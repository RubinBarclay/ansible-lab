#set page(paper: "a4", margin: (x: 2.5cm, y: 2.8cm), numbering: "1")
#set text(font: "Libertinus Serif", size: 11pt, lang: "en")
#set par(justify: true, leading: 0.65em)

#show heading: it => {
  set text(weight: "bold")
  v(0.6em)
  it
  v(0.3em)
}
#show raw: set text(font: "JetBrainsMono Nerd Font", size: 9pt)

#align(center)[
  #text(weight: "bold", size: 18pt)[ansible-lab — Phase 1 Setup Notes]
]

#v(1em)

= Layout

```
~/ansible-lab/
├── ssh/lab_key + lab_key.pub   passphrase-less ed25519 keypair, just for this lab
├── containers/debian-base/
│   ├── Containerfile           Debian (debian:stable-slim), sshd, Python 3, sudo
│   │                           installed for real; nginx + all its deps (including
│   │                           the libpam-cap recommend) fetched with
│   │                           --download-only and left cached, package index
│   │                           left in place, no cleanup of either
│   └── authorized_keys         copy of lab_key.pub, baked into the image for a
│                                non-root lab user (passwordless sudo, key-only
│                                SSH — password auth and root login both disabled)
└── web/index.html              the test page
```

Image: `localhost/ansible-lab/debian-base` (173 MB), builds cleanly.

= What was verified

Verified in a disposable container (built, tested, destroyed separately from
the one used for the hands-on walkthrough, so that one starts from a pristine
container):

- SSH in with `lab_key` works.
- `sudo apt-get install -y nginx` → `Need to get 0 B/2365 kB of archives` — confirmed exact match to the acceptance criterion.
- Copied `index.html`, started nginx, curl from the host through the mapped port returned the page correctly.

= A fix along the way

The first Containerfile draft used `--no-install-recommends` on the nginx
download-only step, which skipped caching `libpam-cap` (a Recommends of
`iproute2`). A plain `apt-get install nginx` later pulled recommends by
default and had to fetch that one package (16.6 kB) — not the "0 B" target.
Fixed by dropping `--no-install-recommends` from that one step so the cache
matches exactly what a default install will ask for.

= Running it yourself

The container has no systemd/init — it's `sshd` as PID 1 — so use
`nginx` / `nginx -s reload` directly, not `systemctl`.

Using container N=1 → SSH 9001, HTTP 9101 (swap N for whichever slot is
being tested):

```sh
# start the container
podman run -d --name lab-test-01 -p 9001:22 -p 9101:80 localhost/ansible-lab/debian-base

# ssh in
ssh -i ~/ansible-lab/ssh/lab_key -p 9001 lab@127.0.0.1

# --- inside the container ---
sudo apt-get install -y nginx     # should report: Need to get 0 B/2365 kB of archives
exit

# copy the test page in and start nginx (no systemd — use the binary directly)
cat ~/ansible-lab/web/index.html | ssh -i ~/ansible-lab/ssh/lab_key -p 9001 lab@127.0.0.1 \
  "sudo tee /var/www/html/index.html >/dev/null && sudo nginx"

# check it from the host
curl http://127.0.0.1:9101/
```

#text(size: 9pt, fill: gray)[
  Note: container names must be unique — if an earlier lab-01 (bound to
  2222/8080) is still running, either `podman rm -f lab-01` first, or rename
  this one (e.g. `--name lab-test-9001`) to run both side by side.
]

= Verified output

```
lab@bc88d10c5758:~$ sudo apt-get install -y nginx
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
The following additional packages will be installed:
  iproute2 libbpf1 libcap2-bin libelf1t64 libmnl0 libpam-cap libtirpc-common libtirpc3t64
  libxtables12 nginx-common
Suggested packages:
  fcgiwrap nginx-doc ssl-cert
The following NEW packages will be installed:
  iproute2 libbpf1 libcap2-bin libelf1t64 libmnl0 libpam-cap libtirpc-common libtirpc3t64
  libxtables12 nginx nginx-common
0 upgraded, 11 newly installed, 0 to remove and 7 not upgraded.
Need to get 0 B/2365 kB of archives.
```

