# Phase 2 Plan — Docker App + Load Balancer (sre-node-1)

Status: **Phase 2A (planning) — design only.** Nothing in this document has been
installed, deployed, or run yet. No Docker Compose file exists. This is the reference
Phase 2B (implementation) will follow exactly, so the build is reproducible rather than
improvised.

## 1. Where this runs

Everything in Phase 2 runs **only on `sre-node-1`** (`192.168.56.11` / `192.168.77.142`),
per the service placement already decided in
[architecture/network-plan.md](../architecture/network-plan.md): `sre-node-1` is the
edge/application node (LB + app + `node_exporter` + `promtail`). `sre-node-2` is not
touched in this phase. No monitoring, logging, DNS, or NTP work happens here — those are
Phases 3–6.

## 2. Load balancer choice: HAProxy vs Nginx

**Decision: HAProxy.** Full rationale in [DECISIONS.md](../DECISIONS.md) — summary:
HAProxy is a purpose-built load balancer with a built-in stats page and explicit
active health-check configuration, which gives cleaner, more visual evidence of load
distribution and failover than configuring Nginx's `upstream` block for the same job.
This also matches the port plan already reserved in `network-plan.md` (LB on `:80`,
stats page on `:8404`).

## 3. Architecture

```
                    sre-node-1 (192.168.56.11)
                    Docker Compose stack
   ┌──────────────────────────────────────────────────┐
   │  lb (haproxy:2.8-alpine)                           │
   │   - frontend :80  → backend app1:80, app2:80       │
   │   - stats page :8404                                │
   │   - balance: roundrobin                             │
   │   - health check: HTTP GET / (rise 2 / fall 3)       │
   └───────────────┬───────────────────┬─────────────────┘
                   │                   │
         ┌─────────▼────────┐ ┌────────▼─────────┐
         │ app1               │ │ app2               │
         │ traefik/whoami     │ │ traefik/whoami     │
         │ internal :80        │ │ internal :80        │
         │ (no host port map)  │ │ (no host port map)  │
         └────────────────────┘ └────────────────────┘

   All 3 containers on one Docker Compose bridge network (name: sre-edge).
   Only `lb` publishes ports to the host (80, 8404); app1/app2 are reachable
   only through the LB, over the Compose network, by service name.
```

## 4. Component definitions

| Item | Value | Why |
|---|---|---|
| App container names | `app1`, `app2` | Matches naming already used in the fallback single-VM IP table in network-plan.md — no new naming scheme to learn. |
| App image | `traefik/whoami` (official, tiny Go HTTP server) | Not building custom app code — this project is scoped as infrastructure/platform work, not an app project. `whoami` responds on any path with plaintext body including its own `Hostname:` — this is what lets `curl` prove *which* backend answered, without writing a single line of app code. |
| App port (internal) | `80` inside each container, not published to the host | Backends should only be reachable through the LB, matching how a real edge/backend split works — also removes the temptation to accidentally curl a backend directly and call it "the load balancer working." |
| LB container name | `lb` | Same fallback-table naming reuse as `app1`/`app2`. |
| LB image | `haproxy:2.8-alpine` (official) | Small, well-documented, matches Ubuntu-package version conceptually (this is the Docker Compose implementation of the "HAProxy on sre-node-1" design). |
| LB frontend port | `80` → published to the host | Matches the `HTTP entry (LB)` row already reserved in network-plan.md's port table. |
| LB stats port | `8404` → published to the host | Matches the `LB stats page` row already reserved in network-plan.md's port table. |
| Load-balancing algorithm | `roundrobin` | Simplest algorithm to explain and to visually prove with repeated curls — alternates evenly across 2 equally-weighted backends. |
| Health check endpoint | `GET /` against `app1:80` / `app2:80` (HAProxy `option httpchk`) | `whoami` has no dedicated health path, but returns `200` on any path, so `/` is a legitimate lightweight check for this lab. Interview note: in a real app I'd want a dedicated `/healthz` that doesn't do full request work. |
| Health check thresholds | `rise 2` (2 consecutive passes to mark UP), `fall 3` (3 consecutive failures to mark DOWN), interval `2s` | Standard conservative defaults — avoids flapping a backend UP/DOWN on a single blip, while still detecting a real outage within ~6 seconds. |
| Compose network | `sre-edge` (Docker-managed bridge, auto-assigned subnet) | Container-to-container resolution only needs Docker's built-in DNS by service name — no need to hand-pin a subnet the way the cross-host VMware networks required, since this traffic never leaves `sre-node-1`. |

