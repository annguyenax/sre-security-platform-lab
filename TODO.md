# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 9 (OS hardening: 9A planning, 9B audit, 9C SSH hardening, 9D firewall planning, 9E
firewall implementation) is now fully DONE — see `hardening/README.md` and
`screenshots/phase-09/firewall-rollout-summary.md` for real, verified results. `ufw` is
now active on both nodes.

1. Decide which 2+ incidents to deliberately induce for Phase 10 (troubleshooting
   scenarios + RCA reports) — PROJECT_BRIEF suggests backend down, disk full, DNS
   failure as examples; pick ones that differ meaningfully from the failure modes
   already covered in cases 01–07.
2. Write Phase 10A planning doc (`troubleshooting/phase-10-plan.md`, same
   plan-before-implement pattern as every prior phase) — incident scope, diagnostic
   tools to use (tcpdump/ss/netstat/dig/curl), RCA report format, and how this differs
   from the case-01–07 runbooks (deliberate incident + RCA report vs. proactive
   diagnostic runbook).
3. Decide whether the still-open Phase 9 candidate (scoping Prometheus/Grafana/Loki/
   node_exporter's listen address to the host-only interface instead of `*`) is worth a
   separate follow-up round, or deferred indefinitely as low-priority given `ufw` now
   provides equivalent protection at the network layer.
4. Confirm Ansible's `validate-all.yml` and Phase 7's `health-check.sh` still reflect
   reality now that `ufw` is active on both nodes — no changes are expected (both tools
   run over allowed ports/paths already), but worth a conscious confirmation, not an
   assumption.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 10 planning is done; then implement and verify with real evidence, mark Phase
   10 DONE, and move to Phase 11 (README + CV bullets + interview notes).