```
$ curl http://127.0.0.1:9101/
<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>ansible-lab</title></head>
<body>
<h1>ansible-lab: phase 1</h1>
<p>Served from a rootless Podman container.</p>
</body>
</html>
```

= Sequential script verification
== containers.sh and sequential.sh
```
❯ podman ps
CONTAINER ID  IMAGE       COMMAND     CREATED     STATUS      PORTS       NAMES

ansible-lab/script on  main
❯ ./containers.sh start 5
started 5 containers

ansible-lab/script on  main
❯ ./sequential.sh 5
debconf: unable to initialize frontend: Dialog
debconf: (Dialog frontend will not work on a dumb terminal, an emacs shell buffer, or without a controlling terminal.)
debconf: falling back to frontend: Readline
debconf: unable to initialize frontend: Readline
debconf: (Can't locate Term/ReadLine.pm in @INC (you may need to install the Term::ReadLine module) (@INC entries checked: /etc/perl /usr/local/lib/x86_64-linux-gnu/perl/5.40.1 /usr/local/share/perl/5.40.1 /usr/lib/x86_64-linux-gnu/perl5/5.40 /usr/share/perl5 /usr/lib/x86_64-linux-gnu/perl-base /usr/lib/x86_64-linux-gnu/perl/5.40 /usr/share/perl/5.40 /usr/local/lib/site_perl) at /usr/share/perl5/Debconf/FrontEnd/Readline.pm line 8, <STDIN> line 11.)
debconf: falling back to frontend: Teletype
debconf: unable to initialize frontend: Teletype
debconf: (This frontend requires a controlling tty.)
debconf: falling back to frontend: Noninteractive
host 1 ok
debconf: unable to initialize frontend: Dialog
debconf: (Dialog frontend will not work on a dumb terminal, an emacs shell buffer, or without a controlling terminal.)
debconf: falling back to frontend: Readline
debconf: unable to initialize frontend: Readline
debconf: (Can't locate Term/ReadLine.pm in @INC (you may need to install the Term::ReadLine module) (@INC entries checked: /etc/perl /usr/local/lib/x86_64-linux-gnu/perl/5.40.1 /usr/local/share/perl/5.40.1 /usr/lib/x86_64-linux-gnu/perl5/5.40 /usr/share/perl5 /usr/lib/x86_64-linux-gnu/perl-base /usr/lib/x86_64-linux-gnu/perl/5.40 /usr/share/perl/5.40 /usr/local/lib/site_perl) at /usr/share/perl5/Debconf/FrontEnd/Readline.pm line 8, <STDIN> line 11.)
debconf: falling back to frontend: Teletype
debconf: unable to initialize frontend: Teletype
debconf: (This frontend requires a controlling tty.)
debconf: falling back to frontend: Noninteractive
host 2 ok
debconf: unable to initialize frontend: Dialog
debconf: (Dialog frontend will not work on a dumb terminal, an emacs shell buffer, or without a controlling terminal.)
debconf: falling back to frontend: Readline
debconf: unable to initialize frontend: Readline
debconf: (Can't locate Term/ReadLine.pm in @INC (you may need to install the Term::ReadLine module) (@INC entries checked: /etc/perl /usr/local/lib/x86_64-linux-gnu/perl/5.40.1 /usr/local/share/perl/5.40.1 /usr/lib/x86_64-linux-gnu/perl5/5.40 /usr/share/perl5 /usr/lib/x86_64-linux-gnu/perl-base /usr/lib/x86_64-linux-gnu/perl/5.40 /usr/share/perl/5.40 /usr/local/lib/site_perl) at /usr/share/perl5/Debconf/FrontEnd/Readline.pm line 8, <STDIN> line 11.)
debconf: falling back to frontend: Teletype
debconf: unable to initialize frontend: Teletype
debconf: (This frontend requires a controlling tty.)
debconf: falling back to frontend: Noninteractive
host 3 ok
debconf: unable to initialize frontend: Dialog
debconf: (Dialog frontend will not work on a dumb terminal, an emacs shell buffer, or without a controlling terminal.)
debconf: falling back to frontend: Readline
debconf: unable to initialize frontend: Readline
debconf: (Can't locate Term/ReadLine.pm in @INC (you may need to install the Term::ReadLine module) (@INC entries checked: /etc/perl /usr/local/lib/x86_64-linux-gnu/perl/5.40.1 /usr/local/share/perl/5.40.1 /usr/lib/x86_64-linux-gnu/perl5/5.40 /usr/share/perl5 /usr/lib/x86_64-linux-gnu/perl-base /usr/lib/x86_64-linux-gnu/perl/5.40 /usr/share/perl/5.40 /usr/local/lib/site_perl) at /usr/share/perl5/Debconf/FrontEnd/Readline.pm line 8, <STDIN> line 11.)
debconf: falling back to frontend: Teletype
debconf: unable to initialize frontend: Teletype
debconf: (This frontend requires a controlling tty.)
debconf: falling back to frontend: Noninteractive
host 4 ok
debconf: unable to initialize frontend: Dialog
debconf: (Dialog frontend will not work on a dumb terminal, an emacs shell buffer, or without a controlling terminal.)
debconf: falling back to frontend: Readline
debconf: unable to initialize frontend: Readline
debconf: (Can't locate Term/ReadLine.pm in @INC (you may need to install the Term::ReadLine module) (@INC entries checked: /etc/perl /usr/local/lib/x86_64-linux-gnu/perl/5.40.1 /usr/local/share/perl/5.40.1 /usr/lib/x86_64-linux-gnu/perl5/5.40 /usr/share/perl5 /usr/lib/x86_64-linux-gnu/perl-base /usr/lib/x86_64-linux-gnu/perl/5.40 /usr/share/perl/5.40 /usr/local/lib/site_perl) at /usr/share/perl5/Debconf/FrontEnd/Readline.pm line 8, <STDIN> line 11.)
debconf: falling back to frontend: Teletype
debconf: unable to initialize frontend: Teletype
debconf: (This frontend requires a controlling tty.)
debconf: falling back to frontend: Noninteractive
host 5 ok
failed: 0/5

ansible-lab/script on  main took 13s
```

