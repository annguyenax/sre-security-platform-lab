# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 8 (Ansible planning + read-only validation) is DONE — see `ansible/README.md` and
`AGENT_PROGRESS.md`'s Phase 8 entry for real, verified results.

1. Decide Phase 9 scope: which OS hardening checklist items apply to a 2-VM lab without
   over-engineering (SSH hardening, basic firewall/`ufw`, user/permission review, unattended
   security updates) — pick items that are genuinely explainable in an interview, not a
   generic checklist dump.
2. Write Phase 9A planning doc (`hardening/phase-09-plan.md`, same plan-before-implement
   pattern as every prior phase) — what to harden, how to capture before/after evidence,
   and a proactive troubleshooting runbook (e.g. "locked out via SSH hardening").
3. Confirm hardening changes won't lock the agent (or the user) out of SSH access to
   either VM before applying anything — this is the one area where a mistake is hard to
   reverse remotely, so the plan must include a safe rollback path.
4. Phase 9B: apply the hardening checklist (user-run for any `sudo`-gated step, per the
   standing no-sudo-by-agent rule), capture real before/after evidence under
   `screenshots/phase-09/`, confirm Phase 2/3/4/5/7/8 remain unaffected.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 9 is verified; mark Phase 9 DONE, then start Phase 10 (troubleshooting
   scenarios + RCA reports).
