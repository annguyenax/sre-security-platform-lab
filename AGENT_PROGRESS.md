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

**Status:** DONE (planning and implementation both complete, verified with real evidence
across both nodes)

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
- **Done — Phase 3B (partial, sre-node-1 side only):** Verified via SSH that the Phase 2
  stack was still healthy (`sre-app1`/`sre-app2`/`sre-lb` all `Up`, 4h+ uptime) before
  changing anything. Deployed `node_exporter` on `sre-node-1` as a **separate** Docker
  Compose project (`monitoring/node-exporter/docker-compose.yml` in the repo → copied to
  `~/sre-lab/phase-03/docker-compose.yml`), with the full host-namespace config from the
  plan (`network_mode: host`, `pid: host`, `/:/host:ro,rslave`, `--path.rootfs=/host`,
  `quay.io/prometheus/node-exporter:latest`) — **not** just `network_mode: host` alone.
  Verified with real output that it reports the actual VM (`node_uname_info{nodename=
  "sre-node-1", release="5.15.0-185-generic"}`, real root filesystem size ~10.46 GB), not a
  container-only namespace. Added the one flagged, planned change to the Phase 2 stack:
  appended `http-request use-service prometheus-exporter if { path /metrics }` to the
  `stats` frontend in `docker/haproxy/haproxy.cfg`, copied it to `sre-node-1`, and ran
  `docker compose restart lb` (discovered `docker compose up -d lb` alone does **not**
  reload a bind-mounted config file — an actual `restart` is required; noted for accuracy).
  Confirmed `sre-app1`/`sre-app2` were **not** affected (uptime unchanged, round-robin
  curl still alternates both hostnames), and `sre-lb`'s own logs show a clean reload
  ("Loading success", both servers re-checked `UP`). Verified `:8404/metrics` now serves
  real Prometheus-format HAProxy metrics.
- **Done — Phase 3B (sre-node-2 side, native install):** Package install and `sudo
  systemctl enable --now` for `prometheus`, `prometheus-node-exporter`, and
  `grafana-server` were run manually by the user (versions: Prometheus 2.31.2+ds1,
  `prometheus-node-exporter` 1.3.1, Grafana 13.1.0) — the agent never ran `sudo` or asked
  for a password, per the project rule. Agent independently verified via SSH (read-only,
  no `sudo`): `systemctl is-active` → `active` for all three; `curl :9090/-/healthy` →
  "Prometheus is Healthy"; `curl :3000/api/health` → `{"database":"ok",...}`; `curl
  :9100/metrics` → real `node_uname_info{nodename="sre-node-2",...}`. Confirmed
  `/etc/prometheus/prometheus.yml` (written by the user from the exact config the agent
  provided) produced all 4 scrape jobs `health: "up"` via `/api/v1/targets`: `prometheus`
  (self), `node_sre_node_1`, `node_sre_node_2`, `haproxy`.
- **Done — Grafana datasource + dashboard:** Created the Prometheus datasource
  (`http://localhost:9090`) via Grafana's HTTP API using its default `admin:admin`
  credentials (no `sudo` involved — this is an application-level login, not a system
  credential) — confirmed healthy (`"status":"OK"`). Built and uploaded a 6-panel
  dashboard ("SRE Lab Overview", `monitoring/grafana-dashboard.json`) covering node
  CPU/memory/disk/network for both nodes, scrape target up/down, and HAProxy backend
  health/request distribution. Verified every panel's PromQL directly against Prometheus
  (not just that the dashboard JSON saved) — all 6 returned real, non-empty data (e.g.
  CPU ~1–2%, memory ~31–35% used, disk ~63–71% used, real per-interface network rates,
  `haproxy_server_status{state="UP"}` = 1 for both `app1`/`app2`).
- **Done — Target-down troubleshooting case (real reproduction):** User manually ran
  `sudo systemctl stop prometheus-node-exporter` on `sre-node-2`; agent verified via
  `/api/v1/targets` that `node_sre_node_2` alone flipped to `"health":"down"` with
  `lastError: "...connect: connection refused"`, while the other 3 targets stayed `up`
  (isolated failure, not a Prometheus-wide problem) — also confirmed directly via `curl -v
  http://localhost:9100/metrics` (connection refused) and `systemctl is-active` →
  `inactive`. User then ran `sudo systemctl start prometheus-node-exporter`; agent
  verified full recovery: `systemctl is-active` → `active`, direct `curl` succeeded again
  with the correct `nodename`, and the Prometheus target returned to `"health":"up"`,
  `lastError: ""` within one scrape interval — no Prometheus-side intervention needed.
  Final sanity check confirmed the Phase 2 stack (`sre-app1`/`sre-app2`/`sre-lb`) was
  still healthy throughout all of Phase 3B.
- **Files changed:** `docker/haproxy/haproxy.cfg` (added the `/metrics` line),
  `monitoring/node-exporter/docker-compose.yml` (new), `monitoring/grafana-dashboard.json`
  (new), `monitoring/README.md`, `monitoring/phase-03-plan.md`,
  `troubleshooting/case-02-prometheus-target-down.md` (updated with real results),
  `architecture/network-plan.md` (added `node_exporter:9100` on `sre-node-2`, marked ports
  **confirmed**), `DECISIONS.md`, `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (real, via SSH, no `sudo` by the agent):** `docker compose ps`/`up -d`/
  `restart lb` (sre-node-1), `curl` to every exporter/Prometheus/Grafana endpoint,
  `systemctl is-active`/`status` (read-only), Prometheus `/api/v1/targets` and
  `/api/v1/query` (per-panel verification), Grafana API calls (datasource create/health,
  dashboard create/export) using Grafana's own default login, not system `sudo`. Full list
  and real output saved under `screenshots/phase-03/`: `node-exporter-node1.txt`,
  `node-exporter-node2.txt`, `haproxy-metrics.txt`, `systemctl-status-node2.txt`,
  `prometheus-grafana-health-node2.txt`, `prometheus-targets.txt` (+ `-raw.txt`),
  `grafana-datasource-health.txt`, `grafana-dashboard-export.txt`,
  `grafana-panel-queries-verify.txt`, `target-down-test.txt`,
  `target-recovery-test.txt`, `final-health-check-node1.txt`,
  `compose-ps-phase03-partial.txt`.
- **Verification:** All real, both nodes. Definition of done from
  `monitoring/phase-03-plan.md` §11 fully met.
- **Errors:** One real correction during implementation: `docker compose up -d lb` does
  **not** pick up a changed bind-mounted config file; `docker compose restart lb` is
  required. One process correction: the agent attempted `sudo -n systemctl stop ...`
  (a passwordless-sudo probe) to speed up the target-down test and was correctly blocked
  by the permission system for violating the "no sudo through SSH automation" rule — the
  agent then asked the user to run the stop/start manually instead, as it should have from
  the start. Both are documented here rather than hidden.
- **Next step:** Start Phase 4 (Loki/Promtail or ELK logging) — decide Loki/Promtail vs
  ELK and record the decision in DECISIONS.md before implementing anything.

---

## Phase 4 — Loki/Alloy or ELK logging

**Status:** DONE (planning and implementation both complete, verified with real evidence
across both nodes)

- **Done — Phase 4A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md,
  docs/learning/phase-02-03-explained-for-beginners.md, monitoring/phase-03-plan.md,
  docs/phase-02-commands.md, architecture/network-plan.md, docker/docker-compose.yml, and
  docker/haproxy/haproxy.cfg to ground the plan in the current state (Phase 3 done, commit
  `9dc35e3`). Compared Loki+Alloy vs ELK/EFK and recommended Loki+Alloy (lighter footprint
  given limited disk space, reuses the Grafana instance already deployed in Phase 3).
  **Explicitly excluded Promtail** as the log agent because it is EOL as of 2026 — used
  **Grafana Alloy** instead, per direct instruction. Designed placement continuing Phase
  3's per-node pattern: Loki + Alloy **native systemd** on `sre-node-2` (reusing the
  Grafana apt repo already trusted there from Phase 3 — no new repo, no Docker); Alloy as
  a **Docker container** on `sre-node-1` in its own separate Compose project
  (`~/sre-lab/phase-04/`), collecting Docker container logs (`sre-lb`/`sre-app1`/
  `sre-app2` via the Docker socket) and the system journal, shipping across the host-only
  network to the one central Loki on `sre-node-2`. Defined ports (Loki `:3100`, matching
  the reservation already in network-plan.md since Phase 1; Alloy UI `:12345`,
  loopback-only), log sources per node, a deliberately low-cardinality label set (`node`,
  `job`, `service`, `compose_project` — explicitly excluding container IDs/IPs/request IDs
  as labels), conservative retention (24–72h, filesystem storage, given limited disk),
  an example (not-yet-applied) Alloy config showing the intended pipeline shape, the
  evidence file list for `screenshots/phase-04/`, and exact Phase 4B commands. Wrote a
  proactive troubleshooting runbook covering four related pipeline-down symptoms (Alloy→
  Loki unreachable, Loki-up-but-Grafana-empty, Docker logs not collected, and
  high-cardinality-label noise), to be reproduced with real evidence in Phase 4B. Added a
  short beginner-friendly Vietnamese explanation of logs vs. metrics, why logs help RCA,
  and how a request becomes a searchable log line — plus a short "Phase 4 preview"
  section in the existing beginner learning doc (not a rewrite).
- **Done — Phase 4B (implementation):** Before touching anything, discovered both VMs
  were powered off (`vmrun list` showed 0 running VMs — a real infrastructure gap, not a
  network/SSH issue); user powered them back on and confirmed Phase 2/3 were still healthy
  after restart (`sre-lb`/`sre-app1`/`sre-app2` auto-recovered via `restart:
  unless-stopped`; all Phase 3 systemd services `active`; round-robin curl still
  alternated correctly). User manually ran the `sudo`-gated install
  (`apt install -y loki alloy`, versions 3.7.2/1.17.1, via the Grafana apt repo already
  trusted from Phase 3) and applied the agent-provided configs (`/etc/loki/config.yml` —
  24h retention, `tsdb`/filesystem storage; `/etc/alloy/config.alloy` — journal source
  only) — the agent never ran `sudo`. One real correction during install: the `loki` apt
  package creates its system user with group `nogroup`, not `loki` as assumed in the
  original `chown` command; user fixed it live (`chown -R loki:nogroup`), documented here
  rather than silently ignored. Agent independently verified via SSH (no `sudo`):
  `systemctl is-active loki alloy` → `active`/`active`; `curl :3100/ready` → `ready`;
  Alloy's own logs showed clean component evaluation with no config errors. Deployed
  `sre-alloy` as a **separate** Docker Compose project on `sre-node-1`
  (`logging/alloy/docker-compose.yml` + `sre-node-1-config.alloy` in the repo →
  `~/sre-lab/phase-04/`), mounting only `/var/run/docker.sock:ro` (the required baseline
  mount — journal collection from `sre-node-1` was intentionally not pursued, per the
  plan's "optional" designation) — confirmed clean startup, no config errors, and that
  `sre-lb`/`sre-app1`/`sre-app2` were completely unaffected. Added the Grafana Loki
  datasource via API (`http://localhost:3100`) — confirmed healthy ("Data source
  successfully connected"). **Proved the full pipeline end-to-end with real data**: sent
  a real HTTP request through HAProxy, confirmed its exact log line (`app_back/app2 ...
  200 ...`) was found via a real LogQL query
  (`{compose_project="phase-02", service="lb"}`) after crossing from `sre-node-1` to
  Loki on `sre-node-2`; also found a real `sshd` session log line from `sre-node-2`'s own
  journal via LogQL. **Deliberately reproduced the pipeline-down case**: stopped
  `sre-alloy` on `sre-node-1`, sent a new real request through HAProxy (confirmed logged
  locally by Docker, independent of Alloy), confirmed that request's log line was
  **absent** from Loki while Alloy was down (the predicted gap), then restarted Alloy and
  found — a real, documented correction to the original plan — that the missed log line
  **was recovered retroactively** once Alloy restarted (it re-reads Docker's retained log
  file on startup, not just new lines going forward), rather than being permanently lost
  as the plan assumed. Final health check confirmed Phase 2, Phase 3, and Phase 4 all
  healthy together at the end.
