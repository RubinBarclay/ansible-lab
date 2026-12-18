#set page(paper: "a4", margin: (x: 2.5cm, y: 2.8cm), numbering: "1")
#set text(font: "Libertinus Serif", size: 11pt, lang: "en")
#set par(justify: true, leading: 0.65em)

#show heading: it => {
  set text(weight: "bold")
  v(0.6em)
  it
  v(0.3em)
}
#show raw: set text(font: "JetBrainsMono Nerd Font", size: 9.5pt)

#align(center)[
  #text(weight: "bold", size: 20pt)[Network Automation with Ansible]

  #v(0.3em)
  #text(size: 13pt, style: "italic")[
    A Comparison with Shell Scripting for Multi-host Configuration — Project Plan
  ]
]

#v(1em)

= Research questions

+ How do Ansible and shell scripts (sequential and parallel) differ in execution time, failure rate and re-run behaviour when configuring 5, 15 and 30 hosts?
+ How do these differences change as scale (number of hosts) and complexity (idempotency and drift handling) increase, and at what point does Ansible become advantageous?
+ Based on the results of RQ1 and RQ2, under which conditions is a shell script sufficient, and when does Ansible justify its tooling cost?

= Grading criteria

#text(style: "italic")[Rapporten granskas utifrån nedanstående kriterier:]

- Omfattning, minst 9 sidor (ej inräknat formalia-sidor), IMRAD
- Formalia (Försättsblad, innehållsförteckning, sidnumrering, figurnummer, referenser från text till tabeller och figurer mm)
- Abstract och Sammanfattning (100–200 ord)
- Språkkvaliteter (ex: grammatik)
- Syfte och frågeställningar
- Metod
- Resultat och diskussion
- Diagram (du ska i Excel skapa ett diagram över någon del av resultatet och inkludera i rapporten)
- Referensteknik
- Referenslista (minst 10 varav 5 måste vara akademiska referenser)

#text(size: 9pt, fill: gray)[
  Note: the rubric mentions both "Abstract" and "Sammanfattning" — confirm whether
  the course wants a separate Swedish summary section in addition to the English
  abstract before finalizing report.typ's structure.
]

= Port range

```
sshd  9000+N
nginx 9100+N
```

#line(length: 100%, stroke: 0.5pt)

= Phases

== [x] Phase 0: Lock the scope

Decide that RQ1–RQ3 stay as they are, and tier the work:

- *Must:* scale test (5/15/30), three implementations (Ansible, sequential script, parallel script), idempotent re-run
- *Should:* drift scenario, fault injection

*Done when:* you have this list written down.

== [x] Phase 1: One container, working by hand (Podman)

- Enable rootless Podman in the NixOS-WSL config and rebuild. Keep the project folder in the WSL filesystem, not under `/mnt/c`.
- Generate a lab SSH key.
- Write the Containerfile: Debian, sshd, Python 3, and the nginx `.deb` files plus the package index cached in the image (no `apt-get update` at configuration time).
- Build the image, start one container with its SSH and web ports mapped, and SSH in with the key.
- Configure it manually: install nginx from the cached package, copy `index.html`, set the port, restart nginx, and check with curl.

*Done when:* curl returns your page from one container, and the nginx install reports 0 B to download.

== [x] Phase 2: Automate one host, then many

- Turn the manual steps into the sequential shell script, then the parallel variant, then the Ansible playbook. Start with 1 host, then 5.
- Keep the controls identical in all three: the same install flags (`--no-install-recommends` / `install_recommends: false`), no `apt-get update`, the same nginx restart method, and the same SSH host-key settings.
- Write a small helper that creates N containers with unique SSH and web ports, generates the inventory, and runs the curl verification loop.

*Done when:* all three implementations configure 5 hosts correctly from fresh containers.

*My notes:*
+ How to make each website visibly unique for each container?
+ Make very simple sequential bash shell script for steps
+ Make a parallel version of shell script
+ Play around and learn Ansible
+ Make a playbook that does exactly the same thing as shell script
+ Verify with 3–5 hosts

== [ ] Phase 3: Run the experiments

*NOTE:* make a inventory.ini, cfg, and anything ansible needs for 5, 15, 30 hosts. Either a subdir for each, or a simple way to change the values like with the scripts shared vars

- Use `hyperfine` with a reset (`--prepare`) that recreates fresh containers from the image before each run.
- *Must:* scale test at 5, 15 and 30 hosts with N repetitions each, then the idempotent re-run.
- *Should* (if time allows): Ansible settings sweep (`forks` 5 vs 15 vs 30, `strategy` linear vs free, optionally `serial`) — dropped earlier for time, back in scope now; reuse the existing harness and inventories. Drift scenario and fault injection remain open too.
- Record lines of code for each implementation.
- Save all raw output as CSV files.

*Done when:* you have a CSV for each scenario. Don't analyse yet.

== [ ] Phase 4: Charts

Import the CSVs into Excel and make the main chart (time against hosts, one line per implementation), plus a table for failure rate, changes on re-run and lines of code.

*Done when:* you have the one required chart.

== [ ] Phase 5: Write

Start the references in parallel with Phases 1–3: aim for 10+ sources, 5 academic. Search Google Scholar, IEEE Xplore, ACM and the LTU library for terms like "Ansible", "infrastructure as code", "configuration management" and "network automation". Finding the academic ones is usually the bottleneck, so it's better done early than the night before.

Write the sections in this order:

+ Method, right after Phase 2, while the setup is fresh. Include the fairness controls: the cached package that removes network variance, identical flags, the same restart method, fresh containers per run, and the number of repetitions.
+ Results, once the data exists
+ Discussion (including limitations)
+ Introduction and Conclusion
+ Abstract, last

*Done when:* a full draft exists, even a rough one.

== [ ] Phase 6: Review

Check page count (9+), the chart, the reference count and type, and that each RQ is answered somewhere.
