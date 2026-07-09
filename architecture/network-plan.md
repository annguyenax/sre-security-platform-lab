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
| `sre-node-1` | Host-only adapter (`ens34`, VMnet1) | `192.168.56.11` | Static, lab-internal traffic — **confirmed** |
| `sre-node-1` | NAT adapter (`ens33`, VMnet8) | `192.168.77.142` (DHCP) | Internet access for `apt`/Docker pulls only — **confirmed** |
| `sre-node-2` | Host-only adapter (`ens34`, VMnet1) | `192.168.56.12` | Static, lab-internal traffic — **confirmed** |
| `sre-node-2` | NAT adapter (`ens33`, VMnet8) | `192.168.77.143` (DHCP) | Internet access for `apt`/Docker pulls only — **confirmed** |
| *(reserved)* | — | `192.168.56.2`–`.10` | Reserved, unused for now |
| *(reserved)* | — | `192.168.56.20`+ | Reserved for future nodes if the lab grows |

Interface names (`ens33` = NAT/VMnet8, `ens34` = Host-only/VMnet1) were the typical VMware
Workstation guest naming predicted for Ubuntu 22.04, and are now **confirmed** by real
`ip a`/`ip route` output from both VMs (see
`screenshots/phase-01/sre-node-1-network.txt` and
`screenshots/phase-01/sre-node-2-network.txt`). The NAT adapter's DHCP subnet
(`192.168.77.0/24`) was not predicted in the original design (NAT is DHCP-assigned by
VMware and wasn't known until the VMs existed) — recorded here now that it's observed.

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
| HTTP entry (LB) | sre-node-1 | 80 | TCP | Lab network / host (test traffic) — **confirmed**, HAProxy, Phase 2 |
| LB stats page + Prometheus metrics | sre-node-1 | 8404 | TCP | Lab network (HAProxy stats UI at `/stats`, Prometheus metrics at `/metrics` since Phase 3B — **confirmed**, HAProxy's built-in exporter, scraped by Prometheus on sre-node-2) |
| node_exporter | sre-node-1 | 9100 | TCP | Scraped by Prometheus on sre-node-2 — **confirmed** (Docker, host-namespace config: `network_mode: host`, `pid: host`, `/:/host:ro,rslave`, `--path.rootfs=/host`), Phase 3B |
| node_exporter | sre-node-2 | 9100 | TCP | Scraped by Prometheus (self-monitoring the monitoring node) — **confirmed** (native systemd, `prometheus-node-exporter` apt package), Phase 3B. Added here; not present in the original Phase 1 table, which only reserved this port for sre-node-1. |
| Alloy UI/API | sre-node-1 | 12345 | TCP | **Confirmed**, Docker (`grafana/alloy`), bound `127.0.0.1:12345` only (loopback, not exposed across the lab network), Phase 4B. Supersedes the original Phase 1 placeholder row for `promtail:9080` — Promtail was never used (EOL as of 2026; see DECISIONS.md), Alloy is the log agent instead. |
| Alloy UI/API | sre-node-2 | 12345 | TCP | **Confirmed**, native systemd (`alloy` apt package), local-only, Phase 4B |
| Prometheus | sre-node-2 | 9090 | TCP | Lab network (UI) — **confirmed**, native systemd (`prometheus` apt package), Phase 3B |
| Grafana | sre-node-2 | 3000 | TCP | Lab network (UI) — **confirmed**, native systemd (official Grafana apt repo), Phase 3B |
| Loki | sre-node-2 | 3100 | TCP | **Confirmed**, native systemd (`loki` apt package), 24h retention, filesystem storage. Written to by Alloy on both `sre-node-1` (cross-host push) and `sre-node-2` (localhost push), Phase 4B. |
| Loki gRPC | sre-node-2 | 9096 | TCP | **Confirmed listening** (`grpc_listen_port: 9096` in `logging/loki/config.yml`), but **not originally listed in this table** — found via `ss -tulnp` during Phase 9B's read-only hardening audit, a real documentation gap corrected here. Not used for any real inter-node traffic in this lab (Loki runs single-instance, `replication_factor: 1`, in-memory ring, no clustering) — this port is just Loki's default binary behavior even in single-binary mode, not an intentionally-opened service. |
| DNS (dnsmasq) | sre-node-2 | 53 | UDP+TCP | **Confirmed**, native systemd (`dnsmasq` apt package), bound only to `192.168.56.12` (host-only interface, not a wildcard — avoids colliding with `systemd-resolved`'s `127.0.0.53:53` stub). Serves 6 `.lab` A records authoritatively, forwards everything else to `192.168.77.2` (the VMware NAT gateway's own DNS proxy). Phase 5B. `bind9` was considered and rejected — see DECISIONS.md. |
| NTP/chrony | sre-node-1, sre-node-2 | 123 | UDP (outbound) | **Confirmed**, native systemd (`chrony` apt package) on **both** nodes (not just `sre-node-2` as the original Phase 1 placeholder assumed) — each node syncs independently to public NTP pool servers over the NAT adapter; no internal NTP server dependency. Phase 5B. `systemd-timesyncd` was automatically removed/masked when `chrony` was installed on `sre-node-1`. |
| Ansible control | sre-node-2 | — | SSH (22) outbound | Connects out to sre-node-1 and itself, no inbound port of its own |

Final LB choice (HAProxy vs Nginx) and DNS choice (dnsmasq vs bind9) are recorded as
decisions in [DECISIONS.md](../DECISIONS.md) during Phase 2 and Phase 5 respectively —
this table uses the current default assumptions from PROJECT_BRIEF.md.

## Service placement summary

- **sre-node-1 (edge):** reverse proxy/LB, app containers, `node_exporter`, **Alloy**
  (log agent — supersedes the original "promtail" placeholder from Phase 1; Promtail was
  never deployed, it's EOL as of 2026, see DECISIONS.md), **chrony** (time sync client).
- **sre-node-2 (core):** Prometheus, Grafana, Loki, **Alloy**, **dnsmasq** (internal DNS),
  **chrony** (time sync client), Ansible control node.

## Internal DNS (`.lab`) — confirmed, Phase 5B

`dnsmasq` on `sre-node-2` serves these 6 records authoritatively (see
`architecture/phase-05-dns-time-plan.md` for the full design and
`troubleshooting/case-04-dns-time-sync-issues.md` for real troubleshooting results):

| Name | IP | Confirmed |
|---|---|---|
| `sre-node-1.lab` | `192.168.56.11` | Yes, from both nodes |
| `sre-node-2.lab` | `192.168.56.12` | Yes, from both nodes |
| `sre-lb.lab` | `192.168.56.11` | Yes — `curl http://sre-lb.lab/` succeeds |
| `prometheus.lab` | `192.168.56.12` | Yes — `curl http://prometheus.lab:9090/-/healthy` succeeds |
| `grafana.lab` | `192.168.56.12` | Yes — `curl http://grafana.lab:3000/api/health` succeeds |
| `loki.lab` | `192.168.56.12` | Yes — `curl http://loki.lab:3100/ready` succeeds |

Both nodes' `systemd-resolved` global `DNS=` points at `192.168.56.12`. External domains
(`ubuntu.com`, etc.) still resolve correctly through `dnsmasq`'s upstream forwarding to
`192.168.77.2`. **Real finding:** external domains also keep resolving even if `dnsmasq`
goes down, because `systemd-resolved` independently keeps `ens33`'s per-link DNS
(`192.168.77.2`, from DHCP) as a parallel fallback resolver — `.lab` names still fail
immediately and correctly in that scenario, since only `dnsmasq` knows them. See
`troubleshooting/case-04-dns-time-sync-issues.md`'s Symptom A write-up for the full real
reproduction.

## `/etc/hosts` fallback (used before real DNS existed, Phases 1–4; still present)

This block was added in Phase 1, before `dnsmasq` existed (Phase 5B). It's still present
on both VMs and does **not** conflict with the new `.lab` DNS records — the entries here
use bare hostnames (`sre-node-1`, `sre-node-2`), not the `.lab`-suffixed names dnsmasq
serves, so Ubuntu's `nsswitch.conf` "files before dns" precedence doesn't shadow anything
introduced in Phase 5. Kept as documented, working name resolution for the two exact
names it covers, and as the legitimate pre-DNS bootstrap technique described in
DECISIONS.md.

```
# /etc/hosts additions on sre-node-1 and sre-node-2
192.168.56.11   sre-node-1  sre-node-1.lab
192.168.56.12   sre-node-2  sre-node-2.lab
```

This is intentionally simple and matches how many real small environments bootstrap name
resolution before central DNS exists — a legitimate interview talking point (see
INTERVIEW_NOTES.md).

**Confirmed:** both VMs have this exact `/etc/hosts` block applied, and `ping sre-node-1`
/ `ping sre-node-2` (by hostname, not just IP) succeed in both directions — see
`screenshots/phase-01/sre-node-1-network.txt` and `sre-node-2-network.txt`.