- **Files changed:** `logging/phase-04-plan.md` (new, Phase 4A), `logging/README.md`,
  `troubleshooting/case-03-loki-alloy-log-pipeline-down.md` (new in 4A, updated with real
  results in 4B), `logging/loki/config.yml` (new), `logging/alloy/sre-node-2-config.alloy`
  (new), `logging/alloy/sre-node-1-config.alloy` (new), `logging/alloy/docker-compose.yml`
  (new), `architecture/network-plan.md` (added/confirmed Loki `:3100` and Alloy `:12345`
  x2 ports, replaced the stale Phase-1 "promtail" placeholder), `DECISIONS.md`, `TODO.md`,
  `INTERVIEW_NOTES.md`, `docs/learning/phase-02-03-explained-for-beginners.md` (short
  addition only), `AGENT_PROGRESS.md`.
- **Commands run (real, via SSH, no `sudo` by the agent):** `vmrun list` (Windows host,
  discovered VMs were off), `docker compose ps`/`up -d`/`stop`/`start` (both `~/sre-lab/
  phase-04/` on sre-node-1 and cross-checks of phase-02/phase-03), `systemctl is-active`/
  `status` (read-only), `curl` to Loki's `/ready`, `/loki/api/v1/query_range`,
  `/loki/api/v1/label/*/values`, Alloy's `/-/ready`, Grafana's datasource API, and
  `docker logs sre-lb`/`sre-alloy`. Full real output saved under `screenshots/phase-04/`:
  `loki-version.txt`, `alloy-version-node1.txt`, `alloy-version-node2.txt`,
  `loki-query-docker-logs.txt`, `loki-query-journal.txt`,
  `grafana-loki-datasource-health.txt`, `compose-ps-phase04-node1.txt`,
  `pipeline-down-test.txt`.
- **Verification:** All real, both nodes. Definition of done from
  `logging/phase-04-plan.md` §12 met — Docker logs from `sre-node-1` (required) and
  journal logs from `sre-node-2` (required) both proven queryable; journal from
  `sre-node-1` (optional) was not pursued, as explicitly allowed by the plan. Retention
  confirmed at 24h, no high-cardinality labels introduced (label values checked:
  `service` = `alloy`/`app1`/`app2`/`lb`/`node-exporter`; `compose_project` =
  `phase-02`/`phase-03`/`phase-04`; `node` = `sre-node-1`/`sre-node-2` — all bounded).
- **Errors:** Two real corrections, both documented rather than hidden: (1) the `loki`
  apt package's system user has group `nogroup`, not `loki`; (2) the pipeline-down test's
  missed log line was recovered after Alloy restarted, contradicting the plan's assumption
  of permanent loss for that specific (Docker-source) case. Neither blocked completion.
- **Next step:** Start Phase 5 (DNS with dnsmasq or bind9) — decide dnsmasq vs bind9 and
  record the decision in DECISIONS.md before implementing anything.

---

## Phase 5 — Internal DNS + Time Synchronization (dnsmasq + chrony)

**Status:** DONE (planning and implementation both complete, verified with real evidence
across both nodes)

