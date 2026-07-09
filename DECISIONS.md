# Decisions Log

Architecture and tooling decisions with rationale. Add a new entry whenever a non-obvious
choice is made (e.g., "why HAProxy over Nginx", "why Loki over ELK"). Do not log routine
implementation details — only decisions with tradeoffs.

Format:

```
## YYYY-MM-DD — Decision title
**Options considered:**
**Decision:**
**Why:**
**Revisit if:**
```

---

## 2026-07-07 — Repo bootstrap approach

**Options considered:** Build everything in one pass vs. phase-by-phase with explicit
memory files.

**Decision:** Phase-by-phase, with dedicated project memory files (this file,
AGENT_PROGRESS.md, PROJECT_BRIEF.md, TODO.md, INTERVIEW_NOTES.md) maintained continuously.

**Why:** Keeps the project interview-explainable at every step, avoids over-engineering,
and produces a verifiable trail of what was actually built vs. planned.

**Revisit if:** The phase boundaries turn out to be too coarse or too fine once VM/network
design (Phase 1) is underway.

---

## 2026-07-07 — Environment: 2 Ubuntu VMs vs 1 VM+Compose vs WSL2-only

**Options considered:** (A) 2 Ubuntu VMs, (B) 1 Ubuntu VM + Docker Compose, (C) WSL2 +
Docker Desktop only (no VM).

**Decision:** Option A (2 Ubuntu VMs) is the primary target, with Option B as an explicit
documented fallback if the laptop can't handle two VMs comfortably. Option C is rejected
as the primary environment.

**Why:** The JD explicitly calls out VM, systemd, TCP/IP, DNS, and NTP/chrony — all best
demonstrated with two real, independent Linux hosts that must route to each other, not
containers on one kernel. Two real hosts also make the troubleshooting/RCA phase (Phase
10) more credible (real network partitions, real per-host resource exhaustion).

**Revisit if:** Laptop RAM/CPU can't sustain 2 VMs + Docker Desktop simultaneously, or
setup time eats too far into the 7–10 day budget — in that case, switch to the fallback
single-VM mode already documented in architecture/architecture.md §4.

---

## 2026-07-07 — Hypervisor: VirtualBox (primary) vs Multipass (fallback)

**Status: SUPERSEDED** by the 2026-07-07 "Hypervisor: VMware Workstation" entry below —
kept here for history, not as the active decision.

**Options considered:** VirtualBox, Multipass, Hyper-V directly.

**Decision:** VirtualBox is the default hypervisor; Multipass is the named fallback if
VirtualBox conflicts with the Hyper-V platform.

**Why:** VirtualBox gives explicit, manual control over two separate network adapters per
VM (Host-only for the private lab network, NAT for internet-only access) — this level of
control matters for the network-design, DNS, and NTP phases where predictable static IPs
are required. The caveat: this laptop's Docker Desktop already uses a WSL2 backend, which
requires the Windows Hypervisor Platform to be enabled — so VirtualBox will run in
Hyper-V-compatible mode with a performance penalty rather than its faster native mode.
Multipass uses Hyper-V natively on Windows, so it's the fallback if that penalty or a
conflict becomes a real problem.

**Revisit if:** VirtualBox fails to create/start VMs on this machine, or performance is
unacceptably slow — switch to Multipass and update this entry with the real outcome.
*(Resolved: revisited same day — switched to VMware Workstation, see below.)*

---

## 2026-07-07 — Hypervisor: VMware Workstation (supersedes VirtualBox decision above)

**Options considered:** Keep VirtualBox as planned, or switch to VMware Workstation.

**Decision:** Use VMware Workstation as the primary hypervisor for both `sre-node-1` and
`sre-node-2`. No fallback hypervisor is defined for now (Multipass is dropped; the
fallback path for this project is the single-VM Compose mode, not a different hypervisor).

