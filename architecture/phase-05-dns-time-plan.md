# Phase 5 Plan — Internal DNS + Time Synchronization

Status: **Phase 5A (planning) — design only.** Nothing here has been installed, deployed,
or run. No `sudo` has been used. `/etc/hosts`, DNS config, `systemd-timesyncd`, `chrony`,
Prometheus, Loki, Alloy, Grafana, and HAProxy are **all untouched** by this plan — Phase
2/3/4 stacks keep running exactly as they are. Anything below is a plan for Phase 5B, not
something already applied.

## 1. Why DNS matters in this lab

- **Avoid hardcoding IPs everywhere.** Right now `docker/haproxy/haproxy.cfg`,
  `prometheus.yml`, and Alloy's `loki.write` config all reference raw IPs
  (`192.168.56.11`, `192.168.56.12`). Every one of those is a place an IP typo or a future
  re-IP would silently break something.
- **Easier-to-remember service URLs.** `curl http://grafana.lab:3000` reads as "the
  Grafana dashboard" the moment you see it; `curl http://192.168.56.12:3000` requires
  remembering which of two nearly-identical IPs hosts which service.
- **Easier-to-read configs.** A scrape target list or Alloy pipeline that says
  `sre-lb.lab`, `prometheus.lab` documents itself; a list of bare IPs doesn't tell you
  anything about what's actually running there without cross-referencing
  `network-plan.md`.
- **Prepares for future scaling.** If a `sre-node-3` were ever added, every config that
  references nodes by IP would need editing. With DNS, only the DNS server's records
  change — every other config that already refers to a name keeps working.

## 2. Why time synchronization matters

- **Logs, metrics, dashboards, alerts, and incident timelines all depend on accurate,
  *agreed-upon* timestamps.** Phase 4 already proved cross-host correlation works — a
  real HAProxy log line from `sre-node-1` was matched, by timestamp, to a metric/log
  event context involving `sre-node-2`. That technique silently breaks if the two VMs'
  clocks drift apart: a log line's timestamp on `sre-node-1` would no longer line up with
  what Loki/Prometheus on `sre-node-2` think "the same moment" was.
- **Clock drift makes RCA confusing, not just cosmetically wrong.** If `sre-node-1` is 90
  seconds ahead of `sre-node-2`, an investigator reading "HAProxy logged a 503 at
  10:00:00" and "Prometheus saw the target go down at 10:01:15" might wrongly conclude the
  outage was detected *after* a 75-second delay, when really both events happened at the
  same real-world instant — the clocks just disagreed.
- **This lab already has a concrete reason to worry about drift.** The VMs were found
  powered off at the start of Phase 4B and had to be restarted — VM suspend/power-off is
  one of the most common real-world causes of clock drift, since a stopped VM's clock
  doesn't advance while the host does something else. This isn't a hypothetical risk for
  this specific lab; it already happened once.

## 3. DNS options — brief comparison

| | `/etc/hosts` only (current) | `dnsmasq` | `bind9` |
|---|---|---|---|
| What it is | Static per-host file, manually duplicated | Lightweight DNS (+ optional DHCP) forwarder/server | Full-featured enterprise DNS server |
| Setup complexity | None (already done, Phase 1) | Low — one config file, few directives | High — zone files, more moving parts than this lab needs |
| Scales to a 3rd node | No — must hand-edit every host's `/etc/hosts` | Yes — add one line to one config, on one node | Yes, but with more ceremony (zone file edits, serial bumps) |
| Resource footprint | None | Very light | Heavier — more features than needed means more surface area |
| Matches "avoid over-engineering" | N/A (already exists) | Yes | No — DNSSEC, zone transfers, etc. are all irrelevant here |
| Counts as "real DNS" for the JD/interview story | No — it's explicitly the *pre-DNS* bootstrap technique (see Phase 1 DECISIONS.md) | Yes | Yes |

**Recommendation: `dnsmasq`.** It's the simplest option that still counts as a real,
running DNS server (not just a static file) — which is what Phase 5 is supposed to add.
`bind9` is a legitimate alternative but its zone-file model and feature set (DNSSEC, zone
transfers, split-horizon, etc.) are built for problems this 2-node lab doesn't have; using
it here would mean explaining machinery that adds no real value, which conflicts with
this project's own "keep it simple and explainable" guardrail. `/etc/hosts` stays as a
*fallback*, not because it's removed, but because DNS resolution failing over to it is
itself a useful, realistic failure mode to be aware of (see §9, Symptom B).

## 4. Time sync options — brief comparison

