<!--
RCA report template — see rca/phase-10-plan.md §3 for the rationale behind each section.

How to use this template in Phase 10B:
- Copy this file to rca/incident-0N-<short-name>.md
- Fill in every section — do not delete a section just because it feels short for this
  incident; write "N/A" with a one-line reason instead, so a missing section reads as a
  deliberate call, not an oversight.
- Every claim of "what happened" must trace to a real file under screenshots/phase-0N/
  or the source troubleshooting/case-0N.md file — link it, don't re-paste it wholesale.
- Follow rca/phase-10-plan.md §9's quality rules (no fabricated timelines, no smoothing
  over surprises, no giant pasted logs).
- Delete this comment block once the report is filled in.
-->

# Incident 0N — <Short, specific title>

**Date:** <real date, from the source case file>
**Phase:** <which project phase this occurred in>
**Source case file:** [`troubleshooting/case-0N-...md`](../troubleshooting/case-0N-....md)
**Status:** Resolved — reproduced deliberately, not a real unplanned outage (state this
explicitly; every incident in this lab was intentionally induced, which is itself worth
saying plainly rather than implying it was an accident)

## Summary

<2–3 sentences: what broke, what it looked like, in plain language. A recruiter with no
infrastructure background should understand this paragraph on its own.>

## Impact

<What was actually affected — which service, which other phases/services depended on
it, whether the effect was isolated or spread. Be specific about scope: "only this one
target went down, the other three stayed healthy" is a real, checkable claim; "things
were broken" is not.>

## Detection

<How the problem was actually noticed. In this lab, every incident was deliberately
induced as part of a planned test — say that plainly, and name the exact command or
health check that first surfaced the symptom.>

## Timeline

<Real, ordered events. Use relative ordering ("first ... then ... immediately after")
if exact timestamps weren't captured — never invent a clock time. Pull real timestamps
from log lines or evidence files wherever they exist.>

1. ...
2. ...
3. ...

## Root cause

<The actual, confirmed mechanism — not the first plausible guess. State the evidence
that confirms it (a specific log line, a specific command's output), not just the
conclusion.>

## What worked

<What went according to plan and is worth doing the same way again — the detection
method, the diagnostic order, an assumption that turned out correct.>

## What failed or surprised us

<Explicitly labeled, not softened. This is usually the most interesting section in this
project's incidents — state clearly what the original plan assumed, and what actually
happened instead.>

## Resolution

<The actual fix applied, with the real command/evidence that confirmed recovery. If
recovery was automatic (e.g., a Prometheus target clearing itself), say that plainly
instead of implying a manual fix that didn't happen.>

## Prevention / follow-up

<What changes as a result of this incident — a corrected assumption in a planning doc, a
new check added to automation, a documented limitation. "We fixed it" is not a
prevention section on its own — what's different going forward?>

## Evidence files

- `screenshots/phase-0N/<real-filename>.txt` — <one-line description of what it proves>
- `troubleshooting/case-0N-....md` — the full diagnostic runbook this incident's
  reproduction is drawn from

## Interview talking point

> "<A short, spoken-language version of the story — one paragraph, the way you'd
> actually say it out loud in an interview.>"