**Why:** The user already runs VMware Workstation for other security labs on this laptop.
Reusing a hypervisor that's already installed, licensed, and known to work removes a
setup step and a source of new unknowns, without changing the architecture at all — the
design still calls for 2 Ubuntu VMs, a Host-only network for lab-internal traffic, and a
NAT network for internet/package access; only the tool implementing those concepts
changes (VMware's `VMnet1`/`VMnet8` instead of VirtualBox's Host-only/NAT adapters).

**Revisit if:** VMware Workstation turns out not to coexist cleanly with the Hyper-V/WSL2
platform already enabled by Docker Desktop on this machine — in that case, fall back to
the single-VM Docker Compose mode rather than introducing a second hypervisor.

---

## 2026-07-07 — Private lab network range: 192.168.56.0/24

**Options considered:** A custom-configured Host-only subnet at `192.168.56.0/24` vs a
different private range (e.g. `10.10.10.0/24`).

**Decision:** Manually configure VMware's Host-only network (**VMnet1**) to use subnet
`192.168.56.0/24`, via Virtual Network Editor.

**Why:** `192.168.56.0/24` is a well-known convention for private lab/host-only networks
(originally VirtualBox's default), so keeping it even after switching hypervisors avoids
re-deriving IP addressing decisions already made in network-plan.md. Note this is *not*
VMware's own out-of-the-box default subnet — it must be set explicitly in the Virtual
Network Editor (unlike the VirtualBox-default assumption in the original entry above). It
remains visibly distinct from typical home/office LANs (`192.168.0.0/24`/`192.168.1.0/24`),
reducing the chance of confusing lab traffic with the host's regular network traffic when
reading `ip a`/`ip route` output.

**Revisit if:** The host's own LAN happens to already use `192.168.56.0/24` (unlikely but
checkable with `ip route` on the Windows host before VM creation).

---

## 2026-07-07 — Name resolution before Phase 5: static `/etc/hosts`

**Options considered:** Stand up DNS immediately (pull Phase 5 forward) vs use static
`/etc/hosts` entries on both VMs until Phase 5.

**Decision:** Use static `/etc/hosts` entries for Phases 1–4; build real DNS (dnsmasq or
bind9) only in Phase 5 as originally planned.

**Why:** Keeps phases independent and in the planned order (rule: don't build everything
at once). `/etc/hosts` is itself a legitimate, common bootstrap technique in small real
environments before central DNS exists, so it's still an honest interview talking point
rather than a shortcut that has to be hidden.

**Revisit if:** Later phases (2–4) turn out to need dynamic/multi-record DNS behavior that
`/etc/hosts` can't express — would force DNS setup earlier than Phase 5.

---

## 2026-07-08 — Load balancer: HAProxy vs Nginx

