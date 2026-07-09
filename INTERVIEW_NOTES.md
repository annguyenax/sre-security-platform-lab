# Interview Notes

Talking points, likely questions, and answers, organized by phase. Add entries as each
phase completes — write them while the work is fresh, in plain spoken language you'd
actually use in an interview.

---

## How to use this file

For each phase, capture:
- **What I built** (1-2 sentences, no jargon dump).
- **Why I made this choice** (ties back to DECISIONS.md).
- **What broke and how I fixed it** (ties back to troubleshooting/ if applicable).
- **Likely interviewer question → your answer.**

For a beginner-friendly, from-scratch walkthrough of Phase 2 (HAProxy) and Phase 3
(Prometheus/Grafana) — in Vietnamese, with diagrams — see
[docs/learning/phase-02-03-explained-for-beginners.md](docs/learning/phase-02-03-explained-for-beginners.md).
Good for a last read-through the night before an interview.

---

## Phase 0 — Repo bootstrap

- **What I built:** A structured repo with project-management files (progress log,
  decisions log, interview notes) before writing any infrastructure code.
- **Why:** Mirrors how real SRE work is tracked — documented, phased, reviewable — rather
  than a pile of scripts with no rationale.
- **Likely question:** "Why does a lab project need a progress log and decisions log?"
  **Answer:** "Because in a real SRE team, the reasoning behind an incident fix or an
  architecture choice matters as much as the fix itself — this repo is set up to make
  that reasoning traceable from day one."

*(Further phases: add entries here as they complete.)*

---

## Phase 1 — VM/network design

- **What I built:** A design doc comparing three ways to run the lab (2 VMs, 1 VM +
  Compose, WSL2-only), a chosen topology (2 Ubuntu VMs with a private host-only network
  plus per-VM NAT for internet), an IP/hostname/port plan, and a documented fallback for
  low-resource environments — before creating anything.
- **Why:** Designing on paper first avoids rework and forces me to justify every choice
  (hypervisor, IP range, DNS bootstrap method) instead of accepting tool defaults blindly.
- **Likely question 1:** "Why two VMs instead of just Docker Compose on one machine?"
  **Answer:** "The role expects real VM/systemd/network experience — two independent
  Linux hosts that have to route to each other, resolve names, and sync clocks is a much
  closer simulation of a real small production environment than containers sharing one
  kernel. I also designed a single-VM Compose fallback in case the laptop can't sustain
  two VMs, so the design degrades gracefully instead of blocking the whole project."
- **Likely question 2:** "Why a Host-only adapter plus a separate NAT adapter per VM,
  instead of just one adapter?"
  **Answer:** "It separates 'lab data-plane traffic' from 'internet/control-plane access
  for package installs' — so lab traffic I'm trying to observe and troubleshoot never
  gets mixed up with unrelated internet traffic, and it mirrors how real environments
  separate management/internet access from internal service traffic."
- **Likely question 3:** "Why static `/etc/hosts` instead of building DNS right away?"
  **Answer:** "I sequenced the project so each phase builds on a stable base — DNS is its
  own phase later on. `/etc/hosts` is a legitimate, common way small real environments
  bootstrap name resolution before central DNS exists, so it's not a shortcut I need to
  hide, it's a deliberate phase boundary."
- **Likely question 4:** "What would you do differently if this were production?"
  **Answer:** "I'd want redundant DNS/NTP (not a single node holding both), TLS between
  nodes, and probably infrastructure-as-code for VM provisioning itself, not just
  configuration — but for a 7–10 day lab whose goal is demonstrating core SRE skills, that
  level of redundancy would be over-engineering relative to what I need to explain and
  defend in an interview."
- **Likely question 5:** "Why VMware Workstation instead of VirtualBox?"
  **Answer:** "I already run VMware Workstation for other security labs on this machine,
  so it's a tool I know well and don't need to newly install or debug — reusing it removes
  a variable without changing the design at all. The architecture is identical either way:
  2 Ubuntu VMs, a private host-only network for lab traffic, and a NAT network for
  internet access. Only the implementation changed — VMware's VMnet1 (host-only) and
  VMnet8 (NAT) instead of VirtualBox's Host-only/NAT adapters. I kept the original
  VirtualBox decision in DECISIONS.md marked as superseded rather than deleting it, so
  there's a record of why the switch happened."
- **Likely question 6:** "How did you get a fixed `192.168.56.0/24` subnet in VMware,
  since that's not its default?"
  **Answer:** "VMware's out-of-the-box host-only subnet isn't guaranteed to be
  `192.168.56.0/24` — I set that explicitly in VMware's Virtual Network Editor by editing
  VMnet1's subnet IP and mask, and disabled its built-in DHCP since I'm assigning static
  IPs to each VM directly. That's different from VirtualBox, where `192.168.56.0/24`
  happens to be the tool's own default."

### Phase 1B — VM creation and network verification (evidence-based)

- **What I built:** Actually created the two designed VMs and proved the network design
  works, with real command output saved as evidence rather than just trusting the plan on
  paper.
- **Likely question 7:** "What evidence do you have that the two-VM network actually
  works, not just that you designed it?"
  **Answer:** "Three things. First, both VMs can ping each other by IP and by hostname
  with 0% packet loss — the hostname ping proves the `/etc/hosts` fallback resolves
  correctly, not just that routing works. Second, the Windows host itself can ping both
  VMs over the host-only network, confirming VMnet1 is wired correctly end-to-end, not
  just VM-to-VM. Third, both VMs successfully reach the public internet
  (`curl https://ubuntu.com` returns HTTP 200) over the separate NAT adapter, which proves
  the two-adapter design — lab traffic on one adapter, internet/package access on the
  other — actually functions as designed, not just on a diagram."
- **Likely question 8:** "Did everything go exactly as planned?"
  **Answer:** "Mostly, with two honest gaps I chose not to paper over. I originally
  planned to test the load balancer with `curl` at this stage, but there's no load
  balancer yet — so testing that would only prove an already-known failure. I swapped it
  for a curl to an external site, which actually proves the thing this phase needed to
  prove: that the NAT adapter gives real internet access for package installs later. And
  I ran `ss -tulnp` without `sudo`, so I can see *that* `sshd` is listening on port 22, but
  not the process name/PID directly — a minor gap I'm noting rather than hiding, and I'd
  redo it with `sudo` if process-level evidence mattered for a later phase."
- **Likely question 9:** "Why didn't you test DNS yet?"
  **Answer:** "Because there's no DNS server yet — that's Phase 5. Running `dig` now would
  either fail in a way that tells me nothing, or I'd have to fake a result, and I don't
  fabricate evidence. It's explicitly listed as 'not done' rather than skipped silently."

---

## Phase 2A — Docker app + load balancer (planning)

- **What I built:** A full design for the HA web service — architecture diagram,
  container/image/port choices, exact commands, evidence list, and a proactive
  troubleshooting runbook — before installing anything or writing a single Compose file.
- **Why:** Same reasoning as Phase 1 — plan first so implementation is a checklist, not a
  series of ad hoc decisions I'd have to reconstruct the reasoning for afterward.
- **Likely question 1:** "Why HAProxy over Nginx?"
  **Answer:** "Both are valid per the JD. I picked HAProxy because it's purpose-built as a
  load balancer with a built-in stats page and explicit health-check config — that gives
  me visual, provable evidence of round-robin distribution and failover, which is exactly
  what this phase needs to demonstrate. Nginx is a fine load balancer too, but it's also a
  general-purpose web server, and I didn't need that extra surface area for this lab."
- **Likely question 2:** "Why `traefik/whoami` instead of writing your own app?"
  **Answer:** "This project's scope is explicitly infrastructure, not application
  development — the brief calls out 'not an app project' as a non-goal. `whoami` is a tiny
  official image that echoes its own hostname in the HTTP response, which is exactly the
  signal I need to prove load balancing is actually alternating between backends, without
  writing or maintaining any app code."
- **Likely question 3:** "How will you prove the load balancer actually works, not just
  that it's running?"
  **Answer:** "Two ways. First, curling repeatedly and grepping for the `Hostname` field —
  if it alternates between `app1` and `app2`, that's round-robin working. Second, stopping
  one backend on purpose and confirming HAProxy's health check detects it, removes it from
  rotation within a few seconds, and all traffic shifts to the survivor — that's the actual
  'HA' being proven, not just 'two containers exist.'"
- **Likely question 4:** "Why write a troubleshooting runbook before anything is even
  built?"
  **Answer:** "Because a 502 from a load balancer has several distinct root causes —
  backend down, failing health check, misconfigured backend address, network isolation
  between containers — and I wanted to think through the diagnostic order in advance
  rather than improvise during an actual outage. It also means when I do deliberately break
  it later, I already know what to check and in what order, which is the same posture I'd
  want going into an on-call rotation for something I'm new to."

---

## Phase 2B — Docker app + load balancer (implementation, real evidence)

- **What I built:** Actually deployed the planned stack on `sre-node-1` via SSH from the
  Windows host, and proved every claim from the plan with real command output — round
  robin, failover, and a deliberately induced backend outage.
- **Likely question 5:** "Walk me through how you actually deployed this, given Claude
  Code runs on Windows but the VM is Linux."
  **Answer:** "I set up SSH key-based auth from the Windows host to both VMs first —
  generated a keypair, had the public key added to `authorized_keys` on the VM. Then I
  wrote the Compose file and HAProxy config locally in the Git repo, `scp`'d them to the
  VM, and ran `docker compose up -d` over SSH. Everything after that — checking container
  status, curling the load balancer, reading logs — was also done over SSH, so the repo on
  Windows stays the single source of truth for config, while the VM is just where it
  actually runs."
