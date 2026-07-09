# hardening/

OS hardening and exposure review for both lab VMs. See
[phase-09-plan.md](phase-09-plan.md) for the OS-level design and
[firewall-plan.md](firewall-plan.md) for the firewall (`ufw`) design.

**Phase 9A (planning) done. Phase 9B (read-only audit) done. Phase 9C (SSH password-auth
hardening) done. Phase 9D (firewall planning) done. Phase 9E (firewall implementation)
done.** `ufw` is now **active on both nodes**, rolled out one node at a time and fully
verified at each step, real evidence saved under
[`../screenshots/phase-09/`](../screenshots/phase-09/). **Phase 9 is now considered
complete** — see `firewall-rollout-summary.md` for the full real rollout results.

## Baseline philosophy

SSH is the *only* way this lab is managed — there is no console access to either VM. A
careless hardening change (disabling SSH password login before confirming key access,
enabling a firewall without an SSH allow rule) could permanently lock out the only path
in. So Phase 9 is split into three sub-phases, each gated on the one before it:

- **9A:** planning (done).
- **9B:** a **read-only audit** — 12 categories, done for real, nothing changed.
- **9C:** **safe, low-risk changes only**, one at a time, each with a documented
  rollback, each verified with Phase 7's `health-check.sh` and Phase 8's
  `validate-all.yml` before moving to the next. **One change done: SSH password-auth
  disabled on both nodes** (see below).
- **9D:** firewall (`ufw`) planning — done, see `firewall-plan.md`.
- **9E:** firewall implementation, one node at a time, each fully verified before the
  other was touched — **done**, see the real results below and
  `firewall-rollout-summary.md`.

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

## Phase 9C real results: SSH password-authentication hardening

Applied `PasswordAuthentication no`, `KbdInteractiveAuthentication no`,
`ChallengeResponseAuthentication no`, `PubkeyAuthentication yes`, `PermitRootLogin no` on
both nodes via a new drop-in file, `/etc/ssh/sshd_config.d/01-lab-hardening.conf` (repo
source of truth: `hardening/ssh/01-lab-hardening.conf`) — deliberately a *separate* file
rather than editing the cloud-init-managed `50-cloud-init.conf` directly, so it survives
a future cloud-init run and has its own clean rollback (remove the file, reload).

**Real, significant finding during implementation:** the file was originally created as
`99-lab-hardening.conf`, per this round's initial instruction. On `sre-node-2`, that
name **did not take effect** — `sudo sshd -T` still showed `passwordauthentication yes`
even after the file existed and passed syntax validation. Root cause: OpenSSH's
`Include` directive resolves `*.conf` files in **lexical filename order** and uses
**first-obtained-value-wins** per keyword — `50-cloud-init.conf` sorts before
`99-lab-hardening.conf`, so cloud-init's `PasswordAuthentication yes` was processed
*first* and won. On `sre-node-1`, the file had (independently) been created as
`01-lab-hardening.conf` instead, which sorts *before* `50-cloud-init.conf` — and its
override worked immediately. Comparing the two real, different results side by side is
what revealed the root cause. **Both nodes are now standardized on the `01-` prefix**,
verified via `sudo sshd -T` to actually take effect, on both nodes, both before and after
reload.

**Verification, both nodes:** `sudo sshd -t` (syntax) passed before any reload;
`sudo sshd -T`'s effective config was checked *before* reload (to catch the ordering
issue without ever touching the live `sshd` process) and confirmed again *after*
`sudo systemctl reload ssh` (not a restart); a **fresh, independent key-based SSH
session** was verified from the Windows host after each reload — by the user and,
separately, by the agent itself, not accepted on trust. `automation/scripts/
health-check.sh` and `ansible-playbook validate-all.yml` were run before and after the
entire change and produced identical, all-clear results on both occasions — the SSH
hardening had zero effect on Phase 2/3/4/5/7/8.

