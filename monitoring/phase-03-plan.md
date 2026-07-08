# Phase 3 Plan — Monitoring: Prometheus + Grafana + Exporters

Status: **Phase 3A (planning) — design only.** Nothing here has been installed, deployed,
or run. The existing Phase 2 stack on `sre-node-1` (`sre-lb`, `sre-app1`, `sre-app2` under
`~/sre-lab/phase-02/`) is **not** touched by this plan except for one explicitly flagged,
deliberate config addition in §6 that requires a brief `lb` restart — everything else is
new and additive.

## 1. Where this runs

- **`sre-node-2`** (`192.168.56.12`) — Prometheus, Grafana, and its own `node_exporter`.
  This matches the original service placement in `architecture/network-plan.md`
  (`sre-node-2` = core/observability node).
- **`sre-node-1`** (`192.168.56.11`) — adds only `node_exporter` (Docker) and a small
  config addition to the existing HAProxy container to expose Prometheus metrics. The
  running `lb`/`app1`/`app2` containers and their compose project
  (`~/sre-lab/phase-02/`) are otherwise left alone.

No logging (Loki/Promtail), DNS, NTP, or hardening work happens in this phase — those
remain Phases 4–6 and 9.

## 2. Docker vs native on sre-node-2

**Decision: native systemd services (apt packages), not Docker.** Full rationale in
[DECISIONS.md](../DECISIONS.md). Summary: `sre-node-2` has no Docker installed yet.
Installing Docker there just to run 3 services would add a whole new daemon to a node
whose job is to *observe*, not run app containers — and it would mean re-doing the same
manual `sudo`-gated install dance from Phase 2B for no real benefit. Ubuntu ships
`prometheus` and `prometheus-node-exporter` as apt packages (systemd-managed out of the
box); Grafana has an official apt repo, also systemd-managed. This also diversifies what
the project demonstrates: Phase 2 showed Docker/container management, Phase 3 shows native
Linux service management via `systemd` — a JD keyword hit a second, distinct way.

`node_exporter` on `sre-node-1` **does** use Docker, specifically because Docker is
already there (from Phase 2) — reusing it for one more container is simpler than
introducing a second install method on the same node.

## 3. Architecture

```
        sre-node-1 (192.168.56.11)                     sre-node-2 (192.168.56.12)
   ┌─────────────────────────────────┐                ┌──────────────────────────────┐
   │ EXISTING Phase 2 stack           │                │  Prometheus (native, systemd)  │
   │ (untouched, own compose project) │   scrape :9100 │   :9090                        │
   │  - lb (HAProxy)     :80, :8404   │◄───────────────┤  Grafana (native, systemd)     │
   │  - app1, app2 (whoami)           │   scrape :8404 │   :3000                        │
   │                                  │◄───────────────┤  node_exporter (native)        │
   │ NEW (Phase 3, separate compose   │   /metrics*    │   :9100  (self-monitoring)     │
   │ project, own lifecycle):         │                └──────────────────────────────┘
   │  - node_exporter (Docker), :9100 │
   │    network_mode: host            │
   │    pid: host                     │
   │    volume /:/host:ro,rslave      │
   │    cmd --path.rootfs=/host       │
   └─────────────────────────────────┘
   * /metrics added to haproxy.cfg in Phase 3B — a small, deliberate, explicitly
     approved one-line config change to the existing lb container (§6), requiring a
     brief restart of just that one container. Nothing else in Phase 2 changes.
```

Prometheus (on `sre-node-2`) scrapes across the host-only network to `sre-node-1` for
`node_exporter` (`:9100`) and HAProxy metrics (`:8404/metrics`), and scrapes its own local
`node_exporter` (`:9100`) and itself (`:9090`) on `sre-node-2`.

## 4. Exporters — what's included and why

| Exporter | Included? | Why |
|---|---|---|
| `node_exporter` on `sre-node-1` | Yes (Docker, `quay.io/prometheus/node-exporter:latest`, host-namespace config — see §4a) | Host CPU/memory/disk/network metrics for the edge node — required by PROJECT_BRIEF success criteria. |
| `node_exporter` on `sre-node-2` | Yes (native systemd) | Same host-level metrics for the monitoring node itself — "who watches the watcher." Not in the original `network-plan.md` port table (which only listed it for `sre-node-1`); this plan extends it to `sre-node-2` too, flagged as a doc gap to reconcile in Phase 3B (see TODO.md). |
| HAProxy metrics | Yes, via **HAProxy's built-in Prometheus exporter** (not a separate exporter container) | `haproxy:2.8-alpine` (already running) ships a native Prometheus exporter service, enabled with one line in `haproxy.cfg`. This gives backend up/down and request-distribution metrics — directly reusable for the "HAProxy/backend health" dashboard panel — without deploying a second tool (the community `haproxy-exporter` sidecar) just to translate the first tool's CSV stats output. See DECISIONS.md. |
| cAdvisor | **No, not in this baseline** | Would add per-container CPU/mem granularity, but PROJECT_BRIEF's success criteria only requires host-level CPU/memory/disk + HTTP latency/error rate — both already covered by `node_exporter` + HAProxy metrics. Adding cAdvisor now would be another container/port to run and explain without a concrete dashboard requirement driving it — conflicts with "avoid over-engineering." Revisit only if a later phase (e.g. Phase 10 RCA) needs per-container attribution. |

