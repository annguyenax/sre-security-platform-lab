# Incident 06 — UFW Firewall Rollout: Validating Both Allow and Deny Behavior

**Date:** 2026-07-09 (Phase 9E)
**Phase:** Phase 9 — OS hardening (firewall/UFW implementation)
**Source case file:** [`troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md) ("Real results from Phase 9E")
**Status:** Resolved — successful rollout, no rollback needed at any point. This is a
**validation** incident, not a failure: the notable finding is what was proven, not
something that broke.

## Summary

`UFW` was enabled on both nodes, one at a time, with a specific, narrow allow-list per
service. Rather than only confirming the firewall didn't break anything, the rollout
deliberately tested the *deny* side too — traffic from a source that should be blocked —
to prove the firewall was actually enforcing rules, not merely reporting an "active"
status.

## Impact

None negative — this was a planned, verified change. Both nodes' full service set
(HAProxy, Prometheus, Grafana, Loki, `node_exporter`, dnsmasq, chrony, Alloy, Docker,
Ansible) was confirmed working after the change.

## Detection

N/A in the usual sense — there was no failure to detect. The relevant "detection" here
is the verification method itself: testing both an allowed source and a deliberately
disallowed source for the same restricted port, on both nodes.

## Timeline

1. Pre-firewall baseline: `health-check.sh` and Ansible `validate-all.yml` both
   all-clear; current listening ports and `ufw status` (confirmed `inactive` on both
   nodes) captured.
2. `ufw` enabled on `sre-node-1` first: SSH/HAProxy/HAProxy-stats allowed from
   `192.168.56.0/24`; `node_exporter` allowed from `192.168.56.12` (`sre-node-2`) only —
   deliberately narrower than the rest.
3. A fresh SSH session, `curl` from the Windows host to HAProxy (`:80`, `:8404`) — both
   succeeded (HTTP 200).
4. A `curl` from the Windows host to `node_exporter` (`:9100`) — returned connection
   status `000` (blocked). This is the deliberate deny-side test: the Windows host isn't
   in that rule's allow-list, only `sre-node-2`'s IP is.
5. The same port, queried from `sre-node-2` (the real direction Prometheus's scrape
   traffic travels) — succeeded (HTTP 200).
6. `health-check.sh` and `validate-all.yml` re-run: identical, all-clear results.
7. Only then, `ufw` enabled on `sre-node-2`: SSH/dnsmasq (both TCP and UDP on 53)/
   Grafana/Prometheus/`node_exporter`/Loki HTTP allowed from `192.168.56.0/24`. Loki's
   gRPC port (`9096`) deliberately **not** allowed.
8. A `curl` from the Windows host to Loki's gRPC port (`:9096`) — also returned `000`
   (blocked), confirming the deliberate non-allow decision actually took effect.
9. `.lab`/external DNS, a real Prometheus targets query, a real Loki log query, and
   Ansible's own SSH path (`sre-node-2` → `sre-node-1`) all confirmed working.
10. Final `health-check.sh`/`validate-all.yml` run: identical, all-clear results — the
    third and final checkpoint.

## Root cause

N/A — this is a validation, not a failure investigation. The "mechanism" being confirmed
is that `UFW`'s allow rules and default-deny policy actually filter traffic as
configured, verified with real `curl` results rather than trusting `ufw status` alone.

## What worked

Every verification succeeded on the first attempt, on both nodes, in both directions
(allow and deny). The one-node-at-a-time rollout with three health-check checkpoints
(before, after `sre-node-1`, after `sre-node-2`) meant a problem after the first node
would have been caught before the second was ever touched — that discipline just wasn't
needed this time.

## What surprised us

Nothing went wrong, which is itself worth stating plainly rather than treating a clean
rollout as unremarkable. One honest limitation is documented rather than glossed over:
`sre-node-1` runs Docker, which manages its own `iptables` rules independently of `UFW`
— a real, flagged risk before the rollout. No discrepancy was found between `UFW`'s
rules and real behavior, but every test source used was already inside the allowed
subnet, so this rollout did not (and could not safely) test whether Docker's rules
would let a *denied* source through anyway for a Docker-published port. That question is
left explicitly open rather than claimed as fully ruled out.

## Resolution

N/A — no incident to resolve. `UFW` is active on both nodes with the planned rule sets.

## Prevention / follow-up

The deliberate deny-side testing method (not just confirming allowed traffic works, but
confirming disallowed traffic is actually blocked) is now the standing verification
approach for any future firewall rule change, documented in `case-07`. The untested
Docker/`UFW` interaction for denied traffic remains a known, explicitly stated
limitation rather than an assumed-safe conclusion.

## Evidence files

- `screenshots/phase-09/ufw-node1-verification.txt` — the real allow/deny test results
  on `sre-node-1`, including the `node_exporter` deny-from-Windows-host confirmation.
- `screenshots/phase-09/ufw-node2-verification.txt` — the real allow/deny test results
  on `sre-node-2`, including the Loki gRPC deny confirmation, DNS, Prometheus targets,
  Loki query, and the Ansible connectivity check.
- `screenshots/phase-09/firewall-rollout-summary.md` — the full rollout summary,
  including the honest Docker/`UFW` limitation statement.
- `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` — the full
  lockout-risk runbook and rollback plan this rollout followed.

## Interview talking point

> "The firewall rollout went cleanly, but I didn't treat 'no errors' as proof it
> worked — I specifically tested the deny cases, not just the allow cases. Confirming
> that `node_exporter` correctly rejected a source that wasn't in its allow-list, and
> that Loki's gRPC port was genuinely unreachable after I deliberately chose not to
> allow it, is real evidence the firewall is enforcing what I intended. I also didn't
> claim more than I could prove — I noted honestly that I couldn't fully test the
> Docker/UFW interaction risk I'd flagged in planning, because every real test source
> happened to already be inside the allowed subnet."
