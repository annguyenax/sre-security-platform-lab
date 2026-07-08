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

**Status:** DONE (planning and implementation both complete, verified with real evidence)

- **Done — Phase 2A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, architecture/network-plan.md, and the Phase 1 evidence files to
  ground the plan in what's actually running. Decided HAProxy over Nginx (see
  DECISIONS.md). Designed the full Phase 2 architecture on `sre-node-1` only: `lb`
  (`haproxy:2.8-alpine`) fronting `app1`/`app2` (`traefik/whoami`, no custom app code) over
  a Docker Compose bridge network (`sre-edge`), round-robin balancing, HTTP health check
  (`GET /`, rise 2/fall 3), LB on `:80` + stats on `:8404` (matching ports already reserved
  in network-plan.md). Wrote a proactive troubleshooting runbook for a "HAProxy 502 Bad
  Gateway" case ahead of implementation.
- **Done — Phase 2B (implementation):** Set up SSH key-based auth from the Windows host
  to `sre-node-1`/`sre-node-2` (password auth was blocking automation; `sudo` on both VMs
  still requires an interactive password, so the agent never ran `sudo` — the user
  installed Docker manually and created the deploy directory). Deploy path changed from
  the originally planned `/opt/sre-lab/phase-02/` to **`~/sre-lab/phase-02/`** (no `sudo`
  needed). Copied `docker/docker-compose.yml` and `docker/haproxy/haproxy.cfg` from this
  repo to `sre-node-1` via `scp`, then `docker compose up -d`. All three containers
  (`sre-lb`, `sre-app1`, `sre-app2`) came up successfully. Verified with real command
  output: round-robin load balancing (alternating `Hostname` across 6 curls), HAProxy
  stats page showing both backends `UP`, listening ports `:80`/`:8404` confirmed, LB
  reachable cross-host from both the Windows host and `sre-node-2` (each getting a
  different backend's response), and a full failover test (stopping `app2` removed it
  from rotation — HAProxy logged `Layer4 timeout` and `DOWN` — all traffic went to `app1`,
  then `app2` rejoined rotation after restart). Deliberately reproduced the planned
  backend-outage case by stopping both backends: **actual result was `503 Service
  Unavailable`, not the originally planned `502 Bad Gateway`** — a real, documented
  correction (HAProxy returns 503 for "no server available" vs. 502 for "server returned
  invalid HTTP"), diagnosed via `docker logs sre-lb` and the stats page, then fixed by
  restarting both backends and confirming recovery with a real `200 OK`.
- **Files changed:** `docker/docker-compose.yml`, `docker/haproxy/haproxy.cfg`,
  `docker/README.md`, `docker/phase-02-plan.md`, `docs/phase-02-commands.md`,
  `troubleshooting/case-01-502-bad-gateway.md` (corrected to reflect the real 503 result),
  `DECISIONS.md`, `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run:** `ssh`/`scp` from the Windows host to `sre-node-1` (and `sre-node-2` for
  cross-host verification): `docker --version`, `docker compose version`,
  `docker compose up -d`, `docker compose ps` (including `-a`), `docker logs sre-lb --tail
  50`, repeated `curl` loops to `http://localhost/`, `curl ".../stats;csv"`,
  `ss -tulnp`, `docker compose stop/start app2`, `docker compose stop/start app1 app2`,
  `curl -v http://localhost/`. Full list with real output in
  `docs/phase-02-commands.md` §6.
- **Verification:** All real, saved as UTF-8 text under `screenshots/phase-02/`:
  `docker-version.txt`, `compose-ps.txt`, `haproxy-logs.txt`, `curl-roundrobin.txt`,
  `haproxy-stats.txt`, `ss-tulnp-phase2.txt`, `cross-host-curl.txt`, `failover-test.txt`,
  `502-troubleshooting.txt`.
- **Errors:** None blocking. One planning correction (502 assumption → real 503 result),
  documented rather than hidden. `ss -tulnp` process column empty (no `sudo`), same known
  limitation as Phase 1.
- **Next step:** Start Phase 3 (Prometheus + Grafana + Node Exporter).

---

## Phase 3 — Prometheus + Grafana + Node Exporter

**Status:** IN PROGRESS (Phase 3A planning done, Phase 3B implementation not started)

- **Done — Phase 3A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, architecture/network-plan.md, docker/phase-02-plan.md,
  docs/phase-02-commands.md, and INTERVIEW_NOTES.md to ground the plan in the current
  state (Phase 1B commit `f7a98df`, Phase 2B commit `4338cbd`, sre-node-1 running
  HAProxy+app1+app2 under `~/sre-lab/phase-02/`). Decided: Prometheus + Grafana +
  `node_exporter` run as **native systemd services** on `sre-node-2` (no Docker installed
  there — see DECISIONS.md); `node_exporter` on `sre-node-1` runs as a **Docker container**
  in a new, separate compose project (`~/sre-lab/phase-03/`) so the existing Phase 2 stack
  is not touched; HAProxy metrics use HAProxy 2.8's **built-in Prometheus exporter**
  (one-line `haproxy.cfg` addition) rather than a separate sidecar exporter; **cAdvisor
  excluded** from the baseline (no concrete dashboard requirement drives it yet). Defined
  ports, Prometheus scrape targets (`node_sre_node_1`, `node_sre_node_2`, `haproxy`,
  self), the minimum 6-panel Grafana dashboard (CPU/memory/disk/network per node, target
  up/down, HAProxy backend health/distribution), exact Phase 3B commands, and the
  evidence file list for `screenshots/phase-03/`. Flagged the one deliberate, explicit
  touch of the Phase 2 stack required (adding the HAProxy metrics line + restarting only
  the `lb` container). Wrote a proactive troubleshooting runbook covering both "Prometheus
  target down" and "Grafana can't reach Prometheus" symptoms, to be reproduced with real
  evidence in Phase 3B.
- **Files changed:** `monitoring/README.md`, `monitoring/phase-03-plan.md`,
  `troubleshooting/case-02-prometheus-target-down.md`, `DECISIONS.md`, `TODO.md`,
  `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No
  packages installed on `sre-node-2`, no Docker touched on `sre-node-1`, the existing
  Phase 2 HAProxy/app stack was not stopped or modified.
- **Verification:** N/A yet — nothing has been implemented. All verification commands are
  documented in `monitoring/phase-03-plan.md` §9–10 but not executed.
- **Errors:** None.
- **Next step:** Phase 3B — install Prometheus/`node_exporter`/Grafana on `sre-node-2`
  (user-run, `sudo` required), deploy `node_exporter` on `sre-node-1` via a separate
  Docker Compose project, add the HAProxy metrics line and restart only `lb`, configure
  scrape targets, build the Grafana dashboard, save real evidence under
  `screenshots/phase-03/`, then mark Phase 3 DONE before starting Phase 4 (Loki/Promtail
  or ELK logging).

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