== curl
```
❯ curl http://127.0.0.1:9101/
<!DOCTYPE html>
<html>
<head><title>Container #1</title></head>
<body>
  <h1>Container #1</h1>
  <p>Served on port 9101</p>
</body>
</html>

ansible-lab/script on  main
❯ curl http://127.0.0.1:9102
<!DOCTYPE html>
<html>
<head><title>Container #2</title></head>
<body>
  <h1>Container #2</h1>
  <p>Served on port 9102</p>
</body>
</html>

ansible-lab/script on  main
❯ curl http://127.0.0.1:9103
<!DOCTYPE html>
<html>
<head><title>Container #3</title></head>
<body>
  <h1>Container #3</h1>
  <p>Served on port 9103</p>
</body>
</html>

ansible-lab/script on  main
❯ curl http://127.0.0.1:9104
<!DOCTYPE html>
<html>
<head><title>Container #4</title></head>
<body>
  <h1>Container #4</h1>
  <p>Served on port 9104</p>
</body>
</html>

ansible-lab/script on  main
❯ curl http://127.0.0.1:9105
<!DOCTYPE html>
<html>
<head><title>Container #5</title></head>
<body>
  <h1>Container #5</h1>
  <p>Served on port 9105</p>
</body>
</html>
```

== verify.sh
```
❯ podman ps
CONTAINER ID  IMAGE                                     COMMAND            CREATED         STATUS         PORTS                                                 NAMES
c6c69535e779  localhost/ansible-lab/debian-base:latest  /usr/sbin/sshd -D  39 minutes ago  Up 39 minutes  0.0.0.0:9001->22/tcp, 0.0.0.0:9101->9101/tcp, 80/tcp  lab-01
67e9da324ba2  localhost/ansible-lab/debian-base:latest  /usr/sbin/sshd -D  39 minutes ago  Up 39 minutes  0.0.0.0:9002->22/tcp, 0.0.0.0:9102->9102/tcp, 80/tcp  lab-02
ee6e3f22c803  localhost/ansible-lab/debian-base:latest  /usr/sbin/sshd -D  39 minutes ago  Up 39 minutes  0.0.0.0:9003->22/tcp, 0.0.0.0:9103->9103/tcp, 80/tcp  lab-03
9cbd104d431d  localhost/ansible-lab/debian-base:latest  /usr/sbin/sshd -D  39 minutes ago  Up 39 minutes  0.0.0.0:9004->22/tcp, 0.0.0.0:9104->9104/tcp, 80/tcp  lab-04
c8c74910a961  localhost/ansible-lab/debian-base:latest  /usr/sbin/sshd -D  39 minutes ago  Up 39 minutes  0.0.0.0:9005->22/tcp, 0.0.0.0:9105->9105/tcp, 80/tcp  lab-05

ansible-lab/script on  main [?⇡]
❯ chmod +x verify.sh

ansible-lab/script on  main [?⇡]
❯ ./verify.sh 5
host 1 ok (port 9101)
host 2 ok (port 9102)
host 3 ok (port 9103)
host 4 ok (port 9104)
host 5 ok (port 9105)
verified: 5/5 ok

ansible-lab/script on  main [?⇡]
❯ ./containers.sh stop
removed all lab containers
```

