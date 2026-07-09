# Mini SRE & Security Platform Lab

A hands-on, interview-explainable lab that reproduces the core responsibilities of a
**System Intern (SRE & Security Platform)** role: high-availability web services, monitoring,
centralized logging, DNS/NTP, Linux hardening, and automation — all built on free tooling
(2 Ubuntu VMs + Docker Compose, no paid cloud).

## Why this project exists

This repo is a structured, 7–10 day build used to prepare a CV project and interview talking
points for SRE/Infrastructure internship applications (GreenNode/VNG target JD). It is built
**phase by phase**, not all at once — see [AGENT_PROGRESS.md](AGENT_PROGRESS.md) for the phase
plan and current status.

## Scope (JD keywords covered)

Linux CLI, systemd, process/permission/package management, TCP/IP, DNS, NTP/chrony,
HAProxy/Nginx load balancing, tcpdump, ss, netstat, dig, curl, Docker Compose, VMs, Bash,
Python, Ansible basics, Prometheus, Grafana, Loki/Promtail (or ELK), OS hardening,
troubleshooting, RCA, incident runbooks, automation.

Explicitly **out of scope**: Kubernetes, public cloud, Terraform, or any unnecessary
over-engineering.

## Repo map

| Path | Purpose |
|---|---|
| [architecture/](architecture/README.md) | Network/VM topology, diagrams, design notes |
| [docker/](docker/README.md) | Docker Compose stack(s): app, load balancer, exporters |
| [ansible/](ansible/README.md) | Playbooks/roles for automating VM configuration |
| [monitoring/](monitoring/README.md) | Prometheus, Grafana, Node Exporter configs & dashboards |
| [logging/](logging/README.md) | Loki/Promtail or ELK configuration |
| [scripts/](scripts/README.md) | Bash/Python automation and helper scripts |
| [troubleshooting/](troubleshooting/README.md) | Incident scenarios, runbooks (proactive, symptom-oriented diagnostic cases) |
| [rca/](rca/README.md) | Final incident/RCA (Root Cause Analysis) reports — recruiter-facing narratives summarizing the strongest real findings from `troubleshooting/`, added in Phase 10 |
| [hardening/](hardening/README.md) | OS hardening checklists and configs |
| [screenshots/](screenshots/README.md) | Evidence captured during each phase |
| [docs/](docs/README.md) | Supporting docs, CV bullets, write-ups |

## Project management files

- [CLAUDE.md](CLAUDE.md) — how the AI assistant should work in this repo
- [PROJECT_BRIEF.md](PROJECT_BRIEF.md) — goal, constraints, target role, success criteria
- [AGENT_PROGRESS.md](AGENT_PROGRESS.md) — phase-by-phase log (done, files, commands, evidence, next step)
- [DECISIONS.md](DECISIONS.md) — architecture/tooling decisions and rationale
- [TODO.md](TODO.md) — next 5 tasks only
- [INTERVIEW_NOTES.md](INTERVIEW_NOTES.md) — talking points and Q&A prep per phase

## Learning write-ups

- [docs/learning/phase-02-03-explained-for-beginners.md](docs/learning/phase-02-03-explained-for-beginners.md) —
  beginner-friendly walkthrough of Phase 2 (HAProxy) and Phase 3 (Prometheus/Grafana),
  in Vietnamese, with diagrams and interview Q&A.

## Status

Phases 2–10 complete (HA web service, monitoring, logging, DNS/NTP, automation,
Ansible, hardening, and RCA reports — all verified with real evidence). **Phase 11
(final packaging for recruiters/CV/interviews) is in progress: 11A planning done, see
[docs/phase-11-plan.md](docs/phase-11-plan.md); this README itself has not been
rewritten yet and still reflects the project's earlier bootstrap phase.** Full
phase-by-phase status: [AGENT_PROGRESS.md](AGENT_PROGRESS.md).
