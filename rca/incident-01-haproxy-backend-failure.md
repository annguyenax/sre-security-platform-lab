# Incident 01 — HAProxy Backend Failure: Expected 502, Actual 503

**Date:** 2026-07-08 (Phase 2B)
**Phase:** Phase 2 — Docker app + HAProxy load balancer
**Source case file:** [`troubleshooting/case-01-502-bad-gateway.md`](../troubleshooting/case-01-502-bad-gateway.md)
**Status:** Resolved — deliberately induced as a planned test, not an unplanned outage.

## Summary

Both backend containers behind HAProxy (`app1`, `app2`) were deliberately stopped to
test HAProxy's failure behavior. The plan assumed clients would see a `502 Bad Gateway`.
The real response was `503 Service Unavailable` instead — a different, more specific
HTTP status than planned for, and the correct one for what actually happened.

## Impact

Isolated and intentional: only the load-balanced edge path (`sre-lb` → `app1`/`app2`)
was affected, for the duration of the test. No other phase's services were touched.

## Detection

A deliberate `curl -v http://localhost/` against the load balancer, run immediately
after stopping both backends on purpose.

## Timeline

1. `docker compose stop app1 app2` — both backends stopped on purpose.
2. `docker compose ps -a` confirmed both containers `Exited (2)`.
3. `curl -v http://localhost/` returned `HTTP/1.1 503 Service Unavailable` (after a real
   client-side delay of roughly 20 seconds while HAProxy's own health check was still
   detecting the outage).
4. `docker logs sre-lb --tail 50` showed HAProxy's own health-check log lines for both
   backends going `DOWN`, then `backend app_back has no server available!`.
5. The HAProxy stats page (`;csv` output) confirmed both `app1` and `app2` rows as
   `DOWN`.
6. `docker compose start app1 app2` — recovery.
7. `curl -v http://localhost/` returned `HTTP/1.1 200 OK` with a real `Hostname:` value
   from one of the two containers again.

## Root cause

Both backend containers were stopped, so HAProxy's health check (`option httpchk GET
/`) failed at Layer 4 (TCP-level — nothing listening, since the containers weren't
running) for both. With zero healthy servers in the `app_back` pool, HAProxy correctly
returns `503 Service Unavailable` — its own defined behavior for "no server available,"
distinct from `502 Bad Gateway`, which specifically means a backend was reached but
answered with invalid HTTP.

## What worked

HAProxy's health check correctly and quickly identified both backends as down (`Layer4
timeout`) and removed them from rotation rather than forwarding requests to dead
backends. The stats page independently confirmed the same state the logs showed.

## What surprised us

The original plan (written before anything was deployed) assumed a `502 Bad Gateway`
response. The real, observed response was `503 Service Unavailable`. This is not a
mistake in HAProxy — it's a correction to the original plan's assumption: 502 and 503
are two distinct HAProxy failure modes, and "no server available at all" (this test's
actual scenario) is specifically a 503, not a 502. The write-up was corrected to match
the real result rather than left describing the originally assumed status code.

## Resolution

`docker compose start app1 app2` restored both backends. Recovery was confirmed with a
real `curl -v http://localhost/` returning `200 OK` and a real `Hostname:` value, plus
`docker compose ps` showing both containers `Up` again.

## Prevention / follow-up

The troubleshooting case file (`case-01`) was corrected to document the real 503 result
as the primary finding, rather than quietly editing it to claim 502 happened. A true
502 (a backend reachable but returning malformed HTTP) was noted as a distinct,
not-yet-reproduced scenario, requiring a deliberately broken backend rather than a
stopped one — left as a known gap, not fabricated.

## Evidence files

- `screenshots/phase-02/502-troubleshooting.txt` — the real `curl -v` output showing
  `503 Service Unavailable`.
- `screenshots/phase-02/haproxy-logs.txt` — HAProxy's own `DOWN`/`no server available`
  log lines.
- `screenshots/phase-02/haproxy-stats.txt` — the stats page confirming both backends
  `DOWN`.
- `screenshots/phase-02/failover-test.txt` — the related single-backend failover test
  (stopping only `app2`), showing traffic correctly shifting to `app1` alone.
- `troubleshooting/case-01-502-bad-gateway.md` — full diagnostic command list and other
  root causes worth checking for a similar symptom in the future.

## Interview talking point

> "I planned for a 502 before I'd built anything, but when I actually killed both
> backends, HAProxy returned 503, not 502 — and that's the more precise, correct
> behavior: 503 means 'no server available,' 502 specifically means 'a server answered
> with garbage.' I kept that correction in the write-up instead of quietly editing the
> doc to match my original guess, because catching your own wrong assumption against
> real evidence is exactly the kind of thing I'd want to surface during an actual
> incident review, not hide."