**Options considered:** HAProxy, Nginx (both explicitly allowed by the JD: "HAProxy or
Nginx").

**Decision:** HAProxy (`haproxy:2.8-alpine` via Docker Compose on `sre-node-1`).

**Why:** HAProxy is a purpose-built load balancer, not a general-purpose web server that
also happens to load balance — that keeps the "one job per component" story simple for an
interview. It ships with a built-in stats page (`:8404`), which gives immediate visual
evidence of backend health and request distribution without extra tooling — useful both
for proving round-robin/failover behavior in Phase 2 and as a first diagnostic stop in the
502 troubleshooting case. Its health-check configuration (`option httpchk`, `rise`/`fall`
thresholds) is explicit and easy to explain line by line, which matters more here than
Nginx's broader feature set (TLS termination, static file serving, etc.) that this lab
doesn't need yet.

**Revisit if:** A later phase needs TLS termination or serving static content directly
from the edge node — at that point Nginx (or adding Nginx in front of HAProxy) might be
reconsidered, but that's out of scope for the current project scope in PROJECT_BRIEF.md.

---

## 2026-07-08 — Monitoring stack on sre-node-2: native systemd vs Docker

**Options considered:** Install Docker on `sre-node-2` and run Prometheus/Grafana/
`node_exporter` as containers (matching the `sre-node-1` pattern), vs. install them as
native apt packages managed by `systemd`.

**Decision:** Native systemd services on `sre-node-2` (Prometheus and `node_exporter` via
Ubuntu's own apt packages; Grafana via its official apt repo). No Docker installed on
`sre-node-2` for this.

**Why:** `sre-node-2` has no Docker installed yet, and introducing it just to run 3
services adds a whole new daemon to a node whose job is to observe, not host app
containers — plus it would mean repeating the same manual `sudo`-gated install dance from
Phase 2B for no clear benefit. Ubuntu ships `prometheus`/`prometheus-node-exporter` as apt
packages that are systemd-managed out of the box; Grafana's official apt repo does the
same. This also diversifies what the project demonstrates across phases: Phase 2 showed
Docker/container orchestration, Phase 3 shows native Linux service management via
`systemd` — a JD keyword ("systemd") hit a second, distinct way instead of repeating the
same tool everywhere.

`node_exporter` on `sre-node-1` **does** use Docker, specifically because Docker is
already installed there from Phase 2 — reusing it for one more container is simpler than
introducing a second install method (apt) on a node that already has a working one.

**Revisit if:** Ubuntu 22.04's `prometheus`/`prometheus-node-exporter` apt packages turn
out to be too outdated or broken to use, forcing a switch to Docker images for version
control instead.

---

## 2026-07-08 — HAProxy Prometheus metrics: built-in exporter vs sidecar

**Options considered:** (a) HAProxy 2.8's built-in Prometheus exporter service
(`http-request use-service prometheus-exporter`, one line in `haproxy.cfg`), (b) a
separate community `prometheus/haproxy-exporter` container that scrapes HAProxy's CSV
stats page and translates it to Prometheus format.

**Decision:** (a) — enable HAProxy's built-in exporter, exposed at the existing stats
port (`:8404/metrics`), no new container.

**Why:** `haproxy:2.8-alpine` (already deployed in Phase 2) ships this feature natively —
turning it on is a one-line config change to a file we already own, versus deploying and
maintaining an entirely separate tool whose only job is translating the first tool's own
output. Simpler to explain in an interview: "I enabled a feature already built into the
load balancer," not "I added a second tool to read the first tool's stats page."

**Revisit if:** The built-in exporter's metric set proves insufficient for a specific
dashboard need that the sidecar exporter would cover instead.

---

## 2026-07-08 — No cAdvisor in the Phase 3 baseline

**Options considered:** Add cAdvisor for per-container CPU/memory metrics on `sre-node-1`,
or skip it for now.

**Decision:** Skip cAdvisor for the Phase 3 baseline.

**Why:** PROJECT_BRIEF's success criteria only requires host-level CPU/memory/disk plus
HTTP latency/error rate dashboards — both already covered by `node_exporter` (host) and
HAProxy's built-in metrics (request-level). Adding cAdvisor now would mean another
container and port to run and explain without a concrete dashboard requirement driving
it, which conflicts with the project's explicit "avoid over-engineering" rule.

**Revisit if:** A later phase (e.g. Phase 10 troubleshooting/RCA) needs per-container
resource attribution to diagnose a specific incident — at that point cAdvisor would earn
its place with a concrete use case behind it.

---

## 2026-07-09 — Logging stack: Loki + Grafana Alloy vs ELK/EFK

**Options considered:** (a) Loki + Grafana Alloy, (b) ELK/EFK (Elasticsearch +
Logstash/Filebeat + Kibana).

**Decision:** Loki + Grafana Alloy.

**Why:** Loki indexes only labels, not full log text, which keeps disk usage far smaller
than Elasticsearch's full inverted index — a real constraint here since disk space on
these lab VMs is limited. It also reuses the Grafana instance already deployed in Phase 3
(one more datasource, same login, same UI), instead of introducing a second query tool
(Kibana) to run and explain. Elasticsearch and Logstash are both JVM processes that
typically want 2GB+ heap each even in small setups — a heavier footprint than this lab's
constrained VMs comfortably support alongside the Prometheus/Grafana/node_exporter stack
already running natively on `sre-node-2`.

**Revisit if:** A later need for heavy full-text search across large log volumes emerges
that LogQL's label-first model can't handle well — at that point ELK's full-text index
would earn its heavier resource cost.

---

## 2026-07-09 — Log collector: Grafana Alloy, not Promtail

**Options considered:** Promtail (the traditional Loki-ecosystem log shipper), Grafana
Alloy (Grafana Labs' current unified telemetry collector).

**Decision:** Grafana Alloy. Promtail is explicitly excluded as the baseline log agent.

**Why:** Promtail is EOL as of 2026. Grafana Labs has been directing all new log
(and broader telemetry) collection work toward Alloy, which replaces Promtail, the old
Grafana Agent, and overlaps with OpenTelemetry Collector functionality in one binary.
Building a portfolio project around a tool that's already past end-of-life is a weak
interview position — "why did you choose a deprecated tool?" is not a question worth
having to answer. Alloy is the currently-supported, officially-recommended path, so it's
what this project uses instead, even though Promtail has a longer track record and more
existing tutorials.

**Revisit if:** Alloy's Docker/journal log-source components turn out to be substantially
less mature or harder to configure than Promtail's in practice during Phase 4B — the EOL
status of Promtail would still stand, but the tradeoff would be worth re-examining and
documenting honestly if it comes up.

---

## 2026-07-09 — Loki/Alloy placement: native on sre-node-2, Docker on sre-node-1

**Options considered:** Run Loki and both Alloy instances the same way everywhere
(all-Docker or all-native), vs. matching each node's existing pattern from Phase 2/3.

**Decision:** Loki + Alloy on `sre-node-2` run **native** (systemd, via the Grafana apt
repo already added there in Phase 3 for Grafana itself). Alloy on `sre-node-1` runs as a
**Docker container**, in its own separate Compose project, alongside (but independent of)
the existing Phase 2/3 Docker projects there.

**Why:** This continues the exact placement logic already established and justified in
Phase 3 (see the "Monitoring stack on sre-node-2: native systemd vs Docker" entry above):
`sre-node-1` is Docker-first (Phase 2's HAProxy/app stack, Phase 3's `node_exporter`), so
adding Alloy there as a container is one more use of a tool already installed. `sre-node-2`
is native-systemd-first (Phase 3's Prometheus/Grafana/`node_exporter`), and critically, the
Grafana apt repository is *already added and trusted* on that host — so `loki` and `alloy`
apt packages install with zero new repo/trust setup, not just "no new Docker daemon."

**Revisit if:** The Grafana apt repo's `loki`/`alloy` packages turn out to be missing,
broken, or too outdated on Ubuntu 22.04 in practice — at that point Docker on `sre-node-2`
(or manual binary + systemd unit installation) would need to be reconsidered.

---

## 2026-07-09 — Internal DNS: dnsmasq vs bind9

**Options considered:** (a) `dnsmasq`, (b) `bind9`, (c) keep `/etc/hosts` only (no real
DNS server).

**Decision:** `dnsmasq`, running on `sre-node-2`.

**Why:** `dnsmasq` is the simplest tool that still counts as a real, running DNS server —
which is the actual point of Phase 5, versus the `/etc/hosts` bootstrap already in place
since Phase 1. `bind9`'s zone-file model and feature set (DNSSEC, zone transfers,
split-horizon) solve problems a 2-node lab doesn't have; using it here would mean
explaining machinery that adds no real value, conflicting with "keep it
interview-explainable." `/etc/hosts` stays in place as a fallback and as a legitimate
example of a DNS-resolution failure mode (see `troubleshooting/case-04`), not removed.

**Revisit if:** A later phase needs DNS features `dnsmasq` doesn't support well (e.g. real
zone delegation, DNSSEC) — none are anticipated given PROJECT_BRIEF's scope.

---

## 2026-07-09 — Time sync: chrony vs systemd-timesyncd

**Options considered:** (a) `systemd-timesyncd` (Ubuntu's built-in default), (b) `chrony`.

**Decision:** `chrony`, installed and enabled on both `sre-node-1` and `sre-node-2`, each
syncing independently to public NTP pool servers over the already-verified NAT/internet
path. No internal NTP server hierarchy is being built — both nodes are simple NTP
clients.

**Why:** `chrony` is the tool explicitly named in the target JD ("NTP/chrony"), and it
handles re-converging after a clock gap (e.g. a suspended/powered-off VM) better than
`timesyncd`'s simpler algorithm — directly relevant since this lab's VMs were found
powered off once already, during Phase 4B. `systemd-timesyncd` would have been "good
enough" in the abstract, but doesn't match the JD keyword and is the weaker choice for a
project whose VMs have already demonstrated they get suspended/restarted between
sessions.

**Revisit if:** Outbound UDP 123 turns out to be blocked in this network in a way that
can't be fixed, forcing a fallback to `timesyncd` or a different sync strategy.

---

## 2026-07-09 — DNS server placement: sre-node-2

**Options considered:** Run `dnsmasq` on `sre-node-1`, on `sre-node-2`, or on both
(redundant).

**Decision:** `sre-node-2` only, no redundancy.

**Why:** Matches the service placement decided in Phase 1 (`sre-node-2` = core/
observability + control node, with port `53` already reserved for DNS in
`network-plan.md` since before any VM existed) and continues the pattern every phase
since has followed: `sre-node-1` only ever gains things needed to *serve* traffic,
`sre-node-2` accumulates "core" services (Prometheus, Grafana, Loki, and now DNS). A
redundant second DNS server would be over-engineering for a 2-node lab with no
high-availability requirement on DNS itself.

**Revisit if:** `sre-node-2` becomes a single point of failure that matters for a later
phase's demonstration goals — not anticipated given PROJECT_BRIEF's scope.

---

## 2026-07-09 — Automation scripts run from the Windows host, not a Linux node

**Options considered:** Run the Phase 7 Bash/Python scripts from the Windows host (via
Git Bash + the existing SSH aliases), vs. installing/running them on `sre-node-2`.

**Decision:** Windows host.

**Why:** Every phase from 1 through 5 has actually been operated from the Windows host —
SSH key auth to both nodes has existed since Phase 2B, and it's already the machine used
to run every verification command in this project so far. Running scripts from there
requires no new setup. `sre-node-2` has deliberately stayed minimal (no Docker, per the
Phase 3 placement decision) — installing a Python toolchain there just to run health
checks would repeat the "why add a new footprint" question already settled for that node
in earlier phases. The Windows host can also reach Prometheus/Loki's HTTP APIs directly
by IP over the host-only network (already proven in Phases 2–4), so Python scripts don't
need SSH at all.

**Known caveat this creates:** the Windows host's own DNS resolver was never pointed at
`dnsmasq` (Phase 5 explicitly left that as an optional, undone convenience) — so any
check needing `.lab` name resolution must run *inside* an SSH session on a node that has
working `.lab` resolution, not natively on Windows. This is a real design constraint
carried into `automation/phase-07-plan.md` §2, not an oversight discovered later.

**Revisit if:** This lab ever adds a scheduled/unattended automation requirement (e.g.
cron-based checks) that specifically needs to run without the Windows host being on — at
that point a Linux-node-resident script would be reconsidered.

---

## 2026-07-09 — Python dependency policy: standard library only, no `requests`

**Options considered:** Use the `requests` library for Phase 7's Python scripts, vs.
Python's built-in `urllib.request` + `json`.

**Decision:** Standard library only (`urllib.request`, `json`) — no `requests`.

**Why:** Both required Python scripts (`check_prometheus_targets.py`,
`check_loki_query.py`) only need a single HTTP GET and a JSON parse, with a timeout —
exactly what `urllib.request` already does without any extra library. Avoiding `requests`
means no `pip install` step, no dependency-version drift to manage, and no risk of a
script failing due to a missing package rather than a real infrastructure problem
(directly relevant to `troubleshooting/case-05`'s Symptom E). This matches the project's
running theme of not adding footprint without a concrete need driving it.

**Revisit if:** A future script genuinely needs something `urllib.request` handles
awkwardly (e.g. complex multipart uploads, connection pooling across many hosts) — at
that point `requests` would be introduced deliberately, with its own DECISIONS.md entry,
not silently.

---

## 2026-07-09 — Phase 7B script location: `automation/scripts/`, not the top-level `scripts/`

**Options considered:** Keep `automation/phase-07-plan.md`'s original plan (scripts live
in the top-level `scripts/` folder Phase 0 reserved for them, `automation/` holds only the
plan), vs. put the real Phase 7B scripts in `automation/scripts/` instead.

**Decision:** `automation/scripts/` — this is where `health-check.sh`,
`collect-evidence.sh`, `check-dns-time.sh`, `check-docker-stack.sh`,
`check_prometheus_targets.py`, `check_loki_query.py`, and
`generate_status_report.py` actually live.

**Why:** This is not a tradeoff decision so much as an explicit instruction correction:
the Phase 7B implementation request named `automation/scripts/` directly, overriding the
path `phase-07-plan.md` had assumed during Phase 7A planning. Logged here (rather than
silently building in one folder while the plan document still says another) so the gap
between the original plan and what was actually built is traceable — consistent with this
project's practice of recording plan-vs-reality corrections rather than quietly editing
history. `phase-07-plan.md` itself has been annotated to point here.

**Revisit if:** A future phase needs a single, unambiguous top-level `scripts/` entry
point (e.g. a CI system that expects one conventional path) — at that point the scripts
could be moved or symlinked, with this entry updated to reflect it.

---

## 2026-07-09 — Ansible control node: `sre-node-2`, not the Windows host or WSL

**Options considered:** (a) run Ansible directly on the Windows host, (b) run Ansible
inside WSL on the Windows host, (c) run Ansible on `sre-node-2`.

**Decision:** (c) — `sre-node-2` is the Ansible control node. Managed nodes are
`sre-node-1` (via SSH, a newly-generated keypair) and `sre-node-2` itself (via
`ansible_connection=local`, not a self-SSH loop).

**Why:** Option (a) isn't actually available — Ansible's control node has to be a
POSIX-like system; Windows can only ever be an Ansible *target* (via WinRM), which isn't
relevant here since every managed node is Ubuntu. That leaves WSL vs. `sre-node-2`. WSL
would introduce a third Linux environment into a project that has deliberately stayed at
"Windows host as orchestrator, two Ubuntu VMs as the lab" — a new toolchain to install,
configure, and explain, for no benefit over the alternative. `sre-node-2` was already
named "Ansible control node" in `architecture/network-plan.md`'s service-placement table
since **Phase 1**, before Ansible was designed in any detail — using it now reuses a role
already reserved rather than inventing a new one, and continues the same "core node
accumulates core services" pattern Phase 1 through 5 already established for Prometheus,
Grafana, Loki, dnsmasq, and chrony.

**Revisit if:** `sre-node-2`'s minimal footprint (no Docker, deliberately kept lean since
Phase 3) turns out to conflict with an Ansible collection/dependency that needs something
heavier — at that point WSL would be reconsidered, with this entry updated.

---

## 2026-07-09 — Phase 8 baseline: read-only validation before configuration enforcement

**Options considered:** (a) have Ansible immediately manage/enforce the Phase 2–5 configs
it validates (install packages, write config files, restart services), (b) start with
inventory + read-only validation + drift detection only, treat enforcement as a later,
optional extension.

**Decision:** (b) — Phase 8's baseline is read-only. No playbook in this baseline
installs a package, writes a config file, or restarts a service. `PROJECT_BRIEF.md`'s
"Ansible can reproduce VM configuration from scratch" success criterion is deferred to a
later, explicitly optional phase, not attempted now.

**Why:** The lab is already healthy — Phases 2 through 5 were built and verified by hand,
and Phase 7 already proved out fast read-only health checks. Having Ansible immediately
start overwriting live configs risks breaking a working system to satisfy "automate
everything" as a goal in itself, which conflicts with this project's explicit
over-engineering guardrail. Validating that Ansible can correctly *observe* the fleet
(inventory parses correctly, facts match reality, drift is detected) is also the necessary
precondition for ever trusting it to *change* the fleet safely later — building the
enforcement layer first, before the observation layer is proven, would be backwards.

**Revisit if:** The read-only baseline proves solid in Phase 8B and there's a concrete,
scoped need to reproduce a specific piece of config via Ansible (e.g. re-installing
`node_exporter` on a rebuilt VM) — at that point a narrowly-scoped enforcement playbook
would be added deliberately, with its own DECISIONS.md entry, not folded quietly into the
validation baseline.

---

## 2026-07-09 — Phase 9 baseline: read-only audit (9B) before any hardening change (9C)

**Options considered:** (a) apply a standard OS hardening checklist directly against
both VMs, (b) split Phase 9 into planning → read-only audit → safe changes only,
gated on the audit's actual findings.

**Decision:** (b) — Phase 9A (this planning round) is followed by Phase 9B (read-only
audit, 12 categories, no `sudo`/no changes except where a read genuinely needs it) and
only then Phase 9C (hardening changes, one at a time, each with a rollback, each verified
by Phase 7's `health-check.sh` and Phase 8's `validate-all.yml` before the next).

**Why:** SSH is the only management path into either VM — there's no console access.
Applying a generic hardening checklist without first confirming what's actually true on
these two specific nodes (is password auth already disabled? is a firewall already
active? what's actually listening?) risks a change that either does nothing useful (fixing
something already fixed) or actively locks out the only access path (disabling password
auth before confirming key auth works, enabling a firewall before an SSH allow rule
exists). This continues the exact same "observe before you change" discipline already
decided for Phase 8 (see the read-only-validation-before-enforcement entry above), applied
here with an even higher bar for caution given SSH's unrecoverable-if-wrong nature on a
console-less VM.

**Revisit if:** The 9B audit turns out to be trivially clean across both nodes (nothing
to harden) — at that point Phase 9C might be very short or skipped, but the sequencing
itself (audit before any change) would not change.

---

## 2026-07-09 — Phase 9 scope: no Lynis/OpenSCAP/CIS automation, no fail2ban/auditd by default

**Options considered:** (a) install a general-purpose security scanner (Lynis, OpenSCAP)
and/or CIS benchmark tooling for the hardening audit, (b) add `fail2ban`/`auditd`
proactively as standard hardening practice, (c) a manual, targeted 12-category audit
(§3 of `hardening/phase-09-plan.md`), with `fail2ban`/`auditd` deferred unless the audit
itself produces concrete evidence justifying them.

**Decision:** (c).

**Why:** `sre-node-2` was recently cleaned up from near-zero free disk space to roughly
1.9 GB free — still limited. A security scanner or CIS automation tool adds an install
and typically a sizable rule database/report for a 2-node lab that a manual, targeted
audit covering the same 12 categories can match without the extra footprint, and a
hand-written audit is more directly explainable line-by-line in an interview (matching
CLAUDE.md's over-engineering guardrail). `fail2ban` and `auditd` are both reasonable,
common tools in general, but `auditd` specifically produces verbose, continuous logs that
could refill the disk space just freed up if enabled without a sizing plan, and
`fail2ban` would be a solution without a confirmed problem unless the Phase 9B auth-log
audit actually shows repeated failed SSH attempts.

**Revisit if:** Phase 9B's audit finds real evidence of brute-force SSH attempts
(`fail2ban` would then be justified) or a concrete compliance/audit-trail requirement
emerges that only `auditd` can satisfy (with a disk-sizing plan attached) — neither is
anticipated given `PROJECT_BRIEF.md`'s scope.
