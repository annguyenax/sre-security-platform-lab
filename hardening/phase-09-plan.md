# Phase 9 Plan — OS Hardening and Exposure Review

Status: **Phase 9A (planning) — design only.** No hardening command has been run, no
`sudo` has been used, no SSH config has been touched, no firewall has been enabled, and
no service has been restarted. Everything below is a plan for Phase 9B/9C, not something
already applied.

**Baseline philosophy, stated up front:** this lab is reachable only over SSH from the
Windows host — if a hardening change locks that out, there is no other way in. So Phase 9
is split into three sub-phases, and **later sub-phases only start once the one before it
is verified**:

- **Phase 9A (this document):** planning only.
- **Phase 9B:** a **read-only audit** — look at the current state (ports, services, SSH
  config, users, firewall, updates, disk, permissions, logs) and write down what's found.
  No config is changed, no service is touched, nothing is enabled or disabled.
- **Phase 9C:** **safe, low-risk hardening changes**, and only the ones the Phase 9B audit
  actually justifies — applied one at a time, each with a documented rollback, each
  verified with Phase 7's `health-check.sh` and Phase 8's `ansible-playbook
  validate-all.yml` before moving to the next change.

No risky change (SSH `PasswordAuthentication no`, enabling `ufw`, restricting
`PermitRootLogin`) is planned to happen inside Phase 9B — those are explicitly Phase 9C
work, gated on the audit being done first.

## 1. Why OS hardening matters here

- **Reduce attack surface.** Every listening port, running service, and installed
  package is something that could have a vulnerability — hardening means running only
  what's actually needed for this lab's 9 confirmed services (Phases 2–5), not
  accumulating default-installed extras nobody uses.
- **Protect SSH access.** SSH is the *only* way anything in this lab gets managed — there
  is no console access, no out-of-band management. It is also the single most
  security-critical service in the entire lab, and the one most dangerous to misconfigure
  (see the baseline philosophy above).
- **Review exposed services and ports.** Phases 2–5 opened 9 ports across two nodes for
  good reasons (HAProxy, Prometheus, Grafana, Loki, DNS, node_exporter, Alloy) — Phase 9
  reviews whether that list is still accurate and whether anything is listening that
  *shouldn't* be (e.g. a default service neither phase intentionally enabled).
- **Enforce least privilege.** Reviewing who has `sudo`, whether unnecessary user accounts
  exist, and whether file permissions on sensitive paths (`/etc/shadow`,
  `~/.ssh/authorized_keys`, `sshd_config`) are correct — the same principle already
  applied inside this project's own automation (no `sudo` through SSH automation),
  extended to the OS itself.
- **Prepare for production-like operations.** This project's success criteria call for
  "a documented OS hardening pass (with before/after evidence)" — this is also a skill
  commonly named in SRE/infrastructure job postings ("OS hardening" is a frequent
  keyword), and the read-audit-first, change-one-thing-at-a-time discipline mirrors how a
  real production hardening pass should be run, not a checklist applied blindly all at
  once.

## 2. Phase 9 baseline: three sub-phases, not one

| Sub-phase | What happens | What must be true before it starts |
|---|---|---|
| 9A (this doc) | Plan only | — |
| 9B | Read-only audit, 12 categories (§3), evidence saved | 9A reviewed |
| 9C | Safe, low-risk changes only, one at a time, each rolled back on failure | 9B's audit findings actually justify each specific change |

