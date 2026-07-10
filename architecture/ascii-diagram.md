# Network Topology Diagrams

Status: **as-built, Phase 11B.** This document originally described the *target* design
from Phase 1, before anything existed, and listed several still-open tool choices
(Nginx **or** HAProxy, dnsmasq **or** bind9, Promtail as the planned log shipper). Every
one of those choices has since been made, built, and verified with real evidence across
Phases 2–9 — this version reflects the actual, final stack, not the original options
list. See [DECISIONS.md](../DECISIONS.md) for why each tool was chosen over its
alternative, and [docs/final-project-summary.md](../docs/final-project-summary.md) for
the phase that built and verified it.

## Primary mode: 2 Ubuntu VMs (as built)

```
                         ┌────────────────────────────────┐
                         │        Windows 11 Host          │
                         │  Hypervisor: VMware Workstation │
                         │  VMnet1 (Host-only): .56.1      │
                         └────────────────┬─────────────────┘
                                          │
                        VMware VMnet1 — Host-only Network
                          192.168.56.0/24  (lab-internal only)
                                          │
                ┌─────────────────────────┴─────────────────────────┐
                │                                                   │
    ┌───────────▼────────────┐                          ┌───────────▼────────────┐
    │      sre-node-1         │                          │      sre-node-2         │
    │   192.168.56.11          │      app traffic :80     │   192.168.56.12          │
    │   Ubuntu 22.04.5 LTS      │◄────────────────────────►│   Ubuntu 22.04.5 LTS      │
    │   ens34 (VMnet1)          │                          │   ens34 (VMnet1)          │
    │---------------------------│                          │---------------------------│
    │ HAProxy (sre-lb) :80      │    scrape :9100/:8404    │ Prometheus       :9090    │
    │  + stats/metrics :8404    │◄─────────────────────────│ Grafana          :3000    │
    │ app1/app2 (whoami, LB'd)  │    logs push  :3100      │ Loki (HTTP)      :3100    │
    │ node_exporter    :9100    │─────────────────────────►│ Loki (gRPC)      :9096    │
    │ Alloy (Docker, loopback)  │    DNS query  :53 tcp+udp│  (not firewall-allowed;   │
    │  → ships Docker container │◄─────────────────────────│   no client needs it)     │
    │    logs to Loki           │                          │ dnsmasq (.lab + upstream) │
    │ chrony (NTP client)       │    Ansible mgmt over SSH │ chrony (NTP client)       │
    │ UFW: deny-in default,     │◄─────────────────────────│ node_exporter    :9100    │
    │  allow 22/80/8404 from    │                          │ Alloy (native, loopback)  │
    │  subnet, 9100 from        │                          │  → ships journal logs to  │
    │  sre-node-2 only          │                          │    local Loki             │
    │                           │                          │ Ansible control node      │
    │                           │                          │  (dedicated SSH key, not  │
    │                           │                          │   the Windows host's key) │
    │                           │                          │ UFW: deny-in default,     │
    │                           │                          │  allow 22/53/3000/9090/   │
    │                           │                          │  9100/3100 from subnet    │
    └───────────┬───────────────┘                          └───────────┬───────────────┘
                │ ens33 (VMnet8 NAT) — internet: apt pulls only        │ ens33 (VMnet8 NAT)
                └────────────────────────────┬──────────────────────────┘
                                             │
                                        Internet (package updates only,
                                        no lab traffic crosses here)
```

**What changed from the original Phase 1 design (all decided and verified — see
`DECISIONS.md`):**

| Originally open | Actually built | Why (see `DECISIONS.md`) |
|---|---|---|
| HAProxy **or** Nginx | **HAProxy** | Purpose-built load balancer with a built-in stats page and Prometheus exporter — simpler "one job per component" story than a general-purpose web server |
| dnsmasq **or** bind9 | **dnsmasq** | Simplest tool that's still a real DNS server; `bind9`'s zone-file features solve problems a 2-node lab doesn't have |
| Promtail (planned) | **Grafana Alloy** | Promtail is EOL as of 2026; Alloy is Grafana Labs' current, supported log/telemetry collector |
| — | **Bash + Python health checks** (Phase 7) | Not part of the original Phase 1 diagram at all — added to replace repeated manual verification across Phases 2–5 |
| — | **Ansible read-only validation** (Phase 8) | `sre-node-2` runs as the Ansible control node (a role reserved for it since Phase 1's original design), using a dedicated SSH key generated on that node, not the Windows host's key |
| — | **SSH password-auth disabled + UFW firewall** (Phase 9) | Added after the base stack was verified working — see `hardening/` and `rca/incident-05`/`incident-06` for the real rollout, including one caught bug and one clean validation |

**Reading the diagram:**
- The **VMnet1 Host-only network** (`192.168.56.0/24`) carries all real inter-node lab
  traffic (app requests, metric scrapes, log pushes, DNS queries, Ansible's SSH
  connections). It has no route to the internet.
- Each VM's separate **VMnet8 NAT** adapter exists only so `apt`/Docker can reach the
  internet for package/image installs — lab traffic never uses it.
- **UFW is active on both nodes** (Phase 9E), with a narrow, per-service allow-list
  scoped to `192.168.56.0/24` (or, for `node_exporter` on `sre-node-1` specifically,
  scoped to `sre-node-2`'s IP alone) — verified in both directions: allowed traffic
  passes, and a deliberately-not-allowed port (Loki's gRPC listener, `9096`) is
  genuinely blocked, not just unlisted. See `rca/incident-06-firewall-rollout-validation.md`.
- **SSH is key-only on both nodes** (Phase 9C) — password authentication is disabled;
  every SSH path in this diagram (Windows host → either node, `sre-node-2` →
  `sre-node-1` for Ansible) uses key-based auth exclusively.

## Fallback mode: 1 Ubuntu VM + Docker Compose (designed, never needed)

This mode was designed in Phase 1 as a resource-constrained fallback and was never
actually built — the 2-VM primary mode above worked throughout the project. Kept here,
updated to name the same real tools chosen for the primary mode, for completeness:

```
┌─────────────────────────────────────────────────────────────────┐
│                     sre-node-fallback (1 VM)                     │
│                Ubuntu 22.04 LTS + Docker Compose                  │
│  ─────────────────────────────────────────────────────────────   │
│   Docker bridge network: sre-lab   (172.20.0.0/24)                │
│                                                                    │
│   ┌────────────┐   ┌──────────┐  ┌──────────┐                     │
│   │ lb (HAProxy)│──►│  app1    │  │  app2    │   :80 exposed       │
│   │172.20.0.11 │   │172.20.0.12│  │172.20.0.13│   to VM host       │
│   └─────┬──────┘   └──────────┘  └──────────┘                     │
│         │ scraped by                                               │
│   ┌─────▼──────┐   ┌──────────┐   ┌────────┐   ┌───────────────┐  │
│   │node_exporter│  │prometheus│   │ grafana│   │ loki + alloy   │  │
│   │172.20.0.14  │─►│172.20.0.16│──►│172.20.0.17│◄──│172.20.0.18/.15│ │
│   └─────────────┘  └──────────┘   └────────┘   └───────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

Used only if the 2-VM mode had proven impractical (see
[architecture.md §4](architecture.md#4-fallback-mode)) — it did not.
