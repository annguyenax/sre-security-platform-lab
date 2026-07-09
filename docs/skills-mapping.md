# Skills Mapping — JD Keywords to Real Evidence

Every row below points at something a reviewer can actually open and check.

| JD Keyword | Real evidence |
|---|---|
| Linux | Ubuntu 22.04.5 LTS on both nodes since Phase 1; confirmed via `screenshots/phase-09/os-version.txt` |
| SSH | Key-based auth since Phase 2B; password auth disabled Phase 9C (`hardening/ssh/01-lab-hardening.conf`); `rca/incident-05-ssh-hardening-config-order.md` |
| Docker Compose | Three Compose projects on `sre-node-1` (`phase-02`/`phase-03`/`phase-04`); `screenshots/phase-02/compose-ps.txt` |
| HAProxy / load balancing | Phase 2; `DECISIONS.md` "Load balancer: HAProxy vs Nginx"; `rca/incident-01-haproxy-backend-failure.md` |
| Prometheus | Phase 3; `rca/incident-02-prometheus-target-down.md`; `screenshots/phase-03/prometheus-targets.txt` |
| Grafana | Phase 3; dashboard evidence in `screenshots/phase-03/grafana-dashboard-export.txt` |
| Loki | Phase 4; `rca/incident-03-logging-pipeline-down.md` |
| Grafana Alloy | Phase 4; `DECISIONS.md` "Log collector: Grafana Alloy, not Promtail" |
| DNS / dnsmasq | Phase 5; `DECISIONS.md` "Internal DNS: dnsmasq vs bind9"; `dns-time/dnsmasq/dnsmasq.conf`; `troubleshooting/case-04-dns-time-sync-issues.md` |
| NTP / chrony | Phase 5; `DECISIONS.md` "Time sync: chrony vs systemd-timesyncd" |
| Bash | Phase 7; `automation/scripts/health-check.sh`, `automation/scripts/collect-evidence.sh`, `automation/scripts/check-dns-time.sh`, `automation/scripts/check-docker-stack.sh` |
| Python | Phase 7; `automation/scripts/check_prometheus_targets.py`, `automation/scripts/check_loki_query.py` (standard library only, per `DECISIONS.md`) |
| Ansible | Phase 8; `ansible/playbooks/validate-all.yml` and related read-only playbooks |
| UFW / OS hardening | Phase 9; `hardening/firewall-plan.md`; `rca/incident-06-firewall-rollout-validation.md` |
| Troubleshooting / RCA | Phase 10; `rca/` (6 reports), `troubleshooting/case-01` through `case-08` |
| Monitoring / logging / incident response | Phases 3/4/10 combined; `rca/incident-summary-table.md` |

## Notes

- Every cited path was confirmed to exist as part of this document's own verification
  pass — see `screenshots/phase-11/skills-mapping-check.txt`.
- Where a keyword has more than one strong piece of evidence, the 1–2 strongest are
  listed rather than every possible reference, to keep this table scannable.
