# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

**All planned phases (2 through 11) are now complete.** The README, CV bullets, skills
mapping, interview demo script, interview Q&A, and project retrospective are all
written with real, verified content — see the top-level `README.md` and `docs/`.

There is no mandatory next phase. If picking this project back up later, in rough
priority order:

1. Resolve the still-open Docker/UFW interaction question from
   `rca/incident-06-firewall-rollout-validation.md` (whether Docker's own `iptables`
   rules could let genuinely denied traffic through for a Docker-published port) — would
   need a safe way to test from a source outside the current allow-list.
2. Scope the observability services that currently bind to `*` (Prometheus, Grafana,
   Loki, `node_exporter`) down to the host-only interface specifically, per
   `docs/project-retrospective.md` §5's top improvement.
3. Decide the still-open question on Loki's gRPC port (`9096`) — currently deliberately
   not firewall-allowed since nothing uses it; revisit only if a real use case appears.
4. If real evidence of brute-force SSH attempts ever appears in the auth logs, add
   `fail2ban` then (not preemptively — see `DECISIONS.md`'s existing reasoning).
5. Before actually applying for roles with this project, do a final read-aloud pass of
   `docs/cv-bullets.md` and `docs/interview-qa-final.md` against real practice
   interviews, and update `INTERVIEW_NOTES.md`/`docs/interview-qa-final.md` with
   anything a real interview surfaces that isn't already covered.
