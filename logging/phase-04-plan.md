# Phase 4 Plan — Centralized Logging: Loki + Grafana Alloy

Status: **Phase 4A (planning) — design only.** Nothing here has been installed, deployed,
or run. No `sudo` has been used. The existing Phase 2 stack (`sre-lb`/`sre-app1`/`sre-app2`
on `sre-node-1`) and Phase 3 stack (Prometheus/Grafana/`node_exporter` on both nodes) are
**not** touched by this plan — logging is purely additive. Any config shown below marked
"EXAMPLE" is a plan/reference for Phase 4B, not something that has been applied.

## 1. Log agent choice: why not Promtail

**Promtail is explicitly excluded as the baseline log agent because it is EOL as of
2026.** Grafana Labs has been steering all new log-collection work toward **Grafana
Alloy** — a single unified telemetry collector (logs, metrics, traces) that replaces
Promtail, the old Grafana Agent, and pieces of OpenTelemetry Collector functionality.
Shipping a portfolio project around a tool that is past end-of-life is a weak interview
position ("why did you pick a deprecated tool?") — Alloy is the currently-supported,
officially-recommended path, so that's what this plan uses.

## 2. Loki + Alloy vs ELK/EFK — brief comparison

| | **Loki + Grafana Alloy** | **ELK/EFK (Elasticsearch + Logstash/Filebeat + Kibana)** |
|---|---|---|
| Resource footprint | Light — Loki indexes only labels, not full text; single small binary | Heavy — Elasticsearch and Logstash are both JVM processes, commonly need 2GB+ heap each even in small setups |
| Fits "disk space is limited" constraint | Yes — filesystem storage, label-only indexing keeps disk/index size small | Risky — Elasticsearch's full-text inverted index grows fast, easy to exhaust a constrained lab disk |
| Reuses what's already running | Yes — same Grafana instance from Phase 3 gets a second datasource; same login, same UI | No — Kibana is a separate UI/tool to install, run, and learn on top of what's already deployed |
| Query power | LogQL — label-based filtering + in-line text/pattern matching; less powerful than full-text search | Full inverted-index search (Elasticsearch DSL) — more powerful, but overkill for this lab's log volume |
| Current support status | Actively developed (Alloy is Grafana Labs' current focus) | Actively developed, but Filebeat/Logstash agent choice doesn't have Promtail's EOL problem either way |

**Recommendation: Loki + Grafana Alloy.** It reuses the Grafana instance already deployed
in Phase 3 (no new UI to run or explain), fits the disk-space constraint far better than
running a JVM-based search cluster, and uses the currently-supported log agent instead of
the deprecated one. ELK would be reconsidered only if a future need for heavy full-text
search across large log volumes outweighs this lab's resource limits (see DECISIONS.md).

## 3. Where things run

Following the same "reuse what's already there per node" philosophy established in Phase 3:

| Component | Node | How | Why |
|---|---|---|---|
| **Loki** | `sre-node-2` | **Native systemd** (`loki` package via the Grafana apt repo already added in Phase 3 for Grafana itself — `apt.grafana.com`) | `sre-node-2` has no Docker and Phase 3 deliberately kept it that way; the Grafana apt repo is already trusted/configured on this host, so adding `loki` there is zero new footprint (no new repo, no new daemon type). |
| **Alloy** | `sre-node-2` | **Native systemd** (`alloy` package, same apt repo) | Collects `sre-node-2`'s own system journal + Prometheus/Grafana/`node_exporter` service logs, ships to Loki over `localhost` (no network hop, same host). |
| **Alloy** | `sre-node-1` | **Docker container** (`grafana/alloy` image), in its own separate Compose project (`~/sre-lab/phase-04/`, independent of `~/sre-lab/phase-02/` and `~/sre-lab/phase-03/`) | `sre-node-1` already has Docker (from Phase 2); reusing it for one more container matches how `node_exporter` was added in Phase 3, rather than introducing apt/systemd tooling on a node that's been Docker-first so far. Ships logs to Loki across the host-only network (`192.168.56.11` → `192.168.56.12:3100`). |

This means **two Alloy instances**, one per node, both shipping to the **one** Loki on
`sre-node-2` — deliberately not centralizing collection through a single agent, since each
node has different log sources reachable only locally on that node.

### 3a. Required mounts for Alloy's Docker container (`sre-node-1`)

For Alloy running **in Docker** on `sre-node-1` to collect Docker container logs at all,
its `docker-compose.yml` must mount:

- **`/var/run/docker.sock:/var/run/docker.sock:ro`** — **required**. This is how Alloy's
  `discovery.docker` component finds running containers and how `loki.source.docker`
  reads their log streams. Without this mount, Alloy sees no containers at all — this is
  the single most important line in the whole Phase 4B Docker setup, and its absence is
  the first thing to check in `case-03`'s Symptom C.
- **`/var/lib/docker/containers:/var/lib/docker/containers:ro`** — **optional**, only
  needed if falling back to reading Docker's raw JSON log files directly from disk instead
  of going through `loki.source.docker`'s socket-based tailing. The socket-based approach
  (mount above) is the primary plan; this second mount is noted here only in case the
  socket approach proves insufficient in Phase 4B, not something both are needed together.

## 4. Log sources — Docker container logs are the sre-node-1 baseline; journal there is optional

**Priority on `sre-node-1` is Docker container logs from `sre-lb`, `sre-app1`, and
`sre-app2`.** That's the concrete, high-value baseline this phase needs: it's what lets
Grafana show a real HAProxy/app log line, which is the evidence Phase 4B's definition of
done actually requires.

Collecting `sre-node-1`'s **system journal from inside the Dockerized Alloy** is
**optional, not baseline**, and only attempted if the required journal mount/config is
clearly defined and working — reading `/var/log/journal` from inside a container has
permission/group-membership caveats (the container's process needs access to the host's
`systemd-journal` group or equivalent) that aren't resolved by this planning pass. If that
turns out to be fiddly in Phase 4B, it's fully acceptable to ship **only** Docker container
logs from `sre-node-1` and skip its journal — the plan does not depend on both.

| Node | Source | Collected via | Priority |
|---|---|---|---|
| `sre-node-1` | Docker container logs: `sre-lb`, `sre-app1`, `sre-app2` | Alloy's Docker log discovery, via the Docker socket (`/var/run/docker.sock:ro`, see §3a) | **Baseline — required** |
| `sre-node-1` | System journal (sshd, systemd units, kernel) | Alloy's journal-reading component, reading `/var/log/journal` (mounted read-only into the Alloy container) | **Optional** — only if the journal mount/permissions are clearly working; not required for Phase 4B's definition of done |
| `sre-node-2` | System journal (sshd, systemd units, kernel) | Native Alloy reading the host's journal directly (no mount needed — it's not containerized, so none of the sre-node-1 caveats above apply here) | Baseline (native Alloy has no container permission boundary to work around) |
| `sre-node-2` | `prometheus.service`, `grafana-server.service`, `prometheus-node-exporter.service` logs | Same journal source as above — these are systemd units, so their logs already flow through journald; no separate configuration needed beyond reading the journal, **if practical** (see caveat below) | Baseline (free, comes with the journal source above) |