| | `systemd-timesyncd` | `chrony` |
|---|---|---|
| What it is | Built-in, minimal SNTP client (Ubuntu default) | Full NTP implementation (client + optional server) |
| Already present | Likely yes, enabled by default on Ubuntu 22.04 | Not installed yet |
| Precision / drift handling | Adequate for basic use; simpler algorithm | Better at re-converging quickly after a gap (e.g. VM suspend/resume) — directly relevant given this lab's actual VM power-off incident |
| Can serve time to other hosts | No — client only | Yes, if ever needed (not required for this plan) |
| Common in SRE job postings | Rarely named explicitly | Frequently named explicitly ("NTP/chrony") |

**Recommendation: `chrony`, on both nodes.** It's the tool most commonly named in
SRE/infrastructure job postings for this exact responsibility, it handles the "clock
resumes after being stopped" scenario better than `timesyncd`
(relevant given this lab's real VM power-off history), and it's still a single, simple
package install with a short config file — not over-engineering. Both nodes will sync
independently to public NTP pool servers over the NAT adapter (already confirmed working
since Phase 1's `curl https://ubuntu.com` test) — no internal NTP server dependency is
needed, since internet access already exists and is proven reliable in this lab.

## 5. Proposed DNS names

| Name | Resolves to | Matches |
|---|---|---|
| `sre-node-1.lab` | `192.168.56.11` | Existing `/etc/hosts` entry (Phase 1) |
| `sre-node-2.lab` | `192.168.56.12` | Existing `/etc/hosts` entry (Phase 1) |
| `sre-lb.lab` | `192.168.56.11` | HAProxy's public-facing name — same IP as `sre-node-1.lab`, different name for a different *role* (the load balancer, not "the machine") |
| `prometheus.lab` | `192.168.56.12` | Prometheus UI (`:9090`) |
| `grafana.lab` | `192.168.56.12` | Grafana UI (`:3000`) |
| `loki.lab` | `192.168.56.12` | Loki API (`:3100`) |

All six are `A` records in one small zone file on the `dnsmasq` instance — no subdomains,
no wildcards, no TTL tuning needed for a lab this size.

## 6. Where DNS should run

**`sre-node-2`.** This matches the service placement decided all the way back in Phase 1
(`sre-node-2` = "core/observability + control node," with port `53` already reserved for
DNS in `network-plan.md`'s port table since before any VM existed). It also keeps
`sre-node-1` purely an edge/application node — consistent with every phase so far, where
`sre-node-1` only ever gained things needed to *serve* traffic (HAProxy, apps,
`node_exporter`, Alloy), while `sre-node-2` accumulated the "core services" (Prometheus,
Grafana, Loki, and now DNS).

**Known technical detail to handle carefully in Phase 5B, not resolved by this planning
pass:** Ubuntu's default `systemd-resolved` already binds a stub resolver on
`127.0.0.53:53` (visible in this lab's own Phase 1 evidence,
`screenshots/phase-01/sre-node-2-network.txt`). `dnsmasq` must be configured to bind
specifically to `sre-node-2`'s host-only interface (`192.168.56.12`), not a wildcard
address, so it doesn't collide with `systemd-resolved`'s existing loopback listener. This
is flagged here so it's a conscious Phase 5B config decision, not a surprise "port already
in use" error.

### 6a. `dnsmasq` must also resolve everything that *isn't* `.lab` — and must not loop

Once both nodes point their resolver at `192.168.56.12`, **every** DNS query from either
node goes through `dnsmasq` — not just the 6 `.lab` names. That includes ordinary
internet domains this lab already depends on: `ubuntu.com` (verified reachable since
Phase 1), `github.com`, and `apt.grafana.com` (the repo Phase 3/4 installed `prometheus`/
`grafana`/`loki`/`alloy` from). If `dnsmasq` only knew about the 6 `.lab` records and
nothing else, every `apt update`/`apt install` and every external `curl` would break the
moment the resolver switch happens — a real regression, not a hypothetical one.

So the plan for Phase 5B is:
- `dnsmasq` answers the 6 `.lab` names **authoritatively**, from its own local
  hosts/records file (§5).
- For everything else, `dnsmasq` **forwards** the query to a real upstream resolver (a
  public resolver such as `8.8.8.8`/`1.1.1.1`, or whatever DNS server is reachable over
  the NAT adapter already proven to work since Phase 1) — configured via `dnsmasq`'s own
  `server=` directive.
- **This upstream must not be `127.0.0.53` (systemd-resolved's local stub) once
  `systemd-resolved` itself has been reconfigured to use `dnsmasq` as its DNS server.**
  Doing so creates a forwarding loop: `systemd-resolved` (configured to ask `dnsmasq` at
  `192.168.56.12`) → asks `dnsmasq` → `dnsmasq` forwards to `127.0.0.53` (the local
  `systemd-resolved` stub) → that stub, per its own `resolved.conf`, forwards back to
  `dnsmasq` at `192.168.56.12` → repeats indefinitely, or times out and fails outright.
  This is the specific failure mode to design around now, before either config is
  written, rather than discover it as a mysterious "everything is slow/broken" symptom in
  Phase 5B.
- Concretely: `dnsmasq`'s `server=` line points at a real external resolver reachable
  independently of `systemd-resolved`, never at `127.0.0.53` or at `dnsmasq`'s own
  address.

**Phase 5B must verify both halves, not just the `.lab` half** — a passing `dig
sre-lb.lab` proves nothing about whether `apt`/external `curl` still work:
```bash
dig sre-lb.lab           # internal — answered by dnsmasq itself
dig grafana.lab          # internal — answered by dnsmasq itself
dig ubuntu.com           # external — must be forwarded upstream correctly, not looped
curl https://ubuntu.com  # confirms the resolution above translates into a real, working
                         # connection, not just a DNS answer
```

## 7. Configs that will be updated in Phase 5B

| Config | Change | Required or optional? |
|---|---|---|
| Local resolver on `sre-node-1` and `sre-node-2` (`systemd-resolved`, likely via an `/etc/systemd/resolved.conf.d/` drop-in pointing `DNS=192.168.56.12`) | Point both nodes at the new `dnsmasq` for `.lab` resolution | **Required** — without this, nothing can actually use the new DNS names |
| Prometheus scrape targets (`prometheus.yml` on `sre-node-2`) | Optionally switch `192.168.56.11:9100`/`:8404` to `sre-node-1.lab:9100`/`sre-lb.lab:8404` | **Optional** — current IP-based targets already work and are stable (static IPs); switching is a readability/interview-story improvement, not a functional requirement. Any change here means a Prometheus reload, so it's worth doing deliberately, not casually. |
| Alloy's `loki.write` endpoint on `sre-node-1` (`logging/alloy/sre-node-1-config.alloy`) | Optionally switch `http://192.168.56.12:3100/...` to `http://loki.lab:3100/...` | **Optional**, same reasoning as above — and the same "config change needs a real restart, already learned the hard way in Phase 3/4" caveat applies. |
| Windows host resolver (optional convenience) | Either add the 6 names to the Windows hosts file (`C:\Windows\System32\drivers\etc\hosts`) or point the Windows host's network adapter DNS at `192.168.56.12` | **Optional** — only useful so a human on the Windows host can type `http://grafana.lab` in a browser instead of an IP. Not required for the lab's own internal operation (node-to-node DNS is the actual Phase 5 requirement). The hosts-file route is simpler and lower-risk than changing the adapter's DNS server. |

None of these are applied in this planning pass — §7 exists so Phase 5B has a checklist,
not so any of it happens now.

## 8. Evidence to collect (Phase 5B) — save under `screenshots/phase-05/`

| File | Captures |
|---|---|
| `dns-resolution.txt` | `dig`/`nslookup` for all 6 `.lab` names **and** at least one external domain (`dig ubuntu.com`), run from both nodes — confirms internal names resolve correctly *and* external resolution still works through `dnsmasq`'s upstream forwarding (§6a), not just the `.lab` half |
| `service-url-curl.txt` | Real `curl` calls using the new hostnames instead of IPs (e.g. `curl http://sre-lb.lab/`, `curl http://grafana.lab:3000/api/health`, `curl http://prometheus.lab:9090/-/healthy`, `curl http://loki.lab:3100/ready`), **plus** `curl https://ubuntu.com` to confirm external HTTPS still works end-to-end through `dnsmasq`'s upstream forwarding, not just that `dig ubuntu.com` returns an answer |
| `prometheus-targets-after-dns.txt` | `/api/v1/targets` still showing all 4 jobs `up` after DNS exists — confirms introducing DNS didn't break existing IP-based scraping (whether or not scrape config itself was switched to hostnames) |
| `loki-query-after-dns.txt` | A real LogQL query against Loki, run using `loki.lab` (if the datasource/target was switched) or at minimum confirming `loki.lab` resolves and `curl`s successfully alongside the existing IP-based query path |
| `time-sync-status.txt` | `chronyc tracking` and `chronyc sources` on both nodes — real sync status, offset, and which NTP servers are being used |
| `final-health-check-phase05.txt` | Confirms Phase 2 (`sre-lb`/`sre-app1`/`sre-app2`), Phase 3 (Prometheus/Grafana/`node_exporter`, all scrape targets), and Phase 4 (Loki/Alloy) are all still healthy after Phase 5B |

## 9. Troubleshooting cases to prepare (see `troubleshooting/case-04-dns-time-sync-issues.md`)

1. **DNS name does not resolve** — `dnsmasq` not running, resolver not pointed at
   `sre-node-2`, or a firewall/binding issue on port 53.
2. **DNS resolves to the wrong IP** — most likely cause in *this specific lab*: the
   existing `/etc/hosts` entries from Phase 1 (`sre-node-1`/`sre-node-2`, no `.lab` suffix
   though, so a direct collision is unlikely, but worth checking) — by default Ubuntu's
   `nsswitch.conf` checks `files` (i.e. `/etc/hosts`) *before* `dns`, so a stale or
   conflicting `/etc/hosts` entry would silently win over a correct DNS answer.
3. **Service reachable by IP but not by DNS name** — isolates whether the problem is at
   the DNS layer or the service layer, same triage-by-layer discipline as cases 1–3.
4. **Time sync not active, or drift suspected** — `chronyd` not running, outbound UDP 123
   blocked, or `chronyc tracking` showing a large offset/"not synchronised" — directly
   relevant given this lab's real VM-suspend history.

## 10. Scope discipline — what this phase deliberately does NOT include

- No Kubernetes, no service mesh, no Consul — a 2-node lab has no service-discovery
  problem that needs anything beyond a small DNS zone.
- No DNSSEC, no split-horizon DNS, no secondary/replica DNS server — single `dnsmasq`
  instance on `sre-node-2` is sufficient; a second DNS server would be redundancy this lab
  doesn't need to demonstrate.
- No NTP server hierarchy/stratum design — both nodes sync independently to public pool
  servers; no internal stratum-1/stratum-2 relationship is being built.

## 11. For a beginner: DNS and time sync, in plain terms (Vietnamese)

### DNS là gì?

DNS (Domain Name System) giống như một **danh bạ điện thoại**: bạn nhớ **tên** người
("Grafana dashboard"), còn máy tính cần **địa chỉ IP** ("192.168.56.12") để thực sự kết
nối. DNS là "cuốn danh bạ" tra tên ra địa chỉ giúp bạn, để bạn không phải nhớ dãy số IP
của từng service.

### NTP / đồng bộ giờ là gì?

NTP (Network Time Protocol) là giao thức giúp nhiều máy tính **đồng ý với nhau về giờ hiện
tại**, bằng cách mỗi máy định kỳ hỏi một máy chủ giờ chuẩn (NTP server) trên Internet:
"bây giờ là mấy giờ?", rồi tự điều chỉnh đồng hồ của mình cho khớp. `chrony` là phần mềm
làm việc đó trên Linux.

### Khác biệt giữa IP và hostname?

- **IP** (`192.168.56.12`) là địa chỉ thật, máy tính dùng để định tuyến gói tin — giống số
  nhà chính xác.
- **Hostname** (`grafana.lab`) là **tên dễ nhớ** con người đặt ra, phải được "dịch" sang
  IP thông qua DNS trước khi máy tính thực sự dùng được. Không có DNS, hostname chỉ là một
  chuỗi chữ vô nghĩa với máy tính.

### Request thay đổi thế nào từ `curl http://192.168.56.11` sang `curl http://sre-lb.lab`?

```
Trước (Phase 1-4, dùng /etc/hosts hoặc IP thẳng):
  curl http://192.168.56.11
       │
       ▼
  Máy tính gửi thẳng gói tin tới 192.168.56.11 — không cần tra cứu gì thêm

Sau (Phase 5, dùng DNS):
  curl http://sre-lb.lab
       │
       ▼
  Máy tính hỏi DNS resolver (đã cấu hình trỏ về dnsmasq trên sre-node-2):
  "sre-lb.lab" ứng với IP nào?
       │
       ▼
  dnsmasq trả lời: 192.168.56.11
       │
       ▼
  Máy tính GIỜ MỚI gửi gói tin thật tới 192.168.56.11 — thêm 1 bước tra cứu,
  nhưng đổi lại, nếu IP của sre-lb thay đổi sau này, bạn chỉ cần sửa 1 chỗ
  (bản ghi DNS), không phải sửa lại mọi nơi từng gõ IP đó.
```

### Giờ sai (time drift) phá hỏng điều tra sự cố (RCA) như thế nào?

Nếu đồng hồ của `sre-node-1` và `sre-node-2` lệch nhau (ví dụ lệch 90 giây), khi bạn ghép
log của HAProxy (ghi trên node-1) với metric của Prometheus (ghi trên node-2) để tìm hiểu
"chuyện gì xảy ra trước, chuyện gì xảy ra sau," bạn sẽ thấy một trình tự **sai lệch** so
với thực tế — dù hai sự kiện đó thực ra xảy ra cùng lúc. Đây chính là lý do đồng bộ giờ là
nền tảng bắt buộc cho bất kỳ hệ thống nào cần ghép log/metric từ nhiều máy để điều tra sự
cố — nếu không đồng bộ, bạn đang điều tra dựa trên một dòng thời gian không có thật.
