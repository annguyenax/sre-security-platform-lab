# rca/

Final, interview-facing incident/RCA (Root Cause Analysis) reports, turning real issues
already discovered and fixed during Phases 2–9 into recruiter-readable narratives. See
[phase-10-plan.md](phase-10-plan.md) for the full design.

**Phase 10A (planning) done.** **Phase 10B (writing the actual reports) not started** —
nothing in this folder describes a finished report yet except the reusable
[`template.md`](template.md). This README describes the *plan*; it will be rewritten
with real links and a completed index once Phase 10B actually writes the reports.

## Folder boundary note

`troubleshooting/README.md` (from Phase 0's original skeleton) describes that folder as
also holding "RCA reports." This round's explicit instruction puts the final RCA reports
in this separate top-level `rca/` folder instead, while `troubleshooting/` keeps its
proactive, symptom-oriented runbooks (cases 01–08). This is a deliberate structural
decision for this round, not an oversight — see `phase-10-plan.md`'s opening note for
the full reasoning (the same kind of plan-vs-reality correction already made once before
in Phase 7, for `automation/scripts/` vs. the originally-planned top-level `scripts/`).

## What will live here (Phase 10B)

- `template.md` — the reusable 11-section RCA skeleton (done, see below).
- `incident-01-haproxy-backend-failure.md` — expected `502`, actual `503` (Phase 2B).
- `incident-02-prometheus-target-down.md` — target down + automatic recovery (Phase 3B).
- `incident-03-logging-pipeline-down.md` — Alloy down, logs recovered retroactively,
  differently than planned (Phase 4B).
- `incident-04-automation-false-positive.md` — a case-insensitive `grep` matched SSH's
  own error text (Phase 7B).
- `incident-05-ssh-hardening-config-order.md` — `99-lab-hardening.conf` silently lost to
  `50-cloud-init.conf`; caught before any reload (Phase 9C).
- `incident-06-firewall-rollout-validation.md` — UFW rollout, both allow and deny
  behavior verified for real (Phase 9E).
- `incident-summary-table.md` (optional) — a one-page index across all 6, if time
  permits in Phase 10B.

**Not planned as full RCA reports** — DNS/time-sync findings
(`troubleshooting/case-04-dns-time-sync-issues.md`) and Ansible validation issues
(`troubleshooting/case-06-ansible-validation-failure.md`) remain real, well-documented
findings in their existing case files; see `phase-10-plan.md` §5 for why they don't
need a duplicate RCA write-up this round.

## RCA report format (see `phase-10-plan.md` §3 and `template.md`)

Every report: Summary, Impact, Detection, Timeline, Root cause, What worked, What failed
or surprised us, Resolution, Prevention/follow-up, Evidence files, Interview talking
point.

## Quality rules (see `phase-10-plan.md` §9)

No fabricated timelines, no smoothing over surprising results, explicit labeling of
corrected assumptions, recruiter-readable plain language first, concise sections,
evidence referenced by filename rather than pasted in full.

See [`../troubleshooting/case-08-rca-documentation-quality.md`](../troubleshooting/case-08-rca-documentation-quality.md)
for the proactive runbook covering how an RCA report itself can go wrong (timeline
contradictions, unsupported root causes, excessive verbosity, hidden surprises, raw-log
dumping, "fixed" claims with no follow-up).
