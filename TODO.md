# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 7 (planning + implementation) is DONE — see `AGENT_PROGRESS.md` Phase 7 entry and
`automation/README.md` for real, verified evidence.

1. Decide Phase 8 scope: what should Ansible actually automate here? Likely candidates —
   re-running Phase 7's health checks as an Ansible playbook, or automating a repeatable
   piece of node setup (e.g. package installs from Phases 3/5) — pick a scope that adds a
   genuinely new skill demonstration, not a reimplementation of Phase 7's scripts.
2. Write Phase 8A planning doc (`ansible/phase-08-plan.md`, following the same
   plan-before-code pattern as every prior phase) — inventory file, what playbook(s) to
   write, idempotency approach, no-sudo constraints if any.
3. Confirm whether Ansible needs to run from the Windows host (WSL2/Git Bash) or is
   better run from inside one of the Linux VMs — resolve this the same way Phase 7's
   "where do scripts run" question was resolved, with a real DECISIONS.md entry.
4. Phase 8B: implement and run the planned playbook(s) for real, save evidence under
   `screenshots/phase-08/`, confirm Phase 2/3/4/5/7 remain unaffected.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 8 is verified; mark Phase 8 DONE, then decide the next phase (hardening/security
   per PROJECT_BRIEF, or troubleshooting/RCA).
