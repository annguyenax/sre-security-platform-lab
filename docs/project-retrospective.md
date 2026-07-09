# Project Retrospective

## 1. What went well

The evidence-based discipline held up across all 11 phases: every claim of "it works"
is backed by a real, saved command output, and every place reality differed from the
plan (there were several) got documented rather than quietly edited to match the
original assumption. The phase-by-phase structure, with an explicit plan sub-phase
before every implementation sub-phase, meant risky changes (SSH hardening, the UFW
firewall rollout) were never improvised — the rollback plan existed before the first
command ran. The habit of writing a proactive troubleshooting runbook *before*
deliberately inducing a failure, established from Phase 2 onward, meant every
deliberate test had a diagnostic plan ready, not one written after the fact to explain
what happened.

## 2. What surprised us

- HAProxy returned `503 Service Unavailable`, not the `502 Bad Gateway` originally
  planned for, when both backends were stopped — a more precise HAProxy behavior than
  assumed (`rca/incident-01`).
- Grafana Alloy recovered a log line from an outage window *retroactively* once it
  restarted, rather than the permanent loss the original plan assumed
  (`rca/incident-03`).
- `systemctl is-active ufw` reported "active" on both nodes well before any firewall
  rule was ever written — a misleading signal from a systemd oneshot unit, not an
  actual "is UFW enforcing anything" answer (found during Phase 9B's audit).
- A new SSH hardening config file silently failed to override an existing setting on
  one node, due to how OpenSSH loads config files in order — caught before any live
  reload (`rca/incident-05`).
- A health-check script's own `grep` pattern matched SSH's own error text, producing a
  false positive discovered while testing something unrelated (`rca/incident-04`).

## 3. What tradeoffs were made

- A single shared admin account (`sre`) on both nodes, rather than a proper
  least-privilege multi-user model — acceptable for a 2-node lab with one operator, not
  something a real multi-user production environment should copy.
- No redundant DNS or NTP server — `sre-node-2` is a deliberate single point of failure
  for both, matching this lab's 2-node scope rather than building out redundancy a
  small lab doesn't need.
- Several observability services (Prometheus, Grafana, Loki, `node_exporter`) still
  bind to all interfaces (`0.0.0.0`) rather than the host-only interface specifically —
  UFW now provides a network-layer control on top of this, but the services' own bind
  addresses were not narrowed as a separate step.
- `fail2ban` and `auditd` were both deliberately not installed — no evidence of
  brute-force SSH attempts existed to justify `fail2ban`, and `auditd`'s verbose,
  continuous logging risked refilling disk space that had just been freed up on
  `sre-node-2`.

## 4. What is intentionally not production-grade

This project explicitly does not use Kubernetes, a public cloud provider, Terraform, or
any CI/CD pipeline — all out of scope by design, not by oversight (see
`PROJECT_BRIEF.md`'s non-goals). There is no high-availability path for the
observability node itself (`sre-node-2`) — if it goes down, monitoring, logging, DNS,
and the Ansible control node all go down together, a real single point of failure
accepted for a 2-node lab's scope. One Docker/UFW interaction question — whether
Docker's own `iptables` rules could let genuinely denied traffic through for a
Docker-published port — was left honestly unresolved after the firewall rollout, rather
than assumed safe without a way to test it (`rca/incident-06`).

## 5. What would be improved next

In priority order: (1) scope the `*`-bound observability services to the host-only
interface specifically, closing the gap UFW currently covers only at the network layer;
(2) resolve the still-open decision on Loki's gRPC port (`9096`) — currently
deliberately not firewall-allowed since nothing uses it, but worth a concrete decision
if a real use case appears; (3) add `fail2ban` if real evidence of brute-force attempts
ever appears in the auth logs; (4) if this lab's scope ever grows past 2 nodes,
introduce redundancy for DNS/NTP rather than a single control/observability node.

## A note on framing

This is a **production-style, lab-scale** project: it uses the same tools and
operational patterns a small production environment would, deployed and verified with
real evidence — but it is not itself production-ready, and every section above exists
so that distinction is never left implicit.