### 4a. Why containerized `node_exporter` needs host-namespace access (sre-node-1)

`network_mode: host` alone is **not sufficient** for `node_exporter` to report the VM
host's real metrics. By default a container has its own PID namespace and its own
filesystem view, so without additional configuration `node_exporter` would report
*its own container's* tiny process list and filesystem — not `sre-node-1`'s actual CPU,
memory, disk, or process count. To make it observe the real VM host, Phase 3B must run it
with all of the following, together:

| Setting | Purpose |
|---|---|
| `network_mode: host` | Binds `:9100` directly on the VM's own network stack (no port mapping/NAT), and lets network-interface metrics reflect the host's real interfaces (`ens33`/`ens34`), not a container-only virtual interface. |
| `pid: host` | Joins the host's PID namespace, so process-count/state metrics reflect every process on the VM, not just the one process inside the container. |
| Volume mount `/:/host:ro,rslave` | Bind-mounts the VM's entire root filesystem read-only into the container at `/host`, with `rslave` propagation so mount/unmount events on the host (e.g. new disks) are reflected live inside the container's view. |
| Command flag `--path.rootfs=/host` | Tells `node_exporter` itself to read filesystem/disk metrics from `/host` (the mounted VM root) instead of the container's own tiny root filesystem — without this flag, the volume mount alone does nothing, since `node_exporter` wouldn't know to look there. |
| Image: `quay.io/prometheus/node-exporter:latest` | The official upstream Prometheus image (published by the Prometheus project itself on Quay, not Docker Hub) — the canonical, most-documented image for exactly this host-monitoring-from-a-container pattern, and the one the official docs demonstrate this pattern with. |

**Why this matters enough to call out explicitly:** without all four settings together, the
exporter would still start, still answer `curl` on `:9100`, and still *look* like it's
working — but it would be silently reporting the container's own namespace (e.g. a few MB
of "disk usage" and one process) instead of the VM's real state. That's a failure mode
that's easy to miss precisely because nothing errors — the dashboard would just quietly
show wrong numbers. This is why the Phase 3B evidence plan (§10) captures actual metric
*values* from `node-exporter-node1.txt`, not just "the endpoint responded" — a response
alone doesn't prove the host-namespace access is configured correctly.

## 5. Ports

| Service | Node | Port | Notes |
|---|---|---|---|
| Prometheus | sre-node-2 | `9090` | Matches `network-plan.md`'s existing reservation. |
| Grafana | sre-node-2 | `3000` | Matches `network-plan.md`'s existing reservation. |
| `node_exporter` | sre-node-1 | `9100` | Matches `network-plan.md`'s existing reservation. |
| `node_exporter` | sre-node-2 | `9100` | **New** — not in the original port table; to be added in Phase 3B (see §8/TODO.md). |
| HAProxy Prometheus metrics | sre-node-1 | `8404` (path `/metrics`) | Reuses the existing stats port already reserved — no new port, just a new path on it. |

## 6. Prometheus scrape targets (planned `prometheus.yml`, not created yet)

```yaml
scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node_sre_node_1'
    static_configs:
      - targets: ['192.168.56.11:9100']

  - job_name: 'node_sre_node_2'
    static_configs:
      - targets: ['192.168.56.12:9100']

  - job_name: 'haproxy'
    metrics_path: /metrics
    static_configs:
      - targets: ['192.168.56.11:8404']
```

**Flagged change to the existing Phase 2 config:** enabling the `haproxy` job requires
adding this to the `stats` frontend block in the already-deployed
`docker/haproxy/haproxy.cfg`:
```
http-request use-service prometheus-exporter if { path /metrics }
```
...and then `docker compose up -d lb` (recreates only the `lb` container, `app1`/`app2`
are untouched) to pick up the new config. This is the **one** deliberate touch of the
Phase 2 stack in all of Phase 3 — called out explicitly here so it's a conscious decision
in Phase 3B, not an accidental one.

## 7. Grafana — minimum dashboard panels

1. **Node CPU usage** (both nodes) — from `node_cpu_seconds_total` (rate, idle-subtracted).
2. **Node memory usage** (both nodes) — `node_memory_MemAvailable_bytes` vs. total.
3. **Node disk usage** (both nodes) — `node_filesystem_avail_bytes` / size, root filesystem.
4. **Node network I/O** (both nodes) — `node_network_receive_bytes_total` / transmit.
5. **Target up/down** — Prometheus's built-in `up` metric, one row per scrape job; this is
   also the panel used to *see* the troubleshooting case in
   [../troubleshooting/case-02-prometheus-target-down.md](../troubleshooting/case-02-prometheus-target-down.md).
6. **HAProxy backend health / request distribution** — `haproxy_server_up` (per backend)
   and a request-rate metric (e.g. `haproxy_backend_http_requests_total` or
   `haproxy_backend_current_sessions`) split by `app1`/`app2`, echoing what the Phase 2
   stats page showed manually, now as a time series.