**No `sudo` was run by the agent at any point** — every `sudo`-gated command (creating
the file, `sshd -t`, `sshd -T`, the rename, `systemctl reload ssh`) was run by the user
directly, with the agent independently verifying the result afterward (a fresh SSH
session, and — where world-readable — the file's own contents) rather than trusting
pasted output alone; one placeholder ("`<paste output>`") in an early user message was
caught and independently re-verified rather than accepted as evidence.

See `screenshots/phase-09/ssh-hardening-node1.txt` and `ssh-hardening-node2.txt` for the
full real command sequence and output on each node, and
`troubleshooting/case-07-hardening-lockout-or-service-breakage.md`'s new "Real
finding from Phase 9C" section for the complete root-cause writeup.

## Required open ports (corrected against real audit results — see `phase-09-plan.md` §5)

- **`sre-node-1`:** 22 (SSH), 80 (HAProxy), 8404 (HAProxy stats/metrics), 9100
  (node_exporter, confirmed bound to `*`). Alloy's 12345 confirmed loopback-only.
- **`sre-node-2`:** 22 (SSH), 53 (dnsmasq, confirmed bound to `192.168.56.12` only),
  3000 (Grafana), 9090 (Prometheus), 9100 (node_exporter), 3100 (Loki) — all confirmed
  bound to `*`. Alloy's 12345 confirmed loopback-only. **Plus `9096/tcp`** (Loki gRPC,
  real finding, not in the original table — see above).

## Phase 9E real results: firewall (UFW) now active on both nodes

`ufw` was enabled **one node at a time** — `sre-node-1` first, fully verified, then
`sre-node-2` — exactly per `firewall-plan.md` §5. **No rollback was needed at any
point**; every check passed on the first attempt on both nodes.

**`sre-node-1`:** default deny incoming / allow outgoing, plus SSH (`22/tcp`), HAProxy
(`80/tcp`), HAProxy stats/metrics (`8404/tcp`) — all three from `192.168.56.0/24` — and
`node_exporter` (`9100/tcp`) from `192.168.56.12` only (not the whole subnet).

**`sre-node-2`:** default deny incoming / allow outgoing, plus SSH (`22/tcp`), dnsmasq
(`53/tcp` **and** `53/udp`), Grafana (`3000/tcp`), Prometheus (`9090/tcp`),
`node_exporter` (`9100/tcp`), Loki HTTP (`3100/tcp`) — all from `192.168.56.0/24`.
**Loki's gRPC port (`9096/tcp`) was deliberately NOT allowed** (per §3a's resolved
decision — nothing in this lab's single-instance Loki setup uses it) — confirmed
blocked after enable (`curl` from the Windows host returned connection failure), not
just assumed from the absence of a rule.

**The most meaningful verification result:** `node_exporter` on `sre-node-1` correctly
**rejected** the Windows host (not in its allow-list, only `sre-node-2`'s IP is) while
`sre-node-2`'s real scrape traffic succeeded — concrete proof `ufw` is actually
enforcing the intended restriction, not merely reporting "active." The same pattern
held for Loki's gRPC port on `sre-node-2`: genuinely blocked, not just unlisted.

**Docker/UFW interaction (§3b's flagged risk):** no discrepancy was found within what
could safely be tested — HAProxy's Docker-published ports (`80`, `8404`) behaved exactly
as their `ufw` rules describe, and the non-Docker `node_exporter` port was correctly
restricted. This is an honest, bounded result: every real test source was already inside
the allowed subnet, so this rollout did not (and could not safely) prove whether
Docker's rules would bypass a `ufw` *deny* from a genuinely unauthorized source — that
question remains open in the abstract but didn't affect this rollout's real, tested
outcome. See `firewall-rollout-summary.md` for the full writeup.

**Full verification performed on both nodes:** fresh independent SSH sessions (by both
the user and the agent), `ss -tulnp` cross-checks, real `curl` tests from every relevant
source (Windows host, cross-host between the two VMs), Docker stack health, all 4
Prometheus targets `up`, `.lab` + external DNS resolution, a real Loki query returning
data, and Ansible's own SSH path (`sre-node-2` → `sre-node-1`) confirmed working.
`automation/scripts/health-check.sh` and `ansible-playbook validate-all.yml` were run
before the whole rollout, after `sre-node-1`, and after `sre-node-2` — three checkpoints,
identical all-clear results every time.

## Phase 9C/9E candidates — final status

**Done:** (1) disable SSH password login (Phase 9C). (2) the port-table documentation
gap for Loki's 9096 — corrected in `architecture/network-plan.md` (Phase 9C). (3) `ufw`
enabled on both nodes with the audited port table (Phase 9E). **Still open, not
applied:** consider scoping observability services to the host-only interface instead
of `*` (a separate, lower-priority hardening step, not part of this round). **Not
justified:** further `PermitRootLogin` restriction (already safe), `fail2ban` (zero
failed logins found), `auditd` (no compliance need, disk still limited), removing
packages (nothing unused found). Full reasoning in
`../screenshots/phase-09/hardening-audit-summary.md` and `firewall-rollout-summary.md`.

See [`../troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md)
for the failure-mode runbook, now updated with Phase 9E's real (successful, no-rollback)
rollout.
