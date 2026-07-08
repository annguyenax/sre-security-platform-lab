# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Install Prometheus + `prometheus-node-exporter` (apt) and Grafana (official apt repo)
   on `sre-node-2` — `sudo` required, user runs manually per
   `monitoring/phase-03-plan.md` §9 (same pattern as Phase 2B).
2. Deploy `node_exporter` as a standalone Docker container on `sre-node-1`, in a separate
   compose project under `~/sre-lab/phase-03/` (does not touch the existing
   `~/sre-lab/phase-02/` stack).
3. Add the built-in Prometheus exporter line to `docker/haproxy/haproxy.cfg` and restart
   only the `lb` service (`docker compose up -d lb`) to expose `:8404/metrics` — the one
   flagged, deliberate touch of the Phase 2 stack (see `monitoring/phase-03-plan.md` §6).
4. Configure Prometheus scrape targets (both `node_exporter`s, HAProxy, self), verify all
   `up` via `/api/v1/targets`, build the 6-panel Grafana dashboard, save evidence under
   `screenshots/phase-03/`. Then deliberately reproduce the target-down case
   (`troubleshooting/case-02-prometheus-target-down.md`) with real output.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 3B once
   verified; also update `architecture/network-plan.md`'s port table to add
   `node_exporter:9100` on `sre-node-2` (documented gap from Phase 3A planning).
