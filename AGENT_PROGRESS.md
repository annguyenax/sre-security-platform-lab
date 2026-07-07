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

**Status:** NOT STARTED

- **Done:** —
- **Files changed:** —
- **Commands run:** —
- **Verification:** —
- **Errors:** —
- **Next step:** Decide VM tooling (VirtualBox/Multipass/WSL2/Hyper-V), define IP plan,
  network topology diagram, and role of each VM (e.g., VM1 = app/LB/monitoring host,
  VM2 = second backend / DNS / NTP).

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
