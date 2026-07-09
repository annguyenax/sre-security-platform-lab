# rca/

Final, interview-facing incident/RCA (Root Cause Analysis) reports, turning real issues
already discovered and fixed during Phases 2–9 into recruiter-readable narratives. See
[phase-10-plan.md](phase-10-plan.md) for the full design.

**Phase 10A (planning) done. Phase 10B (writing the reports) done.** All 6 planned RCA
reports plus the optional summary table are written, using only evidence that already
existed under `screenshots/phase-0N/` before this round started — no new incidents were
induced, no service was touched. See `../screenshots/phase-10/` for the documentation
quality-check evidence.

## Folder boundary note

`troubleshooting/README.md` (from Phase 0's original skeleton) describes that folder as
also holding "RCA reports." This round's explicit instruction put the final RCA reports
in this separate top-level `rca/` folder instead, while `troubleshooting/` keeps its
proactive, symptom-oriented runbooks (cases 01–08). This is a deliberate structural
decision, not an oversight — see `phase-10-plan.md`'s opening note for the full
reasoning (the same kind of plan-vs-reality correction already made once before in
Phase 7, for `automation/scripts/` vs. the originally-planned top-level `scripts/`).

## Contents

- [`template.md`](template.md) — the reusable 11-section RCA skeleton every report
  below follows.
- [`incident-01-haproxy-backend-failure.md`](incident-01-haproxy-backend-failure.md) —
  expected `502`, actual `503` (Phase 2B).
- [`incident-02-prometheus-target-down.md`](incident-02-prometheus-target-down.md) —
  target down + fully automatic recovery, confirmed exactly as designed (Phase 3B).
- [`incident-03-logging-pipeline-down.md`](incident-03-logging-pipeline-down.md) — Alloy
  down, logs recovered retroactively, differently than the original plan assumed
  (Phase 4B).
- [`incident-04-automation-false-positive.md`](incident-04-automation-false-positive.md) —
  a case-insensitive `grep` matched SSH's own error text, found while testing an
  unrelated symptom (Phase 7B).
- [`incident-05-ssh-hardening-config-order.md`](incident-05-ssh-hardening-config-order.md) —
  `99-lab-hardening.conf` silently lost to `50-cloud-init.conf`; `sshd -T` caught it
  before any reload (Phase 9C).
- [`incident-06-firewall-rollout-validation.md`](incident-06-firewall-rollout-validation.md) —
  UFW rollout; both allow and deny behavior verified for real, including one honestly
  unresolved Docker/UFW interaction question (Phase 9E).
- [`incident-summary-table.md`](incident-summary-table.md) — a one-page index across all
  6 reports, plus a note on the two real findings (DNS/time-sync, Ansible validation)
  that stayed as detailed case notes instead of full RCA reports.

## RCA report format (see `phase-10-plan.md` §3 and `template.md`)

Every report: Summary, Impact, Detection, Timeline, Root cause, What worked, What
surprised us, Resolution, Prevention/follow-up, Evidence files, Interview talking point.

## Quality rules applied (see `phase-10-plan.md` §9)

No fabricated timelines, no smoothing over surprising results, explicit labeling of
corrected assumptions, recruiter-readable plain language first, concise sections,
evidence referenced by filename rather than pasted in full. Every report was checked
against `troubleshooting/case-08-rca-documentation-quality.md`'s 6 quality symptoms
before being considered done — see `screenshots/phase-10/rca-summary-check.txt` for the
real check results.

See [`../troubleshooting/case-08-rca-documentation-quality.md`](../troubleshooting/case-08-rca-documentation-quality.md)
for the proactive runbook covering how an RCA report itself can go wrong (timeline
contradictions, unsupported root causes, excessive verbosity, hidden surprises, raw-log
dumping, "fixed" claims with no follow-up).
