# Phase 9D Plan — Firewall (UFW) Hardening

Status: **Phase 9D (planning) — design only.** No firewall has been enabled, no `ufw`
rule has been written to disk, no `sudo` has been used, and no service has been
restarted. Everything below is a plan for a future **Phase 9E**, not something already
applied. `ufw` remains confirmed `inactive` on both nodes (per Phase 9B's real audit —
see `screenshots/phase-09/hardening-audit-summary.md` §7).

**Baseline philosophy, carried forward from Phase 9A/9B/9C:** the lab is reachable only
over SSH — there is no console access to either VM. Phase 9C already proved this
project's hardening discipline works (a real, significant SSH config bug was caught and
fixed *before* ever touching the live `sshd` process). Firewall hardening is a bigger
blast radius than SSH-only hardening, since a single wrong `ufw` rule set can lock out
SSH **and** silently break Prometheus scraping, Loki ingestion, or DNS resolution across
both nodes at once. So this phase gets the same "plan first, verify before every
irreversible step" treatment, split explicitly into two sub-phases:

- **Phase 9D (this document):** planning only.
- **Phase 9E (future, not started):** implementation, **one node at a time**, each node
  fully verified before the other is touched.

## 1. Why firewall hardening matters here

- **Reduce exposed ports.** Phase 9B's real audit (`hardening-audit-summary.md` §2)
  found every service's port matches a genuine Phase 2–5 need — but also found
  `node_exporter`, Prometheus, Grafana, and Loki all bound to `*` (all interfaces), not
  just the host-only IP. A firewall is the concrete enforcement mechanism that turns
  "we intend for only these ports to matter" into "only these ports actually answer,"
  regardless of what interface a service's own config happens to bind to.