**Caveat on Prometheus/Grafana/node_exporter service logs:** since they're ordinary
systemd services, `journalctl -u prometheus` etc. already works today — collecting them
via Alloy is "practical" in the sense that no extra work is needed beyond the journal
source already being configured for `sre-node-2`. Whether they produce anything
interesting to look at is a separate question (these services are quiet when healthy) —
they're included because it's free, not because heavy analysis is expected from them.

## 5. Ports

| Service | Node | Port | Notes |
|---|---|---|---|
| Loki | `sre-node-2` | `3100` | Matches the reservation already sitting in `architecture/network-plan.md`'s port table since Phase 1 — no new port to add. |
| Alloy UI/API | `sre-node-1` (Docker) | `12345` | Alloy's built-in status UI (component health, pipeline graph). Not required to be reachable from the whole lab network — plan is to keep it loopback-only on the VM and check it via SSH (`curl localhost:12345/...`), not published across hosts. |
| Alloy UI/API | `sre-node-2` (native) | `12345` | Same purpose, local-only. |
| Grafana | `sre-node-2` | `3000` | Unchanged from Phase 3 — gets a **second** datasource (Loki) added alongside the existing Prometheus one. |

## 6. Labels — kept deliberately low-cardinality

Loki's cost/performance model depends on labels staying **few and low-cardinality**
(a bounded, small set of distinct values) — the actual log text is not indexed, only
labels are, so putting something highly variable into a label (like a container ID that
changes every restart, a request ID, or a raw timestamp) makes Loki's index balloon and
queries slow. Plan:

| Label | Example values | Why it's safe (low-cardinality) |
|---|---|---|
| `node` | `sre-node-1`, `sre-node-2` | Exactly 2 possible values, ever |
| `job` | `docker`, `journal` | A small, fixed set of source *types* |
| `service` | `sre-lb`, `sre-app1`, `sre-app2`, `sshd`, `prometheus`, `grafana-server`, `prometheus-node-exporter` | A known, bounded list of named services/units — does not grow per-request |
| `compose_project` | `phase-02`, `phase-03`, `phase-04` | One value per Compose project ever created in this lab — bounded by how many phases exist, not by traffic |