= Parallelism: Ansible vs shell scripts

Three Ansible settings get mixed up easily. This pins down what each one
means, how the two bash scripts map onto them, and a small test to check a
claim before relying on it in the report.

== Three settings, not one knob

*forks* — the maximum number of hosts Ansible works on at the same time
(default 5). It's a worker pool: as soon as one host finishes, the next one
starts — a sliding window, not batches of 5.

#text(size: 9pt, fill: gray)[
  Note: the sliding-window behaviour of `forks` is not yet verified here —
  see the test below.
]

*strategy* — how tasks are ordered across hosts.
- *linear* (default): task 1 runs on every host (up to `forks` at a time),
  and only once *all* hosts have finished it does task 2 start anywhere.
- *free*: each host runs through all its tasks at its own pace, not waiting
  on the others.

*serial* — an actual batch mode. `serial: 5` runs the whole play on 5 hosts
at a time; each batch finishes every task before the next batch starts.

```yaml
- hosts: all
  strategy: free   # or: linear (default), or set serial: 5 instead
  tasks:
    - ...
```

== How the bash scripts map onto this

- *Sequential script*: one host at a time, every step for that host, then
  the next. No concurrency at all.
- *Parallel script*: background jobs with `&`, capped with:
  ```sh
  while (( $(jobs -rp | wc -l) >= PARALLEL )); do wait -n; done
  ```
  Also a sliding window — max `PARALLEL` hosts running at once, a new one
  starts the moment one finishes — and each host runs all its steps
  independently of the others. That's the same shape as Ansible's *free*
  strategy, not the default *linear*.

*For the Method section:* set `PARALLEL` equal to Ansible's `forks` (default
5) so the two are comparable, and state explicitly which `strategy` was used.

== To verify: is forks really a sliding window?

10 hosts, run with `ansible-playbook -f 2`. First host sleeps 10 s, the
other nine sleep 1 s:

```yaml
- hosts: all
  gather_facts: false
  tasks:
    - name: sleep to test fork concurrency
      ansible.builtin.command: >
        sleep {{ 10 if inventory_hostname == (groups['all'] | first) else 1 }}
```

~10 s total → sliding window. ~14 s total → batches of 2.

*To-do:* run this test and record the actual result here. The
sliding-window claim for `forks` is not yet verified — unlike the all-hosts
barrier between tasks under `linear`, which is documented behaviour, not an
assumption.

== For the report's "Ansible settings" scenario

- `forks`: 5 vs 15 vs 30
- `strategy`: linear vs free
- optionally: `serial`


