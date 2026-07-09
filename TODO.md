# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 9A (OS hardening planning) is DONE — see `hardening/phase-09-plan.md` and
`hardening/README.md`. Phase 9B (read-only audit) and 9C (safe changes) have not started.

1. Phase 9B: run the 12-category read-only audit on both nodes exactly per
   `hardening/phase-09-plan.md` §3 (OS/kernel, ports, services, SSH config, users/sudo,
   password auth, firewall status, package updates, disk, file permissions, auth logs,
   processes) — no `sudo` unless a specific check genuinely needs it (firewall rule
   dump, auth log access), each flagged and handed to the user first.
2. Phase 9B: save all 9 evidence files under `screenshots/phase-09/` per §7, then write
   `hardening-audit-summary.md` by hand, listing which Phase 9C candidates (§4) are
   actually justified by real findings — don't carry forward a candidate the audit shows
   is already handled.
3. Phase 9C: apply only the audit-justified changes, **one at a time**, each with
   `automation/scripts/health-check.sh` + `ansible-playbook validate-all.yml` run
   before and after, and a documented rollback ready before the change is made — starting
   with the lowest-risk change, saving SSH/firewall changes for last.
4. Phase 9C: if `ufw` is justified, enable it only after the SSH allow rule is confirmed
   in place and a **second**, independent SSH session confirms connectivity survives —
   never close the original session until that's verified.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 9B/9C are verified; mark Phase 9 DONE, then start Phase 10 (troubleshooting
   scenarios + RCA reports).
