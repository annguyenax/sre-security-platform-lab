# Agent Progress Log

This file is the authoritative phase-by-phase log. Update it **after every phase** with:
done, files changed, commands run, verification result, errors, next step. Never record
command output that wasn't actually produced by a real run.

Status legend: `NOT STARTED` / `IN PROGRESS` / `BLOCKED` / `DONE`

---

## Phase 0 — Repo bootstrap

**Status:** IN PROGRESS

- **Done:** Created project management files (README.md, CLAUDE.md, PROJECT_BRIEF.md,
  AGENT_PROGRESS.md, DECISIONS.md, TODO.md, INTERVIEW_NOTES.md) and folder skeleton with
  placeholder READMEs (architecture, docker, ansible, monitoring, logging, scripts,
  troubleshooting, hardening, screenshots, docs). No services implemented yet.
- **Files changed:** README.md, CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  DECISIONS.md, TODO.md, INTERVIEW_NOTES.md, and `README.md` in each subfolder listed above.
- **Commands run:** `git status` (repo already initialized, no commits yet; only
  `.gitignore` present before this phase).
- **Verification:** Manual review of created file tree (see below / next message).
- **Errors:** None.
- **Next step:** Review skeleton, commit, then start Phase 1 (VM/network design).

---

## Phase 1 — VM/network design

**Status:** DONE (design, VM creation, and network verification all complete)

- **Done — Phase 1A (design):** Compared 3 environment options (2 Ubuntu VMs / 1 VM +
  Docker Compose / WSL2 + Docker Desktop only); recommended 2 Ubuntu VMs on **VMware
  Workstation** (already installed/used for other security labs on this machine) — VMnet1
  Host-only (`192.168.56.0/24`) for lab-internal traffic + VMnet8 NAT for internet/`apt`
  access. Defined hostname table, IP plan, port table, service placement (`sre-node-1` =
  edge/LB/app/node_exporter/promtail, `sre-node-2` = Prometheus/Grafana/Loki/DNS/NTP/
  Ansible control), `/etc/hosts` fallback, network topology diagrams for both primary and
  single-VM fallback mode, and a step-by-step VM setup guide with verification commands
  and evidence file naming. Initial draft used VirtualBox/Multipass; superseded same day
  by the VMware Workstation decision (see DECISIONS.md) and synced across all Phase 1 docs.
- **Done — Phase 1B (VM creation & network verification):** Created `sre-node-1`
  (Ubuntu 22.04.5 LTS, VMware) and `sre-node-2` (same spec) with the planned two-adapter
  layout. Real evidence confirms: hostnames set correctly; `ens33` = NAT/VMnet8 (DHCP —
  `192.168.77.142` on node-1, `192.168.77.143` on node-2) and `ens34` = Host-only/VMnet1
  (static `192.168.56.11` / `.12`) exactly as predicted in network-plan.md; routing sends
  the default route out `ens33` while the host-only network has no default route; the
  `/etc/hosts` fallback block is applied on both VMs; bidirectional `ping` by both IP and
  hostname succeeds with 0% packet loss on both VMs, and from the Windows host to both
  VMs; `sshd` listens on `:22` (both IPv4 and IPv6) on both VMs; both VMs reach the
  internet over the NAT adapter (`curl https://ubuntu.com` → `HTTP/2 200` on both).
- **Files changed (this update):** `architecture/network-plan.md` (confirmed NAT IPs and
  interface names), `docs/setup-vm.md` (marked §1–5 done, recorded actual results and two
  deviations from plan), `AGENT_PROGRESS.md`, `TODO.md`, `INTERVIEW_NOTES.md`.
- **Commands run:** `hostnamectl`, `ip a`, `ip route`, `ping` (by IP and hostname, both
  directions), `ss -tulnp`, and a `curl` reachability check to `https://ubuntu.com` — all
  on both `sre-node-1` and `sre-node-2`; plus `ping` from the Windows host to both VMs.
  Real output saved in `screenshots/phase-01/sre-node-1-network.txt`,
  `sre-node-2-network.txt`, and `windows-ping-vms.txt`.
- **Verification:** All of the above passed with 0% packet loss / expected states. Two
  things intentionally **not yet verified**, not fabricated: (1) `dig` — no DNS server
  exists yet, correctly deferred to Phase 5; (2) `ss -tulnp` process attribution — it was
  run without `sudo`, so the `Process` column is empty; port/state are confirmed, exact
  process name is inferred from the well-known port rather than directly observed.
- **Errors:** None encountered.
- **Next step:** Start Phase 2 (Docker app + HAProxy/Nginx load balancer) — decide
  HAProxy vs Nginx and record the decision in DECISIONS.md before implementing anything.

---

## Phase 2 — Docker app + HAProxy/Nginx load balancer

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Stand up a simple multi-instance web app behind HAProxy or Nginx with
  health checks; verify load distribution and failover.

---

## Phase 3 — Prometheus + Grafana + Node Exporter

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Deploy Prometheus + Node Exporter + Grafana; build dashboards for host
  and app metrics; define basic alert rules.

---

## Phase 4 — Loki/Promtail or ELK logging

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Choose Loki/Promtail vs ELK (see DECISIONS.md), centralize logs from app
  + LB + system, verify searchability in Grafana/Kibana.

---

## Phase 5 — DNS with dnsmasq or bind9

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Stand up internal DNS resolution for lab hostnames; verify with `dig`/`nslookup`.

---

## Phase 6 — NTP/chrony

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Configure chrony on both VMs, verify sync status and drift correction.

---

## Phase 7 — Bash/Python automation

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Write scripts for a real operational task (health checks, log rotation,
  backup, deployment helper, etc.) with verification steps.

---

## Phase 8 — Ansible automation

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Write playbooks/roles to reproduce VM configuration (packages, hardening,
  monitoring agents) from scratch; verify idempotency.

---

## Phase 9 — OS hardening

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Apply a hardening checklist (SSH, firewall, users/permissions, updates)
  to both VMs; capture before/after evidence.

---

## Phase 10 — Troubleshooting scenarios + RCA reports

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Deliberately induce 2+ incidents (e.g., backend down, disk full, DNS
  failure), diagnose with tcpdump/ss/netstat/dig/curl, write runbooks + RCA reports.

---

## Phase 11 — README + CV bullets + interview notes

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Finalize top-level README, write CV bullets, consolidate
  INTERVIEW_NOTES.md across all phases.