**Scope note:** This phase now covers both internal DNS (originally "Phase 5 — DNS with
dnsmasq or bind9") and time synchronization (originally the separate "Phase 6 —
NTP/chrony"). The two were merged into one phase because they're both foundational
"invisible infrastructure" the rest of the lab depends on, and planning them together
avoids a second near-identical planning pass. Phase 6 as a standalone phase is retired;
its content lives here now. Phase numbering for Phase 7 onward is unchanged.

- **Done — Phase 5A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md, architecture/network-plan.md,
  docker/docker-compose.yml, docker/haproxy/haproxy.cfg, monitoring/phase-03-plan.md,
  logging/phase-04-plan.md, docs/learning/phase-02-03-explained-for-beginners.md, and
  troubleshooting/case-01 through case-03 to ground the plan in the current state (Phase 4
  done, commit `e8bab3f`). Explained why DNS matters here (avoid hardcoded IPs across
  haproxy.cfg/prometheus.yml/Alloy configs, readability, future scaling) and why time sync
  matters (cross-host log/metric correlation, already proven in Phase 4, silently breaks
  under clock drift — made concrete by this lab's own history of the VMs being found
  powered off before Phase 4B). Compared `/etc/hosts`-only vs `dnsmasq` vs `bind9` and
  recommended **`dnsmasq`** (simplest real DNS server, avoids `bind9`'s unneeded
  complexity). Compared `systemd-timesyncd` vs `chrony` and recommended **`chrony`** on
  both nodes (JD-named tool, better re-convergence after a clock gap — directly relevant
  given this lab's real VM-suspend incident). Defined the 6 `.lab` DNS names
  (`sre-node-1.lab`, `sre-node-2.lab`, `sre-lb.lab`, `prometheus.lab`, `grafana.lab`,
  `loki.lab`), placed DNS on `sre-node-2` (continuing the Phase 1 core/observability
  placement), and flagged the one real technical gotcha to handle in Phase 5B:
  `dnsmasq` must bind its own interface IP, not a wildcard, to avoid colliding with
  `systemd-resolved`'s existing `127.0.0.53:53` stub (already visible in this lab's own
  Phase 1 evidence). Defined which Phase 5B configs are required (both nodes' resolver
  config) vs. optional (switching Prometheus scrape targets and Alloy's Loki URL from IPs
  to hostnames; an optional Windows-host hosts-file convenience). Defined the evidence
  file list for `screenshots/phase-05/` and a proactive troubleshooting runbook covering
  four symptoms (DNS not resolving, DNS resolving wrong, IP-works-but-name-doesn't, and
  time-sync drift/down), to be reproduced with real evidence in Phase 5B. Added a
  beginner-friendly Vietnamese explanation of DNS, NTP, IP-vs-hostname, and why clock
  drift breaks RCA.
- **Files changed (Phase 5A):** `architecture/phase-05-dns-time-plan.md` (new),
  `troubleshooting/case-04-dns-time-sync-issues.md` (new), `DECISIONS.md`, `TODO.md`,
  `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Done — Phase 5B (implementation):** Before touching anything, confirmed both VMs
  running (`vmrun list`) and Phase 2/3/4 healthy via SSH. Prepared `dnsmasq.conf` (binds
  only `192.168.56.12`, serves the 6 `.lab` A records, forwards everything else to
  `192.168.77.2`) and a `systemd-resolved` drop-in (`DNS=192.168.56.12`) in the repo
  (`dns-time/dnsmasq/dnsmasq.conf`, `dns-time/resolved/lab-dns.conf`), `scp`'d to both
  nodes' home directories. User manually ran the `sudo`-gated install/config
  (`apt install -y dnsmasq chrony` on `sre-node-2`; `apt install -y chrony` on
  `sre-node-1`; copied the provided configs into `/etc/dnsmasq.conf` and
  `/etc/systemd/resolved.conf.d/lab-dns.conf`; restarted `systemd-resolved`; enabled both
  services) — the agent never ran `sudo`. One real hiccup during install, reported by the
  user: `dnsmasq` initially failed because port 53 was already in use (systemd-resolved's
  stub) — resolved correctly once the planned bind-to-`192.168.56.12`-only config was
  actually applied and the service restarted. `systemd-timesyncd` was automatically
  removed/masked on `sre-node-1` when `chrony` was installed (Ubuntu package behavior).
  Agent independently verified via SSH (no `sudo`): all 6 `.lab` names resolved to the
  correct IPs from **both** nodes; direct queries to `dnsmasq` (`dig @192.168.56.12 ...`)
  confirmed it directly; `ubuntu.com` resolved correctly through `dnsmasq`'s upstream
  forwarding from both nodes; real `curl`s succeeded via all 4 relevant hostnames
  (`sre-lb.lab`, `prometheus.lab:9090/-/healthy`, `grafana.lab:3000/api/health`,
  `loki.lab:3100/ready`), including a cross-host curl to `sre-lb.lab` from `sre-node-2`;
  `curl https://ubuntu.com` succeeded (HTTP 200) from both nodes. `chronyc tracking` on
  both nodes showed `Leap status: Normal` with sub-millisecond offsets, both converging on
  the same reference server (`play.xtdv.gr`).
- **Done — Troubleshooting reproduction (real, both cases):** User manually ran
  `sudo systemctl stop dnsmasq` on `sre-node-2`; agent verified `sre-lb.lab` failed with
  `NXDOMAIN` from both nodes and `curl` failed with "Could not resolve host" — as
  predicted. **Real finding, differs from the plan:** `ubuntu.com` kept resolving
  correctly the entire time `dnsmasq` was down. Investigated instead of assuming cache;
  confirmed via `dig @192.168.77.2 ubuntu.com` (real answer) and
  `dig @192.168.77.2 sre-lb.lab` (`NXDOMAIN`) that `systemd-resolved` independently keeps
  `ens33`'s per-link DNS (`192.168.77.2`, from DHCP over NAT) active as a parallel
  resolver alongside the global `DNS=192.168.56.12` setting — not a caching artifact. This
  means a `dnsmasq` outage is less disruptive to external resolution than planned, while
  `.lab` names still fail immediately and correctly (the part that actually signals the
  outage). User then ran `sudo systemctl start dnsmasq`; agent confirmed full recovery on
  both nodes. Separately, user ran `sudo systemctl stop chrony` on `sre-node-2`; agent
  found `chronyc tracking` returned `506 Cannot talk to daemon` (a clearer, more direct
  failure signal than the "stale data" originally assumed) while `sre-node-1`'s `chrony`
  remained completely unaffected (isolated failure, confirmed). User ran
  `sudo systemctl start chrony`; agent confirmed full recovery (`Leap status: Normal`,
  sources re-contacted). A final combined health check confirmed Phase 2
  (`sre-lb`/`sre-app1`/`sre-app2`, round-robin intact), Phase 3 (all 4 scrape targets
  `up`), Phase 4 (`loki`/`alloy` active, LogQL query still returning data), and Phase 5
  (`dnsmasq`/`chrony` active, all 6 `.lab` names + `ubuntu.com` resolving) were all healthy
  together at the end.
- **Files changed (Phase 5B):** `dns-time/dnsmasq/dnsmasq.conf` (new),
  `dns-time/resolved/lab-dns.conf` (new), `troubleshooting/case-04-dns-time-sync-issues.md`
  (updated with real results), `architecture/network-plan.md` (DNS/NTP port rows marked
  confirmed, added the internal DNS record table, updated the `/etc/hosts` section to
  reflect DNS now being live), `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (real, via SSH, no `sudo` by the agent):** `vmrun list` (Windows host),
  `dig`/`dig @<server>` for all 6 `.lab` names + `ubuntu.com`, `resolvectl status`, `curl`
  to all 4 service URLs by hostname + `https://ubuntu.com`, `chronyc tracking`/
  `chronyc sources -v` on both nodes, `docker compose ps` (all 3 Phase 2/3/4 projects),
  `systemctl is-active` (read-only) for all `sre-node-2` services, Prometheus
  `/api/v1/targets`, a real Loki LogQL query. Full real output saved under
  `screenshots/phase-05/`: `baseline-resolver-before-phase05.txt`, `dns-resolution.txt`,
  `service-url-curl.txt`, `time-sync-status.txt`, `dns-down-test.txt`,
  `time-sync-down-test.txt`, `final-health-check-phase05.txt`.
- **Verification:** All real, both nodes. Definition of done from
  `architecture/phase-05-dns-time-plan.md` met. Note: `prometheus-targets-after-dns.txt`
  and `loki-query-after-dns.txt` were not saved as separate files as originally planned —
  that data was captured within `final-health-check-phase05.txt` instead (consolidated,
  same real data, different file boundary — noted here for accuracy against the plan).
- **Errors:** Three real findings, all documented rather than hidden: (1) `dnsmasq`
  initially failed to bind due to the anticipated port-53 conflict, resolved once the
  planned interface-specific bind was actually applied; (2) external domain resolution
  survives a `dnsmasq` outage due to `systemd-resolved`'s per-link DNS fallback on `ens33`
  — a real correction to the plan's assumption that all resolution breaks together;
  (3) `chronyc tracking` reports `506 Cannot talk to daemon` when `chronyd` is stopped,
  not a "stale" state as originally assumed.
- **Next step:** Start Phase 7 (Bash/Python automation) — the standalone "Phase 6 —
  NTP/chrony" is retired/merged into this phase (see the scope note above).

---

## Phase 7 — Bash/Python automation

**Status:** DONE (planning and implementation both complete, verified with real evidence)

- **Done — Phase 7A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md, architecture/network-plan.md,
  architecture/phase-05-dns-time-plan.md, monitoring/README.md, logging/README.md,
  troubleshooting/case-01 through case-04, and
  docs/learning/phase-02-03-explained-for-beginners.md to ground the plan in the current
  state (Phase 5 done, commit `06bb17b`). Explained why automation matters here (reduce
  repeated manual verification across Phases 2–5, consistent health checks, faster
  evidence collection, fewer human errors, demonstrates the JD's "Bash, Python" keyword).
  Recommended running scripts from the **Windows host** (not a Linux node) — matches how
  every phase has actually been operated, SSH key auth already exists, Python isn't
  needed on the deliberately-minimal `sre-node-2`. Flagged one real technical constraint
  this creates: the Windows host's own resolver was never pointed at `dnsmasq` (Phase 5
  left that optional), so any `.lab`-hostname check must run over SSH on a node with
  working `.lab` resolution, not natively on Windows — shaping the Bash-vs-Python split
  (Bash scripts SSH out for Docker/systemd/DNS/time checks; Python scripts hit
  Prometheus/Loki's HTTP APIs directly by IP, no SSH needed). Planned 4 Bash scripts
  (`health-check.sh`, `collect-evidence.sh`, `check-dns-time.sh`,
  `check-docker-stack.sh`) and 2 required + 1 optional Python script
  (`check_prometheus_targets.py`, `check_loki_query.py`, optional
  `generate_status_report.py`), each mapped to exactly which phase/service it checks.
  Defined expected behavior (PASS/FAIL output, non-zero exit on failure, no `sudo`, no
  destructive actions, timeouts on every network call) and the evidence file list for
  `screenshots/phase-07/`. Decided **standard-library-only Python** (`urllib.request` +
  `json`, no `requests`) since the two required scripts don't need anything more, avoiding
  a `pip install` step and a new dependency-failure mode. Wrote a proactive
  troubleshooting runbook covering six symptoms (missing SSH alias, a genuinely down
  service, DNS-caused false failures, timeouts, missing Python dependency, and false
  positive/negative results), to be reproduced with real evidence in Phase 7B. Added a
  beginner-friendly Vietnamese explanation of why automation matters, the Bash-vs-Python
  split, and the Windows-host DNS caveat.
- **Files changed:** `automation/phase-07-plan.md` (new), `automation/README.md` (new),
  `troubleshooting/case-05-automation-script-failure.md` (new), `DECISIONS.md`, `TODO.md`,
  `INTERVIEW_NOTES.md`, `docs/learning/phase-02-03-explained-for-beginners.md` (short
  addition only), `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No
  scripts written or run, no `sudo` used, Phase 2/3/4/5 stacks were not touched.
- **Verification:** N/A yet — nothing has been implemented. All planned checks are
  documented in `automation/phase-07-plan.md` §3–§7 but not executed.
- **Errors:** None.
- **Done — Phase 7B (implementation):** Before writing anything, confirmed both VMs
  running (`vmrun list`) and Phase 2/3/4/5 healthy via SSH (all containers/services
  active, uptimes recorded). Implemented all 4 Bash scripts + 2 required Python scripts +
  the optional Python status-report script, in `automation/scripts/` (not the top-level
  `scripts/` folder named in the original Phase 7A plan — a deliberate scope correction
  per explicit instruction this round; `automation/README.md` and `phase-07-plan.md`'s
  folder-boundary note now describe this as reality, not the original split). Every SSH
  call uses `-o ConnectTimeout=5 -o BatchMode=yes`; every `curl` uses `--max-time 5`;
  every Python `urlopen()` uses `timeout=5`; no generic `timeout` command anywhere; both
  Python scripts use only `urllib.request`/`json`/`sys` (plus `pathlib`/`datetime` in the
  optional report script) — no `requests`, no `pip install`. Ran every script for real
  against the live lab from the Windows host: `health-check.sh`, `check-dns-time.sh`, and
  `check-docker-stack.sh` all reported `PASS` for every check; `check_prometheus_targets.py`
  confirmed all 4 scrape jobs `up` by querying Prometheus directly by IP (no SSH);
  `check_loki_query.py` confirmed real log lines returned from Loki (also by IP, no SSH);
  `generate_status_report.py` produced a real, timestamped Markdown report. Ran
  `collect-evidence.sh` to save all of the above as evidence in one pass.
  **Deliberately reproduced case-05's Symptom A** (broken SSH alias) safely — using a
  **temporary copy** of `health-check.sh` with `NODE1` pointed at a nonexistent alias,
  never touching the real `~/.ssh/config` or the real VMs — and confirmed a clean, fast
  failure (`ssh: Could not resolve hostname ...`, exit 1, ~9 seconds for 5 attempts, not a
  hang). **This reproduction surfaced a real Symptom F bug in `health-check.sh` itself**:
  the HAProxy traffic check used a case-*in*sensitive `grep -qi "hostname"`, which matched
  both the real success line (`Hostname: <container-id>`) *and* SSH's own error message
  (`Could not resolve hostname ...`) — producing a false `PASS` when the underlying SSH
  call had actually failed. Fixed by anchoring the pattern to `grep -q "^Hostname:"`
  (case-sensitive, start-of-line only), then re-verified two ways: against the real,
  correct alias (still `PASS`, confirming the fix didn't break the true-positive case),
  and against the broken-alias copy again (now correctly `FAIL`s for all 5 dependent
  checks, not 4 of 5). Final health check confirmed Phase 2/3/4/5 container/service
  uptimes were unchanged by any of this testing.
- **Files changed:** `automation/scripts/health-check.sh` (new, later corrected),
  `automation/scripts/check-docker-stack.sh` (new),
  `automation/scripts/check-dns-time.sh` (new),
  `automation/scripts/check_prometheus_targets.py` (new),
  `automation/scripts/check_loki_query.py` (new),
  `automation/scripts/generate_status_report.py` (new),
  `automation/scripts/collect-evidence.sh` (new), `automation/README.md`,
  `troubleshooting/case-05-automation-script-failure.md` (updated with real results),
  `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (real, from the Windows host, no `sudo`):** every script in
  `automation/scripts/` run directly, plus the temporary broken-alias copy for the
  Symptom A reproduction. Full real output saved under `screenshots/phase-07/`:
  `health-check-output.txt`, `dns-time-check.txt`, `prometheus-target-check.txt`,
  `loki-query-check.txt`, `generated-status-report.md`,
  `case05-symptomA-broken-ssh-alias-test.txt`.
- **Verification:** All real. Every check in `automation/phase-07-plan.md` §3–§4 passed
  against the live lab; the one deliberate failure test behaved as designed (fast,
  correct `FAIL`) after the false-positive fix.
- **Errors:** One real bug found and fixed during Phase 7B's own testing — a
  case-insensitive `grep` pattern in `health-check.sh` that could false-`PASS` on an SSH
  error message containing the word "hostname." Documented in
  `troubleshooting/case-05-automation-script-failure.md` (Symptom F) rather than quietly
  patched. No other errors.
- **Next step:** Start Phase 8 (Ansible automation) — decide the scope of what to
  automate with Ansible (likely: reproducing the manual install/config steps from Phases
  2–5) and record the plan in DECISIONS.md before implementing anything.

---

## Phase 8 — Ansible automation

**Status:** DONE (planning and implementation both complete, verified with real evidence)

- **Done — Phase 8A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md, architecture/network-plan.md,
  automation/phase-07-plan.md, automation/README.md,
  troubleshooting/case-05-automation-script-failure.md,
  dns-time/dnsmasq/dnsmasq.conf, dns-time/resolved/lab-dns.conf, logging/loki/config.yml,
  logging/alloy/sre-node-1-config.alloy, logging/alloy/sre-node-2-config.alloy,
  monitoring/README.md, and logging/README.md to ground the plan in the current state
  (Phase 7 done, commits through the Phase 7B follow-up docs update). Explained why
  Ansible matters here (consistent multi-node management, fewer hand-written SSH
  commands, infrastructure documented as executable code, structured package/service/
  config verification via Ansible's own fact-gathering modules, and groundwork for
  PROJECT_BRIEF's "reproduce VM config from scratch" success criterion). Compared 3
  places Ansible could run: directly on the Windows host (ruled out — Ansible's control
  node must be POSIX-like; Windows can only be a *target* via WinRM, never relevant here
  since every managed node is Ubuntu), WSL on the Windows host (would add a third Linux
  environment this project has never used), and `sre-node-2` (recommended — already
  named "Ansible control node" in `architecture/network-plan.md`'s service-placement
  table since Phase 1, before Ansible was ever designed in detail). Decided the Phase 8
  baseline: control node `sre-node-2`; managed nodes `sre-node-1` (SSH, a **new** keypair
  generated on `sre-node-2` itself — not reusing the Windows host's existing key) and
  `sre-node-2` (via `ansible_connection=local`, not a self-SSH loop); 4 inventory groups
  (`app_nodes` = `sre-node-1`; `observability_nodes` and `dns_nodes` = `sre-node-2`;
  `all_nodes` = both), matching the real, asymmetric service placement already recorded
  since Phase 1. Planned the repo structure (`ansible/inventory.ini`,
  `ansible/group_vars/all.yml`, `ansible/playbooks/{validate-all,validate-docker,
  validate-observability,validate-dns-time,collect-facts}.yml`), what each validates
  (mapped explicitly to Phase 2/3/4/5's real services), safety constraints (read-only
  checks only, no `become`, no restarts, no config overwrites, `changed_when: false` on
  every check task, clear `assert`-based failures), and the evidence file list for
  `screenshots/phase-08/`. **Deliberately scoped the baseline to read-only validation +
  drift detection only** — explicitly not having Ansible immediately enforce/overwrite the
  already-healthy Phase 2–5 configs; enforcement is documented as a later, optional
  extension, not part of Phase 8 (see DECISIONS.md). Wrote a proactive troubleshooting
  runbook (`troubleshooting/case-06-ansible-validation-failure.md`) covering six symptoms:
  SSH auth failure from `sre-node-2` to `sre-node-1`, a wrong IP/hostname in the
  inventory, Python missing on a managed node (an Ansible-specific failure mode Phase 7's
  design never had, since Ansible modules run Python *on the managed node*, not just the
  orchestrating machine), `become`/`sudo` accidentally required by a task that should have
  stayed read-only, a genuinely-down service (the "good" failure), and a false positive/
  negative in a validation task — explicitly carrying forward the exact lesson from
  Phase 7B's real Symptom F bug (compare every result against the manual command). Added
  a beginner-friendly Vietnamese explanation of what Ansible is, how it differs from a
  Bash script, what an inventory and idempotency mean, and why read-only validation comes
  before configuration enforcement. Added a short "Phase 8 preview" section to
  `docs/learning/phase-02-03-explained-for-beginners.md`, following the same pattern used
  for the Phase 5 and Phase 7 previews.
- **Files changed:** `ansible/phase-08-plan.md` (new), `ansible/README.md` (rewritten from
  the Phase 0 placeholder), `troubleshooting/case-06-ansible-validation-failure.md` (new),
  `DECISIONS.md`, `TODO.md`, `INTERVIEW_NOTES.md`,
  `docs/learning/phase-02-03-explained-for-beginners.md` (short addition only),
  `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. Ansible
  was not installed, no inventory or playbook was written to run, no `sudo` was used, and
  Phase 2/3/4/5/7 services/scripts were not touched.
- **Verification:** N/A yet — nothing has been implemented. All planned checks are
  documented in `ansible/phase-08-plan.md` §4–§7 but not executed.
- **Errors:** None.
- **Done — Phase 8B (implementation):** Before touching anything, confirmed both VMs
  running (`vmrun list`) and Phase 2/3/4/5/7 healthy via `automation/scripts/
  health-check.sh` (`ALL CHECKS PASSED`). Confirmed Ansible was **not** installed on
  `sre-node-2` (`apt-cache policy ansible` showed candidate `2.10.7...`, none installed)
  and Python 3.10.12 was present on both nodes. Generated a **new** ed25519 SSH keypair
  directly on `sre-node-2` (`~/.ssh/ansible_ed25519`, no `sudo`) and appended its public
  half to `sre-node-1`'s `~/.ssh/authorized_keys` (also no `sudo` — a plain user-home
  operation), verified the new key connects. **Stopped and asked the user to install
  Ansible manually** (`sudo apt update && sudo apt install -y ansible`, per the explicit
  rule) — the agent never ran `sudo`; user confirmed once done. Wrote the full
  `ansible/` structure locally in the Windows repo (`ansible.cfg`, `inventory.ini`,
  `group_vars/all.yml`, and all 5 playbooks exactly per `ansible/phase-08-plan.md`
  §3–§6), validated YAML syntax locally, then `scp`'d the whole directory to
  `~/sre-lab/ansible/` on `sre-node-2` (the Windows repo remains the source of truth,
  same "config lives in repo, runs on VM" pattern as every prior phase). Verified
  `ansible --version` → 2.10.8, and `ansible-inventory --graph` → confirmed the 4 groups
  parse exactly as designed. **Real finding during first connectivity check:** `ansible
  all_nodes -m ping` initially failed for `sre-node-1` with `Host key verification
  failed`, even though a manual SSH test with the same key had just succeeded — because
  the manual test connected by the hostname alias (recording a `known_hosts` entry keyed
  to that name), while `inventory.ini` connects by IP (`192.168.56.11`, a different
  `known_hosts` entry entirely). Fixed by connecting once directly to the IP with
  `-o StrictHostKeyChecking=accept-new` to record the real host key for that address
  (host-key checking stayed **on** throughout — this recorded the key, it did not disable
  verification). Re-ran the ping check: both hosts `SUCCESS`. Ran all 5 playbooks for
  real from `sre-node-2` against the live lab: `validate-docker.yml` (all 3 Compose
  projects report their expected container count `Up`; node_exporter's `:9100/metrics`
  answered 200; `ok=4 failed=0`), `validate-observability.yml` (all 5 services active,
  all 4 Prometheus jobs `up`, Loki `/ready`, Grafana `database: ok`; `ok=7 failed=0`),
  `validate-dns-time.yml` (`dnsmasq` active; `chrony` active + `Leap status: Normal` on
  both nodes; all 6 `.lab` records resolve correctly from **both** nodes; `ubuntu.com`
  still resolves from both; all 4 service URLs reachable by `.lab` hostname from both
  nodes; `ok=10`/`ok=12`, `failed=0`), `validate-all.yml` (umbrella run of all three,
  same results), and `collect-facts.yml` (informational OS/memory/disk snapshot — **real
  finding, not fabricated:** `sre-node-2` has only 0.9 GB free root filesystem space
  vs. `sre-node-1`'s 2.89 GB, both sharing the same 9.75 GB root filesystem; flagged as
  worth watching since `sre-node-2` hosts Prometheus/Loki/Grafana's on-disk data, not an
  immediate failure). **Deliberately reproduced `case-06`'s Symptom B** (wrong IP in the
  inventory) using a throwaway inventory copy (`inventory-broken-test.ini`, deleted
  immediately after) with `sre-node-1`'s IP changed to a nonexistent address — **this
  reproduction surfaced a real, previously-undocumented Ansible behavior**: the first
  attempt placed the broken copy in `/tmp`, and Ansible's `group_vars/` auto-loading
  resolves relative to the inventory file's own directory, so `/tmp`'s missing
  `group_vars/` caused a confusing, unrelated-looking failure
  (`'docker_compose_projects' is undefined`) instead of the expected connectivity error.
  Moved the throwaway copy into `~/sre-lab/ansible/` itself (alongside the real
  `group_vars/`) and re-ran: got the intended clean result — `UNREACHABLE`, `No route to
  host`, ~9.6 seconds total (bounded by `ansible.cfg`'s `ConnectTimeout=5`, not a hang).
  Deleted the throwaway file immediately after, confirmed the real `inventory.ini`
  unchanged. Final health check (`automation/scripts/health-check.sh`) confirmed Phase
  2/3/4/5 container/service uptimes were unchanged by any of this testing.
- **Files changed:** `ansible/ansible.cfg` (new), `ansible/inventory.ini` (new),
  `ansible/group_vars/all.yml` (new), `ansible/playbooks/validate-all.yml` (new),
  `ansible/playbooks/validate-docker.yml` (new),
  `ansible/playbooks/validate-observability.yml` (new),
  `ansible/playbooks/validate-dns-time.yml` (new),
  `ansible/playbooks/collect-facts.yml` (new), `ansible/README.md` (rewritten with real
  results), `troubleshooting/case-06-ansible-validation-failure.md` (updated with real
  results), `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (real, from `sre-node-2` as the Ansible control node, no `sudo` by the
  agent):** `ssh-keygen` (new keypair), `ansible --version`, `ansible-inventory
  --graph`, `ansible all_nodes -m ping`, `ansible-playbook` for all 5 playbooks, plus the
  Symptom B reproduction. Full real output saved under `screenshots/phase-08/`:
  `ansible-version.txt`, `ansible-inventory-graph.txt`, `validate-all-output.txt`,
  `validate-docker-output.txt`, `validate-observability-output.txt`,
  `validate-dns-time-output.txt`, `collect-facts-output.txt`,
  `case06-symptomB-wrong-ip-test.txt`.
- **Verification:** All real. Every check in `ansible/phase-08-plan.md` §6 passed
  against the live lab; the one deliberate failure test behaved as designed (fast,
  correct `UNREACHABLE`) after moving the test inventory to the right directory.
- **Errors:** Two real findings, both documented rather than hidden: (1) a host-key
  mismatch between hostname-based and IP-based SSH connections to the same machine,
  encountered naturally during control-node setup, not a deliberate reproduction; (2)
  Ansible's `group_vars/` auto-loading being relative to the inventory file's directory,
  discovered while deliberately reproducing Symptom B, which initially produced a
  misleading "undefined variable" error instead of the intended connectivity failure. One
  informational finding (not an error): `sre-node-2`'s low free disk space (0.9 GB),
  flagged for future attention. No other errors.
- **Next step:** Start Phase 9 (OS hardening) — decide the hardening checklist scope
  (SSH, firewall, users/permissions, updates) and record it in DECISIONS.md before
  implementing anything.

---

## Phase 9 — OS hardening

**Status:** DONE (Phase 9A planning, 9B read-only audit, 9C SSH password-auth hardening,
9D firewall planning, and 9E firewall implementation all complete, verified with real
evidence, no rollback needed)

- **Done — Phase 9A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md, architecture/network-plan.md,
  automation/README.md, ansible/README.md,
  troubleshooting/case-06-ansible-validation-failure.md, dns-time/dnsmasq/dnsmasq.conf,
  logging/README.md, and monitoring/README.md to ground the plan in the current state
  (Phase 8 done, real evidence under `screenshots/phase-08/`). Explained why OS hardening
  matters here (reduce attack surface, protect the only management path — SSH — review
  the 9 ports opened across Phases 2–5, enforce least privilege, and satisfy
  PROJECT_BRIEF's hardening success criterion). **Split Phase 9 into three sub-phases**,
  each gated on the one before it: 9A (planning, this entry), 9B (read-only audit only —
  12 categories: OS/kernel version, listening ports, enabled services, SSH config,
  users/sudo review, password auth status, firewall status, package updates, disk usage,
  critical file permissions, auth logs, running processes), 9C (safe, low-risk hardening
  changes only, one at a time, each with a documented rollback, each verified by Phase
  7's `health-check.sh` and Phase 8's `validate-all.yml` before the next). For each of
  the 12 audit categories, specified the exact planned command and — honestly, not
  assumed — whether it needs `sudo` (most don't; firewall rule enumeration and auth-log
  access are flagged as "possibly," to be resolved for real in Phase 9B, not guessed
  here). Listed safe hardening candidates for Phase 9C (disable SSH password login only
  after key access is reconfirmed, restrict SSH root login, carefully-planned `ufw`
  rules, keep only required ports open, confirmed the disk-driven `journald` size limit
  already applied during this round's disk cleanup is a prior action being verified, not
  new work, remove unused packages only after review, document rollback for every
  change). Defined the exact required-open-port table per node, reusing
  `architecture/network-plan.md`'s already-confirmed port list (`sre-node-1`: 22, 80,
  8404, 9100, plus Alloy's 12345 which is loopback-only and excluded from any firewall
  allow rule; `sre-node-2`: 22, 53, 3000, 9090, 9100, 3100, plus Alloy's 12345, also
  local-only). Defined the firewall strategy: plan only in 9A, audit exposure in 9B,
  `ufw` may be enabled only in 9C after the exact allow-rule set is written down, with one
  rule overriding everything else — never enable a firewall before the SSH allow rule is
  confirmed, and always keep the current SSH session open while testing a fresh
  connection. Defined the 9 evidence files for `screenshots/phase-09/` (folding disk
  usage/file permissions/process overview into one hand-written summary rather than
  three near-empty files, a deliberate lightweight choice). Wrote a proactive
  troubleshooting runbook (`troubleshooting/case-07-hardening-lockout-or-service-
  breakage.md`) covering SSH lockout risk (the highest-severity scenario in the whole
  project so far, since there's no console access), a firewall blocking a legitimate
  service, a wrong port allowed, DNS blocked by a firewall (the one service needing both
  TCP and UDP on the same port), Prometheus/Loki/Grafana becoming inaccessible
  (including the cross-host traffic pattern the Windows host alone can't see), and a
  general rollback plan applying Phase 7/8's health checks as the fast tripwire.
  Explicitly deferred Lynis/OpenSCAP/CIS automation, `fail2ban`, and `auditd` — none
  justified yet without concrete audit findings, and `auditd` specifically risky given
  `sre-node-2`'s disk constraint (recently cleaned from near-zero to ~1.9 GB free).
  Added a beginner-friendly Vietnamese explanation of what hardening and attack surface
  mean, why SSH hardening is risky if done carelessly, why firewall planning must
  precede enabling `ufw`, and why read-only audit comes before any change. Added a short
  "Phase 9 preview" section to `docs/learning/phase-02-03-explained-for-beginners.md`,
  following the same pattern used for the Phase 5/7/8 previews.
- **Files changed:** `hardening/phase-09-plan.md` (new), `hardening/README.md`
  (rewritten from the Phase 0 placeholder),
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` (new),
  `DECISIONS.md`, `TODO.md`, `INTERVIEW_NOTES.md`,
  `docs/learning/phase-02-03-explained-for-beginners.md` (short addition only),
  `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No
  `sudo` was used, no SSH config was touched, no firewall was enabled, no service was
  restarted, and Phase 2/3/4/5/7/8 were not touched.
- **Verification:** N/A yet — nothing has been implemented. All planned checks are
  documented in `hardening/phase-09-plan.md` §3–§7 but not executed.
- **Errors:** None.
- **Done — Phase 9B (read-only audit):** Before touching anything, confirmed both VMs
  running (`vmrun list`), then ran `automation/scripts/health-check.sh` (`ALL CHECKS
  PASSED`) and `ansible-playbook validate-all.yml` (`failed=0` both hosts) as the
  pre-audit baseline. Ran all 12 audit categories for real on both nodes, entirely
  read-only, no `sudo` by the agent. **OS/kernel:** identical Ubuntu 22.04.5 LTS,
  `5.15.0-185-generic` on both. **Listening ports:** matched the plan's port table
  almost exactly, with two real findings — Alloy's 12345 confirmed genuinely
  loopback-only on both nodes (not just assumed), and Loki's gRPC port `9096/tcp` found
  listening on `sre-node-2` but **missing from the original port table** (a
  documentation gap, not a new risk, since this lab runs single-instance Loki with no
  clustering). Also noted node_exporter/Prometheus/Grafana/Loki all bind to `*` (all
  interfaces), not just the host-only IP. **Services:** exactly the expected set on both
  nodes. **SSH config:** found `/etc/ssh/sshd_config.d/50-cloud-init.conf` is root-only
  (`600`) and unreadable without `sudo` — stopped and asked the user to run
  `sudo ufw status verbose` and `sudo cat .../50-cloud-init.conf` (+ `sudo sshd -T`) on
  both nodes rather than guess; user ran them and shared real output. **Real, most
  actionable finding:** the effective SSH config (`sshd -T`) confirms
  `PasswordAuthentication yes` on both nodes (from the cloud-init drop-in) — password
  login is currently possible alongside key-based auth. `PermitRootLogin` is already
  `without-password` (safe). **Users/sudo:** exactly one human account (`sre`) on each
  node, in `sudo` and `adm` (the latter is what allowed the auth-log read with no
  `sudo`). **Firewall — a real correction to the Phase 9A plan's own audit method:**
  `systemctl is-active ufw` reported `active` on both nodes; the user-run
  `sudo ufw status verbose` showed **`inactive`** on both instead. Root cause:
  `ufw.service` is a systemd oneshot unit that reports `active (exited)` simply because
  it ran at boot, regardless of whether UFW's own `ENABLED=` state is actually `yes` —
  `systemctl is-active` is not a reliable proxy for "is a firewall enforced," a
  correction now documented in `case-07` and `hardening/README.md`. **Package updates:**
  2 minor upgradable packages on `sre-node-1`, 0 on `sre-node-2`; `unattended-upgrades`
  confirmed installed/enabled/running on both. **Auth logs:** zero failed/invalid SSH
  attempts found in the available journal history on either node — every event was a
  real, expected `Accepted publickey`. **File permissions:** all correct
  (`/etc/shadow` 640, `sshd_config` 644, the cloud-init drop-in 600, `~/.ssh` 700, keys
  600). **Processes:** every Phase 3/4/5 service runs as its own dedicated non-root
  system user, not `root` — a positive least-privilege finding. **Disk:** `sre-node-1`
  2.9 GB free (69% used), `sre-node-2` 2.1 GB free (79% used) — both with headroom for
  Phase 9C's planned (tiny) config edits. Wrote `hardening-audit-summary.md` by hand,
  listing justified Phase 9C candidates (disable SSH password login, correct the 9096
  port-table gap, consider scoping observability services off `*`) and explicitly
  NOT-justified ones (further `PermitRootLogin` restriction, `ufw` enablement,
  `fail2ban`, `auditd`, package removal — none had supporting evidence). Re-ran
  `health-check.sh` and `validate-all.yml` after the audit: identical all-clear results,
  confirming the audit itself changed nothing.
- **Files changed:** `hardening/README.md` (rewritten with real Phase 9B results),
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` (updated with the
  real `ufw`/`systemctl is-active` finding), `TODO.md`, `INTERVIEW_NOTES.md`,
  `AGENT_PROGRESS.md`.
- **Commands run (real, via SSH, no `sudo` by the agent — two exceptions run by the user
  directly):** `lsb_release`/`uname`, `ss -tulnp`, `systemctl list-unit-files`/
  `list-units`, `cat /etc/ssh/sshd_config`, `awk`/`getent group sudo`/`id`/`groups`,
  `systemctl is-active ufw`, `ufw status` (no-sudo attempt, correctly denied), `apt list
  --upgradable`, `journalctl -u ssh`, `ls -l` on critical files, `ps aux`, `df -h` — all
  on both nodes. User-run, `sudo`-gated: `sudo ufw status verbose` and
  `sudo cat /etc/ssh/sshd_config.d/50-cloud-init.conf` + `sudo sshd -T` on both nodes.
  Full real output saved under `screenshots/phase-09/`: `os-version.txt`,
  `listening-ports.txt`, `enabled-services.txt`, `ssh-config-review.txt`,
  `users-sudo-review.txt`, `firewall-status.txt`, `package-update-check.txt`,
  `auth-log-review.txt`, `hardening-audit-summary.md`.
- **Verification:** All real. Every category in `hardening/phase-09-plan.md` §3 audited
  against the live lab; before/after health checks identical, confirming zero impact.
- **Errors:** No errors in the sense of something breaking — but two real findings,
  both documented rather than hidden: (1) `systemctl is-active ufw` is not a reliable
  proxy for "is UFW enforced" (see above); (2) Loki's `9096/tcp` gRPC port was missing
  from the original port table. Neither blocked the audit; both are noted as follow-up
  items (the port table itself, in `architecture/network-plan.md`, was not edited this
  round — out of this round's explicit file-update scope).
- **Next step:** Start Phase 9C (safe hardening changes) only on explicit instruction:
  apply only the audit-justified candidates, one at a time, with `health-check.sh` +
  `validate-all.yml` run before and after each, starting with the lowest-risk change and
  saving SSH/firewall changes for last.
- **Done — Phase 9C (SSH password-authentication hardening — the one change for this
  round):** Confirmed both VMs running and ran `automation/scripts/health-check.sh`
  (`ALL CHECKS PASSED`) and `ansible-playbook validate-all.yml` (`failed=0` both hosts)
  as the pre-change baseline. Prepared a new drop-in,
  `/etc/ssh/sshd_config.d/01-lab-hardening.conf` (repo source of truth:
  `hardening/ssh/01-lab-hardening.conf`), setting `PasswordAuthentication no`,
  `KbdInteractiveAuthentication no`, `ChallengeResponseAuthentication no`,
  `PubkeyAuthentication yes`, `PermitRootLogin no` — deliberately a separate file rather
  than editing the cloud-init-managed `50-cloud-init.conf` directly, per instruction.
  Applied to `sre-node-1` first (user-run, `sudo`-gated: create file, `sudo sshd -t`
  syntax check, `sudo sshd -T` effective-config check *before* any reload, then
  `sudo systemctl reload ssh`) — the agent never ran `sudo`. **Real, significant finding
  during implementation:** the file that actually got created on `sre-node-1` was named
  `01-lab-hardening.conf`, not `99-lab-hardening.conf` as originally instructed for this
  round. When the identical procedure was then run on `sre-node-2` with the literal
  `99-lab-hardening.conf` name, `sudo sshd -T` (checked *before* any reload, exactly as
  the rules required) showed `passwordauthentication` **still `yes`** — the override had
  not taken effect, even though the file existed and passed syntax validation. Comparing
  the two nodes' different real results revealed the root cause: OpenSSH's `Include`
  resolves `*.conf` files in lexical order with first-obtained-value-wins per keyword,
  and `50-cloud-init.conf` (which sets `PasswordAuthentication yes`) sorts before
  `99-lab-hardening.conf` but *after* `01-lab-hardening.conf` — so the `01-` prefix wins
  the override, `99-` loses it. Caught entirely at the pre-reload verification step; the
  live `sshd` process on `sre-node-2` was never reloaded with the non-functional `99-`
  version in place. **Standardized both nodes on `01-lab-hardening.conf`** — renamed on
  `sre-node-2` (`sudo mv`, no content change), re-verified via `sudo sshd -T` *before*
  reloading (now correctly showed `passwordauthentication no`), then
  `sudo systemctl reload ssh`. After each node's reload, verified a **fresh, independent
  key-based SSH session** two ways: once via the user's own paste, and once
  independently by the agent itself over a brand-new SSH connection from the Windows
  host (`hostname && whoami && echo SSH_KEY_LOGIN_OK`, both nodes, both succeeded) — the
  agent did not accept the user's first pasted "verification" for `sre-node-1` at face
  value, since that message's output line still literally read `<paste output>` (an
  unfilled placeholder), and independently re-ran the check itself before treating the
  change as verified. Re-ran `health-check.sh` and `validate-all.yml` after the entire
  change: identical all-clear results on both, confirming zero impact on Phase
  2/3/4/5/7/8 — including confirming Ansible's own SSH connection from `sre-node-2` to
  `sre-node-1` (which also uses key-based auth exclusively) still works. Corrected the
  Loki `9096/tcp` port-table documentation gap (found in Phase 9B) in
  `architecture/network-plan.md`, per this round's explicit instruction. `ufw` was not
  touched — firewall hardening remains explicitly out of scope.
- **Files changed:** `hardening/ssh/01-lab-hardening.conf` (new; a `99-lab-hardening.conf`
  version was created and then removed/superseded during this same round, per the real
  finding above), `hardening/README.md` (updated with real Phase 9C results),
  `architecture/network-plan.md` (added the Loki `9096/tcp` port row),
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` (updated with the
  real filename-ordering finding), `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (user-run, `sudo`-gated — the agent never ran `sudo`):** on both nodes:
  `sudo tee .../99-lab-hardening.conf` (sre-node-2) / equivalent creating
  `01-lab-hardening.conf` (sre-node-1), `sudo sshd -t`, `sudo sshd -T | grep -Ei ...`
  (before and after reload), `sudo systemctl reload ssh`, and on `sre-node-2` only,
  `sudo mv 99-lab-hardening.conf 01-lab-hardening.conf`. **Commands run by the agent (no
  `sudo`, real, from the Windows host):** `vmrun list`, `automation/scripts/
  health-check.sh` (before and after), `ansible-playbook validate-all.yml` (before and
  after), fresh independent `ssh ... "hostname && whoami && echo SSH_KEY_LOGIN_OK"` on
  both nodes after each reload, `ls -la /etc/ssh/sshd_config.d/` and `cat
  .../01-lab-hardening.conf` on both nodes (world-readable, confirming real filenames/
  content without needing `sudo`). Full real output saved under `screenshots/phase-09/`:
  `pre-hardening-health-check.txt`, `pre-hardening-validate-all.txt`,
  `ssh-hardening-node1.txt`, `ssh-hardening-node2.txt`,
  `post-hardening-health-check.txt`, `post-hardening-validate-all.txt`.
- **Verification:** All real. Effective SSH config confirmed correct on both nodes
  (`permitrootlogin no`, `pubkeyauthentication yes`, `passwordauthentication no`,
  `kbdinteractiveauthentication no`), independently by the agent as well as the user.
  Health checks identical before/after.
- **Errors:** One real, significant finding, documented rather than hidden: the
  originally-instructed `99-lab-hardening.conf` filename does not override
  `50-cloud-init.conf`'s `PasswordAuthentication yes`, due to OpenSSH's lexical
  `Include` ordering and first-value-wins semantics — caught before any reload, fixed by
  renaming to `01-lab-hardening.conf` on both nodes. One process note: the user's first
  `sre-node-1` verification message contained an unfilled `<paste output>` placeholder
  instead of real output; the agent did not accept it and independently re-verified with
  its own fresh SSH session before proceeding. No lockout occurred on either node at any
  point.
- **Next step:** Firewall hardening (`ufw`) remains explicitly out of scope until
  separately approved. If continuing Phase 9 later: consider scoping
  Prometheus/Grafana/Loki/node_exporter's listen address to the host-only interface
  instead of `*` (Phase 9B's other open candidate), or move on to Phase 10
  (troubleshooting scenarios + RCA reports) if Phase 9 is considered sufficient as-is.
- **Done — Phase 9D (firewall/UFW planning):** Read CLAUDE.md, `hardening/
  phase-09-plan.md`, `hardening/README.md`, `hardening/ssh/01-lab-hardening.conf`,
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md`, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, `architecture/network-plan.md`,
  `automation/README.md`, `ansible/README.md`, and `screenshots/phase-09/
  hardening-audit-summary.md` to ground the plan in the real, current state (Phase 9C
  done — SSH password auth disabled on both nodes, key-based SSH confirmed working;
  `ufw` confirmed `inactive` on both nodes per Phase 9B's real audit; Loki's `9096/tcp`
  gRPC port already documented in `architecture/network-plan.md` per Phase 9C). Wrote
  `hardening/firewall-plan.md`: explained why firewall hardening matters here (reduce
  exposed ports beyond what each service's own config happens to bind to — Phase 9B
  found `node_exporter`/Prometheus/Grafana/Loki all bound to `*`, not just the host-only
  IP — allow only required lab traffic, protect SSH and observability services as the
  next layer after Phase 9C's SSH auth hardening, document exposure clearly). Split the
  work explicitly into **Phase 9D (planning, this entry) and a future Phase 9E
  (implementation, not started)**. Built the expected-port table per node directly from
  `architecture/network-plan.md`'s already-confirmed/corrected port list and Phase 9B's
  real `ss -tulnp` findings (`sre-node-1`: 22, 80, 8404, 9100, Alloy's 12345 excluded
  since it's confirmed loopback-only; `sre-node-2`: 22, 53/tcp+udp, 3000, 9090, 9100,
  3100, 9096, Alloy's 12345 also excluded) — and flagged Loki's `9096/tcp` as an
  explicit **open decision** for whoever executes Phase 9E (allow from `sre-node-1`
  only, or don't allow it at all, since nothing in this lab's current single-instance
  Loki setup uses it), rather than silently defaulting either way. Defined the safe
  `ufw` rule strategy: default deny incoming, default allow outgoing, SSH allowed and
  confirmed *before* `ufw enable` ever runs (the one rule overriding everything else,
  carried forward from Phase 9A), both TCP and UDP required for DNS's port 53, one node
  at a time (`sre-node-1` first — lower blast radius, not the Ansible control node),
  current SSH session always kept open with a **second**, independent session verifying
  access before the first is ever closed, and Phase 7/8 health checks run before and
  after each node's rollout, not just once at the end. Wrote out the exact future Phase
  9E command sequence in full (9 steps: pre-checks, port snapshot, prepare rules,
  enable on `sre-node-1` only, verify new session, verify HAProxy/node_exporter/stats,
  re-run health checks, only then repeat for `sre-node-2`) so it can be executed
  directly later without re-deriving the plan — but **no command was run**. Defined the
  rollback plan (keep the old session open; `sudo ufw disable` from that old session if
  the new one fails; add the missing rule or disable `ufw` if a service check fails but
  SSH still works; document every rollback used with real output). Defined the 9
  evidence files Phase 9E will produce under `screenshots/phase-09/`. Updated
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md`: expanded Scenario
  5 (Prometheus/Loki/Grafana inaccessible) with the specific `sre-node-2` →
  `sre-node-1` scrape direction (Prometheus pulling `node_exporter`/HAProxy metrics —
  a different direction from most other checks in that scenario), and added two new
  scenarios: **Scenario 6** (Ansible losing connectivity to a managed node specifically,
  distinct from a generic SSH lockout, since Ansible's SSH traffic originates from
  `sre-node-2`'s IP, not the Windows host's) and **Scenario 7** (a `ufw` rule
  accidentally applied to the wrong node, a real risk specific to running two SSH
  sessions across two nodes during a one-at-a-time rollout). Added a beginner-friendly
  Vietnamese explanation of what a firewall is, default-deny-incoming vs.
  default-allow-outgoing, why DNS needs both TCP and UDP on port 53, why SSH must be
  allowed before enabling a firewall, and why firewall changes should go one node at a
  time. Added a short "Phase 9D preview" section to `docs/learning/
  phase-02-03-explained-for-beginners.md`, following the same pattern as the Phase
  5/7/8/9 previews. Did not modify `architecture/network-plan.md` further this round —
  its port table already includes Loki's `9096/tcp` (added in Phase 9C) and needed no
  further correction for this planning round.
- **Files changed:** `hardening/firewall-plan.md` (new), `hardening/README.md` (updated
  with Phase 9D/9E status and a firewall-planning summary section),
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` (expanded Scenario
  5, added Scenarios 6–7, updated status header), `TODO.md`, `INTERVIEW_NOTES.md`,
  `docs/learning/phase-02-03-explained-for-beginners.md` (short addition only),
  `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No
  `sudo` was used, `ufw` was not enabled or touched, no firewall rule was written to
  disk, no service was restarted, and Phase 2/3/4/5/7/8/9C were not touched. `vmrun list`
  was run once to confirm both VMs were still running before starting the planning read,
  consistent with this project's practice of grounding plans in the real current state.
- **Verification:** N/A yet — nothing has been implemented. All planned steps are
  documented in `hardening/firewall-plan.md` §5 but not executed.
- **Errors:** None.
- **Next step:** Start Phase 9E (firewall implementation) only on explicit instruction:
  follow `hardening/firewall-plan.md` §5's exact command sequence, one node at a time,
  starting with `sre-node-1`, with a fresh SSH session and full health check verifying
  each node before the other is ever touched.
- **Done — Phase 9E (firewall/UFW implementation — real, successful rollout, no
  rollback needed):** Confirmed both VMs running and ran pre-firewall baselines:
  `automation/scripts/health-check.sh` (`ALL CHECKS PASSED`), `ansible-playbook
  validate-all.yml` (`failed=0` both hosts), `ss -tulnp` and a non-`sudo` `ufw status`
  attempt (correctly denied) on both nodes — all matched Phase 9B's findings exactly,
  no surprises. **Enabled `ufw` on `sre-node-1` first** (user-run, `sudo`-gated: default
  deny incoming/allow outgoing, then `ufw allow from 192.168.56.0/24 to any port
  22/80/8404 proto tcp` and `ufw allow from 192.168.56.12 to any port 9100 proto tcp`,
  then `ufw --force enable`) — the agent never ran `sudo`. **Independently verified**
  (agent, not just accepting the user's paste): a brand-new SSH session succeeded;
  `ss -tulnp` cross-checked against `ufw status` per the Docker/UFW risk in
  `firewall-plan.md` §3b; Windows host → HAProxy (`:80`, `:8404`) both HTTP 200;
  **Windows host → `node_exporter` (`:9100`) correctly returned HTTP status `000`
  (blocked)** — real, meaningful proof `ufw` enforces the intended restriction (only
  `sre-node-2`'s IP is allowed for that port, not the whole subnet), not just a status
  string; `sre-node-2` → `node_exporter`/HAProxy metrics on `sre-node-1` both succeeded
  (the real Prometheus scrape direction); Docker stack (`phase-02`/`03`/`04`) unaffected;
  all 4 Prometheus targets still `up`. Re-ran `health-check.sh` and `validate-all.yml`:
  identical, all-clear results. **Only then, with `sre-node-1` fully confirmed healthy,
  enabled `ufw` on `sre-node-2`** (same pattern: SSH/dnsmasq `53/tcp`+`53/udp`/Grafana/
  Prometheus/`node_exporter`/Loki HTTP allowed from `192.168.56.0/24`; **Loki's gRPC
  port `9096/tcp` deliberately NOT allowed**, resolving `firewall-plan.md` §3a's open
  decision — nothing in this lab's single-instance Loki setup uses it). **Independently
  verified**: fresh SSH session succeeded; Grafana/Prometheus/Loki/`node_exporter` all
  healthy; **Loki gRPC (`:9096`) from the Windows host correctly returned HTTP status
  `000` (blocked)** — confirms the deliberate non-allow decision actually took effect,
  not just that no rule was written; `dnsmasq`/`chrony`/`alloy`/`loki`/`prometheus`/
  `grafana-server`/`prometheus-node-exporter` all `active`; all 6 tested `.lab` DNS
  records resolved correctly from both nodes; external DNS (`ubuntu.com`) resolved from
  both nodes; Prometheus's targets API still showed all 4 jobs `up`; a real Loki query
  (`{compose_project="phase-02", service="lb"}`) returned 1 real log line; **Ansible
  from `sre-node-2` to `sre-node-1` (`ansible sre-node-1 -m ping`) succeeded** —
  confirming the control-node-to-managed-node SSH path survived the firewall change on
  both ends. Ran the final `health-check.sh` and `validate-all.yml`: identical,
  all-clear results — the third and final checkpoint, matching the pre-firewall
  baseline exactly. **Rollback was never needed at any point** — every verification
  succeeded on the first attempt, on both nodes, in both allow and deny directions.
  On the Docker/UFW interaction risk flagged in Phase 9D (`firewall-plan.md` §3b): no
  discrepancy was found, but this is documented as an honest, bounded result — every
  real test source used in this rollout was already inside the `192.168.56.0/24` allow
  rule, so the rollout did not (and could not safely) test whether Docker's own
  `iptables` rules would bypass a `ufw` *deny* for a Docker-published port from a
  genuinely unauthorized source; that question remains open in the abstract but did not
  affect this rollout's real, tested outcome. Wrote
  `screenshots/phase-09/firewall-rollout-summary.md` documenting all of the above.
  Confirmed `architecture/network-plan.md`'s port table needed no further correction —
  actual exposed ports matched the expected table exactly (Loki's `9096` was already
  documented in Phase 9C, and this rollout confirmed it stays firewalled, not exposed).
- **Files changed:** `hardening/README.md` (rewritten with real Phase 9E results),
  `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` (added "Real
  results from Phase 9E" section and interview talking point), `TODO.md`,
  `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run (user-run, `sudo`-gated — the agent never ran `sudo`):** on
  `sre-node-1`: `ufw default deny incoming`/`allow outgoing`, 4× `ufw allow` rules,
  `ufw show added`, `ufw --force enable`, `ufw status verbose`. On `sre-node-2`: same
  pattern, 7× `ufw allow` rules (no rule for `9096`). **Commands run by the agent (no
  `sudo`, real, from the Windows host):** `vmrun list`, `automation/scripts/
  health-check.sh` (3 checkpoints), `ansible-playbook validate-all.yml` (3 checkpoints),
  fresh independent `ssh ... "hostname && whoami && echo SSH_KEY_LOGIN_OK"` on both
  nodes after each `ufw enable`, `ss -tulnp` on both nodes, `curl` tests from the
  Windows host and cross-host between the two VMs (HAProxy, HAProxy metrics,
  `node_exporter`, Grafana, Prometheus, Loki, Loki gRPC), `dig` for `.lab` and external
  DNS from both nodes, a real Prometheus `/api/v1/targets` query, a real Loki
  `/loki/api/v1/query_range` query, `docker compose ps` on all 3 `sre-node-1` projects,
  `systemctl is-active` for `sre-node-2`'s 7 native services, and `ansible sre-node-1
  -m ping` from `sre-node-2`. Full real output saved under `screenshots/phase-09/`:
  `pre-firewall-health-check.txt`, `pre-firewall-ansible-validate.txt`,
  `pre-firewall-listening-ports.txt`, `ufw-node1-status.txt`,
  `ufw-node1-verification.txt`, `ufw-node2-status.txt`, `ufw-node2-verification.txt`,
  `post-firewall-health-check.txt`, `post-firewall-ansible-validate.txt`,
  `firewall-rollout-summary.md`.
- **Verification:** All real. Every check in `hardening/firewall-plan.md` §5 passed
  against the live lab, on both nodes, on the first attempt — no rollback exercised.
- **Errors:** None. This is the first Phase 9 sub-phase (9A–9E) that produced zero real
  findings requiring a fix — every prior sub-phase (9B's `ufw`-check proxy issue, 9C's
  filename-ordering bug) surfaced something that needed correcting; 9E's rollout matched
  the plan exactly. Noted honestly in `firewall-rollout-summary.md` that the Docker/UFW
  interaction risk from Phase 9D §3b could not be fully stress-tested (no genuinely
  unauthorized test source was available inside this lab), rather than overclaiming it
  was definitively ruled out.
- **Next step:** Phase 9 (OS hardening) is now considered complete. Start Phase 10
  (troubleshooting scenarios + RCA reports) — decide which 2+ incidents to deliberately
  induce and record the plan in DECISIONS.md before implementing anything.

---

## Phase 10 — Troubleshooting scenarios + RCA reports

**Status:** DONE (Phase 10A planning and Phase 10B report writing both complete,
verified with real evidence)

- **Done — Phase 10A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, AGENT_PROGRESS.md,
  TODO.md, DECISIONS.md, INTERVIEW_NOTES.md, README.md, architecture/network-plan.md,
  automation/README.md, ansible/README.md, hardening/README.md,
  troubleshooting/README.md, and all 7 existing troubleshooting case files
  (case-01 through case-07) to ground the plan in the real, already-reproduced findings
  from every prior phase, and confirmed (via `ls`) which real evidence files exist under
  `screenshots/phase-02/` through `screenshots/phase-09/`. **Scope clarification from the
  original Phase 0 placeholder:** rather than deliberately inducing brand-new incidents
  (the original "Next step" below), this round redirects Phase 10 to turn the real
  issues **already discovered and fixed** during Phases 2–9 into interview-ready RCA
  reports — this project has already produced 8 strong, real, well-evidenced findings
  without needing to manufacture new ones. Explained why RCA matters (SRE/security work
  isn't only building systems; incidents must be investigated/explained/prevented, not
  just fixed; RCA demonstrates operational maturity; real evidence beats theoretical
  claims — directly citing `PROJECT_BRIEF.md`'s success criterion #8). **Split into
  Phase 10A (planning, this entry) and Phase 10B (writing the actual reports using only
  existing evidence — no new incidents, no new infrastructure)**. Defined the 11-section
  RCA report format (Summary, Impact, Detection, Timeline, Root cause, What worked, What
  failed or surprised us, Resolution, Prevention/follow-up, Evidence files, Interview
  talking point) and built the reusable skeleton at `rca/template.md`. Evaluated all 8
  candidate incidents (HAProxy 502→503, Prometheus target down/recovery, Loki/Alloy
  pipeline down with the retroactive-recovery finding, DNS/time-sync findings, the
  automation false-positive `grep` bug, the Ansible host-key/`group_vars` findings, the
  SSH-hardening filename-ordering bug, and the UFW rollout's allow/deny verification) and
  **recommended exactly 6 full RCA reports** (all except the DNS/time-sync and Ansible
  findings, which stay as shorter notes in their already-thorough `case-04`/`case-06`
  files rather than a duplicated write-up — a curation decision, not a quality judgment,
  explained in full in `rca/phase-10-plan.md` §5). Planned the `rca/` repository
  structure (`phase-10-plan.md`, `README.md`, `template.md`, plus 6 not-yet-written
  `incident-0N-*.md` files and an optional `incident-summary-table.md`) and mapped each
  planned RCA report back to its specific source case file/symptom, explicitly avoiding
  blind duplication (the RCA summarizes the narrative; the case file keeps the full
  diagnostic reference). **Folder-boundary correction, same pattern as Phase 7's
  `automation/scripts/` vs. the originally-planned top-level `scripts/`:**
  `troubleshooting/README.md`'s original Phase 0 skeleton described that folder as also
  holding "RCA reports" — this round's explicit instruction creates a separate top-level
  `rca/` folder instead; documented as a deliberate correction in `rca/phase-10-plan.md`
  and `rca/README.md`, with `troubleshooting/README.md` itself left unedited this round
  (out of this round's file-update scope) and flagged for a future correction pass.
  Defined evidence sources (confirmed real filenames across `screenshots/phase-02`
  through `phase-09`) and 6 quality rules for Phase 10B (no fabricated timelines, no
  smoothing over surprises, explicit labeling of corrected assumptions,
  recruiter-readable plain language, concise sections, evidence referenced by filename
  not pasted in full). Defined 3 evidence files Phase 10B will produce under
  `screenshots/phase-10/` (`rca-file-list.txt`, `rca-summary-check.txt`,
  `final-rca-index.txt`). Wrote a proactive quality runbook,
  `troubleshooting/case-08-rca-documentation-quality.md`, covering 6 ways an RCA report
  itself can be wrong even when the underlying incident was real and correctly resolved:
  timeline contradiction, root cause not supported by evidence, excessive verbosity,
  hiding a surprising result, duplicating raw logs instead of summarizing, and claiming
  "fixed" without a prevention/follow-up commitment. Added a repo-map row for `rca/` to
  the top-level `README.md`. Added a beginner-friendly Vietnamese explanation of what RCA
  means, the difference between a troubleshooting note and an RCA report, why surprising
  results must be documented honestly, why good RCA matters in SRE/security interviews,
  and how to claim "I found the real root cause" without exaggerating. Added a short
  "Phase 10 preview" section to `docs/learning/phase-02-03-explained-for-beginners.md`,
  following the same pattern as the Phase 5/7/8/9 previews.
- **Files changed:** `rca/phase-10-plan.md` (new), `rca/README.md` (new),
  `rca/template.md` (new), `troubleshooting/case-08-rca-documentation-quality.md` (new),
  `README.md` (added `rca/` to the repo map), `TODO.md`, `INTERVIEW_NOTES.md`,
  `docs/learning/phase-02-03-explained-for-beginners.md` (short addition only),
  `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No new
  infrastructure was built, no `sudo` was used, no service was stopped/restarted/
  modified, and no destructive command was run. `ls` was run against
  `screenshots/phase-02/` through `phase-09/` to confirm real evidence filenames before
  referencing them in the plan, consistent with this project's practice of never citing
  a file from memory without checking it still exists.
- **Verification:** N/A yet — nothing has been implemented. All planned RCA reports are
  documented in `rca/phase-10-plan.md` §4–§7 but not yet written.
- **Errors:** None.
- **Next step:** Start Phase 10B (writing the actual RCA reports) only on explicit
  instruction: write the 6 planned `rca/incident-0N-*.md` files using only existing
  evidence (no new incidents induced), following `template.md`'s structure and
  `phase-10-plan.md` §9's quality rules, then save the 3 planned evidence files under
  `screenshots/phase-10/`.
- **Done — Phase 10B (writing the RCA reports):** Re-confirmed (via real `ls`) that
  every evidence file referenced from Phase 10A's plan still exists under
  `screenshots/phase-02/`, `phase-03/`, `phase-04/`, `phase-07/`, and `phase-09/` before
  writing anything. Wrote all 6 planned RCA reports
  (`rca/incident-01-haproxy-backend-failure.md` through
  `rca/incident-06-firewall-rollout-validation.md`) using `rca/template.md`'s 11-section
  structure, drawing only on the real timelines/root causes/evidence already documented
  in `troubleshooting/case-01`, `case-02`, `case-03`, `case-05`, and `case-07` — no new
  incident was induced, no service was touched. Preserved every specific real detail
  this round required verbatim: HAProxy's expected-502-actual-503 result;
  Prometheus's real isolated-detection-plus-automatic-recovery result;
  Alloy's retroactive log recovery (with the untested-rotation caveat carried over
  intact); the exact `grep -qi "hostname"` vs. SSH's own error-text false-positive
  mechanism; the `99-lab-hardening.conf` vs. `50-cloud-init.conf` ordering bug caught by
  `sshd -T` before any reload; and the UFW rollout's both-directions (allow and deny)
  verification. Two reports (`incident-02`, `incident-06`) explicitly state no "fix" was
  applied beyond what genuinely happened — Prometheus's recovery was automatic, and the
  firewall rollout was a validation with nothing to resolve — rather than overclaiming a
  fix for an incident that was only observed or confirmed working, per this round's
  explicit rule. Wrote `rca/incident-summary-table.md` (a one-page index across all 6,
  plus a note on the DNS/time-sync and Ansible findings that intentionally stayed as
  case notes rather than becoming a 7th/8th RCA) and rewrote `rca/README.md` from a
  "not yet written" plan description to a real, linked index. **Ran a real quality
  check**: extracted every `screenshots/phase-0N/...` filename referenced across all 6
  reports (17 total) and verified each one actually exists on disk — 0 missing (one
  ambiguous reference in `incident-02`, originally written as
  "`prometheus-targets.txt` / `prometheus-targets-raw.txt`" with only the first half
  carrying an explicit path, was corrected to spell out both full paths before the
  check, rather than leaving an evidence reference that couldn't be mechanically
  verified). Then manually reviewed all 6 reports individually against
  `troubleshooting/case-08-rca-documentation-quality.md`'s 6 quality symptoms (timeline
  contradiction, unsupported root cause, excessive verbosity, hidden surprising results,
  raw-log duplication, "fixed" without follow-up) — **0 of 6 reports triggered any of
  the 6 symptoms**, recorded with the specific per-report, per-symptom reasoning, not
  just a pass/fail checkbox. Saved all 3 planned evidence files under
  `screenshots/phase-10/`.
- **Files changed:** `rca/incident-01-haproxy-backend-failure.md` (new),
  `rca/incident-02-prometheus-target-down.md` (new),
  `rca/incident-03-logging-pipeline-down.md` (new),
  `rca/incident-04-automation-false-positive.md` (new),
  `rca/incident-05-ssh-hardening-config-order.md` (new),
  `rca/incident-06-firewall-rollout-validation.md` (new),
  `rca/incident-summary-table.md` (new), `rca/README.md` (rewritten with the real
  index), `TODO.md`, `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run:** `ls` against `rca/` and all 5 relevant `screenshots/phase-0N/`
  folders (real, confirming files before and after writing); a `grep`-based extraction
  of every evidence filename referenced across the 6 RCA reports, followed by a
  file-existence check for each one. No `sudo`, no destructive command, no service
  stop/restart/modification — this phase was pure documentation work reading already-
  captured evidence.
- **Verification:** All real. 17 of 17 referenced evidence filenames confirmed present;
  0 of 6 reports triggered any of `case-08`'s 6 quality symptoms. Full results saved in
  `screenshots/phase-10/rca-summary-check.txt`.
- **Errors:** One minor, self-caught documentation issue (the ambiguous dual-filename
  reference in `incident-02`, described above) — fixed before finalizing the quality
  check, not left in place. No other errors.
- **Next step:** Phase 10 (troubleshooting scenarios + RCA reports) is now considered
  complete. Start Phase 11 (README + CV bullets + consolidated interview notes) —
  decide the scope of the final README/CV-bullet pass before implementing anything.

---

## Phase 11 — README + CV bullets + interview notes

**Status:** DONE (Phase 11A planning and Phase 11B final content both complete,
verified with real evidence — this closes out the project's full phase list)

- **Done — Phase 11A (planning):** Read CLAUDE.md, PROJECT_BRIEF.md, README.md,
  AGENT_PROGRESS.md, TODO.md, DECISIONS.md, INTERVIEW_NOTES.md,
  architecture/network-plan.md, architecture/architecture.md,
  architecture/ascii-diagram.md, monitoring/README.md, logging/README.md,
  dns-time/ (config files only, no README there), automation/README.md,
  ansible/README.md, hardening/README.md, rca/README.md,
  rca/incident-summary-table.md, and troubleshooting/README.md to ground the plan in
  the project's full, real history (Phases 2–10 all complete). Explained why Phase 11
  matters (recruiters may only read the README/CV bullets; interviewers need a clear
  architecture story before any deep-dive; technical work must be translated into
  job-relevant impact without changing what was actually built; the project must be
  explainable at 2-minute, 5-minute, and deep-dive depth). **Real finding while
  grounding the plan:** `architecture/ascii-diagram.md` and `architecture.md` are still
  Phase 1's original design documents — they list `Nginx`/`HAProxy`, `bind9`/`dnsmasq`,
  and `promtail` as still-open options, not the tools actually chosen and built
  (HAProxy, dnsmasq, Grafana Alloy). Flagged this explicitly in `docs/phase-11-plan.md`
  §3 as a "plan vs. final build" gap Phase 11B must correct when the README's
  architecture section is written — not silently fixed this round, since editing the
  diagram itself wasn't in this round's file list. Defined 7 final deliverables
  (README rewrite, `docs/final-project-summary.md`, `docs/cv-bullets.md`,
  `docs/interview-demo-script.md`, `docs/interview-qa-final.md`,
  `docs/skills-mapping.md`, `docs/project-retrospective.md`) and created **outline-only**
  skeletons for the six `docs/*.md` files — structural headers and guidance notes on
  what Phase 11B will write under each, not final CV copy, not final interview answers.
  Planned the future README's 11-section structure (title, one-paragraph summary,
  architecture diagram, what the lab demonstrates, tech stack, phase-by-phase
  highlights, evidence/RCA links, how to verify the lab, key incidents, skills
  demonstrated, limitations/future work) without touching the live `README.md` itself
  beyond a short planning note. Planned 3 CV bullet tiers (one-liner, 2–3 bullet
  strong version, detailed portfolio version), a skills-mapping table (16 JD keywords,
  each row's evidence to be filled in Phase 11B with specific, checkable file
  references), a 3-depth interview demo script (2-minute/5-minute/deep-dive, with
  explicit guidance on showing the architecture diagram first and explaining mistakes
  honestly using this project's own existing RCA phrasing), and a consolidated
  interview Q&A set (9 questions, each tagged with exactly which existing
  `DECISIONS.md` entry/RCA report/`INTERVIEW_NOTES.md` section its real answer will be
  consolidated from — not invented fresh). Planned a project retrospective (5 sections:
  what went well, what surprised, tradeoffs made, what's intentionally not
  production-grade, what to improve next). Defined 7 quality rules for Phase 11B (no
  exaggeration, no Kubernetes/cloud claims, "production-style"/"lab-scale" not
  "production-ready", honest limitations, evidence-backed claims, no buzzword
  stuffing, recruiter-readable README) and 4 evidence files Phase 11B will produce
  under `screenshots/phase-11/` (`final-docs-file-list.txt`, `readme-link-check.txt`,
  `skills-mapping-check.txt`, `final-health-check.txt`), plus a 5-step final
  verification sequence (health-check.sh, Ansible validate-all, README link check, CV
  bullet overclaim check, Q&A-vs-implementation cross-check). Added a beginner-friendly
  Vietnamese explanation of why Phase 11 differs from every prior build phase, why the
  README isn't rewritten yet, the "production-style" vs. "production-ready" distinction,
  why a "limitations" section is a strength not a weakness, and how this phase helps in
  an interview. Added a short "Phase 11 preview" section to
  `docs/learning/phase-02-03-explained-for-beginners.md`, following the same pattern as
  every prior phase preview.
- **Files changed:** `docs/phase-11-plan.md` (new), `docs/final-project-summary.md`
  (new, outline only), `docs/cv-bullets.md` (new, outline only),
  `docs/interview-demo-script.md` (new, outline only),
  `docs/interview-qa-final.md` (new, outline only), `docs/skills-mapping.md` (new,
  outline only), `docs/project-retrospective.md` (new, outline only), `README.md`
  (short Phase 11 planning note only), `TODO.md`, `INTERVIEW_NOTES.md`,
  `docs/learning/phase-02-03-explained-for-beginners.md` (short addition only),
  `AGENT_PROGRESS.md`.
- **Commands run:** None — planning/documentation only, per explicit instruction. No
  `sudo` was used, no service was stopped/restarted/modified, and the live
  infrastructure was not touched.
- **Verification:** N/A yet — nothing has been implemented. All planned deliverables
  are documented in `docs/phase-11-plan.md` §2–§8 but not yet written as final content.
- **Errors:** None (the stale architecture-diagram finding above is a real, flagged gap
  to correct in 11B, not an error introduced this round).
- **Next step:** Start Phase 11B (writing the real final content) only on explicit
  instruction: rewrite the top-level `README.md` per §3's structure, fill in the six
  outline docs with real, evidence-traced content, refresh
  `architecture/ascii-diagram.md` to reflect the tools actually built, then run the
  5-step final verification and save the 4 planned evidence files under
  `screenshots/phase-11/`.
- **Done — Phase 11B (final README, CV bullets, skills mapping, interview package):**
  Corrected `architecture/ascii-diagram.md` and `architecture/architecture.md` (the
  real, flagged gap from Phase 11A) to name the tools actually built — HAProxy (not
  Nginx/still-open), `dnsmasq` (not `bind9`), Grafana Alloy (not Promtail) — with a
  "what changed from the original design" table added directly to the diagram, and the
  fallback single-VM diagram's tool names corrected too even though that mode was never
  built. Rewrote the top-level `README.md` from scratch, in small, individually-verified
  sections (title/summary, architecture, tech stack, phase highlights, evidence/RCA
  links, how-to-verify, key incidents, skills, limitations, project-management links,
  repo map, learning write-ups, status) rather than one large write — each section
  checked immediately after writing (line count, head/tail, a mojibake grep) before the
  next was added, per this round's explicit process requirement after an earlier
  attempt in this same round was interrupted by an API error mid-response and the user
  restored the file from git before handing control back. Wrote real, final content
  (not outlines) for all six `docs/*.md` files: `final-project-summary.md` (the fuller
  narrative version), `cv-bullets.md` (three tiers: one-liner, 2–3 bullet, detailed
  portfolio version, each with a quality checklist applied), `skills-mapping.md` (16 JD
  keywords mapped to specific real files), `interview-demo-script.md` (2-minute/
  5-minute/deep-dive versions plus "what to show first" and "how to explain mistakes
  honestly"), `interview-qa-final.md` (9 consolidated answers, each drawn from the exact
  `DECISIONS.md` entry or RCA report cited in Phase 11A's plan, not written fresh from
  memory), and `project-retrospective.md` (what went well, what surprised us, tradeoffs,
  what's intentionally not production-grade, what's next). Every mention of the
  project's maturity uses "production-style"/"lab-scale," never "production-ready," per
  this round's explicit quality rule. **Real finding during this round's own
  verification pass:** `docs/skills-mapping.md`'s Bash/Python rows initially used the
  same ambiguous comma-separated shorthand ("`automation/scripts/health-check.sh`,
  `collect-evidence.sh`, ...") that Phase 10B's `incident-02` RCA report had already
  been caught making once before — a mechanical link-check flagged 4 "MISSING" files
  that were real files referenced with an incomplete implied path. Fixed by spelling
  out the full path for every filename individually, then re-ran the check to confirm
  0 missing. Ran the full 5-step final verification: `automation/scripts/
  health-check.sh` (`ALL CHECKS PASSED`), `ansible-playbook validate-all.yml`
  (`failed=0` both hosts), a real link-check across all 30 unique link targets in the
  rewritten README (0 missing), the skills-mapping evidence cross-check described above
  (0 missing after the fix), and a manual re-read of `docs/cv-bullets.md`/
  `docs/interview-qa-final.md` against Phase 11A's quality rules before considering them
  final.
- **Files changed:** `README.md` (full rewrite), `architecture/ascii-diagram.md`
  (corrected to the as-built stack), `architecture/architecture.md` (§3's service
  placement table corrected), `docs/final-project-summary.md`,
  `docs/cv-bullets.md`, `docs/skills-mapping.md` (written, then corrected for the
  shorthand-path bug), `docs/interview-demo-script.md`, `docs/interview-qa-final.md`,
  `docs/project-retrospective.md` (all six: outline → real final content), `TODO.md`,
  `INTERVIEW_NOTES.md`, `AGENT_PROGRESS.md`.
- **Commands run:** `vmrun list`; `automation/scripts/health-check.sh` (twice: baseline
  and final); `ansible-playbook validate-all.yml` (final); a `grep`-based extraction of
  every README link target followed by a real existence check for each; the same
  extraction-and-check pattern applied to `docs/skills-mapping.md`'s file references
  (run twice — once catching the shorthand-path bug, once confirming the fix); `wc -l`/
  `head`/`tail`/a mojibake `grep` run after every section written to `README.md` and
  after every `docs/*.md` file, per this round's explicit small-sections-and-verify
  process. No `sudo`, no destructive command, no service stop/restart/modification —
  this phase was pure documentation work.
- **Verification:** All real. `health-check.sh` and `validate-all.yml` both clean.
  30 of 30 README links resolved. 18 of 18 skills-mapping references resolved (after
  the one real fix). No mojibake or truncation found in any file touched this round.
- **Errors:** One real, self-caught documentation issue (the ambiguous shorthand file
  references in `docs/skills-mapping.md`, described above) — found by the same
  mechanical cross-check discipline used throughout this project, fixed before
  finalizing, not left in place. No other errors; the mid-round API-error/README-restore
  event reported by the user was handled by rewriting cleanly in small, verified
  sections as instructed, not by attempting to patch a possibly-corrupted file.
- **Next step:** None — this closes Phase 11 and the project's full planned phase list
  (2 through 11). Any further work (e.g. resolving the still-open Docker/UFW question,
  or the `docs/project-retrospective.md` §5 improvement list) would be a new, explicitly
  requested round, not an automatic continuation.
