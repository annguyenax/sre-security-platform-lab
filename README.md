# Mini SRE & Security Platform Lab

A 2-node Linux lab, built, broken on purpose, fixed, hardened, and documented, that
reproduces the core responsibilities of a **System Intern (SRE & Security Platform)**
role: high-availability web service, monitoring, centralized logging, DNS/NTP,
automation, and OS/network hardening, all on free tooling (2 Ubuntu VMs + Docker
Compose, no paid cloud, no Kubernetes).

Every claim in this README links to real, saved command output; nothing here is
simulated or described from memory. See "How to verify this lab" below to run the same
checks yourself.

## What this lab demonstrates

- A load-balanced, self-healing web service: HAProxy in front of two app instances,
  with real failover and health-check behavior proven by deliberately stopping
  backends. (Phase 2; [RCA](rca/incident-01-haproxy-backend-failure.md))
- Full observability: Prometheus and Grafana dashboards plus Loki/Grafana Alloy
  centralized logs, with a real target-down-and-recovery test and a real cross-host
  log pipeline proof. (Phase 3/4; [RCA-02](rca/incident-02-prometheus-target-down.md),
  [RCA-03](rca/incident-03-logging-pipeline-down.md))
- Internal DNS and time sync: `dnsmasq` serving 6 internal `.lab` records, `chrony`
  keeping both nodes' clocks in agreement. (Phase 5)
- Automation, two layers deep: Bash/Python health checks, then Ansible read-only
  validation on top, both catching real bugs during their own testing. (Phase 7/8;
  [RCA-04](rca/incident-04-automation-false-positive.md))
- OS and network hardening: SSH password authentication disabled, UFW firewall enabled
  on both nodes with a narrow per-service allow-list, rolled out one node at a time
  with zero lockouts. (Phase 9; [RCA-05](rca/incident-05-ssh-hardening-config-order.md),
  [RCA-06](rca/incident-06-firewall-rollout-validation.md))
- Real incident documentation: 6 full RCA reports and 8 troubleshooting runbooks,
  covering both deliberately-induced failures and mistakes found in this project's own
  tooling. (Phase 10; [rca/](rca/README.md))

## Architecture

```
 sre-node-1 (edge)                          sre-node-2 (core/observability)
 192.168.56.11                              192.168.56.12
 -----------------------                    -----------------------------
 HAProxy :80 --> app1/app2                  Prometheus :9090 <-- scrapes both nodes
   + stats/metrics :8404                    Grafana    :3000
 node_exporter :9100                        Loki :3100  <-- logs from both nodes
 Alloy (Docker) -> ships container logs     dnsmasq :53  (6 .lab records + upstream)
 chrony (NTP client)                        chrony (NTP client)
 UFW: deny-in default, narrow allow-list    Ansible control node (Phase 8)
                                             UFW: deny-in default, narrow allow-list

        Both connected via a VMware host-only network (192.168.56.0/24);
        separate NAT adapters per node for package installs only.
```

Full diagram and what changed from the original design:
[architecture/ascii-diagram.md](architecture/ascii-diagram.md). Tool choices and why:
[DECISIONS.md](DECISIONS.md).

## Tech stack

Ubuntu 22.04 LTS, VMware Workstation, Docker Compose, HAProxy, Prometheus, Grafana,
Loki, Grafana Alloy, dnsmasq, chrony, Bash, Python (standard library only), Ansible, UFW.

## Phase-by-phase highlights

| Phase | What it built | Real finding |
|---|---|---|
| 2 | HAProxy + 2 backends, Docker Compose | Expected `502`, got `503`, the more precise HAProxy behavior |
| 3 | Prometheus + Grafana + `node_exporter` | Target-down test: isolated detection, automatic recovery, exactly as designed |
| 4 | Loki + Grafana Alloy, cross-host log pipeline | Logs from an outage window recovered retroactively, differently than planned |
| 5 | `dnsmasq` + `chrony` | `.lab` DNS failed immediately when stopped; external DNS kept working via a resolver fallback |
| 7 | Bash/Python health-check automation | A case-insensitive `grep` matched SSH's own error text, a real false positive, found and fixed |
| 8 | Ansible read-only validation | A host-key mismatch and a `group_vars` path quirk, both caught before they caused a false result |
| 9 | SSH password-auth disabled + UFW firewall | A config-ordering bug silently no-op'd the SSH change on one node, caught before any reload; UFW rollout validated in both allow and deny directions |
| 10 | 6 RCA reports + 8 troubleshooting runbooks | Turned the findings above into recruiter-readable incident reports |

Full real history, commands, and evidence pointers for every phase:
[AGENT_PROGRESS.md](AGENT_PROGRESS.md).

## Evidence and RCA reports

