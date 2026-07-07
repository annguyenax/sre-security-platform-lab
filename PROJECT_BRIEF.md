# Project Brief

## Goal

Build a realistic, 7–10 day CV project demonstrating the skills required for a
**System Intern (SRE & Security Platform)** role (GreenNode/VNG-style JD), producing:
- A working HA web service lab.
- Monitoring (Prometheus/Grafana) and centralized logging (Loki/Promtail or ELK).
- DNS and NTP services.
- Automation via Bash/Python and Ansible.
- Linux/OS hardening applied and documented.
- Troubleshooting scenarios with incident runbooks and RCA reports.
- A README and CV bullets that turn the lab into interview-ready talking points.

## Target role & JD keywords

Linux CLI, systemd, process/permission/package management, TCP/IP, DNS, NTP/chrony,
HAProxy or Nginx, load balancing, tcpdump, ss, netstat, dig, curl, Docker Compose, VM,
Bash, Python, Ansible basics, Prometheus, Grafana, Loki/Promtail or ELK, OS hardening,
troubleshooting, RCA, incident runbook, Automate Everything.

## Constraints

- **Host**: Windows laptop, no paid cloud accounts.
- **Infra**: 2 Ubuntu VMs + Docker Compose preferred over bare-metal cloud services.
- **Complexity ceiling**: No Kubernetes, no Terraform, no public cloud. Keep every piece
  small enough to explain fully in an interview.
- **Time budget**: 7–10 days, phase by phase, one phase at a time.
- **Evidence-based**: No fabricated command output — every claim of "it works" must be
  backed by an actual run and saved evidence.

## Success criteria

1. A working load-balanced web service across 2+ backend instances with health checks.
2. Dashboards showing real metrics (CPU, memory, HTTP latency/error rate) in Grafana.
3. Centralized logs queryable from a single place (Loki/Grafana or Kibana).
4. Working DNS resolution and time sync (NTP/chrony) documented and demonstrated.
5. At least one Bash and one Python automation script solving a real operational task.
6. Ansible playbook(s) that can reproduce VM configuration from scratch.
7. A documented OS hardening pass (with before/after evidence) on both VMs.
8. At least 2 troubleshooting scenarios deliberately induced, diagnosed, and documented
   with RCA reports and runbooks.
9. A polished top-level README + CV bullets + interview notes tying it all together.

## Non-goals

- Production-grade scalability or security beyond what's needed to demonstrate competence.
- Cloud-native tooling (K8s, Terraform, managed cloud services).
- Building custom software — this is an infrastructure/operations lab, not an app project.
