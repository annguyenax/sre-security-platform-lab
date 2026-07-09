# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 9D (firewall/UFW planning) is DONE — see `hardening/firewall-plan.md`. Phase 9E
(firewall implementation) has NOT started; `ufw` remains `inactive` on both nodes.

1. Get explicit approval before starting Phase 9E — firewall changes are the highest
   blast-radius risk in this project (can affect SSH, HAProxy, Prometheus, Grafana,
   Loki, DNS, and Ansible all at once if a rule is wrong).
2. Resolve `firewall-plan.md` §3a's open decision on Loki's `9096/tcp` gRPC port
   (allow from `sre-node-1` only, or don't allow it at all) before writing any `ufw`
   rule for `sre-node-2`.
3. Phase 9E, if approved: follow `hardening/firewall-plan.md` §5's exact 9-step
   sequence — pre-checks, port snapshot, `sre-node-1` only first, verify with a
   **second** independent SSH session before closing the original, health-check +
   Ansible validation before and after each node, only then `sre-node-2`.
4. Phase 9E: save all 9 evidence files under `screenshots/phase-09/` per
   `firewall-plan.md` §7, and update `troubleshooting/case-07`'s Scenarios 1–7 with real
   results if any are actually reproduced.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 9E is verified; mark Phase 9 fully DONE, then start Phase 10 (troubleshooting
   scenarios + RCA reports).
