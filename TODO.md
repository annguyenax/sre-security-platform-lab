# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 11A (final packaging planning) is DONE — see `docs/phase-11-plan.md`. Phase 11B
(writing the real README/CV/interview content) has NOT started. The live `README.md`
has not been rewritten yet.

1. Phase 11B: refresh `architecture/ascii-diagram.md` (and `architecture.md`) to reflect
   what was actually built — HAProxy (not Nginx), dnsmasq (not bind9), Grafana Alloy
   (not Promtail) — a real "plan vs. final build" gap found while grounding Phase 11A's
   plan, corrected here rather than left stale in the future README's architecture
   section.
2. Phase 11B: rewrite the top-level `README.md` per `docs/phase-11-plan.md` §3's
   11-section structure — recruiter-first, scannable, linking out to depth rather than
   inlining everything.
3. Phase 11B: write the real content for the 6 outline docs
   (`docs/final-project-summary.md`, `docs/cv-bullets.md`,
   `docs/interview-demo-script.md`, `docs/interview-qa-final.md`,
   `docs/skills-mapping.md`, `docs/project-retrospective.md`), consolidating from
   existing `DECISIONS.md`/RCA/`INTERVIEW_NOTES.md` sources per §7's citation table —
   not inventing new claims.
4. Phase 11B: run the 5-step final verification from `phase-11-plan.md` §11
   (health-check.sh, Ansible validate-all, README link check, CV-bullet overclaim
   check, Q&A-vs-implementation cross-check) and save the 4 planned evidence files
   under `screenshots/phase-11/`.
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 11B is verified; mark Phase 11 — and the whole project's phase list — complete.
