# Case 01 — HAProxy Backend-Down Gateway Error

Status: **Reproduced for real on 2026-07-08.** This case was originally planned (Phase 2A)
as "HAProxy 502 Bad Gateway." When actually reproduced in Phase 2B, HAProxy returned
**503 Service Unavailable**, not 502 — a real, important correction, kept here rather than
silently fixed, because the discrepancy itself is a useful interview point (see §"Planned
vs. actual" below). Real evidence: `screenshots/phase-02/502-troubleshooting.txt`.

## Planned vs. actual: 502 vs 503

The original plan (written before anything was deployed) assumed HAProxy would return a
502 when both backends were down. Actual behavior, confirmed by real `curl -v` output:

```
< HTTP/1.1 503 Service Unavailable
< content-length: 107
< cache-control: no-cache
< content-type: text/html
<
<html><body><h1>503 Service Unavailable</h1>
No server is available to handle this request.
</body></html>
```

**Why the correction matters:** HAProxy uses two distinct status codes for two distinct
failure modes:
- **503 Service Unavailable** — HAProxy's backend has *no server available at all* (all
  servers `DOWN` per health check, or none configured). This is what actually happened here.
- **502 Bad Gateway** — HAProxy *did* reach a backend, but the backend returned a response
  that isn't valid HTTP (a different, "the server answered but answered garbage" failure
  mode). Reproducing a true 502 would require a backend that accepts the TCP connection
  but sends back malformed HTTP — not the same as a stopped container, and not attempted
  here since it would need a custom broken backend rather than reusing `traefik/whoami`.

This project's rule is to never fabricate output — so rather than rename the finding to
match the original assumption, the file keeps its original name (`case-01-502-bad-gateway.md`,
matching the evidence filename `502-troubleshooting.txt` already referenced elsewhere) but
the content here documents the real, corrected status code.

## Symptom (actual)

A client curling the load balancer while both `app1` and `app2` are stopped gets:
```
curl -v http://localhost/
< HTTP/1.1 503 Service Unavailable
<html><body><h1>503 Service Unavailable</h1>
No server is available to handle this request.
</body></html>
```
HAProxy itself is up and accepting connections on `:80` — the LB is answering, but it has
no healthy backend to forward to.

## How it was actually reproduced

```bash
docker compose stop app1 app2   # both backends down, on purpose
docker compose ps -a            # confirms app1/app2 "Exited (2)"
curl -v http://localhost/        # real 503, ~20s hang before responding (client-side
                                  # curl retried while HAProxy's health check was still
                                  # detecting the outage)
```

## Diagnostic commands actually run (real output in `502-troubleshooting.txt`)

```bash
docker compose ps -a
curl -v http://localhost/
docker logs sre-lb --tail 50
curl -s "http://localhost:8404/stats;csv" | grep -E 'app1|app2'
```

**What the logs showed (real HAProxy log lines):**
```
Server app_back/app1 is DOWN, reason: Layer4 timeout, check duration: 2002ms. 1 active and 0 backup servers left.
Server app_back/app2 is DOWN, reason: Layer4 timeout, check duration: 2002ms. 0 active and 0 backup servers left.
backend app_back has no server available!
```
This confirms root cause precisely: HAProxy's own health check (`option httpchk GET /`)
detected both backends failing to even accept a TCP connection (`Layer4 timeout` — the
container isn't listening at all because it's stopped, as opposed to a `Layer7` failure
where a container is up but the app inside returns a bad status). The stats page
(`;csv` output) confirmed both `app1` and `app2` rows as `DOWN`.

## Root cause

Both backend containers (`app1`, `app2`) were stopped (`docker compose stop app1 app2`),
so HAProxy's health check failed at Layer 4 (TCP-level — no process listening) for both,
removing both from rotation. With zero healthy servers in `app_back`, HAProxy correctly
returns 503 to the client rather than hanging indefinitely.

## Fix (actually applied)

```bash
docker compose start app1 app2
```
Confirmed recovery with a real `curl -v http://localhost/` → `HTTP/1.1 200 OK`, response
body showing a real `Hostname:` from one of the two containers again, and
`docker compose ps` showing both back to `Up`.

## Other root causes worth knowing (not reproduced this session, still valid to check)

These weren't the actual cause this time (both backends were simply stopped), but remain
part of the diagnostic checklist for a similar symptom in the future:

1. **HAProxy's health check is failing while backends are actually running** — e.g. the
   app inside a running container crashed/hung; check would show `Layer7` failure
   (backend reachable but bad HTTP response), not `Layer4 timeout`.
2. **Wrong backend address/port in `haproxy.cfg`** — a typo in the service name or port,
   so HAProxy can't resolve/reach a backend that's actually healthy.
3. **Containers not on the same Docker Compose network** — `lb` can't reach `app1`/`app2`
   by service name; would also show as `Layer4`-type failure (connection refused/timeout),
   distinguishable from "container stopped" only by checking `docker compose ps` first.

## Interview talking point

"I planned for a 502 before I'd built anything, but when I actually killed both backends,
HAProxy returned 503, not 502 — and that's a more precise, correct behavior on HAProxy's
part: 503 means 'no server available,' 502 specifically means 'a server answered with
garbage.' I kept that correction in the write-up instead of quietly fixing the doc to match
my original guess, because catching your own wrong assumption against real evidence is
exactly the kind of thing I'd want to surface during an actual incident review, not hide."