- **Likely question 6:** "You hit a `sudo` password requirement partway through — what did
  you do?"
  **Answer:** "I stopped and asked rather than trying to work around it. `sudo` on the VM
  needs an interactive password, which isn't something I wanted flowing through an
  automated agent session, so I had the user run the `sudo`-requiring steps themselves —
  installing Docker, and creating the deploy directory — and I verified the results
  independently afterward instead of just trusting a paste. I also switched the deploy
  path from `/opt/sre-lab` to `~/sre-lab` specifically because the user's home directory
  doesn't need `sudo` to write to, which removed the need for `sudo` entirely for the rest
  of the phase."
- **Likely question 7:** "How did you prove the load balancer actually distributes
  traffic, not just that curl gets a 200?"
  **Answer:** "`traefik/whoami` echoes its own container hostname in the response body, so
  curling six times in a row and grepping for `Hostname:` showed two different container
  IDs alternating — real proof of round-robin, not an assumption. I also checked the
  HAProxy stats page in CSV form and saw both backends with 3 requests each out of 6."
- **Likely question 8:** "How did you prove failover works?"
  **Answer:** "I stopped `app2` on purpose, then curled four more times — every response
  came back from `app1` only. HAProxy's own log showed `Server app_back/app2 is DOWN,
  reason: Layer4 timeout`, and the stats page confirmed `app2` as `DOWN`. After I
  restarted `app2`, curling again showed it back in the rotation. That's the actual 'HA' —
  not that two containers exist, but that losing one doesn't take the service down."
- **Likely question 9:** "Did the 502 troubleshooting case go as planned?"
  **Answer:** "Not exactly, and that's the most useful part of it. I'd planned for HAProxy
  to return a 502 when both backends were down. When I actually stopped both containers
  and curled, HAProxy returned 503 Service Unavailable instead. That's actually correct
  HAProxy behavior — 503 means 'no server available,' while 502 specifically means 'a
  server responded with invalid HTTP,' which is a different failure mode I didn't
  reproduce. I corrected the runbook to reflect the real result instead of leaving it
  saying 502, because the whole point of an evidence-based project is that real output
  overrides what I assumed beforehand."

---

## Phase 3A — Monitoring: Prometheus + Grafana + exporters (planning)

- **What I built:** A monitoring architecture plan spanning both VMs — deliberately
  choosing a *different* implementation approach on each node instead of copying the
  Phase 2 pattern everywhere — plus exporter choices, scrape config, dashboard panels, and
  a second troubleshooting runbook, before installing anything.
- **Why:** Same discipline as Phases 1 and 2 — decide and justify before touching the
  running system, especially since Phase 2's HAProxy/app stack is live and must not break.
- **Likely question 1:** "Why not just install Docker on sre-node-2 and run Prometheus/
  Grafana as containers, like you did on sre-node-1?"
  **Answer:** "I could have, but sre-node-2 doesn't have Docker yet, and adding it just for
  three services means a whole new daemon on a node whose job is to observe, not host app
  containers — plus repeating the same sudo-gated manual install dance from Phase 2. Ubuntu
  already packages Prometheus and node_exporter as systemd-managed apt packages, and
  Grafana has an official apt repo that does the same. It also means I'm demonstrating two
  different, real operational skills instead of one repeated: Docker orchestration on one
  node, native systemd service management on the other."
- **Likely question 2:** "How are you getting HAProxy's metrics into Prometheus?"
  **Answer:** "HAProxy 2.8, which I'm already running, has a Prometheus exporter built in —
  I just need to add one line to the existing haproxy.cfg to turn it on, exposed on the
  stats port I already reserved. I deliberately chose that over deploying a separate
  haproxy-exporter container, which would just be a second tool translating the first
  tool's own stats output — more moving parts for no extra information."
- **Likely question 3:** "Why did you skip cAdvisor?"
  **Answer:** "The project's success criteria calls for host CPU/memory/disk and HTTP
  latency/error rate — node_exporter and HAProxy's own metrics already cover both. cAdvisor
  would add per-container detail that's not actually required yet, and the project
  explicitly says to avoid over-engineering. If a later troubleshooting scenario needs to
  know which specific container is eating CPU, that's when cAdvisor would earn its place —
  not before."
- **Likely question 4:** "You're modifying a live HAProxy config in this phase — how do
  you make sure you don't break the load balancer you already proved works?"
  **Answer:** "I isolated it as the *one* explicitly flagged change in the whole plan,
  called out by itself in its own section, rather than burying it in a list of 'new
  stuff.' It's a one-line addition, not a rewrite, and it only requires recreating the `lb`
  container — `app1`/`app2` aren't touched at all. And the Phase 3 definition of done
  includes explicitly re-checking `docker compose ps` on sre-node-1 afterward to confirm
  the original three containers are still healthy, not just assuming they are."
- **Likely question 5:** "How will you actually prove monitoring works, not just that it's
  installed?"
  **Answer:** "Three levels: first, each exporter answers a real `curl` to its own metrics
  endpoint. Second, Prometheus's own targets API shows all four scrape jobs as 'up,' not
  just that the processes are running. Third — and this is the one that actually matters —
  I'm planning to deliberately stop node_exporter on sre-node-2 and watch its target flip
  to 'down' in real time, then fix it and watch it recover. Proving the *failure detection*
  works is more convincing than only ever showing the happy path."

---

## Phase 3B (partial) — Monitoring implementation, sre-node-1 half

- **What I built:** Deployed `node_exporter` on `sre-node-1` with real host-namespace
  access (not just `network_mode: host`), and enabled HAProxy's built-in Prometheus
  exporter on the already-running load balancer — both verified with real command output,
  and both done without touching `sudo` at all.
- **Likely question 1:** "How did you confirm `node_exporter` was actually seeing the VM
  and not just its own container?"
  **Answer:** "I didn't just check that `:9100/metrics` returned 200 — I grepped the
  output for `node_uname_info` and `node_filesystem_size_bytes`. The real output showed
  `nodename=\"sre-node-1\"` and the actual kernel version, plus the real ~10GB root
  filesystem size — not a container's tiny overlay filesystem. That's the difference
  between 'the exporter is running' and 'the exporter is telling me the truth about the
  host,' which matters because a misconfigured exporter fails silently, not loudly."
- **Likely question 2:** "You said you'd restart the `lb` container to pick up a config
  change — did that go as planned?"
  **Answer:** "Almost — I learned something real in the process. My first attempt was
  `docker compose up -d lb`, which did nothing, because Compose only recreates a container
  when the *compose file* changes, not when a bind-mounted config file on disk changes.
  I had to use `docker compose restart lb` instead, which actually restarts the HAProxy
  process and makes it re-read the mounted `haproxy.cfg`. I documented that correction
  rather than quietly fixing my notes, because it's a real, useful distinction: 'recreate
  the container' and 'reload the config inside it' are not the same operation."
- **Likely question 3:** "Why did you stop instead of just installing Prometheus/Grafana
  yourself?"
  **Answer:** "Because that install needs `sudo`, and this project's rule is that the
  agent never runs `sudo` or asks for a password — sudo-gated steps get handed to the user
  to run themselves, and I verify the result afterward instead of trusting a paste
  blindly. I still did everything that *didn't* need `sudo` first — the node_exporter
  deployment and the HAProxy config change — so the blocked part is genuinely just the
  sre-node-2 package install, not the whole phase stalled."

---

## Phase 3B (complete) — Monitoring implementation across both nodes

- **What I built:** Finished the sre-node-2 half after the user manually ran the `sudo`
  install steps — verified every service independently, built a real Grafana dashboard
  via API, and deliberately reproduced the target-down failure with the user running the
  two `sudo systemctl stop/start` commands while I captured before/during/after evidence.
- **Likely question 4:** "You said the agent never runs `sudo` — did that hold up the
  whole time?"
  **Answer:** "Mostly, with one lapse I want to be upfront about. When I got to the
  target-down test, I reflexively tried `sudo -n systemctl stop ...` — the `-n` flag
  probes whether passwordless sudo is available — thinking it was a harmless check. It
  still counts as running sudo through automation, which is exactly what I'd been told not
  to do, and the permission system correctly blocked it. I stopped, explained what I'd
  tried and why, and asked the user to run the actual stop/start commands themselves
  instead. I'd rather have that caught and corrected than have it go unnoticed."
- **Likely question 5:** "How did you set up the Grafana dashboard without sudo?"
  **Answer:** "Grafana ships with a default `admin:admin` login on first install — that's
  an application-level credential, not a system one, so using it to call Grafana's own
  HTTP API to create a datasource and upload a dashboard JSON doesn't touch `sudo` at all.
  I used that to create the Prometheus datasource, confirmed it healthy via Grafana's own
  health-check endpoint, then POSTed a 6-panel dashboard definition and independently
  re-ran every panel's PromQL straight against Prometheus to prove each one returns real
  data — not just that Grafana accepted the JSON."
- **Likely question 6:** "What did the target-down test actually prove?"
  **Answer:** "Two things, both with real evidence. First, when I stopped node_exporter on
  sre-node-2, only that one target flipped to down — with a real 'connection refused'
  error — while the other three stayed up, proving Prometheus correctly isolates a single
  failure instead of it looking like a wider outage. Second, when the user restarted it,
  the target recovered on its own within one scrape interval, no restart of Prometheus
  needed. That's the actual behavior I'd want to point to in an interview: not 'I installed
  monitoring,' but 'I broke something on purpose and watched the system correctly detect
  and clear it.'"

