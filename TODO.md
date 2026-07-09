# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 4A planning work (logging/phase-04-plan.md, logging/README.md,
   troubleshooting/case-03, DECISIONS.md, docs updates) — see `AGENT_PROGRESS.md` Phase 4
   entry for the full file list.
2. Phase 4B: have the user manually run `sudo apt install -y loki alloy` on `sre-node-2`
   (Grafana apt repo already trusted from Phase 3) and write `/etc/alloy/config.alloy`
   from the content the agent provides — `sudo` required, agent will not run it.
3. Phase 4B: deploy Alloy as a Docker container on `sre-node-1` (separate Compose project
   under `~/sre-lab/phase-04/`, does not touch `~/sre-lab/phase-02/` or `~/sre-lab/phase-03/`),
   mounting `/var/run/docker.sock` and `/var/log/journal` read-only.
4. Phase 4B: add the Grafana Loki datasource, confirm real log lines from
   `sre-lb`/`sre-app1`/`sre-app2` and both nodes' journals are queryable via LogQL, save
   evidence under `screenshots/phase-04/`. Then deliberately reproduce the pipeline-down
   case (`troubleshooting/case-03-loki-alloy-log-pipeline-down.md`) with real output.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 4B once
   verified; mark Phase 4 DONE, then start Phase 5 (DNS with dnsmasq or bind9).
