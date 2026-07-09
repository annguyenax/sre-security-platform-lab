<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §8. Phase 11B writes honest, specific content under each
heading — this document exists specifically so limitations have a clear home instead of
being omitted from the README/CV materials.
-->

# Project Retrospective

## 1. What went well

<Phase 11B: the evidence-based discipline (never fabricating output, since Phase 1),
the phase-by-phase structure with explicit planning-before-implementation, the habit of
writing troubleshooting runbooks proactively before inducing a failure.>

## 2. What surprised you

<Phase 11B: collect this project's own real, already-documented surprises into one
place — HAProxy 502→503 (`rca/incident-01`), Alloy's retroactive log recovery
(`rca/incident-03`), the `ufw`/`systemctl is-active` gap (Phase 9B), the SSH
config-ordering bug (`rca/incident-05`). Not new content — a curated collection of what
already exists.>

## 3. What tradeoffs you made

<Phase 11B: e.g. a single-admin-account model instead of least-privilege multi-user;
no redundant DNS/NTP server (single point of failure on `sre-node-2`, accepted per
`DECISIONS.md`'s own stated reasoning); accepting `*`-bound observability services
rather than scoping every listener to the host-only interface (Phase 9B finding, not
yet acted on).>

## 4. What is intentionally not production-grade

<Phase 11B: no Kubernetes, no public cloud (PROJECT_BRIEF.md's explicit non-goals); no
HA for the observability node itself (`sre-node-2` is a single point of failure by
design, per `DECISIONS.md`'s "DNS server placement" entry); no `fail2ban`/`auditd`
(deferred per `DECISIONS.md`'s own stated reasoning — no evidence of brute-force
attempts, disk still limited — not an oversight); the still-open Docker/UFW deny-side
question from `rca/incident-06`.>

## 5. What you would improve next

<Phase 11B: a short, honest, prioritized list — e.g. (1) scope `*`-bound services to
the host-only interface, (2) resolve the Loki gRPC allow/deny decision with a real use
case instead of leaving it open, (3) add `fail2ban` if real brute-force evidence ever
appears, (4) consider a second control node or DNS/NTP redundancy if this lab's scope
ever grows beyond 2 nodes.>

## Quality note for Phase 11B

This document is the honest counterweight to the README/CV bullets' necessarily
promotional framing — it should say "production-style, not production-ready" in its own
words at least once, matching `docs/phase-11-plan.md` §9's quality rule.