This mirrors the same "observe before you change" discipline already decided for Phase 8
(`DECISIONS.md`'s "Phase 8 baseline: read-only validation before configuration
enforcement") — applied here to the OS itself instead of to service configs, and with an
even higher bar for caution, since a hardening mistake on SSH is harder to recover from
than a wrong Prometheus scrape config.

## 3. Planned read-only audit checks (Phase 9B — not run yet)

Every command below is read-only. Most need no `sudo` at all; the few that might are
flagged explicitly rather than assumed away.

| # | Category | Planned command(s) | Needs `sudo`? |
|---|---|---|---|
| 1 | OS/kernel version | `lsb_release -a`, `uname -a` | No |
| 2 | Listening ports | `ss -tulnp` | No — but the `Process` column stays empty without `sudo` (same known limitation as Phase 1/2's `ss -tulnp` evidence); port/protocol/address are still fully visible |
| 3 | Enabled services | `systemctl list-unit-files --state=enabled`, `systemctl list-units --type=service --state=running` | No |
| 4 | SSH config review | `cat /etc/ssh/sshd_config` (and `/etc/ssh/sshd_config.d/*.conf` if present) | No — `sshd_config` is world-readable by default on Ubuntu; only *editing* it needs `sudo` |
| 5 | Users and sudo group review | `cut -d: -f1,3 /etc/passwd`, `getent group sudo` | No |
| 6 | Password authentication status | Same `sshd_config` read as #4, checking `PasswordAuthentication`/`PermitRootLogin`/`PubkeyAuthentication` | No |
| 7 | Firewall status | `systemctl is-active ufw` first (confirms whether any firewall is even active, no `sudo`) | **Possibly** — enumerating actual `ufw`/`iptables` rules typically needs root; if `ufw` is inactive, that alone answers "is anything being enforced," and a full rule dump isn't needed yet. If it's active and the ruleset matters, that one read (`sudo ufw status verbose`) would be handed to the user, same handoff pattern as every `sudo`-gated step since Phase 3 |
| 8 | Package update status | `apt list --upgradable` | No |
| 9 | Disk usage | `df -h` | No |
| 10 | Critical file permissions | `ls -l /etc/shadow /etc/ssh/sshd_config ~/.ssh/authorized_keys ~/.ssh` | No — checking *permission bits* doesn't need to read `/etc/shadow`'s contents |
| 11 | Failed login/auth logs | First check group membership (`groups`/`id`) — Ubuntu restricts `/var/log/journal` reads to the `adm`/`systemd-journal` groups; if the `sre` user is already in one of those, `journalctl -u ssh` works with no `sudo`. If not, this is another read that would need a one-time manual `sudo journalctl` | **Possibly**, depends on group membership — checked first, not assumed |
| 12 | Running processes overview | `ps aux` | No |

**Honesty note carried over from every prior phase's audit-style checks (e.g. Phase 1's
`ss -tulnp` without `sudo`):** items #7 and #11 are flagged as "possibly needs `sudo`"
rather than silently assumed to work — the actual answer will be recorded for real in
Phase 9B, not guessed here.

## 4. Safe hardening candidates for later (Phase 9C — not planned as a single batch)

Every candidate below is a **separate**, independently-reversible change, applied only if
Phase 9B's audit shows it's actually needed (e.g. don't touch `PasswordAuthentication` if
the audit shows it's already disabled) — and always in this order, never skipped:

1. **Disable SSH password login — only after key-based access is independently
   reconfirmed working.** This is the highest-risk change in the whole plan (see
   `troubleshooting/case-07`). Never the first change tested, and never applied without a
   second, independent SSH session already open as a safety net (§6).
2. **Restrict SSH root login** (`PermitRootLogin no` or `prohibit-password`, whichever the
   audit shows isn't already set) — lower risk than #1, since this project has never
   logged in as `root` directly (every phase has used the `sre` user with `sudo`), so this
   change should have zero effect on the actual workflow already in use.
3. **Set `ufw` rules carefully, matching the exact required-port table in §5** — planned
   in Phase 9A, audited in Phase 9B, only *enabled* in Phase 9C, and only after every rule
   is written down and reviewed (§6's firewall strategy) — never enabled before the SSH
   allow rule is confirmed in place.
4. **Keep only required ports open** — per §5's per-node table, closing anything the
   audit finds listening that isn't on that list (after understanding *why* it's open —
   don't close something without knowing what it is first).
5. **`journald` size limits — already done, as part of the disk cleanup mentioned in this
   round's brief** (the same real-world action that freed `sre-node-2` from ~0 up to
   ~1.9 GB free). Phase 9B's audit will independently confirm the current
   `journald` size configuration (e.g. `SystemMaxUse` in `/etc/systemd/journald.conf`) for
   the record, but this isn't new Phase 9C work — it's a prior action being verified, not
   re-done.
6. **Remove unused packages — only after review**, i.e. only packages the audit
   positively identifies as unused and unrelated to Phases 2–5/7/8's services; nothing is
   removed on a general "seems unnecessary" guess.
7. **Document rollback for every single change above** — before it's applied, not after
   (§6 and `case-07` define what "rollback" means concretely for each risky category).

**Explicitly not planned, even for Phase 9C, unless the audit surfaces a concrete need
(§10):** a heavyweight security scanner (Lynis, OpenSCAP), CIS benchmark automation,
`fail2ban`, or `auditd` — see §10 for why each is deferred.

## 5. Required open ports (per node, from confirmed Phase 2–5 state)

This table is Phase 9's frame of reference for "what should be listening" — it comes
directly from `architecture/network-plan.md`'s already-confirmed port table, not
re-derived here.

**`sre-node-1`:**

| Port | Service | Why required |
|---|---|---|
| 22 | SSH | The only management path into this VM |
| 80 | HAProxy | Phase 2's load-balanced entry point |
| 8404 | HAProxy stats page + Prometheus metrics | Phase 2/3 — stats UI and the built-in exporter Prometheus scrapes |
| 9100 | node_exporter (Docker, `network_mode: host`) | Phase 3 — scraped by Prometheus on `sre-node-2` |
| 12345 | Alloy UI/API | Phase 4 — **bound to `127.0.0.1:12345` only** (confirmed in Phase 4B), not reachable from the lab network at all. Listed here for completeness, but Phase 9B's audit needs to independently re-confirm it's still loopback-only, not assumed from memory — a firewall rule would be unnecessary either way, since it's not exposed on any routable interface |

**`sre-node-2`:**

| Port | Service | Why required |
|---|---|---|
| 22 | SSH | The only management path into this VM |
| 53 (UDP+TCP) | dnsmasq | Phase 5 — internal `.lab` DNS + upstream forwarding, **bound to `192.168.56.12` only** (not a wildcard, per `dns-time/dnsmasq/dnsmasq.conf`) |
| 3000 | Grafana | Phase 3 — dashboard UI |
| 9090 | Prometheus | Phase 3 — metrics store + UI |
| 9100 | node_exporter (native systemd) | Phase 3 — self-monitoring this node |
| 3100 | Loki | Phase 4 — log store, written to by Alloy on both nodes |
| 12345 | Alloy UI/API | Phase 4 — native systemd, **local-only** (per `architecture/network-plan.md`), same "audit before assuming" note as `sre-node-1`'s Alloy port |

**Not a listening port, but relevant to the firewall strategy (§6):** NTP (UDP 123,
**outbound only** — both nodes are chrony *clients* syncing to public pool servers, not
running an NTP server themselves, so this needs an outbound allow, never an inbound one).

## 6. Firewall strategy

- **Phase 9A (this document): plan only.** No firewall tool has been installed or
  enabled. This section defines the *strategy*, not a ruleset ready to apply.
- **Phase 9B: audit current exposure.** Confirm via `systemctl is-active ufw` (and,
  if needed, a manually-run `sudo ufw status verbose`) whether any firewall is currently
  enforced at all, and independently re-verify §5's port table against real `ss -tulnp`
  output — don't assume the plan's port list is still 100% accurate without checking.
- **Phase 9C: `ufw` may be enabled only after the exact allow-rule set is written down
  and reviewed** — derived directly from §5's required-port table, nothing improvised at
  enable-time.
- **The one rule that overrides everything else in this section: never enable a firewall
  before the SSH allow rule for port 22 is already in place and confirmed.** The standard,
  well-known failure mode this guards against: running `ufw enable` with a default-deny
  policy and no explicit `allow 22` rule immediately cuts off the only access path to a
  remote VM with no console — see `troubleshooting/case-07`'s primary scenario.
- **Always test from the current SSH session before closing it.** Concretely: after any
  firewall change, keep the existing SSH session open and verify a **second**, brand-new
  SSH connection succeeds from the Windows host before closing the first one. If the new
  connection fails, the first session is still open to undo the change — closing the
  working session first would remove that safety net entirely.
- **Order of `ufw` rules, when Phase 9C actually gets there:** allow SSH (22) first,
  verify a fresh connection still works, *then* add every other required port from §5,
  verifying reachability after each one (not all at once) — the same "change one thing,
  verify, then continue" discipline used for every other phase's real command sequence.

## 7. Evidence files — save under `screenshots/phase-09/`

| File | Produced by (Phase 9B) |
|---|---|
| `os-version.txt` | `lsb_release -a`, `uname -a` (both nodes) |
| `listening-ports.txt` | `ss -tulnp` (both nodes) |
| `enabled-services.txt` | `systemctl list-unit-files --state=enabled` (both nodes) |
| `ssh-config-review.txt` | `cat /etc/ssh/sshd_config` + notes on `PasswordAuthentication`/`PermitRootLogin`/`PubkeyAuthentication` (both nodes) |
| `users-sudo-review.txt` | `cut -d: -f1,3 /etc/passwd`, `getent group sudo` (both nodes) |
| `firewall-status.txt` | `systemctl is-active ufw` (+ manually-run `sudo ufw status verbose` if active) (both nodes) |
| `package-update-check.txt` | `apt list --upgradable` (both nodes) |
| `auth-log-review.txt` | `journalctl -u ssh` (or the equivalent, depending on #11's group-membership finding) (both nodes) |
| `hardening-audit-summary.md` | Written by hand after Phase 9B, summarizing all 12 categories' findings across both nodes, plus a recommended, justified Phase 9C candidate list (not all of §4's candidates may turn out to be needed) |

Disk usage and critical file permissions and process overview (categories #9, #10, #12)
are folded into `hardening-audit-summary.md` rather than getting their own dedicated
evidence file each — they're short outputs (a few lines each) better presented as part of
the summary than as three near-empty files, a judgment call to keep the evidence set
itself lightweight given `sre-node-2`'s disk constraint.

## 8. Troubleshooting case to prepare

See `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` — covers: SSH
lockout risk (the highest-severity scenario in this whole phase), a firewall rule
blocking a legitimate service, an incorrectly-allowed port, DNS being blocked by a
firewall rule, Prometheus/Loki/Grafana becoming inaccessible after a firewall change, and
— for every one of the above — a concrete rollback plan, not just a description of the
symptom.

## 9. How Phase 7 and Phase 8 should be used during any future hardening change

- **Before every Phase 9C change:** run `automation/scripts/health-check.sh` (Phase 7)
  and `ansible-playbook -i ansible/inventory.ini ansible/playbooks/validate-all.yml`
  (Phase 8) from `sre-node-2`, and confirm both report all-clear — this is the
  "before" baseline to compare against.
- **After every Phase 9C change:** run the exact same two commands again immediately.
- **If either check fails post-change:** roll back that one specific change immediately
  (per its documented rollback in `case-07`) before doing anything else — don't
  investigate the failure with the change still in place, since the priority is
  restoring a known-good state first, root-causing second (the same "restore service,
  then investigate" priority used in real incident response, and consistent with this
  project's own troubleshooting-case ethos).
- **This is exactly why Phase 7 and Phase 8 were built before Phase 9** — hardening is
  the first phase in this project where a change could plausibly break something built in
  an earlier phase, and having fast, trustworthy, already-verified health checks in place
  *before* that risk exists is the entire point of doing automation (Phase 7/8) ahead of
  hardening (Phase 9) in the phase order.

## 10. Keeping Phase 9 lightweight (disk constraint)

`sre-node-2` was recently cleaned from a near-zero-free-space state up to roughly 1.9 GB
free (per this round's brief) — still limited. Phase 9 deliberately avoids anything that
would meaningfully add to that pressure:

- **No heavy security scanner yet** (Lynis, OpenSCAP) — these typically ship large
  rule databases and produce sizable reports; Phase 9B's manual, targeted audit (§3)
  covers the same 12 categories a scanner would flag, without an extra install.
- **No CIS benchmark automation yet** — same reasoning: valuable in a larger production
  fleet, but for a 2-node lab, the manual audit is both lighter and easier to explain
  line by line, matching this project's own "avoid over-engineering" guardrail.
- **No `fail2ban` unless justified later** — `fail2ban` is a reasonable, common tool, but
  it needs its own log-parsing state and daemon; without evidence of actual repeated
  failed SSH attempts from the Phase 9B audit (#11), installing it now would be a
  solution without a confirmed problem. If Phase 9B's auth-log review shows real brute-force
  attempts, that finding would justify revisiting this.
- **No `auditd` unless planned carefully, specifically because of the disk constraint** —
  `auditd` logs are verbose and continuous by design; enabling it without a carefully
  sized log-rotation policy first could refill the disk space just freed up. If a future
  need justifies it, it needs its own sizing plan before enabling, not a default config.

## 11. For a beginner: what this phase means (Vietnamese)

### OS hardening nghĩa là gì?

"Hardening" (làm cứng hệ điều hành) nghĩa là **thu hẹp những gì có thể bị tấn công** trên
một máy chủ: tắt bớt dịch vụ không cần thiết, đóng bớt cổng mạng không dùng đến, giới hạn
quyền truy cập chỉ cho đúng người/đúng việc cần thiết. Nó không phải là "làm cho máy chạy
nhanh hơn" hay "thêm tính năng mới" — mục tiêu duy nhất là giảm số cách một kẻ tấn công có
thể lợi dụng để xâm nhập.

### "Bề mặt tấn công" (attack surface) là gì?

Bề mặt tấn công là **tổng số điểm mà một kẻ tấn công có thể thử xâm nhập** — mỗi cổng mạng
đang mở, mỗi dịch vụ đang chạy, mỗi tài khoản người dùng tồn tại đều là một điểm như vậy.
Ví dụ: nếu máy có 10 cổng mở nhưng chỉ 7 cổng thực sự cần dùng, thì 3 cổng còn lại là "bề
mặt tấn công" thừa — không mang lại lợi ích gì, chỉ tăng rủi ro. Phase 9 sẽ liệt kê chính
xác cổng nào đang mở và cổng nào thực sự cần thiết (Phần 5 ở trên).

### Vì sao làm cứng SSH lại rủi ro nếu làm ẩu?

Vì SSH là **con đường duy nhất** để quản lý 2 máy ảo trong lab này — không có màn hình,
không có bàn phím cắm trực tiếp vào máy ảo. Nếu tắt đăng nhập bằng mật khẩu (password
login) trong khi việc đăng nhập bằng khóa SSH (key-based) chưa được xác nhận hoạt động
đúng, hoặc bật tường lửa (firewall) mà quên cho phép cổng 22 (SSH) trước, thì **sẽ không
còn cách nào để vào lại máy ảo đó nữa** — dù có cố gắng thế nào đi nữa. Đây là lý do
Phase 9 tách "chỉ đọc, kiểm tra trước" (Phase 9B) ra khỏi "thực sự thay đổi" (Phase 9C),
và luôn giữ 1 phiên SSH đang mở làm "lưới an toàn" trước khi thử bất kỳ thay đổi rủi ro nào.

### Vì sao phải lên kế hoạch tường lửa (firewall) trước khi bật UFW?

Vì tường lửa mặc định thường hoạt động theo kiểu "từ chối tất cả trừ khi được cho phép rõ
ràng" (deny-by-default). Nếu bật tường lửa trước khi khai báo rõ "cổng nào được phép", nó
sẽ chặn luôn cả SSH — con đường duy nhất để sửa lại chính sách đó. Cách an toàn: viết ra
chính xác từng cổng cần mở (Phần 5), rà soát kỹ, cho phép SSH trước tiên và xác nhận vẫn
vào được, rồi mới thêm từng cổng còn lại — không bao giờ bật tường lửa "cho có" rồi tính
sau.

### Vì sao phải kiểm tra chỉ-đọc (audit) trước khi thay đổi bất cứ gì?

Vì kiểm tra chỉ-đọc cho biết **hiện trạng thật sự** trước khi sửa — ví dụ: nếu audit cho
thấy đăng nhập bằng mật khẩu đã bị tắt sẵn rồi, thì không cần "sửa" gì cả, tránh thao tác
thừa. Ngược lại, nếu không kiểm tra trước mà cứ áp dụng một danh sách hardening có sẵn, có
thể vô tình sửa một thứ đang hoạt động đúng, hoặc bỏ sót một lỗ hổng thật sự đang tồn tại.
Đây cũng chính là nguyên tắc đã áp dụng ở Phase 8 (Ansible): quan sát đúng trước, rồi mới
tin tưởng để thay đổi.

### Phase 9 giúp gì khi phỏng vấn (SRE/Security)?

"Tôi không chỉ biết chạy một checklist hardening có sẵn — tôi hiểu vì sao phải audit
trước khi sửa, vì sao SSH là điểm rủi ro cao nhất trong một hệ thống chỉ quản lý qua SSH,
và vì sao tường lửa phải được lên kế hoạch cẩn thận trước khi bật, không phải bật rồi sửa
sau. Tôi cũng biết dùng lại 2 tầng tự động hóa đã xây trước đó (Phase 7 Bash/Python, Phase
8 Ansible) làm 'lưới an toàn' — chạy kiểm tra sức khỏe trước và sau mỗi thay đổi, rollback
ngay nếu có gì sai — thay vì tự tin áp dụng thay đổi rồi mới phát hiện ra vấn đề."