- **Allow only required lab traffic.** Right now, *nothing* is enforced — `ufw` is
  confirmed `inactive` on both nodes (Phase 9B, corrected from the misleading
  `systemctl is-active ufw` result — see `case-07`'s "Real finding from Phase 9B").
  Every port that's open, is open to anything that can reach the NAT/host-only network,
  not just this lab's own traffic.
- **Protect SSH and observability services.** SSH is the single most critical service in
  this lab (per Phase 9C's entire premise); Prometheus/Grafana/Loki hold this project's
  metrics and log evidence. A firewall is the next concrete layer of defense after
  Phase 9C's SSH auth hardening — it protects the *transport* path to every service, not
  just SSH's own authentication method.
- **Document service exposure clearly.** §3 below is a single, explicit table of exactly
  which ports should be reachable, on which node, on which protocol, and why — the same
  kind of executable documentation Phase 8's Ansible inventory provided for "what's
  installed where."

## 2. Phase 9D vs. Phase 9E

| Sub-phase | What happens | Status |
|---|---|---|
| 9D (this document) | Plan only: expected-port table, `ufw` rule strategy, exact future rollout order, rollback plan, evidence file list | **Done — this document** |
| 9E (future) | Implementation: `ufw` enabled **one node at a time**, each node's rules written from §3's table, each verified with a fresh SSH session and a full health check before the other node is touched | **Not started — requires separate explicit approval** |

Phase 9E is described in full in §5 below so it can be executed later without
re-deriving the plan, but **no command in §5 has been run.**

## 3. Expected-port table (per node, from confirmed Phase 2–9C state)

This table is Phase 9E's frame of reference for "what should be allowed" — it comes
directly from `architecture/network-plan.md`'s port table (already corrected in Phase 9C
to include Loki's gRPC port) and Phase 9B's real `ss -tulnp` audit, not re-derived here.

**`sre-node-1`:**

| Port | Protocol | Service | Why required |
|---|---|---|---|
| 22 | tcp | SSH | The only management path into this VM — **must be allowed before `ufw` is ever enabled** |
| 80 | tcp | HAProxy | Phase 2's load-balanced entry point |
| 8404 | tcp | HAProxy stats page + Prometheus metrics | Phase 2/3 — stats UI and the built-in exporter Prometheus scrapes from `sre-node-2` |
| 9100 | tcp | node_exporter (Docker, `network_mode: host`) | Phase 3 — scraped by Prometheus on `sre-node-2` |
| 12345 | tcp | Alloy UI/API | Phase 4 — **confirmed loopback-only (`127.0.0.1`) in Phase 9B's real audit**, not reachable from the lab network at all. **No `ufw` allow rule needed** — a rule would only matter for traffic arriving over a real network interface, and this port never does |

**`sre-node-2`:**

| Port | Protocol | Service | Why required |
|---|---|---|---|
| 22 | tcp | SSH | The only management path into this VM — **must be allowed before `ufw` is ever enabled** |
| 53 | tcp **and** udp | dnsmasq | Phase 5 — internal `.lab` DNS + upstream forwarding, bound to `192.168.56.12` only. **Both protocols required** — DNS uses UDP for ordinary queries and TCP for large responses/zone-style transfers; allowing only one silently breaks the other (see `case-07`'s new DNS-firewall scenario) |
| 3000 | tcp | Grafana | Phase 3 — dashboard UI |
| 9090 | tcp | Prometheus | Phase 3 — metrics store + UI, and the endpoint `sre-node-1`'s cross-host checks query |
| 9100 | tcp | node_exporter (native systemd) | Phase 3 — self-monitoring this node |
| 3100 | tcp | Loki HTTP | Phase 4 — log store, written to by Alloy on both nodes |
| 9096 | tcp | Loki gRPC | **Found listening in Phase 9B's audit, not originally planned** — `logging/loki/config.yml`'s `grpc_listen_port`. Not used for real inter-node traffic in this single-instance Loki setup (no clustering), but it's a real, confirmed-open port and gets an explicit decision here rather than being silently forgotten: **see §3a below** |
| 12345 | tcp | Alloy UI/API | Phase 4 — **confirmed loopback-only** here too (native systemd, per `architecture/network-plan.md`). **No `ufw` allow rule needed**, same reasoning as `sre-node-1` |

**Not a listening port, but relevant to the `ufw` strategy (§4):** NTP (UDP 123,
**outbound only** — both nodes are chrony *clients*, never a server, so this needs
`ufw`'s default-allow-outgoing policy to cover it, never an inbound allow rule).

### 3a. Decision needed on Loki's gRPC port (9096) before Phase 9E writes any rule

Two honest options, **neither applied yet**:

1. **Allow it from `sre-node-1` only** (not from the wider network) — matches the
   principle of "allow only required lab traffic," in case a future phase adds real
   Loki clustering or a client that needs it.
2. **Don't allow it at all** (default-deny handles it) — since Phase 9B's audit
   confirmed nothing in this lab's current design actually uses it (single-instance
   Loki, `replication_factor: 1`, in-memory ring).

**This plan does not pick one yet** — it's flagged here as an explicit open question for
whoever executes Phase 9E to resolve deliberately (most likely option 2, unless a
concrete future need for Loki-to-Loki or client gRPC traffic emerges), rather than
silently defaulting to either "allow everything" or "block everything" without a
documented reason.

### 3b. Real technical risk: Docker manages its own `iptables` rules on `sre-node-1`

**Flagged now, before Phase 9E ever runs, because it's a well-known and real interaction,
not a hypothetical edge case.** `sre-node-1` runs three Docker Compose projects
(Phase 2/3/4). Docker's own daemon inserts its **own** `iptables` rules (in the
`DOCKER`, `DOCKER-USER`, and `DOCKER-ISOLATION-*` chains) to implement container
port publishing (the `ports:` mappings in each `docker-compose.yml`) — independently of,
and in a different `iptables` chain than, whatever `ufw` manages. This is a documented
behavior of Docker itself, not specific to this lab, but it directly matters here because
**`sudo ufw status` alone does not necessarily describe what's actually reachable on a
Docker host.** Two concrete ways this can go wrong:

- **A port `ufw` "denies" might still be reachable**, if Docker's own rules (which are
  processed at a different point in the `iptables` chain than `ufw`'s) already accept
  traffic to a published container port before `ufw`'s rules are ever evaluated. This is
  a widely-reported real-world Docker/UFW interaction, not unique to this lab.
- **A port `ufw` "allows" might still behave unexpectedly**, if Docker's own NAT/
  masquerading rules for a published port interact with `ufw`'s rule in a way that
  isn't obvious from `ufw status` output alone.

**What this means for Phase 9E, concretely:**

- **Do not rely on `sudo ufw status` alone** to decide whether `sre-node-1`'s Docker-
  published ports (`80`, `8404` — both published by the `sre-lb` container; `9100` is
  **not** Docker-published, it uses `network_mode: host`, so it's a more standard case)
  are actually exposed or blocked the way the rule set implies.
- **Verify with `ss -tulnp` on `sre-node-1` after `ufw` is enabled**, in addition to
  `ufw status` — confirming what's actually listening is a separate, necessary check,
  not a redundant one, precisely because Docker's rules live outside `ufw`'s own view.
- **Verify with real connectivity tests from the correct sources** (§5's step 7 already
  plans this; this section is why it's non-negotiable rather than a nice-to-have on a
  Docker host specifically):
  - Windows host → HAProxy (`:80`), and → Grafana/Prometheus/Loki on `sre-node-2` where
    applicable.
  - `sre-node-2` → `sre-node-1`'s `node_exporter` (`:9100`) and HAProxy stats/metrics
    (`:8404`) — the actual direction Prometheus's real scrape traffic travels.
  - Ansible, from `sre-node-2`, to `sre-node-1` over SSH (`:22`) — a distinct path from
    a plain `curl`, per `case-07`'s Scenario 6.
- **If `ufw` turns out not to control Docker-published port exposure the way this plan
  assumes** (i.e. a port `ufw` denies is still reachable, or vice versa), **the correct
  response is to document that honestly** — real evidence overrides the plan's
  assumption, per this project's standing rule — **not to force a risky manual
  `iptables`/`DOCKER-USER` workaround into this lab.** A hand-maintained `iptables` rule
  that fights Docker's own rule management is a well-known source of fragile,
  hard-to-explain firewall behavior, and directly conflicts with this project's
  "avoid over-engineering" and "keep it interview-explainable" principles. If this
  interaction actually blocks Phase 9E from achieving a clean, explainable result on
  `sre-node-1`, the honest options are: (a) document the real, observed Docker/`ufw`
  interaction as a known limitation and accept it, or (b) reconsider `ufw` for the
  Docker-hosted ports specifically and scope firewall enforcement to `sre-node-2` (which
  has no Docker) where the interaction doesn't apply — not silently hand-patching
  `iptables` rules underneath `ufw` and hoping the combination keeps working.

## 4. Safe `ufw` rule strategy

- **Default deny incoming, default allow outgoing.** `ufw`'s own well-known baseline
  (`ufw default deny incoming`, `ufw default allow outgoing`) — deny-by-default on
  inbound traffic is exactly what makes a firewall meaningful (only explicitly allowed
  ports answer), while allow-by-default on outbound traffic is what lets chrony reach
  public NTP pools, `apt`/`unattended-upgrades` reach package mirrors, and Alloy on
  `sre-node-1` push logs to Loki on `sre-node-2` — none of these need special outbound
  rules under this policy.
- **Allow SSH (22/tcp) first, before `ufw` is ever enabled.** This is the one rule that
  overrides every other consideration in this whole phase (carried over unchanged from
  `hardening/phase-09-plan.md` §6 and reinforced by `case-07`'s Scenario 1): running
  `ufw enable` with a default-deny incoming policy and no SSH allow rule already staged
  cuts off the only access path to a remote VM with no console, immediately and
  irreversibly from the network side.
- **Allow only the ports in §3's table** — nothing improvised at enable-time, no
  "allow everything, tighten later" starting position.
- **Both TCP and UDP for DNS (port 53).** Called out explicitly because it's the one
  service in this lab's whole port list that genuinely needs both protocols on the same
  port — allowing only UDP (the more commonly remembered one) would still leave `dig`'s
  TCP fallback and larger responses silently broken (see `case-07`'s new DNS scenario).
- **Apply to one node at a time.** `sre-node-1` first (lower blast radius — it's not the
  Ansible control node), fully verified, *then* `sre-node-2` — never both nodes' `ufw`
  enabled in the same work session without a verified checkpoint in between.
- **Keep the current SSH session open** for the entire duration of enabling `ufw` on a
  given node, and **open a brand-new SSH session to verify access** before the original
  session is ever closed — identical discipline to Phase 9C's SSH hardening rollout,
  applied here because the risk (accidental lockout) is the same shape, just triggered
  by a firewall rule instead of an `sshd_config` directive.
- **Run Phase 7's `health-check.sh` and Phase 8's `ansible-playbook validate-all.yml`
  before and after each node's `ufw` enablement** — not just once at the very end. A
  failure after `sre-node-1`'s firewall is enabled must be caught and rolled back before
  `sre-node-2` is ever touched, not discovered only after both nodes are done.

## 5. Exact future Phase 9E order (defined now, not run)

This is the literal command sequence Phase 9E will follow — written out in full now so
that phase can execute directly from this document without re-deriving the plan, but
**nothing below has been run as part of Phase 9D.**

1. **Pre-check with Phase 7:** `bash automation/scripts/health-check.sh` — confirm
   `ALL CHECKS PASSED` before touching anything.
2. **Pre-check with Phase 8:** `ansible-playbook -i ansible/inventory.ini
   ansible/playbooks/validate-all.yml` from `sre-node-2` — confirm `failed=0` on both
   hosts.
3. **Collect current listening ports** on both nodes (`ss -tulnp`) — a fresh snapshot
   immediately before any `ufw` rule is written, not reused from Phase 9B's now-slightly-
   older audit, in case anything has changed since.
4. **Prepare `ufw` rules for `sre-node-1` only** (write the exact `ufw allow` command
   list from §3's table — nothing enabled yet at this step).
5. **Enable `ufw` on `sre-node-1` only:**
   ```bash
   sudo ufw allow 22/tcp
   sudo ufw allow 80/tcp
   sudo ufw allow 8404/tcp
   sudo ufw allow 9100/tcp
   sudo ufw default deny incoming
   sudo ufw default allow outgoing
   sudo ufw enable
   ```
   (Order matters: the SSH allow rule is added — and, ideally, confirmed present via
   `sudo ufw status` — *before* `ufw enable` is ever run, not after.)
6. **Verify a brand-new SSH session** to `sre-node-1` from the Windows host, independent
   of any session already open, **before closing the original session.**
7. **Do not trust `sudo ufw status` alone on `sre-node-1` — it's a Docker host (§3b).**
   Verify real exposure and connectivity from every angle that actually matters, not
   just one:
   - `ss -tulnp` on `sre-node-1` itself, cross-checked against `ufw status` and against
     the expected-port table in §3 — confirming what's *actually listening*, since
     Docker's own `iptables` rules for published container ports (`:80`, `:8404`) live
     outside `ufw`'s view and can make `ufw status` alone misleading on this specific
     node.
   - **Windows host → `sre-node-1`:** `curl` to HAProxy (`:80`) and the stats/metrics
     port (`:8404`).
   - **`sre-node-2` → `sre-node-1`:** `curl` to `node_exporter` (`:9100`) and HAProxy's
     metrics (`:8404`) — this is the actual direction Prometheus's real scrape traffic
     travels, distinct from the Windows host's point of view (`case-07` Scenario 5).
   - **Ansible, from `sre-node-2`, to `sre-node-1` over SSH** — `ansible sre-node-1 -m
     ping`, not just a plain `curl`, since Ansible's connection is a distinct path
     `case-07`'s Scenario 6 covers separately.
   - **If any of these disagree with what `ufw status` implies** (e.g. a port `ufw`
     shows as not explicitly allowed is still reachable, because of a Docker rule),
     **document the real, observed behavior honestly in `firewall-rollout-summary.md`
     rather than reaching for a manual `iptables`/`DOCKER-USER` rule to force it to match
     the plan** — see §3b for the full reasoning.
8. **Run Phase 7's `health-check.sh` and Phase 8's `validate-all.yml` again**, from
   scratch, after `sre-node-1`'s `ufw` is enabled — confirm identical, all-clear results
   before proceeding.
9. **Only then repeat steps 4–8 for `sre-node-2`**, using its own port list from §3
   (including both `53/tcp` and `53/udp`, and the still-open decision on `9096/tcp` from
   §3a) — never started until `sre-node-1` is fully confirmed healthy and stable.
   Note: `sre-node-2` has no Docker installed (per the Phase 3 placement decision), so
   §3b's Docker/`ufw` interaction risk is specific to `sre-node-1` and does not apply
   here — `sudo ufw status` alone is expected to be a reliable, sufficient check on
   `sre-node-2`.

## 6. Rollback plan

- **Keep the old SSH session open, always**, for as long as any verification from step 6
  or 7 above hasn't yet succeeded — this is the single most important rule in this
  entire phase, repeated deliberately from `hardening/phase-09-plan.md` §6 and
  `case-07`'s Scenario 1, because it's the one rule whose violation is the least
  recoverable mistake possible in this whole project.
- **If the new SSH session fails:** run `sudo ufw disable` **from the still-open old
  session** immediately — this fully reverts to no enforcement at all, the fastest
  possible safe state, rather than trying to debug a specific rule while access might be
  at risk.
- **If a service check fails (HAProxy/node_exporter/Prometheus/Loki/Grafana/DNS/
  Ansible) but SSH itself is still reachable:** the fix is more targeted — add the
  specific missing `ufw allow` rule for that service's port and protocol, then re-run the
  service check; if the cause isn't immediately obvious, `sudo ufw disable` is still the
  safe fallback rather than leaving a partially-broken firewall in place while debugging.
- **If `ufw` on `sre-node-1` doesn't control Docker-published port exposure the way this
  plan expects (§3b)** — e.g. a port `ufw status` shows as denied is still reachable, or
  a rule that should work doesn't, because Docker's own `iptables` rules interact with
  `ufw` in a way this plan didn't fully anticipate — **the rollback here is to document
  the real, observed behavior honestly, not to hand-write an `iptables`/`DOCKER-USER`
  rule to force the outcome the plan assumed.** A manual rule fighting Docker's own rule
  management is itself a new, harder-to-explain risk, and directly conflicts with this
  project's "avoid over-engineering" principle. If the mismatch is severe enough to
  matter, the safe fallback is still `sudo ufw disable` on that node while the finding is
  written up, not an improvised `iptables` patch layered on top of an already-uncertain
  situation.
- **Document every rollback actually used, with real command output** — same standing
  rule as every other phase; a rollback is itself real evidence, not something to skip
  recording just because it means the change didn't go perfectly the first time.
- **Never close the old SSH session until every check in that node's step 6–8 has
  passed** — restated once more because it is worth restating; this is the actual
  mechanism that makes every other rollback step possible.

## 7. Evidence files for future implementation — save under `screenshots/phase-09/`

| File | Produced by (Phase 9E) |
|---|---|
| `firewall-plan.md` | A copy or reference of this planning document at the time Phase 9E executes (so the evidence trail shows exactly what plan was followed) |
| `ufw-rules-planned.txt` | The exact `ufw allow`/`default` command list actually intended to run, written out before execution, per node |
| `pre-firewall-health-check.txt` | Step 1 — `automation/scripts/health-check.sh`, before touching either node |
| `pre-firewall-ansible-validate.txt` | Step 2 — `ansible-playbook validate-all.yml`, before touching either node |
| `ufw-node1-status.txt` | `sudo ufw status verbose` **and** `ss -tulnp` on `sre-node-1`, after enabling — both together, not `ufw status` alone, per §3b's Docker/`ufw` interaction risk, plus the real connectivity test results from the Windows host, `sre-node-2`, and Ansible |
| `ufw-node2-status.txt` | `sudo ufw status verbose` on `sre-node-2`, after enabling (no Docker on this node, so `ufw status` alone is expected sufficient here — see §3b) |
| `post-firewall-health-check.txt` | `automation/scripts/health-check.sh`, after both nodes are done |
| `post-firewall-ansible-validate.txt` | `ansible-playbook validate-all.yml`, after both nodes are done |
| `firewall-rollout-summary.md` | Written by hand after Phase 9E, summarizing what was enabled, what (if anything) needed a rollback, and the final confirmed ruleset on both nodes |

## 8. Troubleshooting case updated

See `troubleshooting/case-07-hardening-lockout-or-service-breakage.md`, which already
had firewall-related scenarios drafted in Phase 9A (SSH lockout, firewall blocks a
service, wrong port allowed, DNS blocked, Prometheus/Loki/Grafana inaccessible) — this
round adds concrete detail specific to Phase 9E's actual planned rollout: DNS blocked
because only one of TCP/UDP 53 was allowed, Prometheus unable to scrape `node_exporter`
across hosts specifically (not just "a service is unreachable" generically), Ansible
losing connectivity to a managed node, and a rule accidentally applied to the wrong node.

## 9. For a beginner: firewall concepts (Vietnamese)

### Tường lửa (firewall) là gì?

Tường lửa là một "người gác cổng" cho mạng máy tính — nó đứng giữa máy chủ và phần còn
lại của mạng, quyết định traffic (lưu lượng mạng) nào được phép đi vào/đi ra. Không có
tường lửa, mọi cổng đang mở trên máy đều trả lời bất kỳ ai gõ cửa. Có tường lửa, chỉ
những cổng được phép rõ ràng mới trả lời — mọi thứ khác bị chặn ngay từ đầu, dù dịch vụ
đó có đang chạy hay không.

### "Default deny incoming" nghĩa là gì?

"Default deny incoming" (mặc định từ chối traffic đi vào) nghĩa là: trừ khi có 1 luật rõ
ràng nói "cho phép cổng X", mọi kết nối từ bên ngoài đến đều bị chặn theo mặc định. Đây
là kiểu tường lửa "an toàn trước, cho phép sau" — ngược với việc mặc định cho phép hết rồi
mới chặn từng cái, vốn rất dễ bỏ sót.

### Khác nhau giữa "incoming" và "outgoing"?

- **Incoming (đi vào):** traffic đến từ bên ngoài, gõ cửa máy chủ này — ví dụ trình duyệt
  ở máy Windows gửi request tới Grafana trên `sre-node-2`.
- **Outgoing (đi ra):** traffic từ chính máy chủ này gửi đi nơi khác — ví dụ `chrony` trên
  `sre-node-2` tự kết nối ra ngoài để đồng bộ giờ với máy chủ NTP công cộng.

Kế hoạch này mặc định **chặn hết incoming trừ khi cho phép rõ ràng**, nhưng **cho phép
hết outgoing** — vì các dịch vụ trong lab này (chrony, apt update, Alloy đẩy log sang
Loki) đều là bên chủ động "gọi ra ngoài", không cần luật đặc biệt nào cho chiều đó.

### Vì sao DNS cần cả TCP và UDP ở cùng cổng 53?

Hầu hết truy vấn DNS (ví dụ tra `sre-lb.lab` ra IP) dùng UDP vì nhanh, gói tin nhỏ. Nhưng
khi câu trả lời quá lớn để vừa 1 gói UDP, DNS tự động chuyển sang dùng TCP. Nếu tường lửa
chỉ cho phép UDP mà quên TCP, những truy vấn nhỏ vẫn chạy bình thường — khiến người quản
trị tưởng DNS hoạt động tốt — nhưng truy vấn lớn sẽ âm thầm thất bại, rất khó phát hiện
nếu không kiểm tra kỹ. Đây là lý do kế hoạch này ghi rõ "cả 2 protocol, không chỉ 1."

### Vì sao phải cho phép SSH trước khi bật tường lửa?

Vì tường lửa mặc định chặn hết incoming — nếu bật tường lửa mà chưa có luật cho phép cổng
22 (SSH), thì ngay khoảnh khắc đó, kết nối SSH hiện tại có thể vẫn còn (nếu đã kết nối từ
trước) nhưng **không kết nối SSH mới nào có thể vào được nữa**. Với 1 lab không có màn
hình cắm trực tiếp vào máy ảo, đó có thể là mất quyền truy cập vĩnh viễn qua mạng. Vì vậy
luật cho phép cổng 22 luôn phải được thêm và xác nhận **trước khi** chạy lệnh bật tường
lửa, không phải sau.

### Vì sao phải áp dụng tường lửa từng máy một, không làm cả 2 cùng lúc?

Vì nếu làm cả 2 máy cùng lúc và có sai sót, sẽ không rõ ràng ngay máy nào gây ra vấn đề,
và rủi ro mất quyền truy cập nhân đôi cùng lúc. Làm từng máy một, xác minh kỹ (phiên SSH
mới, kiểm tra dịch vụ, chạy lại health-check) trước khi đụng đến máy thứ hai, nghĩa là nếu
có gì sai, chỉ 1 máy bị ảnh hưởng và cách khắc phục (rollback) luôn rõ ràng, dễ thực hiện.

### Phase 9D/9E giúp gì khi phỏng vấn?

"Tôi không chỉ biết cấu hình UFW — tôi hiểu vì sao thứ tự thao tác quan trọng hơn cả câu
lệnh: phải cho phép SSH trước khi bật tường lửa, phải giữ 1 phiên SSH đang mở làm lưới an
toàn, phải làm từng máy một thay vì cả 2 cùng lúc, và phải có sẵn kế hoạch rollback cụ thể
trước khi bắt đầu, không phải nghĩ ra khi sự cố đã xảy ra. Đó là cách một SRE thực tế tiếp
cận một thay đổi có rủi ro cao trên hệ thống không có màn hình console."
