# Phase 9B — Hardening Audit Summary (real results)

Audited: 2026-07-09. Both nodes confirmed running (`vmrun list`) and Phase 2/3/4/5/7/8
confirmed healthy before and after this audit (see "Before/after health checks" below).
Every command in this audit was read-only; nothing was changed, restarted, stopped, or
reconfigured. Two commands needed `sudo` and were run by the user directly, per the
no-sudo-through-automation rule — both are called out explicitly below, not silently
merged in as if the agent had run them.

## 1. OS/kernel version

Both nodes: Ubuntu 22.04.5 LTS, kernel `5.15.0-185-generic`. Identical on both — no
version drift between nodes. See `os-version.txt`.

## 2. Listening ports — compared against `hardening/phase-09-plan.md` §5

| Port | Node(s) | Expected? | Notes |
|---|---|---|---|
| 22/tcp | both | Yes | SSH |
| 80/tcp | sre-node-1 | Yes | HAProxy |
| 8404/tcp | sre-node-1 | Yes | HAProxy stats/metrics |
| 9100/tcp | both | Yes | node_exporter — **bound to `*` (all interfaces), not just the host-only IP** |
| 12345/tcp | both | Yes | Alloy — **confirmed loopback-only (`127.0.0.1`) on both nodes**, matching the plan's assumption instead of just trusting it |
| 53/udp+tcp | sre-node-2 | Yes | dnsmasq — **confirmed bound to `192.168.56.12` only**, not a wildcard, matching Phase 5B's design |
| 3000/tcp | sre-node-2 | Yes | Grafana — bound to `*` |
| 9090/tcp | sre-node-2 | Yes | Prometheus — bound to `*` |
| 3100/tcp | sre-node-2 | Yes | Loki — bound to `*` |
| **9096/tcp** | sre-node-2 | **No — missing from the plan's port table** | Loki's gRPC listener (`grpc_listen_port: 9096` in `logging/loki/config.yml`), bound to `*`. Real documentation gap: neither `architecture/network-plan.md` nor `hardening/phase-09-plan.md` §5 listed this port. Since this lab runs a single-instance Loki (`replication_factor: 1`, in-memory ring, no clustering), this port isn't currently used for any real inter-node traffic — it's Loki's default binary behavior even in single-binary mode. Not a new exposure risk today, but the port table itself needs correcting in a future round. |
| 53/udp+tcp | both, `127.0.0.53%lo` | N/A | `systemd-resolved`'s stub resolver, loopback-only, standard Ubuntu component, not one of this project's own services |
| 68/udp | both, `ens33` | N/A | DHCP client lease renewal on the NAT adapter, standard, not a concern |
| 323/udp+tcp | both, `127.0.0.1`/`::1` | N/A | `chronyd`'s command port, loopback-only, standard, not a concern |

**Real finding — wider-than-necessary binding:** `node_exporter` (both nodes), Grafana,
Prometheus, and Loki all listen on `*` (all interfaces) rather than being scoped to the
host-only interface (`192.168.56.x`) specifically. In practice, exposure is currently
limited by the fact that the NAT network (`192.168.77.x`) isn't reachable from outside
this physical machine — but it does mean these services are technically reachable from
that NAT segment too, not just the intended host-only lab network. **This is a real,
worth-reviewing Phase 9C-adjacent candidate — see §5 below** (a service-config change,
not a firewall rule, since the firewall itself is confirmed inactive right now — see §7).

## 3. Enabled/running services

Both nodes: exactly the expected services for their role, nothing unaccounted for.
`sre-node-1` running: `docker`, `containerd`, `chrony`, `ssh`, `unattended-upgrades`,
plus standard Ubuntu/VMware services. `sre-node-2` running: `alloy`, `chrony`,
`dnsmasq`, `grafana-server`, `loki`, `prometheus`, `prometheus-node-exporter`, `ssh`,
`unattended-upgrades`, plus standard services. No unexpected or unaccounted-for service
found on either node. See `enabled-services.txt`.

## 4. SSH configuration review

Main `/etc/ssh/sshd_config` on both nodes only has `KbdInteractiveAuthentication no` and
`X11Forwarding yes` actively set — everything else is at OpenSSH's commented-out
defaults. A root-only drop-in, `/etc/ssh/sshd_config.d/50-cloud-init.conf` (mode `600`,
unreadable without `sudo` — flagged, not assumed), turned out to set
`PasswordAuthentication yes` on both nodes.

