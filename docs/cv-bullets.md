# CV / Resume Bullets

Every bullet below traces to a real phase, `DECISIONS.md` entry, or RCA report — see
`docs/final-project-summary.md` and `rca/incident-summary-table.md` for the full
evidence behind each claim. None of these say "production-ready"; the accurate phrase
used throughout is "production-style" / "lab-scale."

## Tier 1 — Short version (one CV line)

Built and hardened a 2-node Linux SRE lab (HAProxy load balancing, Prometheus/Grafana/
Loki observability, Ansible automation, UFW firewall) with 6 documented incident/RCA
reports — [repo link].

## Tier 2 — Strong 2–3 bullet version (for SRE/Security Platform role applications)

- Designed and deployed a production-style, load-balanced web service on two Ubuntu
  VMs (HAProxy + Docker Compose), verifying round-robin distribution, automatic
  failover, and health-check behavior with real, reproducible tests.
- Built a full observability stack (Prometheus, Grafana, Loki, Grafana Alloy) and two
  layers of automation (Bash/Python health checks, Ansible read-only validation),
  catching and fixing a real false-positive bug in the automation layer itself before
  it could mask a genuine outage.
- Hardened both nodes (SSH key-only authentication, UFW firewall with a per-service
  allow-list) and documented 6 real incidents as interview-ready RCA reports, including
  a config-ordering bug caught before it ever reached a live service.

## Tier 3 — Detailed version (GitHub/portfolio README or LinkedIn "Projects" long-form)

Built a 2-node Ubuntu SRE/Security Platform lab from scratch — VMware Workstation, a
private host-only network, and a NAT path for package installs — to reproduce the
day-to-day responsibilities of an SRE/Security Platform internship: a load-balanced
web service (HAProxy + Docker Compose), full observability (Prometheus, Grafana, Loki,
Grafana Alloy), internal DNS/NTP (dnsmasq, chrony), two layers of automation (Bash/
Python health checks, then Ansible read-only validation on top), and OS/network
hardening (SSH password-auth disabled, UFW firewall with a narrow allow-list).

What sets this project apart from a typical tutorial-following build is its evidence
discipline: every claim is backed by saved, real command output, and every deviation
from the original plan is documented rather than hidden. Concrete examples: HAProxy
returned `503 Service Unavailable` instead of the originally planned `502 Bad Gateway`
when both backends were stopped — a real correction, not a bug; a health-check
script's own `grep` pattern matched SSH's error text and produced a false positive,
found and fixed the same session; an SSH hardening change silently failed to apply on
one node due to a config-file-loading order issue, caught by checking the effective
configuration before ever reloading the live SSH daemon; and the UFW firewall rollout
was validated in both directions — confirming not just that allowed traffic passes, but
that a deliberately-unallowed port is genuinely blocked.

The project produced 6 full RCA (root cause analysis) reports and 8 proactive
troubleshooting runbooks, all linked from the repo's `rca/` and `troubleshooting/`
folders, with every claim traceable to a real evidence file under `screenshots/`. It is
explicitly a production-style, lab-scale project — no Kubernetes, no public cloud, no
CI/CD — built to demonstrate real operational judgment at a scale that stays fully
explainable in an interview.

## Quality checklist (applied to all three tiers above)

- [x] No "production-ready" — "production-style"/"lab-scale" used instead.
- [x] No Kubernetes/cloud claims — this project explicitly does not use either.
- [x] Every claim traces to a real phase, `DECISIONS.md` entry, or RCA report.
- [x] No buzzword stuffing — real tool names only (HAProxy, Prometheus, Grafana, Loki,
      Alloy, dnsmasq, chrony, Ansible, UFW), no generic "cloud-native"/"enterprise-grade"
      filler.
- [x] Each tier reads as a real sentence, not a keyword list.
