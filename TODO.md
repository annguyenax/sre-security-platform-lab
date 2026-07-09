# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 9C's one planned change (SSH password-auth hardening) is DONE and verified on both
nodes — see `hardening/README.md`. Firewall hardening (`ufw`) remains explicitly out of
scope until separately approved.

1. Decide whether Phase 9 needs another sub-round (scoping Prometheus/Grafana/Loki/
   node_exporter's listen address to the host-only interface instead of `*` — the one
   remaining open, lower-priority candidate from the Phase 9B audit) or whether Phase 9
   is sufficient as-is and the project should move to Phase 10.
2. If firewall hardening is approved later: correct the port table is already done
   (Loki's 9096 added to `architecture/network-plan.md`) — the next step would be
   writing the exact `ufw` allow-rule set from that table before ever running
   `ufw enable`, per `hardening/phase-09-plan.md` §6's ordering rule (SSH allow rule
   first, verify, then everything else).
3. Start Phase 10 (troubleshooting scenarios + RCA reports) planning: decide which 2+
   incidents to deliberately induce (backend down, disk full, DNS failure are the
   PROJECT_BRIEF-suggested examples) and how they differ from the failure modes already
   covered in cases 01–07.
4. Write Phase 10A planning doc (`troubleshooting/phase-10-plan.md`, same
   plan-before-implement pattern as every prior phase) — incident scope, diagnostic
   tools to use (tcpdump/ss/netstat/dig/curl), RCA report format.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 10 planning is done; then implement and verify with real evidence, mark Phase
   10 DONE, and move to Phase 11 (README + CV bullets + interview notes).