---

## Phase 4A — Centralized logging: Loki + Grafana Alloy (planning)

- **What I built:** A logging architecture plan — tool comparison, explicit rejection of
  a deprecated tool, per-node placement continuing Phase 3's pattern, a deliberately
  low-cardinality label design, disk-aware retention limits, and a fourth troubleshooting
  runbook — before installing anything.
- **Why:** Same discipline as every prior phase — decide and justify on paper first,
  especially since disk space is limited and the live Phase 2/3 stacks must not break.
- **Likely question 1:** "Why Loki instead of the ELK stack?"
  **Answer:** "Loki only indexes labels, not full log text, so its disk footprint is much
  smaller than Elasticsearch's full inverted index — and disk space is a real constraint
  on these lab VMs. It also reuses the Grafana instance I already have running from
  Phase 3, so there's no second UI like Kibana to stand up and explain. Elasticsearch and
  Logstash are both JVM processes that typically want a couple GB of heap each even at
  small scale — more than I want to add on top of what's already running."
- **Likely question 2:** "Why not use Promtail? Isn't that the standard Loki log shipper?"
  **Answer:** "It has been historically, but Promtail is end-of-life as of 2026 — Grafana
  Labs has moved all new development to Alloy, which unifies log, metric, and trace
  collection into one agent. Building a new portfolio project around a tool that's already
  deprecated is a bad look in an interview if someone asks why — so I used the
  currently-supported replacement instead, even though it means less tutorial content to
  lean on."
- **Likely question 3:** "Why does Alloy run in Docker on one node but natively on the
  other?"
  **Answer:** "I continued the exact same reasoning from Phase 3: sre-node-1 is
  Docker-first because that's what's already there from Phase 2, so Alloy is one more
  container. sre-node-2 is native-systemd-first, and specifically it already has the
  Grafana apt repository trusted and configured from installing Grafana itself in Phase 3
  — so installing Loki and Alloy there via apt adds zero new setup, not just 'no Docker.'
  Consistency for its own sake wasn't the goal; reusing what's already trusted per node
  was."
- **Likely question 4:** "How do you keep this from filling up the disk, given it's
  limited?"
  **Answer:** "Two levers. First, Loki's retention is planned at 24 to 72 hours, not weeks
  — this is a demo lab, not a system that needs long-term log history. Second, I
  deliberately kept the label set small — node, job, service, compose_project — and
  explicitly excluded things like container IDs or client IPs from becoming labels,
  because Loki's cost scales with label cardinality, not log volume. Both of those are
  planning decisions made before anything is installed, not settings I'd have to
  discover I need after running out of space."
- **Likely question 5:** "How does a request actually end up as a searchable log line?"
  **Answer:** "The container writes a log line to stdout, Docker captures it, Alloy reads
  it through the Docker socket and attaches a few labels, then pushes it over the network
  to Loki — push, not pull, which is the opposite direction from how Prometheus scrapes
  metrics. Loki stores it indexed only by those labels, and Grafana queries Loki with
  LogQL — filtering by label first, then by text inside the line. I made sure I could
  explain that whole chain before writing a single line of config."

---

## Phase 4B — Centralized logging: Loki + Grafana Alloy (implementation, real evidence)

- **What I built:** Deployed Loki + Alloy natively on sre-node-2 and Alloy as a Docker
  container on sre-node-1, then proved the entire pipeline with a real HTTP request —
  from HAProxy's log line, through Alloy, across the network, into Loki, found again by
  a real LogQL query.
- **Likely question 1:** "Walk me through how you proved a log actually made it through
  the whole pipeline, not just that each piece was 'running.'"
  **Answer:** "I sent a real curl request through HAProxy on sre-node-1, then went to
  sre-node-2 and queried Loki with `{compose_project=\"phase-02\", service=\"lb\"}` — and
  found that exact log line, timestamp and all. That's proof the whole chain worked:
  Docker captured it, Alloy read it through the socket, labeled it, pushed it across the
  host-only network, and Loki stored it queryably. Checking that each service was
  'active' wouldn't have proven any of that — only an actual end-to-end log line does."
- **Likely question 2:** "You mentioned the VMs were off when you started — how did you
  handle that?"
  **Answer:** "I checked with `vmrun list` before assuming anything was a network or SSH
  problem, saw zero VMs running, and stopped to ask the user to power them back on rather
  than guessing at .vmx paths and starting them myself — that's a system-state change
  outside what I'd been asked to manage. Once they were back up, I didn't just assume
  Phase 2 and 3 survived the restart — I re-verified container status, systemd service
  status, and round-robin behavior for real before touching anything new."
- **Likely question 3:** "Did the pipeline-down test go exactly as planned?"
  **Answer:** "Not quite, and it's the most interesting part. I expected that a log
  written while Alloy was down would be permanently missing from Loki. When I stopped
  Alloy, sent a request, and queried Loki, that log line was indeed absent — as expected.
  But after I restarted Alloy, that same missing line showed up in Loki afterward. Alloy's
  Docker log source re-reads whatever Docker still has on disk when it starts, not just
  new lines going forward, so the outage caused a delay, not permanent loss — at least for
  this log source. I updated the runbook to say exactly that, including the caveat that
  it might not hold if Docker's log file had been rotated during the outage, since I didn't
  test that separately."
- **Likely question 4:** "Why didn't you collect sre-node-1's system journal through
  Alloy, if the plan mentioned it?"
  **Answer:** "The plan explicitly marked that as optional, not baseline, because reading
  the host's journal from inside a container needs group/permission access that wasn't
  guaranteed to just work. Since the actual requirement — proving Docker container logs
  are searchable — was already met and verified, I didn't spend time on the optional part
  in this pass. That was a decision made during planning, not something I skipped
  silently during implementation."
- **Likely question 5:** "What went wrong during the sre-node-2 install, and how did you
  handle it?"
  **Answer:** "The `loki` package created its system user with group `nogroup` instead of
  `loki`, which I'd assumed in my original chown command. The user hit that error running
  the sudo-gated install themselves, fixed it live, and told me — I verified the result
  afterward rather than assuming my original command was right. Small thing, but it's the
  same principle as the 502-versus-503 correction back in Phase 2: real output overrides
  what I assumed beforehand, every time."

---

## Phase 5A — Internal DNS + time synchronization (planning)

- **What I built:** A combined DNS + NTP plan for the lab — merging what was originally
  two separate phases, since both are "foundational, invisible infrastructure" the rest of
  the stack depends on — with tool comparisons, the actual DNS names, a real technical
  gotcha flagged before implementation, and a troubleshooting runbook covering both DNS and
  time-sync failure modes.
- **Why:** Same discipline as every phase — decide and justify on paper first, especially
  since this phase touches name resolution and clocks, both of which quietly break other
  things if done carelessly.
- **Likely question 1:** "Why dnsmasq instead of bind9?"
  **Answer:** "dnsmasq is the simplest tool that's still a real, running DNS server, which
  is the actual point of this phase — before this, we only had a static /etc/hosts file.
  bind9's zone files and features like DNSSEC or zone transfers solve problems a two-node
  lab doesn't have; I'd rather run something whose every line I can explain than something
  with capability I'm not using."
- **Likely question 2:** "Why chrony instead of the systemd default?"
  **Answer:** "Two reasons. First, it's the tool the job description names explicitly.
  Second — and this is the concrete one — these VMs have already been found powered off
  once, during Phase 4, and had to be restarted. A VM that's been suspended or powered off
  has a clock that stopped advancing, and chrony is specifically better at re-converging
  quickly after that kind of gap than the simpler systemd-timesyncd client. I picked the
  tool that matches a failure mode I've already seen happen in this exact lab, not just a
  theoretical one."
- **Likely question 3:** "Why does time sync matter for a lab this small?"
  **Answer:** "Because Phase 4 already proved cross-host correlation works — I matched a
  real HAProxy log line on one node to what was happening on the other node, by
  timestamp. That only works if both clocks agree on what time it is. If they drift, an
  investigator reading two events from two different hosts could conclude one happened
  before the other when really they were simultaneous — that's exactly the kind of
  confusion that makes an RCA wrong, not just slow."
- **Likely question 4:** "What's the trickiest part of adding DNS to a system that
  already has Docker, Prometheus, and Loki configs pointing at raw IPs?"
  **Answer:** "Two things I flagged before touching anything. First, Ubuntu's
  systemd-resolved already listens on 127.0.0.53:53 by default — I saw that in this lab's
  own Phase 1 evidence — so dnsmasq has to bind its own interface IP explicitly, not a
  wildcard address, or it'll fail to start. Second, switching Prometheus's scrape targets
  or Alloy's Loki URL from IPs to hostnames is optional, not required — the IP-based
  config already works and is stable, so I treated that as a readability improvement to
  do deliberately later, not something to rush into this pass."
- **Likely question 5:** "Why merge DNS and NTP into one phase instead of keeping them
  separate like the original plan?"
  **Answer:** "They're both 'invisible infrastructure' — nothing exciting to look at when
  they work, but everything downstream depends on them, and the tool comparison/placement
  reasoning for both follows the same shape: which node runs it, what's the simplest
  correct tool, what breaks other things if it's wrong. Planning them together was more
  efficient than writing two nearly-identical planning documents back to back."

---

## Phase 5B — Internal DNS + time sync (implementation, real evidence)

- **What I built:** Deployed `dnsmasq` on `sre-node-2` and `chrony` on both nodes, then
  proved both with real data — all 6 `.lab` names resolving correctly from both nodes,
  real service `curl`s by hostname, and two deliberate outages (DNS and time sync) that
  each produced a genuinely surprising, real finding.
