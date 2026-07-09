# logging/

Centralized logging configuration — **Loki + Grafana Alloy** (decided, see
[../DECISIONS.md](../DECISIONS.md); Promtail explicitly excluded, it's EOL as of 2026).

**Phase 4A (planning) done** — see [phase-04-plan.md](phase-04-plan.md) for the full
design: Loki+Alloy vs ELK comparison, where each component runs, log sources, ports,
labels, retention limits, evidence plan, and a beginner-friendly explanation of what logs
are and how they differ from metrics.

**Phase 4B (implementation) not started yet** — no config files exist in this folder yet;
nothing has been installed, deployed, or touched on either VM. The existing Phase 2
(HAProxy/app) and Phase 3 (Prometheus/Grafana/exporters) stacks are unaffected so far.

Expected contents once Phase 4B runs:
- `docker-compose.yml` for the Alloy container on `sre-node-1` (separate project under
  `~/sre-lab/phase-04/`, independent of the Phase 2/3 stacks).
- Alloy config (`config.alloy`) for both nodes — Docker + journal sources on
  `sre-node-1`, journal-only on `sre-node-2` (native).
- Loki config (native systemd service on `sre-node-2`, via the Grafana apt repo already
  added in Phase 3).
- Real command output/evidence pointers under `../screenshots/phase-04/`.

DNS, NTP, and hardening are **not** part of this folder — those are Phases 5, 6, and 9.
