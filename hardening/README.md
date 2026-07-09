# hardening/

OS hardening and exposure review for both lab VMs. See
[phase-09-plan.md](phase-09-plan.md) for the full design.

**Phase 9A (planning) done.** **Phase 9B (read-only audit) and Phase 9C (safe hardening
changes) not started** — nothing in this folder has been run against the live lab yet.
This README describes the *plan*; it will be rewritten with real, verified results once
Phase 9B/9C actually run.

## Baseline philosophy

SSH is the *only* way this lab is managed — there is no console access to either VM. A
careless hardening change (disabling SSH password login before confirming key access,
enabling a firewall without an SSH allow rule) could permanently lock out the only path
in. So Phase 9 is split into three sub-phases, each gated on the one before it:

- **9A (this):** planning only.
- **9B:** a **read-only audit** — 12 categories (OS/kernel version, listening ports,
  enabled services, SSH config, users/sudo, password auth status, firewall status,
  package updates, disk usage, critical file permissions, auth logs, running processes).
  Nothing is changed.
- **9C:** **safe, low-risk changes only**, one at a time, each with a documented
  rollback, each verified with Phase 7's `health-check.sh` and Phase 8's
  `validate-all.yml` before moving to the next.

## Required open ports (from confirmed Phase 2–5 state — see `phase-09-plan.md` §5)

- **`sre-node-1`:** 22 (SSH), 80 (HAProxy), 8404 (HAProxy stats/metrics), 9100
  (node_exporter). Alloy's 12345 is loopback-only (`127.0.0.1`), not exposed on the lab
  network — Phase 9B will re-confirm this rather than assume it from memory.
- **`sre-node-2`:** 22 (SSH), 53 (dnsmasq, bound to `192.168.56.12` only), 3000
  (Grafana), 9090 (Prometheus), 9100 (node_exporter), 3100 (Loki). Alloy's 12345 is also
  local-only here.

## Firewall strategy (see `phase-09-plan.md` §6)

Plan only in 9A, audit current exposure in 9B, and — the one rule that overrides
everything else — **never enable a firewall before the SSH allow rule for port 22 is
already in place and confirmed, and always keep the current SSH session open while
testing a fresh connection** before trusting a firewall change.

## What Phase 9 deliberately avoids for now (see `phase-09-plan.md` §10)

No heavyweight security scanner (Lynis, OpenSCAP), no CIS benchmark automation, no
`fail2ban` without evidence of real brute-force attempts, no `auditd` without a sizing
plan first — `sre-node-2` was recently cleaned up to roughly 1.9 GB free, still limited,
so Phase 9 stays lightweight and targeted rather than installing broad tooling.

See [`../troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md)
for the planned failure modes this phase needs to handle correctly, including the SSH
lockout scenario and rollback plans.
