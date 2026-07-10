# Incident 02 — Prometheus Target Down and Automatic Recovery

**Date:** 2026-07-08 (Phase 3B)
**Phase:** Phase 3 — Prometheus + Grafana + Node Exporter
**Source case file:** [`troubleshooting/case-02-prometheus-target-down.md`](../troubleshooting/case-02-prometheus-target-down.md) (Symptom A)
**Status:** Resolved — deliberately induced as a planned test, not an unplanned outage.

## Summary

`node_exporter` on `sre-node-2` was deliberately stopped to test whether Prometheus
correctly detects and isolates a real scrape-target failure, and whether it recovers
automatically once the exporter comes back — without needing any manual intervention on
Prometheus's own side.

## Impact

Isolated to exactly one of Prometheus's four scrape targets
(`node_sre_node_2`). The other three (`prometheus` itself, `node_sre_node_1`,
`haproxy`) stayed healthy throughout, confirmed via Prometheus's own targets API — not a
Prometheus-wide problem.

## Detection

A direct query of Prometheus's `/api/v1/targets` API, plus an independent, direct
`curl` to the exporter's own `:9100/metrics` endpoint (bypassing Prometheus entirely) to
confirm the failure was real and not a Prometheus-side reporting error.

## Timeline

1. `sudo systemctl stop prometheus-node-exporter` was run manually on `sre-node-2`
   (`sudo` is always run manually, never through remote automation, per this project's
   standing rule).
2. Independently verified via SSH: `curl http://localhost:9090/api/v1/targets`
   showed `node_sre_node_2` with `"health": "down"` and `"lastError": "...connect:
   connection refused"`, while the other 3 targets remained `"health": "up"`.
3. A direct `curl -v http://localhost:9100/metrics` on `sre-node-2` itself confirmed
   `Connection refused` — matching a stopped process, not a network/firewall issue.
4. `systemctl is-active prometheus-node-exporter` confirmed `inactive`.
5. `sudo systemctl start prometheus-node-exporter` was run manually.
6. Verified: `systemctl is-active` → `active`; direct `curl` to `:9100/metrics`
   succeeded again, showing the real `node_uname_info{nodename="sre-node-2"}` (proving
   the exporter came back reporting the real host, not just that *a* process was
   listening); Prometheus's targets API showed `node_sre_node_2` back to `"health":
   "up"`, `"lastError": ""` — recovered within one scrape interval, no Prometheus-side
   action taken.

## Root cause

`node_exporter`'s systemd service was stopped, so Prometheus's scrape request to
`sre-node-2:9100` was refused at the TCP level. Prometheus correctly marked only that
specific target as down, based on its own scrape health check, rather than treating it
as a broader outage.

## What worked

Prometheus's failure isolation worked exactly as designed: one dead target didn't
affect the health reporting of the other three. Recovery was also fully automatic —
once the exporter was reachable again, Prometheus's next scrape cycle (15-second
interval) cleared the `down` state with no restart or manual reset needed on the
Prometheus side.

## What surprised us

Nothing contradicted the plan here — this incident's value is that it confirms the
*expected* detection-and-recovery behavior actually holds in practice, not just in
theory. The plan predicted isolated detection and automatic recovery; the real test
confirmed both, which is itself worth documenting rather than assuming.

## Resolution

Restarting `prometheus-node-exporter` resolved the target-down state automatically — no
change was needed on Prometheus's own configuration or service.

## Prevention / follow-up

No prevention change was needed — the system's existing design (Prometheus's per-target
health tracking, systemd's service management) already handled this correctly. The
value of this incident is validating that design decision with real evidence, not
identifying a gap to close.

## Evidence files

- `screenshots/phase-03/target-down-test.txt` — the real target-down state, isolated
  failure, and direct `connection refused` confirmation.
- `screenshots/phase-03/target-recovery-test.txt` — the real recovery, including the
  `node_uname_info` confirmation and the cleared target health.
- `screenshots/phase-03/prometheus-targets.txt` and
  `screenshots/phase-03/prometheus-targets-raw.txt` — the baseline healthy state for
  comparison.
- `troubleshooting/case-02-prometheus-target-down.md` — full diagnostic checklist,
  including Symptom B (Grafana-can't-reach-Prometheus), which remains a planned runbook,
  not reproduced.

## Interview talking point

> "This is the one incident where the system behaved exactly as I hoped, and I think
> that's worth reporting just as clearly as the ones with surprises — I stopped a real
> exporter, confirmed Prometheus isolated the failure to that one target, and confirmed
> it self-healed the moment the exporter came back, with zero manual intervention on the
> monitoring side. Proving the *failure-detection* story with a real test is more
> convincing than only ever showing dashboards on the happy path."
