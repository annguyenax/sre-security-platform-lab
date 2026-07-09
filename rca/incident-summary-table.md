# RCA Incident Summary Table

A one-page index across all 6 RCA reports — for a quick skim before reading any one in
full. See each linked report for the complete Summary/Impact/Detection/Timeline/Root
cause/etc.

| # | Incident | Phase | Expected | Actual | Report |
|---|---|---|---|---|---|
| 01 | HAProxy backend failure | 2B | `502 Bad Gateway` | `503 Service Unavailable` (no server available, a distinct HAProxy failure mode) | [incident-01](incident-01-haproxy-backend-failure.md) |
| 02 | Prometheus target down | 3B | Isolated detection + automatic recovery | Confirmed exactly as expected — one target down, others unaffected, self-healed in one scrape interval | [incident-02](incident-02-prometheus-target-down.md) |
| 03 | Logging pipeline down | 4B | Logs written during the outage permanently lost | Recovered retroactively once Alloy restarted (re-reads Docker's retained log file) — not guaranteed if the log file had rotated | [incident-03](incident-03-logging-pipeline-down.md) |
| 04 | Automation false positive | 7B | A health-check script should fail cleanly when SSH is broken | A case-insensitive `grep` matched SSH's own error text, producing a false `PASS` | [incident-04](incident-04-automation-false-positive.md) |
| 05 | SSH hardening config order | 9C | A new SSH drop-in file overrides cloud-init's setting | `99-lab-hardening.conf` silently lost to `50-cloud-init.conf`; `sshd -T` caught it before any reload | [incident-05](incident-05-ssh-hardening-config-order.md) |
| 06 | Firewall rollout validation | 9E | UFW enforces the configured allow-list | Confirmed on both allow and deny sides — including a deliberately-not-allowed port genuinely blocked | [incident-06](incident-06-firewall-rollout-validation.md) |

## Two real findings that stayed as detailed case notes, not full RCA reports

- **DNS/time-sync findings** (Phase 5B) — `.lab` names failed immediately when `dnsmasq`
  was stopped, but external domains kept resolving via `systemd-resolved`'s per-link DNS
  fallback; `chronyc tracking` returned `506 Cannot talk to daemon` (not "stale data") when
  `chronyd` was stopped. See
  [`troubleshooting/case-04-dns-time-sync-issues.md`](../troubleshooting/case-04-dns-time-sync-issues.md).
- **Ansible validation issues** (Phase 8B) — a host-key mismatch between hostname- and
  IP-based SSH connections to the same machine, and `group_vars` resolving relative to
  the inventory file's directory rather than the playbook's. See
  [`troubleshooting/case-06-ansible-validation-failure.md`](../troubleshooting/case-06-ansible-validation-failure.md).

Both are real, well-evidenced findings — they were left out of the full-RCA set because
their existing case files already tell the story in full detail; see
[`phase-10-plan.md`](phase-10-plan.md) §5 for the reasoning.
