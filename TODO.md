# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Commit Phase 5A planning work (architecture/phase-05-dns-time-plan.md,
   troubleshooting/case-04, DECISIONS.md, docs updates) — see `AGENT_PROGRESS.md` Phase 5
   entry for the full file list.
2. Phase 5B: have the user manually run `sudo apt install -y dnsmasq chrony` on the
   relevant nodes (`dnsmasq` on `sre-node-2` only; `chrony` on both) — `sudo` required,
   agent will not run it.
3. Phase 5B: configure `dnsmasq`'s 6 `.lab` records (bound to `192.168.56.12`, not a
   wildcard, to avoid the `systemd-resolved` port-53 collision flagged in
   `phase-05-dns-time-plan.md` §6), point both nodes' resolvers at it, verify with
   `dig`/`nslookup` from both nodes.
4. Phase 5B: verify `chronyc tracking`/`sources` on both nodes, confirm real service
   `curl`s work via the new `.lab` hostnames, save evidence under `screenshots/phase-05/`.
   Then deliberately reproduce the DNS-down and time-sync-down cases
   (`troubleshooting/case-04-dns-time-sync-issues.md`) with real output.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, and `INTERVIEW_NOTES.md` for Phase 5B once
   verified; mark Phase 5 DONE (Phase 5 now covers both DNS and time sync — the original
   standalone "Phase 6 — NTP/chrony" is merged into it, see AGENT_PROGRESS.md), then start
   Phase 7 (Bash/Python automation).
