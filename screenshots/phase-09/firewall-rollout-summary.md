# Phase 9E — Firewall (UFW) Rollout Summary (real results)

Rolled out: 2026-07-09. Both nodes confirmed running (`vmrun list`) and Phase 2/3/4/5/7/8
confirmed healthy before and after this rollout. `ufw` enabled **one node at a time**,
`sre-node-1` first, fully verified before `sre-node-2` was ever touched. **No rollback was
needed at any point** — every check passed on the first attempt.

## What was enabled

**`sre-node-1`:** default deny incoming / allow outgoing, plus:

| Port | Protocol | Source | Service |
|---|---|---|---|
| 22 | tcp | 192.168.56.0/24 | SSH |
| 80 | tcp | 192.168.56.0/24 | HAProxy |
| 8404 | tcp | 192.168.56.0/24 | HAProxy stats/metrics |
| 9100 | tcp | 192.168.56.12 only | node_exporter |

**`sre-node-2`:** default deny incoming / allow outgoing, plus:

| Port | Protocol | Source | Service |
|---|---|---|---|
| 22 | tcp | 192.168.56.0/24 | SSH |
| 53 | tcp | 192.168.56.0/24 | dnsmasq |
| 53 | udp | 192.168.56.0/24 | dnsmasq |
| 3000 | tcp | 192.168.56.0/24 | Grafana |
| 9090 | tcp | 192.168.56.0/24 | Prometheus |
| 9100 | tcp | 192.168.56.0/24 | node_exporter |
| 3100 | tcp | 192.168.56.0/24 | Loki HTTP |

**Deliberately NOT allowed:** Loki's gRPC port (`9096/tcp`) on `sre-node-2` — per
`hardening/firewall-plan.md` §3a, nothing in this lab's single-instance Loki setup
(no clustering) uses it. Confirmed blocked after enable (see verification below), not
just assumed.

**Alloy's port (`12345`) on both nodes:** no rule needed or added — confirmed
loopback-only (`127.0.0.1`) in both Phase 9B's audit and this rollout's `ss -tulnp`
snapshots, never reachable over the network regardless of `ufw`.

## Rollout order and verification (real, both nodes)

1. **Pre-checks:** `health-check.sh` → `ALL CHECKS PASSED`. `ansible-playbook
   validate-all.yml` → `failed=0` both hosts. `ss -tulnp` and `ufw status` (non-`sudo`
   attempt, correctly denied) captured on both nodes as the pre-firewall baseline.
2. **`sre-node-1` enabled first** (lower blast radius — not the Ansible control node).
   User ran the `sudo`-gated rule staging + `ufw --force enable`; agent never ran `sudo`.
3. **Independent verification, `sre-node-1`:**
   - Brand-new SSH session from the Windows host: succeeded.
   - `ss -tulnp`: unchanged from the pre-firewall snapshot (as expected — `ufw` filters
     packets, it doesn't change what's listening; this is exactly why `ss` alone can't
     prove blocking either way, only `curl` tests can).
   - Windows host → HAProxy (`:80`): HTTP 200. → HAProxy metrics (`:8404`): HTTP 200.
   - **Windows host → `node_exporter` (`:9100`): HTTP status `000` (blocked) — correct
     and expected, since the rule only allows `192.168.56.12` (`sre-node-2`), not the
     whole subnet.** This is real, meaningful proof `ufw` is actually enforcing the
     intended restriction, not just reporting an "active" status.
   - `sre-node-2` → `node_exporter` (`:9100`): HTTP 200. → HAProxy metrics (`:8404`):
     HTTP 200 — the real direction Prometheus's scrape traffic travels.
   - Docker stack (`phase-02`/`phase-03`/`phase-04` Compose projects): all containers
     still `Up`, uptimes unaffected.
   - Prometheus's own `/api/v1/targets`: all 4 jobs (`prometheus`, `node_sre_node_1`,
     `node_sre_node_2`, `haproxy`) still `up`.
   - `health-check.sh` and `validate-all.yml` re-run: identical, all-clear results.
4. **`sre-node-2` enabled only after `sre-node-1` was fully confirmed healthy.** Same
   `sudo`-gated procedure, user-run.
5. **Independent verification, `sre-node-2`:**
   - Brand-new SSH session from the Windows host: succeeded.
   - Grafana (`/api/health`): `database: ok`. Prometheus (`/-/healthy`): healthy. Loki
     (`/ready`): ready. `node_exporter` (`:9100`): HTTP 200.
   - **Loki gRPC (`:9096`): HTTP status `000` (blocked) — confirms the deliberate
     decision not to allow it actually took effect, not just that no rule was written.**
   - `dnsmasq`, `chrony`, `alloy`, `loki`, `prometheus`, `grafana-server`,
     `prometheus-node-exporter`: all `active`.
   - `.lab` DNS resolution: all tested records (`sre-lb.lab`, `prometheus.lab`,
     `grafana.lab`, `loki.lab`, `sre-node-1.lab`, `sre-node-2.lab`) resolved correctly
     from both nodes.
   - External DNS (`ubuntu.com`): resolved correctly from both nodes (dnsmasq's upstream
     forwarding unaffected).
   - Prometheus's own targets API: all 4 jobs still `up`.
   - Loki query (`{compose_project="phase-02", service="lb"}`): returned 1 real log line
     — the pipeline is still alive end-to-end, not just that the process is running.
   - **Ansible, from `sre-node-2` to `sre-node-1` (`ansible sre-node-1 -m ping`):**
     `SUCCESS`/`pong` — confirms the control-node-to-managed-node path (a distinct
     traffic source from the Windows host, per `case-07` Scenario 6) survived the
     firewall change on both ends.
6. **Final health checks, both nodes firewalled:** `health-check.sh` → `ALL CHECKS
   PASSED`. `ansible-playbook validate-all.yml` → `failed=0` both hosts — identical to
   the pre-firewall baseline.

## Docker/UFW interaction (the risk flagged in Phase 9D §3b)

**No discrepancy was observed** between `ufw status` and real, tested connectivity on
`sre-node-1` (the Docker host) within what could practically be tested from inside this
lab: HAProxy's Docker-published ports (`80`, `8404`) behaved exactly as their `ufw`
rules describe (reachable from the allowed subnet), and `node_exporter` (not
Docker-published — uses `network_mode: host`) was correctly restricted to exactly its
allowed source. This is an honest, bounded finding, not a exhaustive proof: every source
address tested was already inside the `192.168.56.0/24` allow rule, so this rollout did
not (and could not safely, without introducing a genuinely unauthorized test host)
confirm whether Docker's own `iptables` rules would bypass a `ufw` **deny** for a
Docker-published port from a source outside the allowed subnet. No such scenario arose,
because no rule in this rollout denies a real, needed source for `80`/`8404` — the
question remains open in the abstract, but did not affect this rollout's actual, tested
outcome.

## Rollback

**Not needed.** Every verification step succeeded on the first attempt, on both nodes,
in both directions (allow-cases and deny-cases both confirmed). `sudo ufw disable` was
never run.

## Evidence files (all real, see `screenshots/phase-09/`)

`pre-firewall-health-check.txt`, `pre-firewall-ansible-validate.txt`,
`pre-firewall-listening-ports.txt`, `ufw-node1-status.txt`, `ufw-node1-verification.txt`,
`ufw-node2-status.txt`, `ufw-node2-verification.txt`, `post-firewall-health-check.txt`,
`post-firewall-ansible-validate.txt`, this file.