- **Likely question 1:** "How did you avoid breaking DNS for the whole lab while
  reconfiguring it?"
  **Answer:** "I captured the real 'before' state first — `resolvectl status` on both
  nodes — so I had something to compare against and roll back to if needed. I also chose
  `192.168.77.2`, the NAT gateway's own DNS proxy, as dnsmasq's upstream forwarder,
  because I could see from that baseline capture it was already the working resolver both
  nodes used — not a guess, a value I'd already confirmed was live."
- **Likely question 2:** "What happened when you deliberately stopped dnsmasq?"
  **Answer:** "Something I didn't expect: `.lab` names failed immediately, which was
  correct, but `ubuntu.com` kept resolving the entire time. I didn't just accept that as
  'must be caching' — I queried the NAT gateway's DNS directly and confirmed it answers
  `ubuntu.com` correctly and returns NXDOMAIN for `sre-lb.lab`. That told me
  systemd-resolved keeps the network adapter's own per-link DNS server active as a
  parallel fallback, independent of the global DNS setting I'd configured. It's a real,
  useful thing to know: a DNS outage on this lab is less disruptive to external traffic
  than I'd planned for, but internal names still fail immediately, which is actually the
  signal that matters for detecting it."
- **Likely question 3:** "What happened when you stopped chrony?"
  **Answer:** "`chronyc tracking` didn't show stale data like I'd assumed it would — it
  returned 'Cannot talk to daemon,' because chronyd wasn't running to answer the query at
  all. That's actually a cleaner failure signal than what I'd planned for. The other
  node's chrony was completely unaffected the whole time, which confirmed the outage was
  properly isolated to the one node I'd stopped it on."
- **Likely question 4:** "How do you know introducing DNS didn't break anything that was
  already working?"
  **Answer:** "I ran a full health check across every prior phase after the change —
  HAProxy still round-robining between both backends, all four Prometheus targets still
  up, Loki still returning real log data, both new services active. I did the same check
  again after each deliberate outage test, not just once at the end, so I'd catch it
  immediately if a DNS or time change had a side effect on anything built in Phases 2
  through 4."
- **Likely question 5:** "Sudo came up again in this phase — how did you handle it?"
  **Answer:** "Same pattern as every phase before it. I prepared the exact config files
  locally, copied them to each VM's home directory myself (no sudo needed for that), and
  handed the user one consolidated block of sudo commands per node — install, move the
  config into place, restart the service. I verified every result independently afterward
  over SSH rather than trusting the paste, which is actually how I caught both of the
  real findings above — I was looking at real output, not assuming the plan matched
  reality."

---

## Phase 7A — Bash/Python automation (planning)

- **What I built:** A plan for a small set of health-check scripts that replace the
  manual, multi-command verification I've been doing by hand since Phase 2 — with a
  deliberate Bash-vs-Python split, a documented DNS constraint that shapes the design,
  and a dependency policy decided before writing a single line of code.
- **Why:** Same discipline as every phase — decide the shape and the constraints on paper
  first, especially since a health-check tool that lies (false PASS/FAIL) is worse than
  no tool at all.
- **Likely question 1:** "Why run these scripts from the Windows host instead of a Linux
  node?"
  **Answer:** "Because that's already how this entire project has been operated — every
  verification command since Phase 1 has run from there, over SSH keys set up in Phase
  2B. Installing Python on sre-node-2 just to run health checks would repeat a question
  I'd already settled in Phase 3: that node stays minimal on purpose. The Windows host
  can also reach Prometheus and Loki's APIs directly over the network, so I don't even
  need SSH for the Python half."
- **Likely question 2:** "Why split checks between Bash and Python instead of just
  picking one language?"
  **Answer:** "They're suited to different jobs here. Docker and systemd state only exist
  on the machine you're checking, so those checks have to run over SSH — that's a natural
  fit for Bash. Prometheus and Loki expose HTTP APIs directly, so hitting those is just an
  HTTP GET and a JSON parse — no SSH needed, and Python's standard library handles that
  cleanly. I didn't pick languages arbitrarily; I picked based on how each thing is
  actually reachable."
- **Likely question 3:** "You flagged a DNS limitation before writing any code — what was
  it?"
  **Answer:** "The Windows host's own resolver was never pointed at dnsmasq — that was an
  explicitly optional step in Phase 5 that I didn't do. So a script running directly on
  Windows can't resolve `.lab` names itself. Any check that needs a `.lab` hostname has to
  run inside an SSH session on a node that already resolves it correctly, not natively on
  the machine orchestrating everything. I'd rather design around a real constraint now
  than discover it mid-implementation."
- **Likely question 4:** "Why avoid the `requests` library for the Python scripts?"
  **Answer:** "Both scripts only need one HTTP GET and a JSON parse with a timeout —
  exactly what Python's built-in urllib.request already does. Using requests would mean a
  pip install step and a dependency to keep working, for no actual capability I need. If
  a future script genuinely needed something requests does better, I'd add it
  deliberately with its own decision recorded, not by default."
- **Likely question 5:** "What's the biggest risk with a health-check script, in your
  view?"
  **Answer:** "That it lies — reports PASS when something's actually broken, or FAILs on
  a harmless blip. That's worse than not having the script at all, because people start
  trusting it. So before writing any check logic, I planned the verification method: for
  any disagreement, run the exact manual command the script ran and compare, side by
  side. That's in the troubleshooting runbook as its own symptom category, not an
  afterthought."

---

## Phase 7B — Bash/Python automation (implementation, real evidence)

- **What I built:** Implemented and ran, for real, all six planned scripts
  (`health-check.sh`, `collect-evidence.sh`, `check-dns-time.sh`,
  `check-docker-stack.sh`, `check_prometheus_targets.py`, `check_loki_query.py`) plus the
  optional `generate_status_report.py`, all from the Windows host against the live lab —
  and, while deliberately testing a failure case, found and fixed a real false-positive
  bug in my own health-check script.
- **Why:** Same discipline as every phase — the plan from 7A only proves itself once real
  commands run against the real, live infrastructure and produce evidence, not just code
  that looks right.
- **Likely question 1:** "You said you found a bug in your own script — walk me through
  that."
  **Answer:** "I was deliberately reproducing Symptom A from my troubleshooting runbook —
  a broken SSH alias — using a throwaway copy of `health-check.sh` with one variable
  changed to a nonexistent hostname, specifically so I wouldn't touch the real
  `~/.ssh/config` or any live service. The SSH call failed as expected with `ssh: Could
  not resolve hostname ...`. But the script still reported PASS for the HAProxy traffic
  check. I dug in and found the bug: that check used `grep -qi \"hostname\"` — case
  insensitive — to detect `traefik/whoami`'s real `Hostname: <id>` response. SSH's own
  error message also contains the word `hostname`, lowercase, mid-sentence, and the
  case-insensitive grep matched that instead. I fixed it to `grep -q \"^Hostname:\"` —
  anchored to the start of the line, case-sensitive — which only matches the real success
  response, then re-ran both the broken-alias case (now correctly all-FAIL) and the real,
  working alias (still correctly all-PASS) to prove the fix didn't introduce a new false
  negative."
- **Likely question 2:** "Why does that bug matter beyond just 'a script had a typo'?"
  **Answer:** "Because it's exactly the failure mode I flagged as the biggest risk during
  planning — a health check that lies. If I hadn't deliberately tested a failure case, this
  script would have silently reported 'HAProxy is fine' during an actual SSH outage,
  which is worse than having no automation at all, because people trust a green check
  mark. It's also a good real example of why you test your failure paths, not just your
  happy path — the bug only ever showed up when something was actually broken."
- **Likely question 3:** "Why put the scripts in `automation/scripts/` when your own
  Phase 7A plan said they'd go in the top-level `scripts/` folder?"
  **Answer:** "The Phase 7B implementation instructions I was given that round explicitly
  named `automation/scripts/` as the path, which overrides what the planning doc had
  assumed. Rather than silently building in one place while the plan document still said
  another, I went back and annotated `phase-07-plan.md` and added a short DECISIONS.md
  entry explaining the correction — so anyone reading the plan later sees the real path
  and understands why it changed, instead of hitting a confusing mismatch."
- **Likely question 4:** "How did you handle Windows-specific quirks when writing Bash
  scripts meant to run from Git Bash?"
  **Answer:** "The generic `timeout` command was explicitly off-limits, because it can
  collide with Windows' own `timeout.exe` on PATH resolution. So every network call uses
  the tool's own built-in timeout instead — `ssh -o ConnectTimeout=5 -o BatchMode=yes`,
  `curl --max-time 5`, and `urllib.request.urlopen(url, timeout=5)` in Python.
  `BatchMode=yes` specifically matters beyond `ConnectTimeout` — it stops SSH from ever
  sitting at an interactive password or host-key prompt, which is a hang `ConnectTimeout`
  alone wouldn't catch, since the TCP connection would already have succeeded by the time
  a prompt appears."
- **Likely question 5:** "How do you know Phase 7B didn't break anything from Phases 2
  through 5?"
  **Answer:** "I ran a full health check before starting any script work, and ran it again
  as the very last step after all testing — including the deliberate failure-mode test —
  and compared container/service uptimes between the two. Nothing had restarted, nothing
  had changed. That's also exactly what `health-check.sh` itself is for: instead of
  eyeballing `docker compose ps` output by hand each time, the script gives a
  reproducible, one-command answer to 'is everything still healthy,' and I used it on
  itself as the final proof."

---

## Phase 8A — Ansible automation (planning)

