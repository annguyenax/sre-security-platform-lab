# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Decide HAProxy vs Nginx as the Phase 2 load balancer/reverse proxy and record the
   decision + rationale in `DECISIONS.md` before implementing anything.
2. Design the Phase 2 layout on `sre-node-1` (which containers, which ports, health-check
   approach) as a short doc/diagram before writing any Compose file.
3. Install Docker Engine + Docker Compose on `sre-node-1` (currently only the Windows host
   has Docker Desktop — the VM itself has nothing installed yet).
4. Stand up a simple multi-instance app + LB with health checks on `sre-node-1`; verify
   load distribution and failover with `curl` and `ss`, save evidence under
   `screenshots/phase-02/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 2 once
   verified.
