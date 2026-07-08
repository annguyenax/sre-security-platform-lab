# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 3 work (node_exporter compose, haproxy.cfg change, Grafana dashboard,
   docs, evidence) — see `AGENT_PROGRESS.md` Phase 3 entry for the full file list.
2. Start Phase 4 (Loki/Promtail or ELK logging): decide Loki/Promtail vs ELK and record
   the decision + rationale in `DECISIONS.md` before implementing anything.
3. Design the Phase 4 layout (log sources: app1/app2/lb on sre-node-1, system logs on
   both nodes; where Loki/Promtail or ELK components run — likely sre-node-2 per its
   observability role) as a short plan doc, same pattern as `monitoring/phase-03-plan.md`,
   before installing anything.
4. Implement and deploy Phase 4 via SSH (same no-`sudo`-by-agent rule applies — flag any
   install step needing `sudo` and hand it to the user), verify logs are actually
   queryable end-to-end (e.g. a real HAProxy/app log line searchable in Grafana/Kibana),
   save evidence under `screenshots/phase-04/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 4 once
   verified.
