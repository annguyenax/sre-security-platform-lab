# Case 08 — RCA Documentation Quality

Status: **Planned runbook only — not yet exercised.** Written during Phase 10A
(planning), before any RCA report has been drafted. Unlike cases 01–07, this case isn't
about a system failure — it's about **failure modes in the RCA reports themselves**,
written proactively before Phase 10B drafts a single one, same discipline as every prior
phase's "write the runbook before you need it" pattern, applied here to a documentation
process instead of infrastructure.

This case covers **six ways an RCA report can be wrong or low-quality**, even when the
underlying incident was real and correctly resolved. A technically accurate incident can
still produce a bad RCA report — these are the specific ways that happens.

```
Real incident (already resolved) → RCA report written → report reviewed for quality
              ①                            ②                        ③
```

---

## Symptom 1: Timeline contradiction

The Timeline section's events don't actually support each other in order — e.g. the
"Root cause" section states something was confirmed *before* the Timeline says the
diagnostic command that confirmed it was even run.

### Likely root causes

1. **The report was written from memory/summary instead of the real evidence file**,
   introducing an order that feels right but doesn't match what actually happened.
2. **A step was reordered for narrative flow** (e.g. writing "we suspected X, so we
   checked Y" when the real order was the reverse — Y was checked first, incidentally,
   and *led to* suspecting X).

### How to check

Cross-reference every Timeline entry against the actual evidence file's own timestamps
(where present) or the source `troubleshooting/case-0N.md`'s "How this was actually
reproduced" section, which already has the real order — the RCA's timeline should never
contradict it.

### Fix

Rewrite the Timeline to match the source case file's real, already-documented order
exactly — the RCA is a summary of that order, not a new, independently-reconstructed one.

---

## Symptom 2: Root cause not supported by evidence

The "Root cause" section states a mechanism, but no linked evidence file or quoted
output actually demonstrates it — it reads as plausible, but unproven.

### Likely root causes

1. **The root cause was inferred but never directly confirmed** (this project's own
   case files are careful about this — e.g. `case-03` explicitly says the retroactive
   log-recovery finding "is not guaranteed to generalize," rather than overclaiming).
2. **The RCA paraphrases the root cause without carrying over the specific command
   output that proved it** (e.g. stating "the exporter was down" without the actual
   `connection refused` line that confirmed it, versus some other failure mode that
   would look similar from the outside).

### How to check

For every sentence in "Root cause," ask: which real file, or which quoted line, proves
this specific claim? If the answer is "none, it's my best explanation," either find the
supporting evidence in the original case file or explicitly soften the claim ("the most
likely explanation, based on X, though Y wasn't separately tested" — the same honest
hedging `case-03` and `case-04` already model).

### Fix

Add the specific evidence reference or quoted line; if genuinely unconfirmed, label it
as an inference, not a fact — matching this project's standing "never fabricate, never
overclaim" rule extended to root-cause claims specifically.

---

## Symptom 3: Report too verbose

The RCA report reads more like a full transcript than a summary — every command re-run,
every intermediate result restated — to the point that the actual story (what happened,
why, what's different now) gets lost in volume.

### Likely root causes

1. **Copy-pasting from the source `troubleshooting/case-0N.md` file wholesale** instead
   of summarizing it — the case file's job is to be thorough; the RCA's job is to be
   readable in one sitting.
2. **Trying to preemptively answer every possible follow-up question** inside the report
   itself, rather than trusting the "Evidence files" section and source case file to
   hold the detail a curious reader can go find.

### How to check

Read the report start to finish and time it — `phase-10-plan.md` §9's target is roughly
one screen-page per section group. If it takes materially longer than a couple of
minutes to read, that's the signal.

### Fix

Cut to the specific claim + the specific evidence that proves it; move anything else
into "see the source case file for the full diagnostic sequence" rather than repeating
it.

---

## Symptom 4: Report hides a surprising result

The RCA describes the incident as if the original plan/assumption was correct all
along, when the real case file shows the actual behavior differed — softening or
omitting the surprise rather than stating it plainly.

### Likely root causes

1. **Discomfort with reporting "I was wrong initially"** — exactly the instinct this
   project has pushed back against since Phase 2's 502→503 correction; an RCA that hides
   this is a regression from that standard, not a neutral choice.
2. **The surprising detail got summarized into blandness** — e.g. writing "the pipeline
   recovered" instead of "the pipeline recovered in a way the original plan didn't
   predict, because Alloy re-reads Docker's retained log file on restart."

### How to check

Compare the RCA's "What failed or surprised us" section against the source case file's
own "real finding" / "differs from the plan" language — if the case file has a clearly
labeled surprise and the RCA doesn't mention it, or states it as if it were expected all
along, that's this symptom.

### Fix

Restate the surprise explicitly, in the same plain terms the source case file already
uses — this project's whole credibility rests on this exact behavior, so the RCA layer
can't be the place that quietly loses it.

---

## Symptom 5: Report duplicates raw logs instead of summarizing

The "Evidence files" section (or worse, the Timeline/Root cause sections) contains large
pasted blocks of raw command output instead of a filename reference and a one-line
description of what it proves.

### Likely root causes

1. **Treating "evidence" as "as much raw output as possible"** rather than "the specific
   line that proves the specific claim."
2. **Not trusting the reader to go open the referenced file** — over-including out of an
   instinct to be thorough, which conflicts directly with `phase-10-plan.md` §9's
   "reference filenames, quote at most 3–5 lines" rule.

### How to check

Count how many lines of quoted terminal output appear in the report. More than roughly
5–10 lines total across the whole document is a sign this symptom is present.

### Fix

Replace large pasted blocks with `screenshots/phase-0N/<filename>.txt — <what it
proves>`, keeping only the single most decisive line quoted directly if it's the crux of
the finding (e.g. the exact `503 Service Unavailable` line, or the exact `passwordauthentication no` confirmation).

---

## Symptom 6: Claims "fixed" without prevention/follow-up

The report's Resolution section describes the fix and stops — no "Prevention /
follow-up" content beyond restating that the fix worked.

### Likely root causes

1. **Treating "resolved" as the end of the story**, rather than "resolved, and here's
   what's different going forward" — the same gap identified in §1 of
   `phase-10-plan.md` ("why RCA matters" specifically calls out "not just fixed").
2. **The incident genuinely didn't need a new prevention measure** (e.g. an automatic
   recovery that needed no human intervention) — a real possibility, but one that still
   needs to be *stated*, not left as an empty section.

### How to check

Read the "Prevention / follow-up" section in isolation — does it name something
concrete (a doc correction, a new automated check, a design decision made differently
next time), or does it just repeat that the incident is over?

### Fix

If a genuine prevention step exists (and for most of this project's six selected
incidents, one does — e.g. `case-05`'s grep pattern was actually fixed, `case-07`'s
`01-` vs `99-` finding changed how future SSH drop-ins get named), name it explicitly.
If nothing changed because the system already behaved correctly (e.g. Prometheus's
automatic target recovery), say that plainly as the finding — "no follow-up needed
because the system's existing design already handled this correctly" is a legitimate,
honest answer, not a gap to paper over.

---

## Interview talking point

"I wrote a quality checklist for my own RCA reports before drafting any of them — the
same 'plan the runbook before you need it' discipline I used for every infrastructure
phase in this project, just applied to documentation quality instead. The two failure
modes I was most worried about were reports that hide a surprising result to make the
original plan look right in hindsight, and reports that paste raw logs instead of
actually summarizing what they prove — both of which would undermine the exact thing
that makes this project's evidence-based approach credible in the first place."