## 5. Exact commands for Phase 2B (not run yet)

**On `sre-node-1` (via SSH), install Docker:**
```bash
sudo apt update
sudo apt install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER   # re-login (or `newgrp docker`) for group to take effect
docker --version
docker compose version
```

**Create the project and deploy (Phase 2B — files not written yet):**
```bash
mkdir -p ~/sre-lab/docker && cd ~/sre-lab/docker
# write docker-compose.yml (lb, app1, app2) and haproxy.cfg here in Phase 2B
docker compose up -d
docker compose ps
```

**Verify round-robin load balancing (repeated curl, expect alternating Hostname):**
```bash
for i in $(seq 1 6); do curl -s http://localhost/ | grep -i hostname; done
```

**Verify via the HAProxy stats page:**
```bash
curl -s "http://localhost:8404/stats;csv"
```

**Verify failover (stop one backend, confirm the other absorbs all traffic):**
```bash
docker compose stop app2
for i in $(seq 1 4); do curl -s http://localhost/ | grep -i hostname; done
curl -s "http://localhost:8404/stats;csv" | grep app2   # expect DOWN state
docker compose start app2
for i in $(seq 1 4); do curl -s http://localhost/ | grep -i hostname; done  # app2 back in rotation
```

**Verify listening ports:**
```bash
ss -tulnp | grep -E ':80|:8404'
```

**Cross-host verification (from `sre-node-2` or the Windows host, over the host-only network):**
```bash
curl -s http://192.168.56.11/
curl -s http://192.168.56.11:8404/stats
```

## 6. Evidence to collect (Phase 2B) — save under `screenshots/phase-02/`

| File | Captures |
|---|---|
| `docker-version.txt` | `docker --version` + `docker compose version` on sre-node-1 |
| `compose-ps.txt` | `docker compose ps` showing `lb`, `app1`, `app2` all `Up`/healthy |
| `curl-roundrobin.txt` | Output of the repeated-curl loop, showing alternating `Hostname:` values |
| `haproxy-stats.txt` | Output of `curl ".../stats;csv"` showing both backends `UP` with request counts |
| `failover-test.txt` | Curl loop output while `app2` is stopped (only `app1` answers) + stats showing `app2` `DOWN`, then recovery after `docker compose start app2` |
| `ss-tulnp-phase2.txt` | Confirms `:80` and `:8404` listening on sre-node-1 |
| `cross-host-curl.txt` | `curl` to `192.168.56.11` from `sre-node-2` or the Windows host, proving the LB is reachable over the lab network, not just `localhost` |

## 7. Known troubleshooting case (planned, not yet reproduced)

See [../troubleshooting/case-01-502-bad-gateway.md](../troubleshooting/case-01-502-bad-gateway.md)
for the planned "HAProxy 502 Bad Gateway" scenario — written now as a runbook, to be
deliberately reproduced with real evidence either at the end of Phase 2B (quick check) or
formally in Phase 10 (troubleshooting scenarios + RCA).

## 8. Definition of done for Phase 2B

- `docker compose ps` shows all 3 containers running.
- Repeated curl shows both `app1` and `app2` answering (round-robin proven).
- Stopping one backend removes it from rotation within a few seconds (failover proven),
  and it rejoins after restart.
- HAProxy stats page reachable and reflects backend state accurately.
- All of the above backed by real saved output under `screenshots/phase-02/`, not
  summarized from memory.