Grafana's Prometheus datasource points at `http://localhost:9090` (same host, no network
hop, since both run on `sre-node-2`).

## 8. Known documentation gap to reconcile in Phase 3B

`architecture/network-plan.md`'s port table currently only reserves `node_exporter:9100`
for `sre-node-1`. This plan adds a second `node_exporter` on `sre-node-2`. `network-plan.md`
is intentionally **not** edited in this planning pass (out of scope for Phase 3A's
authorized file list) — Phase 3B should update that table once the exporter is actually
deployed, so the network plan stays the single source of truth for ports.

## 9. Exact commands for Phase 3B (not run yet)

**On `sre-node-2` (native install, `sudo` required — user runs manually, same pattern as
Phase 2B):**
```bash
sudo apt update
sudo apt install -y prometheus prometheus-node-exporter
# Grafana: add the official apt repo first (not in Ubuntu's default repos), then:
sudo apt install -y grafana
sudo systemctl enable --now prometheus
sudo systemctl enable --now prometheus-node-exporter
sudo systemctl enable --now grafana-server
```

**Verify services (no `sudo` needed for read-only checks):**
```bash
systemctl status prometheus --no-pager
systemctl status prometheus-node-exporter --no-pager
systemctl status grafana-server --no-pager
curl -s http://localhost:9100/metrics | head -5
curl -s http://localhost:9090/-/healthy
curl -s http://localhost:3000/api/health
```

**On `sre-node-1` (Docker, already installed, no `sudo` needed):**
```bash
mkdir -p ~/sre-lab/phase-03
# write a standalone docker-compose.yml for node_exporter only (separate project,
# does not touch ~/sre-lab/phase-02/). Per §4a, the service definition must include
# ALL of the following together, not just network_mode: host:
#
#   node-exporter:
#     image: quay.io/prometheus/node-exporter:latest
#     network_mode: host
#     pid: host
#     volumes:
#       - /:/host:ro,rslave
#     command:
#       - '--path.rootfs=/host'
#
cd ~/sre-lab/phase-03 && docker compose up -d
curl -s http://localhost:9100/metrics | head -5
# Evidence must include actual metric VALUES (not just a 200 response) to confirm
# host-namespace access is really working — see §4a and §10.
```

**Enable HAProxy Prometheus metrics (the one flagged Phase 2 touch, §6):**
```bash
# edit docker/haproxy/haproxy.cfg in the repo, scp it to sre-node-1, then:
cd ~/sre-lab/phase-02 && docker compose up -d lb
curl -s http://localhost:8404/metrics | head -5
```

**Verify Prometheus is scraping everything (from sre-node-2):**
```bash
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool
```

**Deliberately induce and diagnose the "target down" case (see troubleshooting/case-02):**
```bash
sudo systemctl stop prometheus-node-exporter   # on sre-node-2, breaks its own target
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool   # expect health: "down"
sudo systemctl start prometheus-node-exporter
```

## 10. Evidence to collect — save under `screenshots/phase-03/`

| File | Captures |
|---|---|
| `node-exporter-node1.txt` | `curl http://192.168.56.11:9100/metrics \| grep -E 'node_filesystem_size_bytes\|node_uname_info'` — must show the **VM's real root filesystem size and hostname**, not container-namespace values, to actually confirm `pid: host`/`rslave` mount/`--path.rootfs` are working (see §4a) — a plain 200 response alone would not prove this |
| `node-exporter-node2.txt` | `curl http://localhost:9100/metrics \| head` on sre-node-2 — confirms the native exporter answers |
| `prometheus-targets.txt` | `curl http://localhost:9090/api/v1/targets` (pretty-printed) — all 4 jobs `health: "up"` |
| `haproxy-metrics.txt` | `curl http://192.168.56.11:8404/metrics \| head` — confirms the built-in exporter is live after the flagged config change |
| `grafana-dashboard.png` (or `.txt` API export) | The built dashboard actually rendering real data — a screenshot from a browser on the Windows host to `http://192.168.56.12:3000`, since panel rendering can't be captured via `curl` |
| `target-down-test.txt` | The deliberate `node_exporter` stop/start on `sre-node-2`, showing the target's `health` flip from `up` → `down` → `up` in the Targets API |

## 11. Definition of done for Phase 3B

- `systemctl status` (or `docker compose ps` for the node-1 exporter) shows every new
  service running.
- Prometheus's `/api/v1/targets` shows all 4 scrape jobs `up`.
- Grafana renders a real dashboard with the 6 panels in §7, backed by live data.
- The deliberate target-down case is reproduced, diagnosed, and fixed with real evidence.
- The existing Phase 2 HAProxy/app stack is confirmed still healthy afterward
  (`docker compose ps` on `sre-node-1` shows `sre-lb`/`sre-app1`/`sre-app2` all `Up`).
- `architecture/network-plan.md`'s port table is updated to add `node_exporter:9100` on
  `sre-node-2` (§8).