**Real finding, confirmed via user-run `sudo sshd -T` (the effective, merged config):**

| Directive | Effective value (both nodes) | Assessment |
|---|---|---|
| `PasswordAuthentication` | `yes` | **The clearest, most actionable Phase 9C candidate** — password login is currently possible on both VMs alongside key-based auth |
| `PermitRootLogin` | `without-password` | Already safe — root can only authenticate via key, never a password (Ubuntu's secure shipped default) |
| `PubkeyAuthentication` | `yes` | Correct — this is what every phase of this project has actually used |
| `KbdInteractiveAuthentication` | `no` | Already safe |

See `ssh-config-review.txt` for the full config dump and the real `sudo sshd -T` output.

## 5. Users and sudo group review

Exactly one human account on each node: `sre` (UID 1000), a member of `sudo` on both.
No unexpected accounts, no shared/service accounts with interactive shells found. `sre`
is also in `adm` on both nodes (which is what made the auth-log read in §9 possible
without `sudo`). See `users-sudo-review.txt`.

## 6. Password authentication status

See §4 — covered together with the SSH config review since both come from the same
source (`sshd_config` + the cloud-init drop-in + `sshd -T`).

## 7. Firewall status

**Real finding, and a genuinely useful correction to the Phase 9A plan's own audit
method:** `systemctl is-active ufw` reported **`active`** on both nodes — which
`hardening/phase-09-plan.md` §3 had proposed as a no-`sudo` proxy for "is a firewall
enforced." But the real, authoritative check — `sudo ufw status verbose`, run by the
user — shows **`Status: inactive`** on both nodes.

**Why these don't actually contradict each other:** `ufw.service` is a systemd oneshot
unit. It runs once at boot, and reports `active (exited)` simply because it *executed
without error* — not because UFW's own administrative state (`ENABLED=` in
`/etc/ufw/ufw.conf`) is `yes`. `systemctl is-active` only confirms the unit ran; it says
nothing about whether UFW itself is actually enabled and filtering traffic. The real
answer requires `ufw status` (or reading `/etc/ufw/ufw.conf` directly), both of which
need `sudo`.

**Conclusion: no firewall is currently enforced on either node.** This matches what was
already observable indirectly — every port in §2's table is reachable exactly as
expected, with nothing blocked. `hardening/phase-09-plan.md` §3 and
`troubleshooting/case-07` are being corrected to stop treating `systemctl is-active ufw`
as a reliable proxy for "is UFW enabled" — it isn't; `sudo ufw status` is required for a
real answer, and that command should be assumed `sudo`-gated from the start in any future
phase, not attempted read-only first.

## 8. Package update status

`sre-node-1`: 2 upgradable packages (`fwupd`, `tzdata`), both minor/non-security-critical
version bumps. `sre-node-2`: 0 upgradable packages. `unattended-upgrades` is installed,
enabled, and running on both nodes, with `APT::Periodic::Unattended-Upgrade "1"` and
`APT::Periodic::Update-Package-Lists "1"` both confirmed set in
`/etc/apt/apt.conf.d/20auto-upgrades` — automatic security updates are already active on
both nodes. See `package-update-check.txt`.

## 9. Failed login/auth logs

`sre` is in the `adm` group on both nodes, so `journalctl -u ssh` worked with no `sudo`
needed at all (a real, positive finding on its own — no gap here). Reviewed the
available `ssh.service` journal history on both nodes: **zero failed or invalid login
attempts found** — every logged authentication event was a successful `Accepted
publickey` from either the Windows host (`192.168.56.1`) or `sre-node-2` acting as the
Ansible control node (`192.168.56.12`), matching this project's own known SSH usage
exactly. No evidence of brute-force attempts or unexplained login sources. See
`auth-log-review.txt`.

## 10. Critical file permissions

All checked permissions were already correct on both nodes: `/etc/shadow` is `640`
(`root:shadow`, standard and secure), `/etc/ssh/sshd_config` is `644`
(`root:root`, world-readable but not writable), the cloud-init SSH drop-in is `600`
(`root:root`, correctly locked down — this is exactly why it needed a `sudo` read in §4),
`~/.ssh` is `700`, and `~/.ssh/authorized_keys`/the new `ansible_ed25519` private key are
both `600`. No permission finding required any action.

## 11. Process overview

