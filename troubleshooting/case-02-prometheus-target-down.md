# Case 02 — Prometheus Target Down / Grafana Can't Reach Prometheus

Status: **planned runbook — not yet reproduced.** Written during Phase 3A (planning),
before anything is deployed, following the same proactive-runbook approach as
`case-01-502-bad-gateway.md`. Will be deliberately reproduced with real evidence in
Phase 3B. Nothing in this document is fabricated command output.

This case covers **two related but distinct symptoms**, since they're often confused with
each other in practice: (A) a Prometheus scrape target showing `down`, and (B) Grafana
itself failing to reach Prometheus. Diagnosing which one you actually have is the first
step.

---

## Symptom A: Prometheus target DOWN

Prometheus's own Targets page (`/targets`) or API (`/api/v1/targets`) shows a job's
`health` as `"down"` instead of `"up"`, and its `up` metric reads `0`.

### Likely root causes (in the order I'd check them)

1. **The exporter process/service isn't running** — `node_exporter` stopped/crashed
   (systemd service on `sre-node-2`, or the Docker container on `sre-node-1`).
2. **The exporter port isn't reachable over the network** — process is running but
   bound to `127.0.0.1` only (not reachable cross-host), or a firewall/`ufw` rule blocks
   `:9100`/`:8404` between `sre-node-1` and `sre-node-2`.
3. **Wrong target address in `prometheus.yml`** — typo'd IP/port, or the exporter moved
   to a different port than what's configured.
4. **Exporter is up but returning non-2xx / malformed metrics** — rare, but possible if a
   custom config (like the HAProxy `/metrics` path) is misconfigured.

### Diagnostic commands (planned)

```bash
# 1. Confirm Prometheus's own view
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool

# 2. Is the exporter process/container actually running?
systemctl status prometheus-node-exporter --no-pager     # sre-node-2 (native)
docker compose ps                                         # sre-node-1, in ~/sre-lab/phase-03/

# 3. Is the port reachable FROM Prometheus's host, not just locally?
curl -v http://192.168.56.11:9100/metrics   # from sre-node-2, targeting sre-node-1
curl -v http://192.168.56.12:9100/metrics   # from sre-node-2, targeting itself

# 4. What is the exporter actually bound to?
ss -tulnp | grep 9100   # 0.0.0.0:9100 (reachable) vs 127.0.0.1:9100 (local-only — the bug)

# 5. Check Prometheus's own logs for scrape errors
journalctl -u prometheus --no-pager --since "10 min ago"
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Exporter stopped | `sudo systemctl start prometheus-node-exporter` (native) or `docker compose start node-exporter` (sre-node-1) |
| Bound to `127.0.0.1` only | Reconfigure the exporter to bind `0.0.0.0` (native: check its systemd unit/flags; Docker: confirm `network_mode: host` is actually set) |
| Firewall blocking | Check `sudo ufw status` (not configured until Phase 9 hardening, so unlikely root cause before then, but worth ruling out) |
| Wrong address in `prometheus.yml` | Correct the target, `sudo systemctl reload prometheus` (or restart) |

---

## Symptom B: Grafana can't reach Prometheus

Grafana's dashboards show "No data" or the datasource test (Configuration → Data Sources
→ Prometheus → Test) fails, even though Prometheus itself is up and scraping fine.

### Likely root causes (in the order I'd check them)

1. **Wrong datasource URL in Grafana** — e.g. pointing at `9091` instead of `9090`, or at
   the wrong host (shouldn't happen here since both run on `sre-node-2`, but worth
   confirming it's `http://localhost:9090`, not an unreachable external address).
2. **Prometheus itself is down or not listening** — check directly with `curl` before
   blaming Grafana.
3. **Grafana service itself isn't running** — `systemctl status grafana-server`.
4. **A query in the dashboard panel references a metric that doesn't exist** — shows as
   "No data" for that *specific panel* while the datasource test itself passes; different
   root cause from an actual connectivity problem, easy to misdiagnose as the same thing.

### Diagnostic commands (planned)

```bash
systemctl status grafana-server --no-pager
curl -s http://localhost:3000/api/health
curl -s http://localhost:9090/-/healthy
# From inside Grafana's own troubleshooting UI: Configuration → Data Sources →
# Prometheus → "Test" button, which performs the same check server-side.
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Wrong datasource URL | Correct to `http://localhost:9090` in Grafana's datasource config |
| Prometheus down | Fix per Symptom A first — Grafana can't succeed if Prometheus itself is unreachable |
| Grafana service down | `sudo systemctl start grafana-server` |
| Bad panel query | Fix the PromQL query itself, not a connectivity issue |

---

## How this will be deliberately reproduced (Phase 3B, real evidence)

The most honest, simplest real reproduction — break Symptom A first since it's the root
of most Symptom B cases too:
```bash
sudo systemctl stop prometheus-node-exporter   # on sre-node-2
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool   # expect health: "down"
# (optionally) check the Grafana dashboard's node panels go blank at the same time,
# demonstrating how a target-down issue surfaces as a Grafana symptom too
sudo systemctl start prometheus-node-exporter
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool   # expect health: "up" again
```
Evidence saved as `screenshots/phase-03/target-down-test.txt`, following the same
never-fabricate rule as `case-01`: this file will be updated with the real output and
outcome once Phase 3B actually runs this, not before.

## Interview talking point

"These two symptoms look similar from a user's perspective — 'the dashboard is broken' —
but they have different root causes and different fixes, so the first thing I do is
figure out *which* layer is actually broken: exporter, Prometheus, or Grafana, checked in
that dependency order. That's the same triage logic as the HAProxy 502/503 case: don't
guess the fix, isolate the layer first."