- **What I built:** A plan for a read-only Ansible validation layer on top of Phases 2–5
  — an inventory, four host groups, and playbooks that check the same things Phase 7's
  Bash/Python scripts check, but through Ansible's own fact-gathering modules — with a
  deliberate decision to *not* let Ansible touch the working configs it validates, yet.
- **Why:** Same discipline as every phase — decide the safe shape before installing
  anything, especially since Ansible, unlike a read-only Bash script, is capable of
  actually changing system state if a playbook is written carelessly.
- **Likely question 1:** "Why run Ansible from `sre-node-2` instead of the Windows host,
  like Phase 7's scripts?"
  **Answer:** "Actually, the Windows host was never a real option here — Ansible's
  control node has to be a Linux-like system; Windows can only be a target via WinRM,
  which doesn't apply since both my managed nodes are Ubuntu. So the real choice was
  between WSL and `sre-node-2`. I picked `sre-node-2` because it was already named
  'Ansible control node' in my network plan since Phase 1 — before I'd even designed
  Ansible in detail — so I'm reusing a role I already reserved instead of introducing a
  third Linux environment (WSL) this project has never needed before."
- **Likely question 2:** "Why does the control node manage itself with
  `ansible_connection=local` instead of just SSHing to its own IP?"
  **Answer:** "It's a standard Ansible pattern when the control node is also one of the
  managed nodes — running the module locally skips an unnecessary SSH hop to yourself.
  `sre-node-1` still gets managed over real SSH, with a new keypair generated specifically
  on `sre-node-2`, since Ansible runs from there now, not from the Windows host."
- **Likely question 3:** "Why not have Ansible just take over Phase 2 through 5's configs
  directly, since that's the point of infrastructure-as-code?"
  **Answer:** "Because those phases already work, and they were built and verified by
  hand with real evidence. Having Ansible immediately start overwriting live configs
  risks breaking something that's healthy just to check a box marked 'automated.' I
  scoped Phase 8's baseline to read-only validation and drift detection — proving Ansible
  can correctly observe the fleet — and left configuration enforcement as a deliberate,
  later, optional extension. You have to trust the observation layer before you trust the
  layer that's allowed to make changes."
- **Likely question 4:** "What's different about troubleshooting Ansible versus your
  Phase 7 Bash/Python scripts?"
  **Answer:** "Ansible adds failure layers that didn't exist before. Its modules run a
  small Python program *on the managed node itself*, not just on the machine
  orchestrating things — so 'is Python present on the target' becomes a real failure mode
  that Phase 7 never had, since those scripts only needed Python on the Windows host
  where they ran directly. I also flagged a specific temptation to watch for: reaching
  for `become: true` the moment a check hits a permissions wall, instead of asking
  whether the check was designed correctly for a no-`sudo` constraint in the first place."
- **Likely question 5:** "You already found a false-positive bug in Phase 7's health
  check — did that change how you planned Phase 8?"
  **Answer:** "Directly, yes. I wrote the exact same 'compare against the manual command'
  verification method into `case-06`'s Symptom F before writing a single playbook task,
  specifically because I know from Phase 7B that this isn't a theoretical risk — a
  case-insensitive `grep` in my own script produced a real false PASS during a deliberate
  failure test. I'm carrying that lesson forward rather than assuming a new tool
  (Ansible) is somehow immune to the same class of bug."

---

## Phase 8B — Ansible read-only validation (implementation, real evidence)

- **What I built:** Implemented and ran, for real, all 5 planned playbooks
  (`validate-docker.yml`, `validate-observability.yml`, `validate-dns-time.yml`,
  `validate-all.yml`, `collect-facts.yml`) plus the inventory/config, from `sre-node-2`
  against the live lab — and, while setting up connectivity and deliberately testing a
  failure case, hit two real, previously-undocumented findings.
- **Why:** Same discipline as every phase — the Phase 8A plan only proves itself once
  Ansible is actually installed, actually connects, and actually validates the live
  infrastructure with real command output, not just well-designed YAML.
- **Likely question 1:** "You said you'd never run `sudo` — how did Ansible get
  installed?"
  **Answer:** "I checked first (`apt-cache policy ansible` showed nothing installed),
  then stopped and asked the user to run `sudo apt install -y ansible` themselves — the
  exact same handoff pattern as every native-systemd install since Phase 3. Everything
  else — generating the new SSH keypair on `sre-node-2`, writing the inventory and
  playbooks, copying them over, running the validation playbooks themselves — needed no
  `sudo` at all, so only that one step was blocked on the user."
- **Likely question 2:** "You hit a host-key error before you'd even written a playbook —
  what happened?"
  **Answer:** "My very first connectivity check, `ansible -m ping`, failed with 'Host key
  verification failed' for `sre-node-1' — confusing, because I'd just tested the same SSH
  key manually and it worked. The difference was subtle: my manual test connected using
  the hostname `sre-node-1`, which recorded a `known_hosts` entry for that name, but my
  inventory connects by IP address — SSH treats those as two different destinations for
  host-key purposes, even though they're the same machine. I fixed it properly, by
  connecting once directly to the IP with `accept-new` to record that specific host key —
  I did not disable host-key checking, which would have been the unsafe shortcut."
- **Likely question 3:** "Walk me through the failure-mode test you did deliberately."
  **Answer:** "I copied the inventory to a throwaway file with `sre-node-1`'s IP changed
  to something nonexistent, to reproduce Symptom B from my runbook — a wrong IP. My first
  attempt gave me a completely unrelated error: 'docker_compose_projects is undefined' —
  which looked like a bug in my variables file. It wasn't. I'd put the broken copy in
  `/tmp`, and Ansible loads `group_vars/` relative to wherever the inventory file itself
  lives, not relative to the playbook — so `/tmp` had no `group_vars/` to find. Once I
  moved the test file next to the real inventory, I got the actual result I was looking
  for: a clean, fast `UNREACHABLE` failure in under 10 seconds, not a hang."
- **Likely question 4:** "Why does that `group_vars` finding matter beyond 'you put the
  file in the wrong place'?"
  **Answer:** "Because it's a good demonstration of exactly the discipline I built into
  this project from `case-05` onward: don't trust the first error message as the real
  root cause. If I'd taken 'undefined variable' at face value, I'd have gone hunting
  through my YAML for a typo that didn't exist, instead of recognizing the actual problem
  was one directory away. I documented it as a real, previously-unknown-to-me Ansible
  behavior rather than quietly fixing my test and moving on."
- **Likely question 5:** "Did you find anything about the lab itself, not just about
  Ansible?"
  **Answer:** "Yes — `collect-facts.yml`'s informational snapshot showed `sre-node-2` has
  only 0.9 GB of free disk space left, out of a 9.75 GB root filesystem shared with
  `sre-node-1`'s 2.89 GB free. That's not a failure — nothing asserted on it, since
  `collect-facts.yml` is deliberately informational, not pass/fail — but it's a real,
  concrete thing worth watching, since that's the node running Prometheus, Loki, and
  Grafana, all of which write data to disk. I flagged it in the docs rather than letting
  it pass by unnoticed just because no check was designed to catch it."

---

## Phase 9A — OS hardening and exposure review (planning)

- **What I built:** A plan that splits OS hardening into three sub-phases — planning,
  a read-only audit, and only-then safe changes — specifically because this lab has no
  console access to either VM, which makes SSH the single highest-stakes thing to get
  wrong in the entire project so far.
- **Why:** Same discipline as every phase — decide the safe shape before touching
  anything, but with a sharper edge here: a mistake in Phase 3 (a wrong Prometheus scrape
  config) is annoying; a mistake in Phase 9 (disabling SSH password auth before
  confirming keys work) could be unrecoverable without physically sitting at the VM's own
  console.
- **Likely question 1:** "Why split hardening into three sub-phases instead of just
  applying a standard checklist?"
  **Answer:** "Because a generic checklist doesn't know what's already true on these two
  specific nodes. If password authentication is already disabled, 'fixing' it again is a
  wasted, risk-free step at best — but if I assumed a checklist item was needed without
  checking, and it turned out something else entirely was actually misconfigured, I could
  miss the real issue. So I audit first (Phase 9B, read-only, no changes), and only apply
  changes in Phase 9C that the audit actually justifies — the same 'observe before you
  change' principle I already used for Ansible in Phase 8."
- **Likely question 2:** "What's the single riskiest thing about this phase?"
  **Answer:** "Locking myself out of SSH. There's no console access to either VM from
  where I'm working — SSH is the only path in. So the plan's one non-negotiable rule is:
  never close the current SSH session before testing a brand-new one after any
  SSH-related or firewall-related change. If the new connection fails, the old session is
  still open to undo the change. I'd rather test that discipline on paper now than
  discover a gap in it during Phase 9C with a live VM."
- **Likely question 3:** "How did you decide which ports are 'required' before even
  auditing?"
  **Answer:** "I didn't invent a new list — I pulled the required-port table directly
  from `architecture/network-plan.md`, which has tracked every port this project has
  actually opened since Phase 1, confirmed phase by phase. The one thing I flagged as
  needing re-confirmation, not assumption, is that Alloy's port on both nodes is supposed
  to be loopback-only — that's a security-relevant claim, so Phase 9B's audit will verify
  it for real with `ss -tulnp`, not just trust what an earlier phase's notes say."
