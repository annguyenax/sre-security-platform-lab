# hardening/

OS hardening and exposure review for both lab VMs. See
[phase-09-plan.md](phase-09-plan.md) for the full design.

**Phase 9A (planning) done. Phase 9B (read-only audit) done** — 12 categories audited
for real on both nodes, evidence saved under
[`../screenshots/phase-09/`](../screenshots/phase-09/). **Phase 9C (safe hardening
changes) not started** — nothing has been changed on either VM yet.

## Baseline philosophy

SSH is the *only* way this lab is managed — there is no console access to either VM. A
careless hardening change (disabling SSH password login before confirming key access,
enabling a firewall without an SSH allow rule) could permanently lock out the only path
in. So Phase 9 is split into three sub-phases, each gated on the one before it:

- **9A:** planning (done).
- **9B:** a **read-only audit** — 12 categories, done for real, nothing changed.
- **9C:** **safe, low-risk changes only**, one at a time, each with a documented
  rollback, each verified with Phase 7's `health-check.sh` and Phase 8's
  `validate-all.yml` before moving to the next. Not started.

## Phase 9B real results (see `../screenshots/phase-09/hardening-audit-summary.md` for full detail)

- **OS/kernel:** both nodes Ubuntu 22.04.5 LTS, kernel `5.15.0-185-generic` — identical.
- **Listening ports:** matched the required-port table almost exactly. Two real
  findings: (1) Alloy's port 12345 confirmed genuinely loopback-only on both nodes, not
  just assumed; (2) Loki's gRPC port `9096/tcp` was found listening on `sre-node-2` but
  was **missing from the original port table** — a documentation gap, not a new risk
  (this lab runs single-instance Loki, so the port isn't used for real inter-node
  traffic). Also noted: `node_exporter`/Prometheus/Grafana/Loki all bind to `*` (all
  interfaces) rather than the host-only IP specifically.
- **Services:** exactly the expected set on both nodes, nothing unaccounted for.
- **SSH config — the most actionable finding:** a root-only cloud-init drop-in
  (unreadable without `sudo`, flagged and confirmed by the user) sets
  `PasswordAuthentication yes` on both nodes. Confirmed via user-run `sudo sshd -T`
  (the effective config): password auth **is** currently enabled alongside key-based
  auth. `PermitRootLogin` is already `without-password` (safe).
- **Users/sudo:** exactly one human account (`sre`) on each node, in `sudo` (and `adm`).
  No unexpected accounts.
- **Firewall — a real correction to the Phase 9A audit method itself:**
  `systemctl is-active ufw` reported `active` on both nodes, which the Phase 9A plan had
  proposed as a no-`sudo` proxy for "is UFW enforced." The real answer
  (user-run `sudo ufw status verbose`) shows **`inactive`** on both. Reason: `ufw.service`
  is a oneshot unit that reports `active (exited)` just because it ran, regardless of
  UFW's own enabled state — `systemctl is-active` is **not** a reliable proxy for this
  question (`case-07` now documents this finding in full). No firewall is currently
  enforced on either node. Note: `hardening/phase-09-plan.md` §3 itself still describes
  the original (incorrect) assumption and is flagged for correction in a future pass,
  not silently rewritten this round.
- **Package updates:** 2 minor upgradable packages on `sre-node-1`, 0 on `sre-node-2`;
  `unattended-upgrades` confirmed installed, enabled, and running on both.
- **Auth logs:** zero failed/invalid SSH login attempts found in the available journal
  history on either node — every logged event was a real, expected `Accepted publickey`.
- **File permissions:** everything already correct (`/etc/shadow` 640, `sshd_config` 644,
  the cloud-init drop-in 600, `~/.ssh` 700, keys 600).
- **Processes:** each of this project's own services runs as its own dedicated
  non-root system user (`alloy`, `dnsmasq`, `grafana`, `loki`, Prometheus) — a positive
  least-privilege finding.
- **Disk:** `sre-node-1` 2.9 GB free (69% used), `sre-node-2` 2.1 GB free (79% used) —
  both with adequate headroom for Phase 9C's planned (tiny) config edits.
- **Before/after health checks:** `health-check.sh` (`ALL CHECKS PASSED`) and
  `ansible-playbook validate-all.yml` (`failed=0` on both hosts) were run both before
  and after the audit, with identical results — confirming the audit itself changed
  nothing.

## Required open ports (corrected against real audit results — see `phase-09-plan.md` §5)

- **`sre-node-1`:** 22 (SSH), 80 (HAProxy), 8404 (HAProxy stats/metrics), 9100
  (node_exporter, confirmed bound to `*`). Alloy's 12345 confirmed loopback-only.
- **`sre-node-2`:** 22 (SSH), 53 (dnsmasq, confirmed bound to `192.168.56.12` only),
  3000 (Grafana), 9090 (Prometheus), 9100 (node_exporter), 3100 (Loki) — all confirmed
  bound to `*`. Alloy's 12345 confirmed loopback-only. **Plus `9096/tcp`** (Loki gRPC,
  real finding, not in the original table — see above).

## Firewall strategy (see `phase-09-plan.md` §6, corrected per the real §7 finding above)

No firewall is currently enforced on either node (confirmed via `sudo ufw status`, not
just `systemctl is-active`). Phase 9C may enable `ufw` later, but not before: the
missing `9096/tcp` port table gap is corrected, the exact allow-rule set is written
down, the SSH allow rule for port 22 is confirmed in place, and a **second**, independent
SSH session confirms connectivity survives before the original session is ever closed.

## Phase 9C candidates (from the real Phase 9B audit — not applied yet)

**Justified:** (1) disable SSH password login — the clearest finding, low-risk since key
auth is proven working; (2) correct the port-table documentation gap for Loki's 9096;
(3) consider scoping observability services to the host-only interface instead of `*`.
**Not justified yet:** further `PermitRootLogin` restriction (already safe), `ufw`
enablement (nothing urgent, and the port table needs fixing first), `fail2ban` (zero
failed logins found), `auditd` (no compliance need, disk still limited), removing
packages (nothing unused found). Full reasoning in
`../screenshots/phase-09/hardening-audit-summary.md`.

See [`../troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md)
for the failure-mode runbook, now corrected with Phase 9B's real firewall-check finding.
