# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 4B work (Loki/Alloy configs, troubleshooting case-03 real results,
   network-plan.md port updates, evidence) — see `AGENT_PROGRESS.md` Phase 4 entry for the
   full file list.
2. Start Phase 5 (DNS with dnsmasq or bind9): decide dnsmasq vs bind9 and record the
   decision + rationale in `DECISIONS.md` before implementing anything.
3. Design the Phase 5 layout (where the DNS server runs — likely `sre-node-2` per its
   original core/observability role; which lab hostnames it resolves; how it coexists with
   the existing `/etc/hosts` fallback) as a short plan doc, same pattern as
   `logging/phase-04-plan.md`, before installing anything.
4. Implement and deploy Phase 5 via SSH (same no-`sudo`-by-agent rule — flag any install
   step needing `sudo` and hand it to the user), verify resolution with `dig`/`nslookup`
   from both nodes, save evidence under `screenshots/phase-05/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 5 once
   verified.
