# monitoring/

Prometheus, Grafana, and Node Exporter configuration and dashboards.

**Phase 3A (planning) done** — see [phase-03-plan.md](phase-03-plan.md) for the full
design: architecture, exporter decisions, ports, scrape targets, dashboard panels, exact
commands, and evidence plan.
**Phase 3B (implementation) not started yet** — no config files exist in this folder yet;
nothing has been installed or deployed. The existing Phase 2 HAProxy/app stack on
`sre-node-1` is unaffected so far.

Expected contents once Phase 3B runs:
- `prometheus.yml` (or a pointer to where it lives on `sre-node-2`, since Prometheus/
  Grafana are planned as native systemd services there, not Docker — see
  `phase-03-plan.md` §2 and `../DECISIONS.md`).
- A standalone `docker-compose.yml` for `node_exporter` on `sre-node-1` (separate compose
  project under `~/sre-lab/phase-03/`, independent of the Phase 2 stack).
- Grafana dashboard JSON export(s).
- Real command output/evidence pointers under `../screenshots/phase-03/`.

Logging (Loki/Promtail), DNS, NTP, and hardening are **not** part of this folder — those
are Phases 4–6 and 9.
