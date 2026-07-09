<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §6. Phase 11B writes the real, spoken-language script under
each heading, reusing existing "Interview talking point" quotes from INTERVIEW_NOTES.md
and the 6 rca/incident-0N-*.md reports rather than writing new ones from scratch.
-->

# Interview Demo Script

## What to show first (before any depth level below)

<Phase 11B: the architecture diagram (architecture/ascii-diagram.md, refreshed per
phase-11-plan.md §3.3) — orient the listener on the shape of the system before any
command output or drill-down.>

## 2-minute version

<Phase 11B: the one-paragraph project summary (docs/final-project-summary.md §1) +
architecture diagram, spoken aloud, ending on the RCA-reports point — "and I have real
incident reports to back up how I found problems, not just that I built things."
Target: genuinely readable out loud in under 2 minutes — time it.>

## 5-minute version

<Phase 11B: adds one live/screenshot walkthrough of a Grafana dashboard (Phase 3) and
one RCA report (pick the strongest one for the audience — likely
rca/incident-05-ssh-hardening-config-order.md or rca/incident-01-haproxy-backend-failure.md).
Enough to show the observability stack and the RCA discipline without a full phase-by-
phase replay.>

## Deep-dive version

<Phase 11B: phase-by-phase, following AGENT_PROGRESS.md's real order, with a note on
which phase to expect to spend the most time on based on the interviewer's own
background (SRE-leaning interviewer → Phases 3/4/8; security-leaning interviewer →
Phase 9; automation-leaning interviewer → Phases 7/8).>

## What evidence to open (have these ready in browser tabs / terminal history)

- `rca/incident-summary-table.md` — the single best "here's proof I investigate
  problems, not just build things" artifact.
- A live `automation/scripts/health-check.sh` run — the single best "here's proof this
  still actually works right now" artifact.
- <Phase 11B: 1–2 more, chosen once the final README/summary exist.>

## How to explain mistakes honestly

<Phase 11B: name the specific correction rather than a vague "I learned a lot" —
reusing this project's own established phrasing pattern, e.g. "I expected 502, got 503,
and here's why that's actually the more precise HAProxy behavior" (see
rca/incident-01's Interview talking point for the exact model to follow).>
