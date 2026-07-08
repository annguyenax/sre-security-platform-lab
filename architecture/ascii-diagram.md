# Network Topology Diagrams — Phase 1

Status: **design only** — diagrams describe the target state, not yet built.

## Primary mode: 2 Ubuntu VMs

```
                         ┌───────────────────────────────┐
                         │        Windows 11 Host        │
                         │   Hypervisor: VMware Workstation│
                         │   VMnet1 (Host-only): .56.1    │
                         └───────────────┬────────────────┘
                                         │
                        VMware VMnet1 — Host-only Network
                          192.168.56.0/24  (lab-internal only)
                                         │
                ┌────────────────────────┴────────────────────────┐
                │                                                 │
    ┌───────────▼───────────┐                         ┌───────────▼───────────┐
    │      sre-node-1        │                         │      sre-node-2        │
    │   192.168.56.11         │      app traffic :80    │   192.168.56.12         │
    │   Ubuntu 22.04 LTS       │◄───────────────────────►│   Ubuntu 22.04 LTS       │
    │   ens34 (VMnet1)         │                         │   ens34 (VMnet1)         │
    │--------------------------│                         │--------------------------│
    │ HAProxy/Nginx (LB) :80   │    metrics scrape :9100 │ Prometheus       :9090   │
    │ App containers           │◄────────────────────────│ Grafana          :3000   │
    │ node_exporter    :9100   │    logs push  :3100     │ Loki             :3100   │
    │ promtail         :9080   │────────────────────────►│ dnsmasq/bind9    :53     │
    │                          │    DNS query  :53        │ chrony (NTP)     :123   │
    │                          │◄────────────────────────│ Ansible control (SSH out)│
    └───────────┬──────────────┘                         └───────────┬──────────────┘
                │ ens33 (VMnet8 NAT) — internet: apt/docker pulls    │ ens33 (VMnet8 NAT)
                └───────────────────────────┬─────────────────────────┘
                                            │
                                       Internet (updates only,
                                       no lab traffic crosses here)
```

`ens33`/`ens34` are the *typical* VMware Workstation interface names for an Ubuntu 22.04
guest (order depends on virtual PCI slot) — treat them as examples only and confirm the
real names on each VM with `ip a` once they exist; do not assume them to be verified yet.

**Reading the diagram:**
- The **VMnet1 Host-only network** (`192.168.56.0/24`, manually configured in VMware's
  Virtual Network Editor) is the private lab network — this is where all inter-node lab
  traffic happens (app requests, metric scrapes, log pushes, DNS queries, NTP sync). It
  has no route to the internet by itself.
- Each VM **also** has a separate **VMnet8 NAT** adapter, used only so `apt`/Docker can
  reach the internet to install packages/images. Lab traffic never uses this adapter.
- This two-adapter-per-VM pattern (one Host-only, one NAT) is standard VMware Workstation
  lab practice and is worth being able to explain in an interview: it isolates
  "control-plane/internet access" from "data-plane/lab traffic."

## Fallback mode: 1 Ubuntu VM + Docker Compose

```
┌─────────────────────────────────────────────────────────────────┐
│                     sre-node-fallback (1 VM)                     │
│                Ubuntu 22.04 LTS + Docker Compose                  │
│  ─────────────────────────────────────────────────────────────   │
│   Docker bridge network: sre-lab   (172.20.0.0/24)                │
│                                                                    │
│   ┌────────────┐   ┌──────────┐  ┌──────────┐                     │
│   │ lb (HAProxy│──►│  app1    │  │  app2    │   :80 exposed        │
│   │  /Nginx)   │   │172.20.0.12│  │172.20.0.13│   to VM host       │
│   │172.20.0.11 │   └──────────┘  └──────────┘                     │
│   └─────┬──────┘                                                   │
│         │ scraped by                                               │
│   ┌─────▼──────┐   ┌──────────┐   ┌────────┐   ┌───────────────┐  │
│   │ node-exporter│  │prometheus│   │ grafana│   │ loki + promtail│  │
│   │172.20.0.14   │─►│172.20.0.16│──►│172.20.0.17│◄──│172.20.0.18/.15│ │
│   └──────────────┘  └──────────┘   └────────┘   └───────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

Used only if the 2-VM mode is not practical on this laptop (see
[architecture.md §4](architecture.md#4-fallback-mode)).
