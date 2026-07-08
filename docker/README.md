# docker/

Docker Compose stack(s): web app instances, HAProxy load balancer, exporters.

**Phase 2A (planning) done** — see [phase-02-plan.md](phase-02-plan.md) for the design
rationale: architecture, component definitions, evidence plan.
**Phase 2B (implementation) done** — deployed and verified for real on `sre-node-1`
(`192.168.56.11`), under `~/sre-lab/phase-02/` on the VM (not `/opt`, see deviation note
in [../docs/phase-02-commands.md](../docs/phase-02-commands.md) §7). Real commands run and
evidence: [../docs/phase-02-commands.md](../docs/phase-02-commands.md); saved output:
[../screenshots/phase-02/](../screenshots/phase-02/).

## Contents

- `docker-compose.yml` — `lb` (HAProxy), `app1` + `app2` (`traefik/whoami`), all on a
  Compose bridge network (`sre-edge`). This is the source of truth; the copy deployed on
  `sre-node-1` is kept identical.
- `haproxy/haproxy.cfg` — frontend `:80`, stats `:8404`, `roundrobin` balancing, HTTP
  health check (`GET /`, rise 2 / fall 3).

## Verified (real evidence, see `../screenshots/phase-02/`)

- Round-robin load balancing across `app1`/`app2` (`curl-roundrobin.txt`).
- HAProxy stats page reachable, both backends `UP` (`haproxy-stats.txt`).
- Failover: stopping one backend removes it from rotation within seconds; it rejoins
  after restart (`failover-test.txt`).
- Cross-host reachability from the Windows host and from `sre-node-2`
  (`cross-host-curl.txt`).
- Deliberately induced backend-down outage, diagnosed, and fixed
  (`502-troubleshooting.txt` — actual status code was **503 Service Unavailable**, not
  502; see `../troubleshooting/case-01-502-bad-gateway.md` for why).

Monitoring/logging/DNS/NTP stacks are **not** part of this folder yet — those are
Phases 3–6.
