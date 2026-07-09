# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 10A (troubleshooting/RCA planning) is DONE — see `rca/phase-10-plan.md` and
`rca/README.md`. Phase 10B (writing the actual RCA reports) has NOT started.

1. Phase 10B: write `rca/incident-01-haproxy-backend-failure.md` and
   `rca/incident-02-prometheus-target-down.md` using `rca/template.md`'s structure and
   only existing evidence (`screenshots/phase-02/502-troubleshooting.txt`,
   `screenshots/phase-03/target-down-test.txt` + `target-recovery-test.txt`) — no new
   incidents induced.
2. Phase 10B: write `rca/incident-03-logging-pipeline-down.md` and
   `rca/incident-04-automation-false-positive.md`
   (`screenshots/phase-04/pipeline-down-test.txt`,
   `screenshots/phase-07/case05-symptomA-broken-ssh-alias-test.txt`).
3. Phase 10B: write `rca/incident-05-ssh-hardening-config-order.md` and
   `rca/incident-06-firewall-rollout-validation.md`
   (`screenshots/phase-09/ssh-hardening-node1.txt`/`node2.txt`,
   `ufw-node1-verification.txt`/`ufw-node2-verification.txt`).
4. Phase 10B: run `rca/phase-10-plan.md` §9's quality check on all 6 reports against
   `troubleshooting/case-08-rca-documentation-quality.md`'s 6 symptoms before
   considering them done; save the 3 planned evidence files under
   `screenshots/phase-10/` (`rca-file-list.txt`, `rca-summary-check.txt`,
   `final-rca-index.txt`).
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 10B is verified; mark Phase 10 DONE, then start Phase 11 (README + CV bullets +
   consolidated interview notes).
