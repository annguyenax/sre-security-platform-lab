<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §2/§3 for the rationale. Phase 11B fills in the real prose
under each heading below, using only facts already documented in AGENT_PROGRESS.md,
DECISIONS.md, rca/, and the phase READMEs — no new claims invented here.

Purpose of this document, distinct from the top-level README: the README must stay
short enough that a recruiter reads the whole thing (docs/phase-11-plan.md §3). This
document is the fuller narrative version — more technical depth, still written for a
non-specialist reader, for anyone who wants more than the README but isn't ready to read
every phase log yet.
-->

# Final Project Summary — Mini SRE & Security Platform Lab

## 1. What this project is

<Phase 11B: 2–3 paragraphs. What was built, on what infrastructure, over what
timeframe, targeting which role. Draws from PROJECT_BRIEF.md's goal statement.>

## 2. Why it was built this way

<Phase 11B: the reasoning behind the 2-VM design, phase-by-phase structure, and
evidence-based discipline — drawing from architecture/architecture.md §2 and this
project's own working agreement in CLAUDE.md.>

## 3. Architecture

<Phase 11B: the real, current topology — reuse/update architecture/ascii-diagram.md,
correcting it to reflect what was actually built (HAProxy not Nginx, dnsmasq not bind9,
Grafana Alloy not Promtail) rather than the original open-options version.>

## 4. What was built, phase by phase

<Phase 11B: one paragraph per phase (2 through 10), each ending with a link to the
relevant AGENT_PROGRESS.md section and evidence folder. Not a full log replay — a
summary with pointers to depth.>

- Phase 2 — HA web service (Docker + HAProxy)
- Phase 3 — Monitoring (Prometheus + Grafana + node_exporter)
- Phase 4 — Centralized logging (Loki + Grafana Alloy)
- Phase 5 — DNS + time sync (dnsmasq + chrony)
- Phase 7 — Automation (Bash + Python health checks)
- Phase 8 — Ansible read-only validation
- Phase 9 — Hardening (SSH password-auth disabled, UFW firewall)
- Phase 10 — Troubleshooting & RCA reports

## 5. Real incidents and what they proved

<Phase 11B: a condensed version of rca/incident-summary-table.md — the 6 selected
incidents, one line each, linking to the full RCA report.>

## 6. How to verify this project is real, not simulated

<Phase 11B: the exact commands a technical reviewer could run (health-check.sh,
ansible-playbook validate-all.yml), plus where all raw evidence lives
(screenshots/phase-0N/).>

## 7. Skills demonstrated

<Phase 11B: link to docs/skills-mapping.md rather than repeating the table here.>

## 8. Honest limitations

<Phase 11B: link to docs/project-retrospective.md §4 rather than repeating it here —
this document should point to the retrospective, not duplicate it.>
