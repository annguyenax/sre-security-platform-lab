# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 9B (read-only hardening audit) is DONE — see `hardening/README.md` and
`screenshots/phase-09/hardening-audit-summary.md` for real, verified results. Phase 9C
(safe changes) has not started.

1. Phase 9C, lowest risk first: correct the Loki `9096/tcp` port-table documentation gap
   in `architecture/network-plan.md` and `hardening/phase-09-plan.md` §5 — a docs-only
   fix, no system change, safe to do before anything else.
2. Phase 9C: disable SSH password login (`PasswordAuthentication no` in the cloud-init
   drop-in or a new `sshd_config.d` file) — the audit's most justified candidate. Apply
   **last**, only with `automation/scripts/health-check.sh` + `ansible-playbook
   validate-all.yml` run before and after, and only with a **second**, independent SSH
   session open to confirm connectivity survives before closing the first.
3. Phase 9C (optional, lower priority): evaluate scoping Prometheus/Grafana/Loki/
   node_exporter's listen address to the host-only interface instead of `*` — needs its
   own small plan/rollback before touching any service config.
4. Do **not** enable `ufw` yet — not justified by the Phase 9B audit (no urgent exposure
   found), and the port table needs correcting (task 1) before any firewall rule set is
   written.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 9C changes are verified with before/after evidence under
   `screenshots/phase-09/`; mark Phase 9 DONE, then start Phase 10 (troubleshooting
   scenarios + RCA reports).