**Explicitly avoided as labels** (kept in the log line body instead, searchable via LogQL
text filters like `|= "error"` or `|~ "regex"`, not as a label):
- Container ID / container hash (changes every time a container is recreated — unbounded
  over the life of the lab).
- Client IP address, request ID, HTTP status code per line, timestamps — all high-
  cardinality or effectively unique per log line.
- Full log message content itself (that's what you search *inside*, not what you index
  *as* a label).

## 7. Retention & storage limits (disk space is limited — non-negotiable for this lab)

Disk space on these lab VMs is limited, so the following are explicit, concrete rules for
Phase 4B, not vague guidance:

- **Retention: short and explicit — 24h or 48h, not longer.** Configure
  `compactor.retention_enabled: true` with `retention_period: 24h` (or `48h` at most) in
  Loki's config. This is a portfolio lab generating a small, bounded amount of demo
  traffic — there is no real need to keep more than a day or two of logs.
- **Do not retain logs indefinitely.** No config in Phase 4B should leave retention
  unset/unlimited (Loki's default, if retention is left disabled, keeps data forever) —
  `retention_enabled` must be explicitly turned on with the short period above, not left
  at the default.
- **Do not use high-cardinality labels.** This is the other side of the same disk-space
  constraint: cardinality drives Loki's index size independently of retention. The label
  set is fixed at exactly `node`, `job`, `service`, `compose_project` (§6) — container
  IDs, client IPs, request IDs, and timestamps are never to be used as labels, in Phase 4B
  or later. If a future need arises to filter on one of those, it stays in the log line
  body and gets filtered with a LogQL text/regex match, not a label.
- **Storage backend: local filesystem**, not object storage (S3/GCS) — no extra
  infrastructure, matches "no paid cloud services" from PROJECT_BRIEF.md.
- **Ingestion limits kept at conservative defaults** (`ingestion_rate_mb`,
  `ingestion_burst_size_mb`) — not raised, since this lab's log volume is intentionally
  small (2–3 containers, 2 hosts' journals).
- **Docker's own log rotation** (separate from Loki retention, but equally relevant to
  "disk space is limited"): Phase 4B should consider adding `logging: driver: json-file`
  with `max-size`/`max-file` options to `docker/docker-compose.yml` for `lb`/`app1`/`app2`,
  so Docker's on-disk log files don't grow unbounded *before* Alloy ever reads them. This
  is **not** applied in this planning pass (it would touch the live Phase 2 compose file)
  — flagged here as a Phase 4B decision to make deliberately, the same way the HAProxy
  `/metrics` line was flagged in Phase 3.

## 8. EXAMPLE Alloy configuration (not yet deployed — Phase 4B reference only)

This is a **plan/example**, not applied config. Exact syntax will be verified for real
against the installed Alloy version in Phase 4B before use.

```river
// EXAMPLE — sre-node-1 Alloy config (Docker source = baseline/required;
// journal source = optional, included here only to show the shape — see §4).
// Not yet deployed. Illustrates the intended pipeline shape only.

discovery.docker "containers" {
  host = "unix:///var/run/docker.sock"
}

discovery.relabel "docker_logs" {
  targets = discovery.docker.containers.targets
  rule {
    source_labels = ["__meta_docker_container_label_com_docker_compose_project"]
    target_label  = "compose_project"
  }
  rule {
    source_labels = ["__meta_docker_container_label_com_docker_compose_service"]
    target_label  = "service"
  }
  rule {
    target_label = "node"
    replacement  = "sre-node-1"
  }
  rule {
    target_label = "job"
    replacement  = "docker"
  }
}

loki.source.docker "containers" {
  host       = "unix:///var/run/docker.sock"
  targets    = discovery.relabel.docker_logs.output
  forward_to = [loki.write.central.receiver]
}

// OPTIONAL — only include this block if the /var/log/journal mount and its
// permissions are confirmed working in Phase 4B (see §4). Not required for
// Phase 4B's definition of done; skip it entirely if it's not clearly working.
loki.source.journal "system" {
  path       = "/var/log/journal"
  labels     = { node = "sre-node-1", job = "journal" }
  forward_to = [loki.write.central.receiver]
}

loki.write "central" {
  endpoint {
    url = "http://192.168.56.12:3100/loki/api/v1/push"
  }
}
```

`sre-node-2`'s Alloy config follows the same shape, minus `discovery.docker`/
`loki.source.docker` (no Docker there), pointed at `http://localhost:3100/loki/api/v1/push`
instead (Loki is local).

## 9. How logs reach Grafana

```
Container/journal writes a log line
        │
        ▼
Alloy reads it (Docker socket or journal), attaches labels
(node, job, service, compose_project)
        │
        ▼
Alloy PUSHES the log line to Loki's HTTP push API
(unlike Prometheus, which PULLS metrics — Loki is push-based)
        │
        ▼
Loki stores it, indexed only by label, on local filesystem
        │
        ▼
Grafana (already running, Phase 3) queries Loki via a
second datasource, using LogQL: {service="sre-lb"} |= "error"
```

## 10. Evidence to collect (Phase 4B) — save under `screenshots/phase-04/`

| File | Captures |
|---|---|
| `loki-version.txt` | `loki --version` / `systemctl status loki` on `sre-node-2` |
| `alloy-version-node1.txt` | Alloy container version, `docker compose ps` in `~/sre-lab/phase-04/` |
| `alloy-version-node2.txt` | `systemctl status alloy` on `sre-node-2` |
| `loki-ready.txt` | `curl http://localhost:3100/ready` on `sre-node-2` |
| `alloy-components-node1.txt` / `-node2.txt` | Alloy's own component health via its UI/API (`curl localhost:12345/...`) |
| `loki-query-docker-logs.txt` | A real LogQL query (`{compose_project="phase-02", service="sre-lb"}`) returning an actual HAProxy log line |
| `loki-query-journal.txt` | A real LogQL query against journal logs (e.g. an `sshd` login line) from `sre-node-2` (required); from `sre-node-1` too only if that optional source was pursued (§4) |
| `grafana-loki-datasource-health.txt` | Grafana's Loki datasource health check via API (same pattern as the Prometheus datasource check in Phase 3) |
| `compose-ps-phase04-node1.txt` | Confirms Alloy container running **and** that Phase 2/Phase 3 containers on `sre-node-1` are still healthy afterward |
| `pipeline-down-test.txt` | The deliberate troubleshooting reproduction (see `troubleshooting/case-03-loki-alloy-log-pipeline-down.md`) |

## 11. Exact commands for Phase 4B (not run yet)

**On `sre-node-2` (native install, `sudo` required — user runs manually, same pattern as
Phases 2B/3B):**
```bash
sudo apt update
sudo apt install -y loki alloy
# Alloy's config file (/etc/alloy/config.alloy) will need sudo to write — content
# provided by the agent, applied by the user, same pattern as prometheus.yml in Phase 3B.
sudo systemctl enable --now loki
sudo systemctl enable --now alloy
```

**Verify (no `sudo` needed):**
```bash
systemctl status loki --no-pager
systemctl status alloy --no-pager
curl -s http://localhost:3100/ready
curl -s http://localhost:12345/-/ready
```

**On `sre-node-1` (Docker, already installed, no `sudo` needed):**
```bash
mkdir -p ~/sre-lab/phase-04
# write docker-compose.yml for the Alloy container (separate project, does not touch
# ~/sre-lab/phase-02/ or ~/sre-lab/phase-03/). Required mount (Docker log collection,
# the sre-node-1 baseline — see §3a):
#   - /var/run/docker.sock:/var/run/docker.sock:ro
# Optional mount, only if falling back to file-based log tailing instead of the
# socket (not the primary plan):
#   - /var/lib/docker/containers:/var/lib/docker/containers:ro
# Optional mount, only attempted if journal collection from sre-node-1 is pursued
# (not required for Phase 4B's definition of done — see §4):
#   - /var/log/journal:/var/log/journal:ro
cd ~/sre-lab/phase-04 && docker compose up -d
curl -s http://localhost:12345/-/ready
```

**Add the Grafana Loki datasource (API, default `admin:admin` login, no `sudo`):**
```bash
curl -s -u admin:admin -X POST -H 'Content-Type: application/json' \
  -d '{"name":"Loki","type":"loki","url":"http://localhost:3100","access":"proxy"}' \
  http://localhost:3000/api/datasources
```

**Verify real log data reaches Loki:**
```bash
curl -s -G http://localhost:3100/loki/api/v1/query_range \
  --data-urlencode 'query={compose_project="phase-02"}' \
  --data-urlencode 'limit=5'
```

**Deliberately break the pipeline (see troubleshooting/case-03):**
```bash
# e.g. stop Alloy on sre-node-1, confirm Loki stops receiving new sre-node-1 logs,
# confirm Grafana Explore shows a gap, then restart and confirm recovery
docker compose -f ~/sre-lab/phase-04/docker-compose.yml stop alloy
# ... verify, then:
docker compose -f ~/sre-lab/phase-04/docker-compose.yml start alloy
```

## 12. Definition of done for Phase 4B

- `systemctl status loki`/`alloy` (native) and `docker compose ps` (sre-node-1) show
  everything running.
- **Required:** a real LogQL query returns an actual `sre-lb`/`sre-app1`/`sre-app2` log
  line (the sre-node-1 Docker baseline from §4).
- **Required:** a real LogQL query returns an actual journal log line from `sre-node-2`
  (native Alloy, no container permission caveats).
- **Optional, not blocking:** a journal log line from `sre-node-1` — only if that mount/
  config was pursued and confirmed working (§4); its absence does not fail Phase 4B.
- Grafana's Loki datasource is healthy and Explore can show real logs.
- The deliberate pipeline-down case is reproduced, diagnosed, and fixed with real evidence.
- Loki's retention is confirmed set to 24h or 48h (not left at an unlimited default) and
  no high-cardinality label was introduced.
- Phase 2 and Phase 3 stacks confirmed still healthy afterward.

---

## 13. For a beginner: what logs are, and why they matter (in Vietnamese)

### Log là gì?

Một "log" là **một dòng ghi lại một sự kiện đã xảy ra**, kèm mốc thời gian. Ví dụ, khi
HAProxy nhận một request, nó ghi lại một dòng đại loại: "lúc 10:03:05, nhận GET / từ
IP này, chuyển tới app1, trả về mã 200." Mỗi dòng như vậy là một "log line."

### Khác gì giữa metric và log?

- **Metric** (đã làm ở Phase 3) là **con số đo theo thời gian** — ví dụ "CPU đang dùng
  45%," "có 3 request/giây." Metric cho biết **"có gì đó đang xảy ra"** một cách tổng
  quan, dễ vẽ biểu đồ, dễ đặt cảnh báo (alert) khi vượt ngưỡng.
- **Log** là **dòng text mô tả chi tiết một sự kiện cụ thể**. Log không tổng hợp thành
  con số — nó giữ nguyên "chuyện gì đã thực sự xảy ra," kể cả nội dung lỗi, IP nguồn,
  đường dẫn request...

Ví dụ dễ hình dung: metric giống như đồng hồ đo tốc độ xe (biết xe đang chạy nhanh hay
chậm); log giống như camera hành trình (biết chính xác chuyện gì xảy ra tại một thời
điểm cụ thể).

### Vì sao log giúp ích cho RCA (Root Cause Analysis — phân tích nguyên nhân gốc)?

Metric giúp bạn **biết CÓ sự cố** (dashboard đỏ, target down, CPU tăng vọt). Nhưng metric
không nói được **VÌ SAO**. Log mới là thứ trả lời câu hỏi đó — mở đúng log line tại đúng
thời điểm sự cố xảy ra, bạn thấy chính xác request nào lỗi, thông báo lỗi là gì, tiến
trình nào gây ra nó. Đây là lý do một hệ thống SRE tốt cần **cả hai**: metric để phát
hiện sự cố nhanh, log để điều tra nguyên nhân sâu.

### Một request trở thành một dòng log có thể tìm kiếm được như thế nào?

```
Client gửi request
       │
       ▼
HAProxy/app ghi 1 dòng log (ra stdout của container)
       │
       ▼
Docker lưu dòng log đó (log driver mặc định: json-file)
       │
       ▼
Alloy đọc dòng log đó (qua Docker socket), gắn thêm "nhãn"
(label: node, job, service, compose_project — KHÔNG gắn nhãn theo
 nội dung chi tiết, để tránh làm Loki quá tải)
       │
       ▼
Alloy ĐẨY (push) dòng log đó qua mạng tới Loki
(khác với Prometheus — Prometheus tự ĐI HỎI (pull) metric,
 còn log thì ngược lại, Alloy chủ động gửi đi)
       │
       ▼
Loki lưu lại, chỉ đánh index theo nhãn (không đánh index toàn bộ
nội dung dòng log — đây là lý do Loki nhẹ hơn Elasticsearch)
       │
       ▼
Grafana hỏi Loki theo nhãn + từ khóa (LogQL), hiển thị đúng
dòng log gốc cho người xem
```

Đây cũng là lý do phần "nhãn" (label) ở mục 6 phải được chọn cẩn thận: nhãn dùng để
**lọc nhanh** ("cho tôi log của service sre-lb"), còn nội dung chi tiết thì tìm bằng
từ khóa bên trong dòng log, không phải bằng nhãn.
