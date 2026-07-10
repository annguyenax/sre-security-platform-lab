# Case 02 — Prometheus Target Down / Grafana Can't Reach Prometheus

Status: **Reproduced for real on 2026-07-08 (Phase 3B).** Symptom A (target down) was
deliberately induced and confirmed end-to-end with real evidence. Symptom B (Grafana→
Prometheus connectivity) was not separately broken this session — Grafana's datasource
and dashboard queries were verified healthy throughout (see `monitoring/README.md`), so
Symptom B's diagnostic steps below remain a planned runbook, not yet reproduced. Real
evidence for Symptom A: `screenshots/phase-03/target-down-test.txt` and
`target-recovery-test.txt`.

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

**Not deliberately reproduced this session** — Grafana's datasource health check
(`/api/datasources/uid/.../health` → `"status": "OK"`) and all 6 dashboard panel queries
were verified working throughout Phase 3B (see `monitoring/README.md`), so there was no
real failure of this kind to capture evidence from. The diagnostic steps below remain a
planned runbook for if/when this symptom actually occurs.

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

## How this was actually reproduced (Phase 3B, real evidence)

`systemctl stop`/`start` require `sudo`, which this project never runs through remote
automation — both commands were run manually, directly on `sre-node-2`, and the
before/during/after state was verified independently via SSH (no `sudo`, read-only
checks only):

```bash
# Run manually on sre-node-2 (sudo-gated):
sudo systemctl stop prometheus-node-exporter

# Verified afterward via SSH (read-only, no sudo):
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool
curl -v http://localhost:9100/metrics 2>&1     # direct check, not just via Prometheus
systemctl is-active prometheus-node-exporter    # read-only status check
```

**Real result while stopped** (`screenshots/phase-03/target-down-test.txt`):
- `node_sre_node_2` target: `"health": "down"`, `"lastError": "Get
  \"http://192.168.56.12:9100/metrics\": dial tcp 192.168.56.12:9100: connect: connection
  refused"`.
- The other 3 targets (`prometheus`, `node_sre_node_1`, `haproxy`) stayed `"health": "up"`
  throughout — confirming the failure was isolated to the one stopped exporter, not a
  Prometheus-wide problem.
- Direct `curl -v http://localhost:9100/metrics` on `sre-node-2` itself confirmed
  `Connection refused` — matching the root cause (process not running) rather than a
  network/firewall issue.
- `systemctl is-active prometheus-node-exporter` → `inactive`.

```bash
# Run manually on sre-node-2 (sudo-gated):
sudo systemctl start prometheus-node-exporter

# Verified afterward via SSH (read-only, no sudo):
systemctl is-active prometheus-node-exporter
curl -s http://localhost:9100/metrics | grep node_uname_info
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool
```

**Real result after restart** (`screenshots/phase-03/target-recovery-test.txt`):
- `systemctl is-active` → `active`.
- Direct `curl` to `:9100/metrics` succeeded again, `node_uname_info` showing
  `nodename="sre-node-2"` (the real host, confirming the exporter came back up correctly,
  not just that *a* process is listening).
- `node_sre_node_2` target: `"health": "up"`, `"lastError": ""` — recovered within one
  scrape interval (15s), no manual Prometheus restart needed.

This confirms both halves of the failure-detection story: Prometheus correctly flags a
real outage isolated to the affected target, and correctly clears it the moment the
exporter is reachable again — without any Prometheus-side intervention.

## Interview talking point

"These two symptoms look similar from a user's perspective — 'the dashboard is broken' —
but they have different root causes and different fixes, so the first thing I do is
figure out *which* layer is actually broken: exporter, Prometheus, or Grafana, checked in
that dependency order. That's the same triage logic as the HAProxy 502/503 case: don't
guess the fix, isolate the layer first."
