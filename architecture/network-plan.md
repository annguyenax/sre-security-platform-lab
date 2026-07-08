# Network Plan — Phase 1

Status: **design only** — these tables define the target state. Nothing below has been
created yet; actual VM creation happens as a follow-up action (see TODO.md), tracked
separately from this design doc.

## Hostname table

| Hostname | Role | Mode |
|---|---|---|
| `sre-node-1` | Edge / application node (LB + app + node_exporter + promtail) | 2-VM mode |
| `sre-node-2` | Core / observability + control node (Prometheus, Grafana, Loki, DNS, NTP, Ansible control) | 2-VM mode |
| `sre-node-fallback` | All services on one host via Docker Compose | Fallback single-VM mode |

## IP address table (2-VM mode)

Private lab network uses a custom VMware Workstation Host-only network (**VMnet1**),
manually configured in the Virtual Network Editor to use subnet `192.168.56.0/24` (this is
*not* VMware's out-of-the-box default — it must be set explicitly, see
[../docs/setup-vm.md](../docs/setup-vm.md)).

| Host | Interface | IP | Notes |
|---|---|---|---|
| Windows host | VMnet1 (Host-only) | `192.168.56.1` | Gateway for the lab network only (not internet gateway) |
| `sre-node-1` | Host-only adapter (`ens34`, VMnet1) | `192.168.56.11` | Static, lab-internal traffic |
| `sre-node-1` | NAT adapter (`ens33`, VMnet8) | DHCP (VMware NAT) | Internet access for `apt`/Docker pulls only |
| `sre-node-2` | Host-only adapter (`ens34`, VMnet1) | `192.168.56.12` | Static, lab-internal traffic |
| `sre-node-2` | NAT adapter (`ens33`, VMnet8) | DHCP (VMware NAT) | Internet access for `apt`/Docker pulls only |
| *(reserved)* | — | `192.168.56.2`–`.10` | Reserved, unused for now |
| *(reserved)* | — | `192.168.56.20`+ | Reserved for future nodes if the lab grows |

Interface names (`ens33`/`ens34`) are the typical VMware Workstation guest naming for
Ubuntu 22.04 (order depends on virtual PCI slot) and will be confirmed with `ip a` once the
VMs actually exist — do not treat as verified yet.

## IP address table (fallback single-VM mode)

Docker bridge network `sre-lab`, subnet `172.20.0.0/24` (Compose-managed, not yet created).

| Container | Suggested IP/alias | Role |
|---|---|---|
| `lb` | `172.20.0.11` | HAProxy/Nginx |
| `app1`, `app2` | `172.20.0.12`, `172.20.0.13` | App backend instances |
| `node-exporter` | `172.20.0.14` | Host/container metrics |
| `promtail` | `172.20.0.15` | Log shipping |
| `prometheus` | `172.20.0.16` | Metrics store |
| `grafana` | `172.20.0.17` | Dashboards |
| `loki` | `172.20.0.18` | Log store |

## Port table

| Service | Node (2-VM mode) | Port | Protocol | Exposed to |
|---|---|---|---|---|
| SSH | sre-node-1, sre-node-2 | 22 | TCP | Host-only network (mgmt access) |
| HTTP entry (LB) | sre-node-1 | 80 | TCP | Lab network / host (test traffic) |
| LB stats page | sre-node-1 | 8404 | TCP | Lab network (HAProxy stats, if HAProxy chosen) |
| node_exporter | sre-node-1 | 9100 | TCP | Scraped by Prometheus on sre-node-2 |
| promtail | sre-node-1 | 9080 | TCP | Local health/metrics endpoint |
| Prometheus | sre-node-2 | 9090 | TCP | Lab network (UI) |
| Grafana | sre-node-2 | 3000 | TCP | Lab network (UI) |
| Loki | sre-node-2 | 3100 | TCP | Written to by promtail on sre-node-1 |
| DNS (dnsmasq/bind9) | sre-node-2 | 53 | TCP+UDP | Lab network (name resolution) |
| NTP/chrony | sre-node-2 | 123 | UDP | Lab network (time sync) |
| Ansible control | sre-node-2 | — | SSH (22) outbound | Connects out to sre-node-1 and itself, no inbound port of its own |

Final LB choice (HAProxy vs Nginx) and DNS choice (dnsmasq vs bind9) are recorded as
decisions in [DECISIONS.md](../DECISIONS.md) during Phase 2 and Phase 5 respectively —
this table uses the current default assumptions from PROJECT_BRIEF.md.

## Service placement summary

- **sre-node-1 (edge):** reverse proxy/LB, app containers, `node_exporter`, `promtail`.
- **sre-node-2 (core):** Prometheus, Grafana, Loki, DNS, NTP/chrony, Ansible control node.

## `/etc/hosts` fallback (used before real DNS exists, i.e. Phases 1–4)

Until Phase 5 stands up dnsmasq/bind9, name resolution between the two VMs is done with
static `/etc/hosts` entries on **both** VMs (and optionally the Windows host, for
convenience when curling from the laptop):

```
# /etc/hosts additions on sre-node-1 and sre-node-2
192.168.56.11   sre-node-1  sre-node-1.lab
192.168.56.12   sre-node-2  sre-node-2.lab
```

This is intentionally simple and matches how many real small environments bootstrap name
resolution before central DNS exists — a legitimate interview talking point (see
INTERVIEW_NOTES.md).