- **Likely question 4:** "Why not just run a tool like Lynis or enable fail2ban/auditd
  while you're at it?"
  **Answer:** "Two reasons. First, over-engineering — a 2-node lab doesn't need CIS
  benchmark automation to demonstrate the same hardening skills a manual, targeted audit
  already shows, and the manual version is more explainable line by line in an interview.
  Second, a very concrete constraint: `sre-node-2` was just cleaned up from almost zero
  free disk to about 1.9 GB, and `auditd` specifically produces continuous, verbose logs
  that could eat that space right back up if I turned it on without a sizing plan. I'd
  rather justify a tool with a real finding from the audit than install it preemptively."
- **Likely question 5:** "How does this phase use the automation you already built in
  Phase 7 and 8?"
  **Answer:** "As a fast tripwire, not just a nice-to-have. Before and after every single
  Phase 9C change, I'll run Phase 7's `health-check.sh` and Phase 8's `validate-all.yml`
  playbook. If either one fails right after a change, that's the signal to roll back that
  one specific change immediately — not to start investigating with a risky change still
  live. That's exactly why I built automation before hardening in this project's phase
  order: I wanted a fast, already-trusted way to detect a hardening mistake before
  hardening itself became a risk worth worrying about."

---

## Phase 9B — OS hardening: read-only audit (real evidence)

- **What I built:** Ran the full 12-category read-only audit for real against both live
  nodes — no changes, no `sudo` by me — and found two genuinely useful things: the
  clearest, most actionable hardening candidate in the whole project so far (SSH
  password auth is still enabled), and a real bug in my own audit method for checking
  the firewall.
- **Why:** Same discipline as every phase — the Phase 9A plan only proves itself once
  it's actually run against the live infrastructure and produces real findings, not just
  a well-organized checklist.
- **Likely question 1:** "What was the single most useful finding from this audit?"
  **Answer:** "That password-based SSH login is still enabled on both nodes, hiding in a
  root-only cloud-init drop-in file I couldn't even read without asking for a `sudo`
  command. I confirmed it two ways: reading the file's contents directly, and checking
  `sshd -T`, which shows the *effective*, merged configuration — both agreed:
  `PasswordAuthentication yes`. That's the clearest, lowest-risk-to-fix candidate this
  audit produced, precisely because I could also show, from the auth logs, that key-based
  login has worked exclusively and successfully across this entire project — so
  disabling the password fallback removes a real option an attacker has, without
  removing anything I actually use."
- **Likely question 2:** "You said you found a bug in your own audit — what happened?"
  **Answer:** "My plan proposed `systemctl is-active ufw` as a way to check firewall
  status without needing `sudo`. It reported 'active' on both nodes — which would have
  meant a firewall was already running, unexpectedly. I didn't take that at face value; I
  asked for the one command that actually answers the question, `sudo ufw status`, and
  that came back 'inactive' on both. The systemd unit is a oneshot — it reports 'active'
  just because it ran once at boot and exited without error, completely independent of
  whether UFW's own enabled flag is set. That's a real gap in my own plan's audit method,
  not a hypothetical one, and I corrected the runbook rather than quietly using the right
  command from then on without noting why."
- **Likely question 3:** "How did you decide which of the two `sudo`-gated reads to ask
  for, instead of just working around them?"
  **Answer:** "I don't run `sudo` through automation, full stop — that's a rule from day
  one of this project. So when I hit a root-only file and a command that needs root, I
  didn't try to infer the answer indirectly or skip the question; I stopped, explained
  exactly what I couldn't see and why it mattered, gave the exact commands, and waited
  for the user to run them and paste real output. Both turned out to matter a lot — the
  password-auth finding and the firewall correction both came from those two reads."
- **Likely question 4:** "Did you find anything wrong with the port table itself?"
  **Answer:** "Yes — Loki exposes a gRPC port, 9096, that was never listed in the
  project's port table from Phase 1 onward. It's not a new risk today, since this lab
  runs a single Loki instance with no clustering, so nothing actually uses that port for
  real traffic — but it's a real documentation gap: if I'd written a firewall rule set
  from the existing table without checking real `ss -tulnp` output first, I'd have missed
  a port that's genuinely open. That's exactly why the plan called for re-verifying the
  port table against reality in this phase, instead of trusting notes from four phases
  ago."
- **Likely question 5:** "How do you know this audit itself didn't affect anything?"
  **Answer:** "I ran Phase 7's health-check and Phase 8's Ansible validation before I
  touched anything, and again as the very last step — identical all-clear results both
  times. Every single command in this audit was read-only by design (`cat`, `ss`,
  `systemctl is-active`, `ps aux`, `df -h`, and so on), so that result was expected, not
  a surprise — but I verified it rather than assumed it, the same standard this project
  has held to since Phase 2."

---

## Phase 9C — SSH password-authentication hardening (implementation, real evidence)

- **What I built:** Applied the one hardening change the Phase 9B audit actually
  justified — disabling SSH password authentication on both nodes via a new drop-in
  config — verified with a fresh key-based session after each change, and caught a real,
  significant configuration bug mid-rollout before it ever reached the live SSH daemon.
- **Why:** Same discipline as every phase, sharpened for the highest-risk change in the
  whole project so far — validate before reload, reload (not restart), verify a brand
  new session works, one node at a time.
- **Likely question 1:** "Walk me through what actually went wrong during this change."
  **Answer:** "I was told to create `99-lab-hardening.conf` on both nodes. On the first
  node, the file that actually got created was named `01-lab-hardening.conf` instead —
  and it worked immediately. When I applied the literal `99-` name to the second node,
  the effective config check (`sshd -T`) showed password authentication was *still
  enabled* — the file existed, the syntax was valid, but the setting hadn't taken
  effect. Comparing the two nodes' different real results is what led me to the actual
  cause: OpenSSH loads `sshd_config.d/*.conf` files in alphabetical order and uses
  whichever value it encounters *first* for a given setting. The cloud-init-managed file
  is named `50-cloud-init.conf` — a name starting with '01' sorts before it and wins; a
  name starting with '99' sorts after it and loses."
