# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 7A planning work (automation/phase-07-plan.md, automation/README.md,
   troubleshooting/case-05, DECISIONS.md, docs updates) — see `AGENT_PROGRESS.md` Phase 7
   entry for the full file list.
2. Phase 7B: write the 4 Bash scripts (`scripts/health-check.sh`,
   `scripts/collect-evidence.sh`, `scripts/check-dns-time.sh`,
   `scripts/check-docker-stack.sh`) exactly per `automation/phase-07-plan.md` §3 — no
   `sudo`, no destructive commands, timeouts on every SSH/curl call.
3. Phase 7B: write the 2 required Python scripts
   (`scripts/check_prometheus_targets.py`, `scripts/check_loki_query.py`, standard
   library only) per §4/§8; consider `scripts/generate_status_report.py` if time permits
   (optional, not blocking).
4. Phase 7B: run every script for real, save evidence under `screenshots/phase-07/` per
   §7, then deliberately reproduce at least one symptom from
   `troubleshooting/case-05-automation-script-failure.md` with real output.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 7B once
   verified; mark Phase 7 DONE, then start Phase 8 (Ansible automation).
