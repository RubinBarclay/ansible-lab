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