= Ansible test commands (Phase 2)
```
nix-shell -p ansible
ansible --version
```
```
cd ~/ansible-lab/ansible
./../script/gen-inventory.sh 1 > inventory.ini      # start with 1 host
../script/containers.sh start 1
ansible web -m ping                                   # SSH + Python working?
ansible-playbook playbook.yml
../script/verify.sh 1
ansible-playbook playbook.yml                         # re-run: expect changed=0
```
== Ansible config verification
```
[nix-shell:~/ansible-lab/ansible]$ ./../script/gen-inventory.sh 15 > inventory.ini

[nix-shell:~/ansible-lab/ansible]$ ../script/containers.sh start 15
started 15 containers

[nix-shell:~/ansible-lab/ansible]$ ansible-playbook playbook.yml

PLAY [Configure web servers] **********************************************************************************************************

TASK [Install nginx] ******************************************************************************************************************
changed: [lab-04]
changed: [lab-05]
changed: [lab-03]
changed: [lab-02]
changed: [lab-01]
changed: [lab-07]
changed: [lab-10]
changed: [lab-06]
changed: [lab-08]
changed: [lab-09]
changed: [lab-11]
changed: [lab-12]
changed: [lab-13]
changed: [lab-15]
changed: [lab-14]

TASK [Render index.html] **************************************************************************************************************
changed: [lab-04]
changed: [lab-02]
changed: [lab-03]
changed: [lab-05]
changed: [lab-01]
changed: [lab-10]
changed: [lab-08]
changed: [lab-06]
changed: [lab-07]
changed: [lab-09]
changed: [lab-15]
changed: [lab-13]
changed: [lab-14]
changed: [lab-11]
changed: [lab-12]

TASK [Set listen port] ****************************************************************************************************************
changed: [lab-05]
changed: [lab-01]
changed: [lab-03]
changed: [lab-04]
changed: [lab-02]
changed: [lab-07]
changed: [lab-06]
changed: [lab-09]
changed: [lab-10]
changed: [lab-08]
changed: [lab-11]
changed: [lab-12]
changed: [lab-14]
changed: [lab-13]
changed: [lab-15]

TASK [Start nginx] ********************************************************************************************************************
changed: [lab-04]
changed: [lab-02]
changed: [lab-01]
changed: [lab-03]
changed: [lab-05]
changed: [lab-06]
changed: [lab-09]
changed: [lab-07]
changed: [lab-08]
changed: [lab-10]
changed: [lab-12]
changed: [lab-11]
changed: [lab-13]
changed: [lab-14]
changed: [lab-15]

RUNNING HANDLER [Reload nginx] ********************************************************************************************************
changed: [lab-04]
changed: [lab-01]
changed: [lab-02]
changed: [lab-03]
changed: [lab-05]
changed: [lab-06]
changed: [lab-08]
changed: [lab-07]
changed: [lab-09]
changed: [lab-10]
changed: [lab-13]
changed: [lab-11]
changed: [lab-14]
changed: [lab-15]
changed: [lab-12]

PLAY RECAP ****************************************************************************************************************************
lab-01                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-02                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-03                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-04                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-05                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-06                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-07                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-08                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-09                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-10                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-11                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-12                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-13                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-14                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
lab-15                     : ok=5    changed=5    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0


[nix-shell:~/ansible-lab/ansible]$ ../script/verify.sh 15
host 1 ok (port 9101)
host 2 ok (port 9102)
host 3 ok (port 9103)
host 4 ok (port 9104)
host 5 ok (port 9105)
host 6 ok (port 9106)
host 7 ok (port 9107)
host 8 ok (port 9108)
host 9 ok (port 9109)
host 10 ok (port 9110)
host 11 ok (port 9111)
host 12 ok (port 9112)
host 13 ok (port 9113)
host 14 ok (port 9114)
host 15 ok (port 9115)
verified: 15/15 ok
```

= run-experiments.sh (hyperfine testing script)
== nix-shell environment
```
cd ~/ansible-lab
nix-shell -p hyperfine jq ansible
```
== first test (1 host, 1 run)
```
[nix-shell:~/ansible-lab]$ HOSTS=1 ./script/run-experiments.sh 1
Benchmark 1: sequential
  Time (abs ≡):         2.904 s               [User: 0.036 s, System: 0.009 s]

Benchmark 2: parallel
  Time (abs ≡):         2.537 s               [User: 0.038 s, System: 0.010 s]

Benchmark 3: ansible
  Time (abs ≡):         5.590 s               [User: 0.994 s, System: 0.327 s]

Summary
  parallel ran
    1.14 times faster than sequential
    2.20 times faster than ansible
Benchmark 1: sequential
  Time (abs ≡):        966.4 ms               [User: 18.8 ms, System: 19.5 ms]

Benchmark 2: parallel
  Time (abs ≡):        981.5 ms               [User: 21.0 ms, System: 20.6 ms]

Benchmark 3: ansible
  Time (abs ≡):         2.976 s               [User: 0.991 s, System: 0.198 s]

Summary
  sequential ran
    1.02 times faster than parallel
    3.08 times faster than ansible
removed all lab containers
results in results/20261217-225710
```