- [`rca/`](rca/README.md): 6 full incident/RCA reports plus a one-page summary table.
- [`troubleshooting/`](troubleshooting/README.md): 8 proactive diagnostic runbooks.
- [`screenshots/`](screenshots/): real, saved command output for every phase
  (`phase-02/` through `phase-11/`), the receipts behind every claim in this README.

## How to verify this lab

From the Windows host, with SSH access to both nodes:

```bash
bash automation/scripts/health-check.sh
# Ansible, from the control node (sre-node-2):
ansible-playbook -i ansible/inventory.ini ansible/playbooks/validate-all.yml
```

Both are read-only, safe to re-run any number of times, and were run as the final
verification step for every phase in this project; see `screenshots/phase-*/` for real
output from every run.

## Key incidents and lessons learned

The short version (full reports linked above):

1. HAProxy returned 503, not the 502 originally planned for, a real correction to an
   assumption, not a bug. ([RCA-01](rca/incident-01-haproxy-backend-failure.md))
2. Loki/Alloy recovered logs from an outage window automatically on restart, better
   than expected, but explicitly not assumed to generalize.
   ([RCA-03](rca/incident-03-logging-pipeline-down.md))
3. A health-check script's own `grep` produced a false positive, matched from an SSH
   error message, found while testing something else entirely.
   ([RCA-04](rca/incident-04-automation-false-positive.md))
4. An SSH hardening config silently failed to apply on one node due to file-load
   ordering, caught by checking the effective config before ever reloading the live
   service. ([RCA-05](rca/incident-05-ssh-hardening-config-order.md))
5. The UFW firewall rollout was validated in both directions, confirming allowed
   traffic passes and a deliberately-unallowed port is genuinely blocked, not just
   unlisted. ([RCA-06](rca/incident-06-firewall-rollout-validation.md))

## Skills demonstrated

See [docs/skills-mapping.md](docs/skills-mapping.md) for the full JD-keyword-to-evidence
table.

## Limitations and future work

This is a production-style, lab-scale project: it uses the same tools and operational
patterns a small production environment would, but it is not itself production-ready.
Explicitly out of scope: Kubernetes, public cloud, CI/CD pipelines, Terraform. Known,
honestly-stated limitations: a single admin account rather than least-privilege
multi-user; no redundant DNS/NTP server (`sre-node-2` is a single point of failure by
design); some observability services still bind to all interfaces rather than the
host-only interface specifically; one Docker/UFW interaction question from the firewall
rollout was left honestly unresolved rather than assumed safe. Full discussion:
[docs/project-retrospective.md](docs/project-retrospective.md).

## Project management files

- [CLAUDE.md](CLAUDE.md): how the AI assistant works in this repo.
- [PROJECT_BRIEF.md](PROJECT_BRIEF.md): goal, constraints, target role, success criteria.
- [AGENT_PROGRESS.md](AGENT_PROGRESS.md): full phase-by-phase log.
- [DECISIONS.md](DECISIONS.md): every tool/architecture decision and its rationale.
- [TODO.md](TODO.md): next 5 tasks only, not a full backlog.
- [INTERVIEW_NOTES.md](INTERVIEW_NOTES.md): talking points and Q&A per phase.
- [docs/interview-qa-final.md](docs/interview-qa-final.md): the consolidated final Q&A.
- [docs/cv-bullets.md](docs/cv-bullets.md): CV/resume bullet versions.

## Repo map

| Path | Purpose |
|---|---|
| [architecture/](architecture/README.md) | Network/VM topology, diagrams, design notes |
| [docker/](docker/README.md) | Docker Compose stack(s): app, load balancer, exporters |
| [ansible/](ansible/README.md) | Read-only validation playbooks |
| [monitoring/](monitoring/README.md) | Prometheus, Grafana, Node Exporter configs and dashboards |
| [logging/](logging/README.md) | Loki + Grafana Alloy configuration |
| [dns-time/](dns-time/) | `dnsmasq` + `chrony` configuration |
| [automation/](automation/README.md) | Bash/Python health-check scripts |
| [hardening/](hardening/README.md) | SSH hardening + UFW firewall configs |
| [troubleshooting/](troubleshooting/README.md) | Proactive incident runbooks |
| [rca/](rca/README.md) | Final incident/RCA reports |
| [screenshots/](screenshots/) | Real evidence captured during every phase |
| [docs/](docs/README.md) | CV bullets, interview prep, learning write-ups |

## Learning write-ups

- [docs/learning/phase-02-03-explained-for-beginners.md](docs/learning/phase-02-03-explained-for-beginners.md):
  a from-scratch, beginner-friendly walkthrough (in Vietnamese) of every phase in this
  project, written for someone new to SRE/infrastructure.

## Status

All planned phases (2 through 11) are complete. See
[AGENT_PROGRESS.md](AGENT_PROGRESS.md) for the full real history.
