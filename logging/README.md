# logging/

Centralized logging — **Loki + Grafana Alloy** (Promtail explicitly excluded, EOL as of
2026 — see [../DECISIONS.md](../DECISIONS.md)).

**Phase 4A (planning) done** — see [phase-04-plan.md](phase-04-plan.md) for the full
design.
**Phase 4B (implementation) done** — deployed and verified for real across both nodes.
Evidence under [../screenshots/phase-04/](../screenshots/phase-04/); real commands and
results in [docs/final-project-summary.md](../docs/final-project-summary.md)'s Phase 4
entry.

## What runs where (real, verified)

- **`sre-node-2`** (native systemd, apt packages via the Grafana repo already trusted from
  Phase 3 — no Docker installed there): `loki` 3.7.2 (`:3100`, 24h retention, filesystem
  storage) and `alloy` 1.17.1 (collects the local system journal, including
  Prometheus/Grafana/`node_exporter`'s own service logs, pushes to Loki on `localhost`).
- **`sre-node-1`** (Docker): `sre-alloy` container (`grafana/alloy:latest`), in its own
  Compose project (`~/sre-lab/phase-04/`, independent of the Phase 2/3 stacks there).
  Collects Docker container logs from `sre-lb`/`sre-app1`/`sre-app2` via the Docker socket
  (`/var/run/docker.sock:ro`), pushes across the host-only network to Loki on
  `sre-node-2:3100`. Journal collection from `sre-node-1` was **not** pursued (optional
  per the plan — the container-permission caveat wasn't worth resolving for this baseline).

## Contents

- `loki/config.yml` — Loki config actually applied on `sre-node-2` (24h retention,
  `tsdb`/filesystem storage, conservative ingestion limits).
- `alloy/sre-node-2-config.alloy` — Alloy config actually applied natively on `sre-node-2`
  (journal source only).
- `alloy/sre-node-1-config.alloy` + `alloy/docker-compose.yml` — Alloy config and Compose
  file actually deployed as a container on `sre-node-1` (Docker source only).

## Verified (real evidence, see `../screenshots/phase-04/`)

- Both Loki and Alloy (both nodes) confirmed running, versions captured.
- A real HTTP request sent through HAProxy → its log line found via LogQL
  (`{compose_project="phase-02", service="lb"}`), proving the full pipeline
  (container → Alloy → cross-host push → Loki → query) works end to end.
- A real `sshd` journal log line found from `sre-node-2` via LogQL.
- Grafana's Loki datasource confirmed healthy ("Data source successfully connected").
- Deliberately stopped Alloy on `sre-node-1`, confirmed a real request's log line was
  briefly missing from Loki, then confirmed it was recovered after restarting Alloy (see
  `../troubleshooting/case-03-loki-alloy-log-pipeline-down.md` for the full real result,
  including a finding that differs from the original plan).
- Phase 2 (`sre-lb`/`sre-app1`/`sre-app2`) and Phase 3 (Prometheus/Grafana/`node_exporter`,
  all 4 scrape targets) confirmed still healthy throughout.

DNS, NTP, and hardening are **not** part of this folder — those are Phases 5, 6, and 9.