= Ansible settings sweep: which cells are worth running

Why this test only runs at the largest host count, why the swept values are
derived (default / half / full) instead of fixed numbers, and which cells
got cut because they'd just repeat data we already have.

== Why only the largest host count

`forks` is a cap: effective concurrency is `min(forks, num_hosts)`. Testing
default/half/full at smaller host counts doesn't just waste time — it makes
the test meaningless, because "half" and "full" collapse into each other
and into the default once the host count is small enough:

- At a host count equal to the default (5): default, half and full are all
  ≤ 5, so three runs produce one data point three times.
- At a host count where half already exceeds the default: full and half
  are still distinguishable from default, but full and the "genuinely
  uncapped" ceiling don't separate out until the host count is largest.
- Only at the largest host count in `$HOSTS` do all three positions
  (default/half/full) actually impose three different concurrency caps.

So running this only at the largest `n` isn't "good enough to save time" —
it's the only host count where the test measures what it claims to.

`strategy` (linear vs free) doesn't have that same hard requirement — its
cost shows up from per-host straggler variance (linear's barrier only costs
something if one host lags), so it doesn't strictly need the largest n. But
more hosts means more chance of a straggler appearing, so bundling it into
the same run is a reasonable, if softer, choice — not a mathematical
necessity the way forks is. If scale itself turns out to matter for
`strategy`, that's a different test (strategy swept at each n), not this one.

== Why default / half / full, not fixed numbers

The original sketch used fixed literals (5, 15, 30 for forks; 5, 15 for
serial). Those only worked because the scale test's own max happened to be
30 — 15 was "half" and 30 was "full" purely by coincidence. Change `$HOSTS`
to anything else and that coincidence breaks: at 40 hosts, a fixed `30` is
still capped, never reaching the uncapped case the test is supposed to
exercise, and a fixed `15` is no longer half of anything.

So both are now derived from `$SETTINGS_N` (the largest value in `$HOSTS`)
instead:

- *`forks`*: `5` (Ansible's actual cfg default, fixed — this is a real
  configuration default, not a fraction of host count, so it doesn't scale)
  — `$((SETTINGS_N / 2))` (half) — `$SETTINGS_N` (full, guaranteed uncapped
  by construction, for any host count).
- *`serial`*: `5` (fixed batch size equal to the forks default — each batch
  is already saturating the concurrency pool, so this is the cleanest "pure
  batching, no internal throttling" case) — `$((SETTINGS_N / 2))` (half,
  guaranteed ≈2 batches, for any host count). Full is intentionally left
  out — see below.

This keeps the *meaning* of each cell ("uncapped", "two batches") true
regardless of what `$HOSTS` is, instead of true only for one specific list.

== Odd host counts: integer division rounds down

Bash's `$(( ))` does integer division truncated toward zero, so
`$((SETTINGS_N / 2))` floors rather than rounding. At 31 hosts that's
`15`, not `15.5` or `16`. Concretely: `serial=15` over 31 hosts gives
batches of 15, 15, 1 — three batches, not a clean two-way split — so "half"
degrades to "roughly half, plus a small leftover batch" on odd totals
rather than breaking outright. Still a meaningful, reproducible data point,
just worth naming in the Method section rather than assuming an exact 2x
split.

The sharper edge case is a *small* `$SETTINGS_N`, not an odd one: if the
largest host count is small enough that half drops to ≤5, it collides with
the fixed default value, which is why the script dedupes (`sort -un`)
before looping — see `run-experiments.sh.proposed`. For the host counts
actually in scope here (30/40+), this doesn't come up.

== Cells excluded, and why they'd be redundant

- *`forks=5 (default), strategy=linear`* — this is Ansible's cfg default
  with no override, i.e. the exact command already timed as the "ansible"
  entry in Test 1's scale test at the largest host count. Re-running it
  would just reproduce that number under a new label.
- *`serial=full`* (one batch covering every host) — has no batch boundary
  to enforce, so it behaves like not using `serial` at all. Same redundancy
  as the cell above: it duplicates the existing largest-host-count
  scale-test result instead of adding new information. This is why only
  the default and half serial values are tested, not a third "full" value.

Net: of the candidate cells (forks × strategy, plus serial values), two are
dropped for duplicating data the scale test already produced.
