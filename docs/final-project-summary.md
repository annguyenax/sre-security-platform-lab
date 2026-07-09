# Final Project Summary — Mini SRE & Security Platform Lab

## 1. What this project is

This is a 2-node Linux lab built over 11 phases to demonstrate the core
responsibilities of a **System Intern (SRE & Security Platform)** role
(GreenNode/VNG-style JD): a high-availability web service, full observability
(metrics + logs), internal DNS/NTP, two layers of automation, OS/network hardening, and
documented incident response. Everything runs on two real Ubuntu 22.04 VMs under VMware
Workstation, with no paid cloud and no Kubernetes.

## 2. Why it was built this way

The project follows one working agreement throughout (see `CLAUDE.md`): work phase by
phase, never all at once; inspect the real state before changing anything; never
fabricate command output; and treat every deliberate failure as an opportunity for a
documented finding, not something to quietly patch over. Two real VMs were chosen over
a single-host container simulation specifically because the target role's JD calls out
VM, systemd, TCP/IP, DNS, and NTP/chrony as real skills — best demonstrated with two
independent Linux hosts that actually have to route traffic, resolve names, and sync
clocks with each other, not containers sharing one kernel.

## 3. Architecture

`sre-node-1` (192.168.56.11, edge/application node): HAProxy load-balancing two app
instances, `node_exporter`, Grafana Alloy (Docker, ships container logs), `chrony`, UFW
firewall. `sre-node-2` (192.168.56.12, core/observability/control node): Prometheus,
Grafana, Loki, `node_exporter`, `dnsmasq`, Grafana Alloy (native, ships journal logs),
`chrony`, the Ansible control node, UFW firewall. Both connect over a VMware host-only
network (`192.168.56.0/24`) for all lab traffic, with separate NAT adapters used only
for package installs. Full diagram: `architecture/ascii-diagram.md`.

## 4. What was built, phase by phase

- **Phase 2 — HA web service:** HAProxy (`haproxy:2.8-alpine`) load-balancing two
  `traefik/whoami` backends via Docker Compose, with round-robin and failover proven by
  real `curl` loops and a deliberate backend outage. Real finding: stopping both
  backends returned HTTP `503`, not the originally planned `502` — a more precise
  HAProxy behavior, not a bug. See `rca/incident-01-haproxy-backend-failure.md`.
- **Phase 3 — Monitoring:** Prometheus + Grafana + `node_exporter`, native systemd on
  `sre-node-2`, Docker on `sre-node-1`. HAProxy's own built-in Prometheus exporter used
  instead of a separate sidecar. A deliberate target-down test confirmed isolated
  failure detection and fully automatic recovery. See
  `rca/incident-02-prometheus-target-down.md`.
- **Phase 4 — Centralized logging:** Loki + Grafana Alloy (chosen over Promtail, which
  is EOL as of 2026) collecting Docker container logs on `sre-node-1` and the system
  journal on `sre-node-2`, all queryable in one place. A deliberate Alloy outage showed
  logs recovering retroactively once Alloy restarted — different from the original
  "permanent loss" assumption. See `rca/incident-03-logging-pipeline-down.md`.
- **Phase 5 — DNS + time sync:** `dnsmasq` serving 6 internal `.lab` records (chosen
  over `bind9` for simplicity), `chrony` keeping both nodes' clocks in agreement (chosen
  over `systemd-timesyncd` for better re-convergence after a clock gap). Real finding:
  stopping `dnsmasq` broke `.lab` resolution immediately but external DNS kept working
  via `systemd-resolved`'s per-link fallback.
- **Phase 7 — Bash/Python automation:** Health-check scripts covering every prior
  phase, run from the Windows host, Python limited to the standard library. A
  case-insensitive `grep` in the HAProxy check matched SSH's own error text, producing
  a false `PASS` — found and fixed the same session. See
  `rca/incident-04-automation-false-positive.md`.
- **Phase 8 — Ansible read-only validation:** A second automation layer on top of
  Phase 7, using `sre-node-2` as the control node with its own dedicated SSH key. Found
  a host-key mismatch (hostname vs. IP) and a `group_vars`-resolves-relative-to-inventory
  quirk during its own setup and testing.
- **Phase 9 — Hardening:** SSH password authentication disabled on both nodes (keys
  only), then UFW enabled on both nodes with a narrow, per-service allow-list, rolled
  out one node at a time. A config-file-ordering bug silently prevented the SSH change
  from taking effect on one node — caught by checking the effective config before ever
  reloading the live service. The firewall rollout was validated in both directions:
  allowed traffic passes, a deliberately-unallowed port is genuinely blocked. See
  `rca/incident-05-ssh-hardening-config-order.md` and
  `rca/incident-06-firewall-rollout-validation.md`.
- **Phase 10 — RCA reports:** Six of the real findings above turned into
  interview-ready RCA reports, plus 8 proactive troubleshooting runbooks covering both
  induced failures and mistakes found in this project's own tooling.

## 5. Real incidents and what they proved

See `rca/incident-summary-table.md` for the full one-page index; the short version is
in the top-level `README.md`'s "Key incidents and lessons learned" section.

## 6. How to verify this project is real, not simulated

```bash
bash automation/scripts/health-check.sh
ansible-playbook -i ansible/inventory.ini ansible/playbooks/validate-all.yml
```

Both are read-only and safe to re-run. Every phase's real command output is saved under
`screenshots/phase-0N/` — nothing in this project's claims is asserted without a
corresponding saved file.

## 7. Skills demonstrated

See `docs/skills-mapping.md` for the full JD-keyword-to-evidence table.

## 8. Honest limitations

See `docs/project-retrospective.md` §4 for the full, honest list. In short: this is a
**production-style, lab-scale** project — no Kubernetes, no public cloud, no CI/CD, a
single admin account, no redundant DNS/NTP server, and at least one interaction
question (Docker's own `iptables` rules vs. UFW) left explicitly unresolved rather than
assumed safe.