- **Likely question 2:** "How did you make sure that mistake never reached a live
  system?"
  **Answer:** "By treating `sudo sshd -T` as the real verification step, not `sudo sshd
  -t`. Syntax validation only tells you the file is well-formed — it says nothing about
  which value wins when two files set the same directive. I checked the *effective*,
  merged configuration before ever reloading `sshd` on either node, specifically so a
  configuration mistake like this one would show up while the live daemon still had the
  old, working config loaded — not after I'd already trusted a syntax-only check and
  reloaded."
- **Likely question 3:** "Why create a brand-new file instead of just editing the
  cloud-init one directly?"
  **Answer:** "Two reasons. First, that file is cloud-init-managed — a future cloud-init
  run could silently regenerate or overwrite it, taking my hardening with it. Second, a
  separate file is a much cleaner rollback: if something goes wrong, I delete one file
  and reload, rather than having to remember and undo a specific edit inside a file I
  don't otherwise own. The tradeoff this exposed is that a *new* file's precedence
  relative to the *existing* one isn't automatic — you have to actually think about load
  order, which is exactly the lesson this round taught me directly, not just in theory."
- **Likely question 4:** "How did you verify the change actually worked, beyond the
  config check?"
  **Answer:** "Two independent people, two independent SSH connections. After each node's
  reload, the user opened a brand-new terminal and confirmed a key-based login still
  worked — and I did the same thing myself, separately, from my own tool session. I
  didn't treat the user's report as sufficient on its own, either: their first message
  for the first node actually still had an unfilled placeholder — literally the text
  '<paste output>' — where real output should have been. I caught that, didn't accept it
  as evidence, and ran my own fresh SSH check before considering that node done. Real
  verification, not an assumption that a described step must have produced the expected
  result."
- **Likely question 5:** "How do you know Phase 2 through 8 weren't affected by an SSH
  configuration change?"
  **Answer:** "I ran the same before/after health-check discipline as every risky change
  in this project — Phase 7's `health-check.sh` and Phase 8's Ansible `validate-all.yml`,
  both before touching SSH at all and again immediately after both nodes were done.
  Identical, all-clear results both times. That also happens to prove something specific
  to this change: Ansible's own connection from the control node to the other node uses
  key-based auth exclusively, so if password-auth hardening had broken key-based login
  somehow, Phase 8's validation would have failed immediately — it didn't, which is
  itself real evidence the change was safe, not just an assumption that it should be."

---

## Phase 9D — Firewall (UFW) hardening planning

- **What I built:** A plan for enabling `ufw` on both nodes — an expected-port table,
  a safe rule strategy, the exact future rollout sequence, and a rollback plan — without
  touching `ufw` itself at all. Also expanded my troubleshooting runbook with two new
  scenarios specific to this lab's actual topology (Ansible's control-node traffic, and
  the risk of applying a rule to the wrong node).
- **Why:** Firewall hardening is a bigger blast radius than Phase 9C's SSH change — one
  wrong rule can affect SSH, HAProxy, all of Prometheus/Grafana/Loki, DNS, and Ansible at
  once, instead of just one login path. That's worth an even more careful plan-first
  pass than SSH hardening got.
- **Likely question 1:** "Why split this into a planning phase and a separate,
  not-yet-approved implementation phase, when Phase 9C just went straight to
  implementation?"
  **Answer:** "Scope and risk. Phase 9C was one config file, one setting, already
  narrowly justified by a specific audit finding. A firewall touches every service in
  the lab at once, and getting the rule set wrong in either direction — too permissive,
  or missing something like DNS's TCP fallback — has a much wider blast radius. I wanted
  the full port table, the rule strategy, and the rollback plan reviewed and approved on
  their own, separately from the moment any `ufw enable` command actually runs."
- **Likely question 2:** "What's the one rule that matters most here?"
  **Answer:** "Allow SSH before you ever enable the firewall, and confirm it's allowed
  before you flip the switch — not after. `ufw`'s default-deny-incoming policy blocks
  everything that isn't explicitly allowed, immediately, the moment it's enabled. On a
  lab with no console access, getting that order wrong means the only way back in is
  physically sitting at the VM's own screen in VMware, which defeats the entire point of
  managing this remotely."
- **Likely question 3:** "You flagged an open decision about Loki's gRPC port instead of
  just picking one — why?"
  **Answer:** "Because I don't have a strong justification either way yet. This lab runs
  a single Loki instance, so nothing today actually needs that port reachable from
  another host — which argues for not allowing it at all. But it's possible a future
  phase adds something that does need it. Rather than silently pick one path and bury
  the reasoning, I wrote it down as an explicit decision point for whoever runs Phase 9E,
  so it gets a deliberate answer instead of a default."
- **Likely question 4:** "How is this plan different because of what you learned in
  Phase 9C?"
  **Answer:** "Phase 9C taught me that 'the change looks like it should work' and 'the
  change actually works' can be two different things, and the way to close that gap is
  to verify the *effective* state before ever touching something live. I carried that
  directly into this plan: enable `ufw` on one node, open a brand-new SSH session to
  prove access before closing the old one, check the actual services work — not just
  that the daemon reports 'active' — and only then move to the second node. Nothing here
  is enabled on faith that the rule set is correct."
- **Likely question 5:** "Why did you add scenarios about Ansible and about applying a
  rule to the wrong node — those seem specific to this lab, not generic firewall
  advice."
  **Answer:** "Because generic advice wouldn't have caught them. Ansible's SSH traffic
  to `sre-node-1` comes from `sre-node-2`'s IP, not the Windows host's — a firewall rule
  that only accounts for 'my laptop's IP' would look completely fine to a human testing
  from their own terminal while silently breaking Phase 8's automation. And applying a
  rule to the wrong node is a very real risk specifically because the plan requires
  having multiple SSH sessions open across two hosts during a one-node-at-a-time
  rollout — that's a mistake this exact rollout process makes more likely, not a
  hypothetical one copied from a generic firewall checklist."

---

## Phase 9E — Firewall (UFW) implementation (real evidence, no rollback needed)

- **What I built:** Enabled `ufw` on both nodes for real, one at a time exactly per the
  Phase 9D plan, and proved it actually enforces the intended rules — not just that it
  reports "active" — by deliberately testing the *deny* cases, not only the allow cases.
- **Why:** This was the highest blast-radius change in the whole project — a single
  wrong rule could have affected SSH, HAProxy, every observability service, DNS, and
  Ansible all at once. The plan from Phase 9D existed specifically to make this rollout
  boring and predictable instead of eventful.
- **Likely question 1:** "How do you know the firewall actually did anything, rather
  than just being 'on' with rules that happen to allow everything anyway?"
  **Answer:** "I specifically tested a case where the rule should reject traffic:
  `node_exporter` on `sre-node-1` is only allowed from `sre-node-2`'s specific IP, not
  the whole subnet. A `curl` from the Windows host to that port returned connection
  status zero — genuinely blocked. The same node's HAProxy ports, which *are* allowed
  from the whole subnet, worked fine from the same Windows host at the same time. That
  contrast is real proof the firewall is discriminating between allowed and
  not-allowed sources, not just running in a permissive, do-nothing state."
- **Likely question 2:** "You flagged an open decision in the planning phase about
  Loki's gRPC port — what did you actually do, and how do you know it worked?"
  **Answer:** "I went with not allowing it at all, since nothing in this lab's
  single-instance Loki setup uses it. And I didn't just trust the absence of a rule —
  I tested it directly: a `curl` to that port from the Windows host after enabling
  `ufw` returned a connection failure, confirming it's genuinely unreachable, not just
  unlisted in the rule set by omission."
- **Likely question 3:** "Did the Docker/UFW interaction risk you flagged in planning
  actually show up?"
  **Answer:** "No — but I was careful not to overclaim that as 'proven safe.' Every
  source I tested from was already inside the allowed subnet, so I confirmed the
  Docker-published ports behaved exactly as their `ufw` rules describe for *allowed*
  traffic. What I couldn't test, without introducing a genuinely unauthorized host into
  the lab, is whether Docker's own rules would let *denied* traffic through anyway. I
  documented that gap honestly instead of pretending the risk was fully ruled out just
  because nothing went wrong in the cases I could actually test."
- **Likely question 4:** "What would you have done if something had broken?"
  **Answer:** "Nothing improvised — the rollback was already written before I ran a
  single command. Keep the old SSH session open, `sudo ufw disable` from that session
  if a new one failed, or add the specific missing rule if a service check failed but
  SSH still worked. I never needed either path this time, but having them decided in
  advance is what let me move through the rollout confidently instead of hesitating at
  each step."
- **Likely question 5:** "How many times did you actually verify health during this
  rollout?"
  **Answer:** "Three separate checkpoints — before touching either node, immediately
  after `sre-node-1`, and immediately after `sre-node-2` — using the same two tools
  every time: Phase 7's `health-check.sh` and Phase 8's Ansible `validate-all.yml`.
  Identical, all-clear results at all three points. That's what let me confidently move
  from `sre-node-1` to `sre-node-2` without wondering whether the first node's change
  had some effect I hadn't noticed yet."

---

## Phase 10A — Troubleshooting & RCA documentation (planning)

- **What I built:** A plan to turn eight real, already-reproduced findings from this
  project into six interview-ready RCA reports — a report format, a curated case
  selection, a repo structure, and a proactive quality checklist for the reports
  themselves, written before drafting a single one.
- **Why:** This project has already done the hard part — inducing real failures and
  documenting real root causes — across Phases 2 through 9. Phase 10 isn't about finding
  new bugs; it's about presenting the ones already found in the format an actual
  post-incident review uses, which is a distinct, demonstrable skill from building the
  systems in the first place.
- **Likely question 1:** "Why not just point an interviewer at your existing
  troubleshooting case files instead of writing separate RCA reports?"
  **Answer:** "The case files are deliberately thorough — full diagnostic checklists,
  every root cause worth checking, not just the one that happened. That's exactly right
  for their job, but it's the wrong shape for a recruiter skimming a portfolio. An RCA
  report is the other half: a short, ordered narrative of one specific real incident —
  what I expected, what actually happened, why, what changed as a result. I didn't want
  to duplicate the case files; I wanted a second, shorter document that tells the story
  the case files are built from."
- **Likely question 2:** "You picked 6 out of 8 real findings — how did you decide?"
  **Answer:** "The six I picked each have a clean 'expected X, observed Y, confirmed
  mechanism Z' shape and map to a different phase of the project, so together they show
  breadth — load balancing, metrics, logging, automation, SSH hardening, network
  hardening. The two I left out, the DNS fallback behavior and the Ansible
  inventory/host-key findings, are just as real, but their existing case files already
  tell those stories well in full detail — a separate RCA would have mostly duplicated
  content under different headings. That's a curation call about where a second document
  adds value, not a judgment that those findings are weaker."
- **Likely question 3:** "What's the one section of your RCA format you think matters
  most?"
  **Answer:** "'What failed or surprised us.' Every one of the six incidents I selected
  is a case where my original assumption was wrong — HAProxy returned 503 instead of the
  502 I'd planned for, Alloy recovered logs I expected to be permanently lost, a
  `grep` pattern I wrote produced a false positive. A good RCA doesn't bury that under
  neutral language to make the original plan look right in hindsight — it states the
  correction plainly. That section is where this project's whole 'never fabricate
  output' discipline actually shows up in the writing, not just in the terminal."
- **Likely question 4:** "You wrote a troubleshooting case about writing troubleshooting
  reports — isn't that overkill?"
  **Answer:** "It's the same pattern as every proactive runbook in this project, just
  pointed at a different kind of failure. A technically accurate incident can still
  produce a bad report — one that hides the surprising result, one that pastes raw logs
  instead of summarizing, one that says 'fixed' without saying what's different going
  forward. I'd rather have that checklist before I draft six reports than discover the
  pattern by writing a bad one first and fixing it after."
- **Likely question 5:** "How do you make sure the RCA reports don't just repeat what's
  already true from memory, the same way you avoid that everywhere else in this
  project?"
  **Answer:** "Same rule as always — every claim has to trace to a real file. Before
  finalizing this plan, I actually ran `ls` against every `screenshots/phase-0N/` folder
  the six reports will cite, rather than trusting my own summary of what's in them from
  earlier in the project. Phase 10B's evidence-file plan includes a specific
  cross-check step for the same reason: confirm every filename an RCA report references
  actually exists before treating the report as done."

---

## Phase 10B — Writing the final RCA reports (real evidence, quality-checked)

- **What I built:** All 6 planned RCA reports, a one-page summary table, and a real
  quality check of every report against my own pre-written quality checklist — not just
  writing the reports, but verifying them the same way I'd verify any other claim in
  this project.
- **Why:** A plan is only as good as its execution — Phase 10A's format and case
  selection only prove themselves once six real reports actually get written without
  fabricating a timeline or quietly softening a surprising result along the way.
- **Likely question 1:** "How did you make sure you didn't accidentally invent details
  while writing six reports from memory of a long project?"
  **Answer:** "I didn't write from memory — I pulled the timeline, root cause, and exact
  wording of each surprising finding directly from the specific `troubleshooting/case-0N`
  file that already documented it in full, and only referenced evidence filenames I'd
  just re-confirmed exist with a real `ls`. When I finished, I ran a mechanical check:
  extract every `screenshots/phase-0N/...` filename mentioned across all six reports,
  and verify each one is a real file. All 17 were real. I actually found and fixed one
  sloppy reference during that check — a filename written as shorthand
  ('X.txt / Y.txt') where only one of the two had an explicit path — before I trusted
  the check's result."
- **Likely question 2:** "You wrote a quality checklist in Phase 10A and then graded
  your own work against it in Phase 10B — did you find anything?"
  **Answer:** "I went through all six reports individually against all six checklist
  symptoms — timeline contradictions, unsupported root causes, verbosity, hidden
  surprises, raw-log dumping, and unfollowed-up 'fixed' claims — and recorded the
  specific reasoning for each, not just a pass/fail mark. None of the six reports
  triggered any of the six symptoms, but the value wasn't just getting a clean result —
  it was having a structured way to check, instead of just rereading my own writing and
  assuming it was fine."
- **Likely question 3:** "Two of your reports don't really have a 'root cause' or
  'resolution' in the usual sense — why?"
  **Answer:** "Because two of the six incidents I selected aren't failures at all — the
  Prometheus target-down test and the firewall rollout both worked exactly as intended.
  I explicitly labeled their Root Cause and Resolution sections as not applicable rather
  than inventing a problem to solve, because the instruction was clear: don't claim a
  fix was applied if the incident was only observed or validated. Reporting 'this
  confirms the design works, here's the evidence' is a legitimate, honest RCA outcome,
  not a gap in the report."
- **Likely question 4:** "What's an example of a specific detail you were careful to
  preserve exactly, rather than paraphrase loosely?"
  **Answer:** "The SSH hardening ordering bug is a good one. It would have been easy to
  write 'the config didn't apply correctly' as a vague summary, but the actual,
  specific mechanism — OpenSSH's `Include` resolves files in lexical order and uses the
  first value it finds per keyword, so `50-cloud-init.conf` beat `99-lab-hardening.conf`
  but lost to `01-lab-hardening.conf` — is the entire point of the finding. A vaguer
  version would have been easier to write but far less useful to an interviewer asking
  'so what exactly was the bug?'"
- **Likely question 5:** "Why keep the DNS/time-sync and Ansible findings out of the
  final RCA set instead of just writing all eight?"
  **Answer:** "I stuck with the curation decision from Phase 10A rather than expanding
  it under time pressure. Both are real, good findings, but their existing case files
  already tell those stories completely — a seventh and eighth RCA would have mostly
  repeated that content under new headings. I referenced both from the summary table
  instead, so they're still visible to anyone skimming the RCA folder, just not
  duplicated as full reports."

---

## Phase 11A — Final packaging planning (README, CV, interview materials)

- **What I built:** A plan for turning ten completed, evidence-backed phases into the
  documents a recruiter or interviewer would actually read — a README structure, three
  CV-bullet tiers, a skills-mapping table, a 3-depth demo script, a consolidated Q&A
  set, and an honest retrospective — without rewriting any of them yet.
- **Why:** This is the first phase in the whole project that isn't about building or
  verifying infrastructure — it's about translating ten phases of real technical work
  into something a non-specialist reader can actually use in the first two minutes of
  looking at this project.
- **Likely question 1:** "You found that your own architecture diagram was out of date —
  what happened, and why not just fix it immediately?"
  **Answer:** "While reading through the repo to ground this round's plan, I noticed
  `architecture/ascii-diagram.md` still listed Nginx, bind9, and Promtail as open
  options — the actual project ended up building HAProxy, dnsmasq, and Grafana Alloy
  instead, decisions made and documented in later phases. I didn't fix it on the spot,
  because this round's explicit instruction was planning only, and the diagram itself
  wasn't in this round's file list. I flagged it clearly in the plan instead, so it gets
  corrected deliberately in Phase 11B when the README's architecture section is
  actually written — the same 'note it, don't silently patch it out of scope' discipline
  this project has used since Phase 7's folder-naming correction."
- **Likely question 2:** "Why plan the README instead of just rewriting it now, if you
  already know what should go in it?"
  **Answer:** "Because 'I know roughly what should go in it' and 'I've actually checked
  every claim traces to something real' aren't the same thing yet. The plan defines the
  structure and the quality rules — no 'production-ready' claims, no Kubernetes/cloud
  claims, evidence-backed only — before I write a single sentence of final copy. That
  ordering matters more here than in most phases, because this is the document most
  likely to be read by someone who can't independently verify a claim the way I can
  with a live health check."
- **Likely question 3:** "What's the difference between the README and
  `docs/final-project-summary.md` — isn't that redundant?"
  **Answer:** "The README has to stay short enough that a recruiter actually reads the
  whole thing — that's a hard constraint I planned around directly. The summary
  document is where the fuller version lives, for someone who wants more depth than the
  README but isn't ready to read ten phases of raw logs yet. Same underlying facts,
  different compression level, written for a different moment in someone's attention
  span."
- **Likely question 4:** "Why insist on 'production-style' instead of
  'production-ready' as a phrase?"
  **Answer:** "Because 'production-ready' is a specific, checkable claim, and this
  project doesn't meet it — no Kubernetes, no cloud, a single admin account, no
  redundant DNS/NTP server, services still bound to `*` instead of scoped to the
  host-only interface. 'Production-style' says something true and still impressive:
  the tools and operational patterns are the real ones a production environment would
  use, at lab scale. I'd rather use the phrase that survives a technical interviewer's
  first follow-up question than the one that sounds better for five seconds."
- **Likely question 5:** "How did you make sure the planned CV bullets and Q&A wouldn't
  end up overclaiming once actually written?"
  **Answer:** "I built the citation directly into the plan — every planned Q&A answer
  in `docs/interview-qa-final.md`'s outline is tagged with the exact `DECISIONS.md`
  entry or RCA report its real answer has to come from, and the CV bullets outline has
  its own quality checklist to run before finalizing, the same self-check discipline I
  used on the RCA reports in Phase 10B. The goal is that Phase 11B is consolidation of
  things already proven true, not persuasive writing from scratch."

---

## Phase 11B — Final README, CV bullets, skills mapping, interview package (real content)

- **What I built:** The actual final content for everything Phase 11A only outlined —
  a rewritten README, three CV bullet tiers, a skills-mapping table, a 3-depth demo
  script, a consolidated Q&A, and a project retrospective — plus a real correction to
  the architecture diagrams that had been flagged as stale since Phase 11A.
- **Why:** A plan is only useful once it's actually executed without drifting from its
  own quality rules — this round is where "production-style, not production-ready" and
  "every claim traces to something real" either hold up under real writing or don't.
- **Likely question 1:** "You had an API error corrupt a README write mid-round — how
  did you recover?"
  **Answer:** "The user caught it and restored the file from git before handing control
  back, which was the right move — I didn't try to guess what the corrupted version
  might have been missing. I rewrote the README from scratch, but deliberately in small
  sections instead of one large write: title and summary first, verify it looks right,
  then architecture, verify again, and so on through the whole document. After every
  section I checked the line count, the first and last few lines, and grepped for
  mojibake before adding the next piece. It's slower, but it means a failure mid-write
  would only ever cost one section, not the whole document, and I'd catch it
  immediately instead of discovering it later."
- **Likely question 2:** "Did your own verification process actually catch anything
  real, or was it just process for its own sake?"
  **Answer:** "It caught a real bug. `docs/skills-mapping.md`'s Bash and Python rows
  listed several script filenames in a comma-separated shorthand where only the first
  one had the full path spelled out — the exact same mistake I'd already made once in
  Phase 10B's Prometheus RCA report and thought I'd learned from. My own mechanical
  link-check flagged four files as 'missing' that were actually real; I'd just
  referenced them ambiguously. Finding that the same mistake pattern recurred, and that
  the same kind of automated check caught it again, is itself a small piece of evidence
  that checking mechanically is worth more than trusting yourself to remember a lesson
  from a previous round."
- **Likely question 3:** "Why go back and fix the architecture diagrams in this round
  instead of earlier?"
  **Answer:** "I found the gap while planning Phase 11A but deliberately didn't fix it
  then, since that round's instruction was planning only and the diagram itself wasn't
  in that round's file list. I flagged it clearly instead, so it would get fixed
  deliberately once the README's architecture section actually needed it to be
  accurate. This round is exactly that moment — I corrected both the primary diagram
  and the architecture decision doc's service-placement table to name HAProxy, dnsmasq,
  and Grafana Alloy instead of the original open options, and added a small table
  showing what changed and why, rather than silently overwriting the history."
- **Likely question 4:** "How did you make sure the CV bullets and Q&A didn't quietly
  overclaim once you actually wrote them?"
  **Answer:** "Every Q&A answer was written by consolidating the exact `DECISIONS.md`
  entry or RCA report Phase 11A had already tagged for it, not from general memory of
  the project. For the CV bullets, I ran the quality checklist from the plan against
  all three tiers before considering them done — no 'production-ready,' no Kubernetes/
  cloud claims, every claim traceable to a real phase. The retrospective document is
  where the honest limitations live in full, specifically so the README and CV bullets
  don't have to awkwardly hedge every sentence — they can be confident, and the
  retrospective is where the honest counterweight lives instead."
- **Likely question 5:** "What's the one sentence you'd want a recruiter to read if they
  only read one thing?"
  **Answer:** "The README's opening line: every claim in this project links to real,
  saved command output, and nothing is simulated or described from memory. That's not a
  feature of this particular project — it's the whole reason the RCA reports, the
  troubleshooting runbooks, and the decisions log all exist in the first place, and I
  wanted the final packaging to lead with that instead of burying it."
