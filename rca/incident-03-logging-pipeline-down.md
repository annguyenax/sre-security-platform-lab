# Incident 03 — Logging Pipeline Down: Logs Recovered Differently Than Expected

**Date:** 2026-07-09 (Phase 4B)
**Phase:** Phase 4 — Loki + Grafana Alloy centralized logging
**Source case file:** [`troubleshooting/case-03-loki-alloy-log-pipeline-down.md`](../troubleshooting/case-03-loki-alloy-log-pipeline-down.md) (Symptom A)
**Status:** Resolved — deliberately induced as a planned test, not an unplanned outage.

## Summary

Alloy (the log collector) on `sre-node-1` was deliberately stopped to test what happens
to logs generated while the pipeline is down. The plan assumed any log written during
the outage would be permanently lost. The real result was different: the missed log
line was recovered once Alloy restarted, because Alloy's Docker log source re-reads
Docker's retained log file from where it currently stands, not just new lines going
forward.

## Impact

Isolated to the logging pipeline only. `sre-lb`/`sre-app1`/`sre-app2` (Phase 2) kept
running and logging locally via Docker throughout — confirmed unaffected via `docker
compose ps` during the test.

## Detection

A real HTTP request sent through HAProxy while Alloy was deliberately stopped, followed
by a direct Loki query for that specific request's log line.

## Timeline

1. `docker compose -f ~/sre-lab/phase-04/docker-compose.yml stop alloy` — Alloy stopped
   on purpose; `sre-lb`/`app1`/`app2` untouched.
2. A real request sent through HAProxy: `curl -s http://localhost/ | grep -i hostname`.
3. `docker logs sre-lb` confirmed HAProxy itself had already written that request's log
   line locally, independent of Alloy — proving the request really happened.
4. A Loki query for `{compose_project="phase-02", service="lb"}` while Alloy was still
   down did **not** return that line — the newest entry Loki had was from before Alloy
   was stopped, confirming the expected pipeline gap.
5. `docker compose -f ~/sre-lab/phase-04/docker-compose.yml start alloy` — Alloy
   restarted.
6. A second real request sent through HAProxy, then Loki re-queried.
7. The re-query **did** return the earlier, previously-missing log line (the one from
   step 2/3) — not just the newest request from step 6.

## Root cause

Alloy's Docker log source (`loki.source.docker`) reads from Docker's own retained
container log file. On restart, it re-reads from what Docker currently has available,
not strictly "new lines from this moment forward" — so a log line written while Alloy
was down was recovered once Alloy restarted and re-read Docker's log file, rather than
being permanently lost.

## What worked

The detection method worked exactly as intended: confirming the request was really
logged by HAProxy itself (independent of Alloy) made it possible to distinguish "the
request never happened" from "the request happened but the pipeline missed it" — and
then to prove definitively whether it was later recovered or not.

## What surprised us

The original plan assumed a permanent gap for any log line generated during an Alloy
outage. The real result was retroactive recovery instead — a better outcome than
planned for, but the finding is explicitly **not** generalized beyond what was tested:
if Docker's own log file had been rotated or truncated during the outage window, that
older data could plausibly still be lost — that scenario was not separately tested, and
the write-up says so directly rather than implying a stronger guarantee than what was
actually verified.

## Resolution

Restarting Alloy resolved the gap — and, as the surprising finding shows, also
recovered the specific log line that had been missing during the outage, without any
additional action.

## Prevention / follow-up

The original plan's assumption ("a pipeline outage means permanent log loss for that
window") was corrected in `case-03` to reflect the real, more nuanced behavior, with the
untested rotation/truncation caveat stated explicitly — so a future reader doesn't
over-rely on retroactive recovery as a guarantee it isn't.

## Evidence files

- `screenshots/phase-04/pipeline-down-test.txt` — the full real sequence: the absent
  query during the outage, and the recovered line after Alloy restarted.
- `screenshots/phase-04/loki-query-docker-logs.txt` — a real, healthy Loki query for
  comparison against the outage-window result.
- `troubleshooting/case-03-loki-alloy-log-pipeline-down.md` — full diagnostic checklist,
  including Symptoms B/C/D, which remain planned runbooks, not reproduced.

## Interview talking point

> "I planned for a permanent gap when Alloy goes down, but when I actually tested it,
> the missed log line came back once Alloy restarted, because it re-reads Docker's
> retained log file on startup rather than only picking up new lines. That's a better
> outcome than I assumed, but I was careful not to overclaim it — it depends on Docker
> not having rotated or truncated that log file during the outage, which I didn't
> separately test. I'd rather report the specific, real behavior I observed than
> generalize past what I actually verified."
