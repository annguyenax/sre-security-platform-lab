# automation/

Planning and rationale for Phase 7 (Bash/Python automation). The **scripts themselves**
do not live here — they go in [`../scripts/`](../scripts/README.md), the folder Phase 0's
skeleton already reserved for them. This folder holds the design doc only.

**Phase 7A (planning) done** — see [phase-07-plan.md](phase-07-plan.md) for the full
design: why automation matters here, where scripts run (and the one real DNS-resolution
caveat that shapes the design), what each planned Bash/Python script checks, expected
behavior (PASS/FAIL, exit codes, no `sudo`, no destructive actions, timeouts), the Python
dependency policy (standard library only), and a beginner-friendly Vietnamese explanation.

**Phase 7B (implementation) not started yet** — no scripts exist yet in `scripts/`;
nothing has been run. The existing Phase 2/3/4/5 services are unaffected so far.

Expected once Phase 7B runs:
- `scripts/health-check.sh`, `scripts/collect-evidence.sh`, `scripts/check-dns-time.sh`,
  `scripts/check-docker-stack.sh` (Bash).
- `scripts/check_prometheus_targets.py`, `scripts/check_loki_query.py`, and optionally
  `scripts/generate_status_report.py` (Python, standard library only).
- Real command output under [`../screenshots/phase-07/`](../screenshots/phase-07/).
