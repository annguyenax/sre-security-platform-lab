# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 5B work (dnsmasq/resolved configs, case-04 real results,
   network-plan.md updates, evidence) — see `AGENT_PROGRESS.md` Phase 5 entry for the
   full file list.
2. Start Phase 7 (Bash/Python automation): decide on a real operational task to automate
   (health check script, log rotation, backup, deployment helper) and record the choice
   + rationale in `DECISIONS.md` before implementing anything.
3. Design the Phase 7 layout (what the script(s) do, which language for which task, where
   they run) as a short plan doc, same pattern as prior phases, before writing code.
4. Implement and test the script(s) via SSH (same no-`sudo`-by-agent rule applies), verify
   with real output (not just "it ran without error"), save evidence under
   `screenshots/phase-07/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 7 once
   verified.