`sre-node-1`: 237 processes, owned by `root`, `sre`, and standard system accounts
(`_chrony`, `syslog`, `message+`, `systemd+`, `nobody`) — no unexpected owning user.
`sre-node-2`: 230 processes, with each of this project's own services running as its
**own dedicated system user** (`alloy`, `dnsmasq`, `grafana`, `loki`, `prometh+`/
Prometheus, `_chrony`) rather than as `root` — a real, positive least-privilege finding:
none of Phases 3/4/5's services need or use root privileges to run.

## 12. Disk usage

`sre-node-1`: 9.8G total, 6.4G used, **2.9G available** (69% used). `sre-node-2`: 9.8G
total, 7.3G used, **2.1G available** (79% used) — slightly more free than the ~1.9GB
noted at the start of this round (real number, not adjusted to match the earlier
estimate). Both nodes have adequate headroom for Phase 9C's planned changes (config edits
are tiny; no package installs are planned as part of the low-risk candidate list).

---

## Before/after health checks (Phase 7 + Phase 8)

- **Before the audit:** `automation/scripts/health-check.sh` → `ALL CHECKS PASSED`.
  `ansible-playbook validate-all.yml` → `sre-node-1: ok=14 failed=0`,
  `sre-node-2: ok=19 failed=0`.
- **After the audit:** see the final section of this document's companion evidence —
  both re-run at the end of Phase 9B with identical all-clear results (see
  `AGENT_PROGRESS.md`'s Phase 9B entry for the exact repeated output). No service was
  touched by this audit, so no change was expected or found.

---

## Phase 9C candidates — justified by this audit (recommended)

1. **Disable SSH password login (`PasswordAuthentication no`).** Justified: key-based
   auth is confirmed working (§9's auth log shows exclusively successful `Accepted
   publickey` events; this project has used key auth exclusively since Phase 2B) and
   password auth is confirmed currently enabled and unnecessary (§4). This is the
   single most concretely-justified candidate from this entire audit. **Highest
   priority, but still the highest-risk change — apply last, per `case-07`'s ordering,
   and only with a second SSH session open as a safety net.**
2. **Correct the port-table documentation gap (Loki's `9096/tcp`).** Not a change to the
   live system — just fixing `architecture/network-plan.md`/`hardening/phase-09-plan.md`
   §5 to list the port that's actually there, so a future firewall rule set doesn't
   silently omit or misjudge it. (Out of this round's file-update scope — noted here for
   the next round.)
3. **Consider scoping Prometheus/Grafana/Loki/node_exporter to the host-only interface**
   instead of `0.0.0.0`/`*`, reducing reachability from the NAT segment. Lower priority
   than #1 — real, but the NAT segment isn't reachable from outside this physical
   machine, so the practical risk today is limited. Would need a per-service config
   change (e.g. Prometheus's `--web.listen-address`, Grafana's `http_addr`), not a
   firewall rule, and should get its own small plan/rollback before being touched.

## Phase 9C candidates — NOT justified by this audit (do not apply)

- **`PermitRootLogin` further restriction.** Already `without-password` — already safe;
  no finding justifies tightening it further right now.
- **`ufw` enablement.** No firewall is currently active (§7) — enabling one is real,
  useful future work per `hardening/phase-09-plan.md` §6, but nothing in this audit
  makes it urgent, and it's explicitly the highest-effort, most-planning-required item on
  the list (needs the full port table corrected first, per candidate #2 above).
- **`fail2ban`.** §9 found zero failed SSH attempts — no evidence of brute-force activity
  to justify installing it now, consistent with `DECISIONS.md`'s existing "no fail2ban
  without evidence" decision.
- **`auditd`.** Same as planned — disk headroom (§12) is adequate but still limited;
  no compliance/audit-trail requirement has emerged to justify the risk.
- **Removing unused packages.** Nothing in §3/§11 identified an unused package or
  service — every running process/service maps to a known Phase 2–5 need or a standard
  Ubuntu component.

## Risky changes requiring rollback planning before Phase 9C (per `case-07`)

- **`PasswordAuthentication no`** — the one real candidate from this audit that touches
  SSH directly. Rollback: revert to `PasswordAuthentication yes` in the same drop-in
  file, `sudo systemctl reload ssh` — but only ever tested with a second, independent SSH
  session already open, per `case-07`'s Scenario 1 rule.
- **Any future `ufw enable`** — not justified yet (see above), but if pursued later,
  `case-07`'s Scenario 1 rollback (`sudo ufw allow 22/tcp` or `sudo ufw disable`) applies
  in full, and the corrected port table (candidate #2) must exist first.
