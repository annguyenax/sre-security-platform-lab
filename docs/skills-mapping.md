<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §5. Phase 11B fills in the "Real evidence" column with
specific, checkable file paths (a phase folder, a DECISIONS.md entry, an RCA report) —
verified to actually exist before this document is considered final (see
docs/phase-11-plan.md §10/§11's skills-mapping-check.txt).
-->

# Skills Mapping — JD Keywords to Real Evidence

Every row below must, once filled in during Phase 11B, point at something a reviewer
can actually open and check — not a bare claim.

| JD Keyword | Real evidence (Phase 11B fills in) |
|---|---|
| Linux | <phase, e.g. Ubuntu 22.04 across both nodes since Phase 1> |
| SSH | <Phase 2B key-based auth setup; Phase 9C hardening; `rca/incident-05`> |
| Docker Compose | <Phase 2/3/4 Compose projects on `sre-node-1`> |
| HAProxy / load balancing | <Phase 2; `DECISIONS.md`; `rca/incident-01`> |
| Prometheus | <Phase 3; `rca/incident-02`> |
| Grafana | <Phase 3; dashboard evidence in `screenshots/phase-03/`> |
| Loki | <Phase 4; `rca/incident-03`> |
| Grafana Alloy | <Phase 4; `DECISIONS.md` "Log collector: Grafana Alloy, not Promtail"> |
| DNS / dnsmasq | <Phase 5; `DECISIONS.md` "Internal DNS: dnsmasq vs bind9"; `troubleshooting/case-04`> |
| NTP / chrony | <Phase 5; `DECISIONS.md` "Time sync: chrony vs systemd-timesyncd"> |
| Bash | <Phase 7; `automation/scripts/*.sh`> |
| Python | <Phase 7; `automation/scripts/*.py`, stdlib-only per `DECISIONS.md`> |
| Ansible | <Phase 8; `ansible/`, read-only validation playbooks> |
| UFW / OS hardening | <Phase 9; `hardening/`; `rca/incident-06`> |
| Troubleshooting / RCA | <Phase 10; `rca/`, `troubleshooting/case-01` through `case-08`> |
| Monitoring / logging / incident response | <Phases 3/4/10 combined; `rca/incident-summary-table.md`> |

## Notes for Phase 11B

- Prefer the most specific real file over a folder-level link where one exists (e.g.
  cite the exact `DECISIONS.md` entry title, not just "see DECISIONS.md").
- If a keyword has multiple strong pieces of evidence, list the 1–2 strongest rather
  than every possible reference — this table should stay scannable.
- Cross-check every filled-in reference actually exists before finalizing (per
  `docs/phase-11-plan.md` §10's `skills-mapping-check.txt`).
