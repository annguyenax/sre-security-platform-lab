# monitoring/

Prometheus, Grafana, and Node Exporter configuration and dashboards.

**Phase 3A (planning) done** — see [phase-03-plan.md](phase-03-plan.md) for the full
design rationale.
**Phase 3B (implementation) done** — deployed and verified for real across both nodes.
See [../docs/phase-02-commands.md](../docs/phase-02-commands.md)-style real command
records in [docs/final-project-summary.md](../docs/final-project-summary.md)'s Phase 3
entry, and evidence under [../screenshots/phase-03/](../screenshots/phase-03/).

## Contents

- `node-exporter/docker-compose.yml` — standalone Docker Compose project for
  `node_exporter` on `sre-node-1` (deployed to `~/sre-lab/phase-03/` on the VM,
  independent of the Phase 2 stack). Runs `quay.io/prometheus/node-exporter:latest` with
  `network_mode: host`, `pid: host`, `/:/host:ro,rslave`, and `--path.rootfs=/host` — all
  four are required together for it to report the real VM host, not its own container
  namespace (see `phase-03-plan.md` §4a).
- `grafana-dashboard.json` — the "SRE Lab Overview" dashboard definition (6 panels: node
  CPU/memory/disk/network usage for both nodes, scrape target up/down, HAProxy backend
  health/request distribution), created via the Grafana HTTP API and confirmed live at
  `http://192.168.56.12:3000/d/sre-lab-overview`.

## What runs where (real, verified)

- **`sre-node-2`** (native systemd, apt packages — no Docker installed there):
  `prometheus` (`:9090`), `prometheus-node-exporter` (`:9100`), `grafana-server` (`:3000`).
  Prometheus's scrape config (`/etc/prometheus/prometheus.yml`, not tracked in this repo
  since it lives on the VM) has 4 jobs: `prometheus` (self), `node_sre_node_1`,
  `node_sre_node_2`, `haproxy` — all confirmed `health: "up"` via `/api/v1/targets`.
- **`sre-node-1`** (Docker): `node_exporter` in its own compose project (above), plus one
  flagged, deliberate addition to the existing Phase 2 `haproxy.cfg` —
  `http-request use-service prometheus-exporter if { path /metrics }` — enabling HAProxy's
  built-in Prometheus exporter on the already-reserved stats port `:8404`. Applying it
  required `docker compose restart lb` (not just `up -d`, which does not reload a
  bind-mounted config file — a real correction made during Phase 3B, documented in
  [docs/final-project-summary.md](../docs/final-project-summary.md)). `sre-app1`/`sre-app2`
  were confirmed unaffected throughout.

## Verified (real evidence, see `../screenshots/phase-03/`)

- Both `node_exporter`s report real host data (`node_uname_info` with the correct
  `nodename`, real filesystem sizes) — not container-namespace values.
- HAProxy's `/metrics` endpoint live and scraped.
- All 4 Prometheus scrape targets `up`.
- Grafana's Prometheus datasource healthy; the dashboard's 6 panel queries all return
  real, non-empty data (confirmed by querying each panel's PromQL directly against
  Prometheus, not just checking the dashboard JSON saved).
- Target-down troubleshooting case — see `../troubleshooting/case-02-prometheus-target-down.md`
  for the real outcome.

Logging (Loki/Promtail), DNS, NTP, and hardening are **not** part of this folder — those
are Phases 4–6 and 9.
