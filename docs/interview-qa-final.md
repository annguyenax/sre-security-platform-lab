<!--
OUTLINE ONLY — Phase 11A planning artifact, not final content.
See docs/phase-11-plan.md §7. Phase 11B writes each real answer by consolidating the
cited source below, not from memory — cross-check against the cited file before
finalizing, same discipline as the RCA evidence cross-check in Phase 10B.
-->

# Final Interview Q&A

Each question below is tagged with exactly where its real answer already lives in this
repo. Phase 11B's job is consolidation into one interview-ready document, not inventing
new justifications.

## Why did you choose HAProxy (over Nginx)?

**Source:** `DECISIONS.md` — "Load balancer: HAProxy vs Nginx" entry.
<Phase 11B: consolidated answer here.>

## Why Prometheus/Grafana?

**Source:** `monitoring/phase-03-plan.md`, `DECISIONS.md`'s Phase 3 entries.
<Phase 11B: consolidated answer here.>

## Why Loki/Alloy instead of ELK?

**Source:** `DECISIONS.md` — "Logging stack: Loki + Grafana Alloy vs ELK/EFK" and
"Log collector: Grafana Alloy, not Promtail."
<Phase 11B: consolidated answer here.>

## Why dnsmasq instead of bind9?

**Source:** `DECISIONS.md` — "Internal DNS: dnsmasq vs bind9."
<Phase 11B: consolidated answer here.>

## Why chrony instead of systemd-timesyncd?

**Source:** `DECISIONS.md` — "Time sync: chrony vs systemd-timesyncd."
<Phase 11B: consolidated answer here.>

## What did Ansible add beyond the Bash/Python scripts?

**Source:** `INTERVIEW_NOTES.md` Phase 8A section, `ansible/phase-08-plan.md` §1.
<Phase 11B: consolidated answer here.>

## What was the hardest bug you ran into?

**Source:** candidates — `rca/incident-05-ssh-hardening-config-order.md` (OpenSSH
Include ordering) or `rca/incident-04-automation-false-positive.md` (the `grep`
false positive). <Phase 11B: pick one as the primary answer, mention the other
briefly as a runner-up — don't try to tell both stories at full length in one answer.>

## How did you avoid locking yourself out during SSH/UFW hardening?

**Source:** `troubleshooting/case-07-hardening-lockout-or-service-breakage.md`,
`hardening/phase-09-plan.md` §6, `rca/incident-06-firewall-rollout-validation.md`.
<Phase 11B: consolidated answer here — the "keep the old session open, verify a new one
before closing it" discipline is the core of this answer.>

## What would you improve if this were production?

**Source:** `docs/project-retrospective.md` §4/§5 (this round's outline).
<Phase 11B: consolidated answer here — must say "production-style"/"lab-scale," never
imply this lab is itself production-ready.>

## (Reserve slot) Any question the interviewer asks that isn't listed above

<Phase 11B note: this document covers the anticipated core questions; it is not meant
to be exhaustive. If a real interview surfaces a good question not listed here, add it
after the fact rather than trying to predict every possible question in advance.>
