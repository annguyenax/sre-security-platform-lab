# hardening/

OS hardening and exposure review for both lab VMs. See
[phase-09-plan.md](phase-09-plan.md) for the OS-level design and
[firewall-plan.md](firewall-plan.md) for the firewall (`ufw`) design.

**Phase 9A (planning) done. Phase 9B (read-only audit) done. Phase 9C (SSH password-auth
hardening) done. Phase 9D (firewall planning) done.** The one planned low-risk SSH change
has been applied to both nodes, real evidence saved under
[`../screenshots/phase-09/`](../screenshots/phase-09/). **Phase 9E (firewall
implementation) has NOT been done** — `firewall-plan.md` is a plan only; `ufw` remains
`inactive` on both nodes, unchanged, until Phase 9E is separately approved and executed.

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
- **9D:** firewall (`ufw`) planning only — done, see `firewall-plan.md`. No firewall
  rule has been written or enabled.
- **9E (future):** firewall implementation, one node at a time, each fully verified
  before the other is touched — **not started**, requires separate explicit approval.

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

## Phase 9D: firewall (UFW) planning — see `firewall-plan.md` for full detail

No firewall is currently enforced on either node (confirmed via `sudo ufw status`, not
just `systemctl is-active`). `firewall-plan.md` defines, in full, but does **not**
apply: the expected-port table per node (including the still-open decision on Loki's
`9096/tcp` gRPC port — allow it from `sre-node-1` only, or don't allow it at all, since
nothing in this lab's current design uses it), a safe `ufw` rule strategy (default deny
incoming, default allow outgoing, SSH allowed *before* `ufw enable`, both TCP and UDP for
DNS's port 53, one node at a time), the exact future Phase 9E command sequence, a
rollback plan, and the evidence files Phase 9E will produce. The one rule that overrides
everything else, unchanged from Phase 9A: **never enable `ufw` before the SSH allow rule
for port 22 is confirmed in place, and always verify a brand-new SSH session before
closing the one already open.**

## Phase 9C candidates — status

**Done:** (1) disable SSH password login — applied and verified on both nodes (see
above). **Done (docs-only):** (2) the port-table documentation gap for Loki's 9096 —
corrected in `architecture/network-plan.md`. **Still open, not applied:** (3) consider
scoping observability services to the host-only interface instead of `*` — needs its
own small plan/rollback before touching any service config, not part of this round.
**Not justified:** further `PermitRootLogin` restriction (already safe, and now `no`
rather than `without-password` after this round's change), `ufw` enablement (nothing
urgent, explicitly out of scope this round), `fail2ban` (zero failed logins found),
`auditd` (no compliance need, disk still limited), removing packages (nothing unused
found). Full reasoning in `../screenshots/phase-09/hardening-audit-summary.md`.

See [`../troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md)
for the failure-mode runbook, now corrected with Phase 9B's real firewall-check finding.
