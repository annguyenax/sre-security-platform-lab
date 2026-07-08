# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 2 work (docker-compose.yml, haproxy.cfg, docs, evidence) — see
   `AGENT_PROGRESS.md` Phase 2 entry for the full file list.
2. Start Phase 3 (Prometheus + Grafana + Node Exporter): decide where each runs
   (`node_exporter` on `sre-node-1` per network-plan.md; Prometheus/Grafana on
   `sre-node-2`) and record any non-obvious choices in `DECISIONS.md` before implementing.
3. Design the Phase 3 scrape/dashboard layout (what `node_exporter` exposes, what
   Prometheus scrapes, what Grafana dashboards to build) as a short plan doc, same pattern
   as `docker/phase-02-plan.md`, before installing anything.
4. Implement and deploy Phase 3 on both VMs via SSH (same key-based auth already set up),
   verify scrape targets are `UP` in Prometheus and at least one real Grafana dashboard
   renders host + app metrics, save evidence under `screenshots/phase-03/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 3 once
   verified.
