# docker/

Docker Compose stack(s): web app instances, HAProxy/Nginx load balancer, exporters.

Populated in **Phase 2 — Docker app + HAProxy/Nginx load balancer**. Empty for now
(Phase 0 skeleton only).

Expected contents once populated:
- `docker-compose.yml` for app + LB (+ later, monitoring/logging stacks).
- LB config (haproxy.cfg or nginx.conf).
- Notes on health checks and failover testing.
