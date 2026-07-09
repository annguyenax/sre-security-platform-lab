<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §4 and §9 (quality rules) before writing real bullet text in
Phase 11B. Every bullet must trace to a real phase/DECISIONS.md entry/RCA report — no
new claims invented here, no "production-ready," no Kubernetes/cloud claims.
-->

# CV / Resume Bullets

## Tier 1 — Short version (one CV line)

<Phase 11B: a single sentence. Must name the role-relevant technologies and the single
strongest, evidence-backed outcome. Target: fits one line on a real CV, not a paragraph
disguised as a bullet.>

- Draft target: names the 2-node lab, HA + observability + automation + hardening in
  one breath, links to the repo.

## Tier 2 — Strong 2–3 bullet version (for SRE/Security Platform role applications)

<Phase 11B: 2–3 bullets, each pairing a concrete build with a concrete, evidence-backed
outcome. Suggested split, one bullet per theme:>

1. <HA web service + full observability stack bullet — HAProxy, Prometheus, Grafana,
   Loki/Alloy, with a real verified-failure-detection claim (Phase 2/3/4, e.g.
   `rca/incident-02`).>
2. <Automation bullet — Bash/Python health checks + Ansible read-only validation, with
   a real bug-caught-before-shipping claim (e.g. `rca/incident-04`).>
3. <Hardening + incident-response bullet — SSH hardening + UFW firewall + 6 documented
   RCA reports, with a real caught-before-reload claim (e.g. `rca/incident-05`,
   `rca/incident-06`).>

## Tier 3 — Detailed version (GitHub/portfolio README or LinkedIn "Projects" long-form)

<Phase 11B: the fuller narrative version, allowed to name specific real findings as
evidence of depth (the 503-not-502 correction, the SSH config-ordering bug, the UFW
allow/deny validation) — not just a list of tool names. Should read like a condensed
version of docs/final-project-summary.md, not a repeat of Tier 2 in more words.>

## Quality checklist (apply before finalizing any tier — see phase-11-plan.md §9)

- [ ] No "production-ready" — use "production-style" or "lab-scale" instead.
- [ ] No Kubernetes/cloud claims — this project explicitly does not use either.
- [ ] Every claim traces to a real phase, `DECISIONS.md` entry, or RCA report.
- [ ] No buzzword stuffing — name real tools, not generic category words.
- [ ] Each tier read aloud once — does it sound like a real sentence a recruiter would
      believe, not a keyword list?
