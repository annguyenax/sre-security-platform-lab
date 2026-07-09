# Architecture — VM/Network Design

Status: **as-built, Phase 11B.** This document was originally written in Phase 1, before
any VM existed, to decide *what* to build and *why*. Every decision below was carried
out and verified with real evidence across Phases 2–9 — §3's service placement table has
been updated to name the tools actually chosen (HAProxy, dnsmasq, Grafana Alloy) rather
than the still-open options this document originally listed. See
[ascii-diagram.md](ascii-diagram.md) for the as-built topology and
[DECISIONS.md](../DECISIONS.md) for the full rationale behind each tool choice.

## 1. Options considered

| Option | Description | Pros | Cons |
|---|---|---|---|
| **A. 2 Ubuntu VMs** | Two independent Ubuntu VMs (via VMware Workstation) on the Windows host, connected by a private network. Each VM is a real, separate Linux host with its own kernel, systemd, network stack. | Most production-like: real multi-host networking, real routing/firewall between nodes, true systemd services, matches JD's literal "VM" requirement. Lets us practice `ip a`/`ip route`/`ss`/`tcpdump`/DNS/NTP across real hosts, not just containers. Failure scenarios (node down, network partition) are realistic. | Heavier on RAM/CPU (2 VMs running simultaneously). Requires a working hypervisor. Slower to rebuild from scratch than a container. |
| **B. 1 Ubuntu VM + Docker Compose** | Single Ubuntu VM running all services as containers via Compose, containers talk over a Docker bridge network. | Lighter than two VMs. Still teaches Docker/Compose, Linux CLI, systemd for the VM itself. Fast to rebuild. | Only one real "host" — no true multi-host network hop, no second independent kernel/systemd to harden, weaker story for JD's "VM" and multi-host troubleshooting keywords. DNS/NTP between "nodes" is simulated via container names, not real routing. |
| **C. WSL2 + Docker Desktop only** | No VM at all from the user's point of view; everything runs as containers under WSL2/Docker Desktop directly on Windows. | Fastest to start (Docker Desktop is already installed on this laptop — see `screenshots/phase-00/local-env-versions.txt`). Lowest resource use. | Weakest interview story: WSL2 is a hidden lightweight VM, not something you configured; no independent Ubuntu host to hardened, no believable "2-node" network to diagnose; systemd support in WSL2 is inconsistent depending on config. Not recommended as the primary environment for this project. |

## 2. Recommendation

**Option A — 2 Ubuntu VMs** is the primary design for this project.

**Why:** the JD explicitly lists VM, systemd, TCP/IP, DNS, NTP/chrony, and troubleshooting
across a networked service — all of these are best demonstrated with two real, separate
Linux hosts that must actually route traffic, resolve names, and sync clocks between each
other. This is also the most interview-credible setup: "I ran two Ubuntu VMs and had to make
them talk to each other" is a stronger sentence than "I ran everything in one container
network."

**Hypervisor choice:** VMware Workstation is the chosen hypervisor, because it's already
installed and in daily use on this laptop for other security labs, and because it gives
full manual control over network adapters — a **VMnet1 Host-only** network for the
private lab traffic (`192.168.56.0/24`) + a **VMnet8 NAT** network for internet/`apt`
access — this matters for the network-design and DNS/NTP phases where we want static,
predictable IPs. No separate fallback hypervisor is defined; if VMware Workstation turns
out not to coexist cleanly with the Hyper-V/WSL2 platform already enabled by Docker
Desktop on this machine, the fallback path is the single-VM Compose mode (§4), not a
different hypervisor. See [DECISIONS.md](../DECISIONS.md) and
[docs/setup-vm.md](../docs/setup-vm.md) for the full rationale and setup steps.

## 3. Default service placement (as built)

| Node | Role | Services |
|---|---|---|
| **sre-node-1** | Edge / application node | HAProxy load balancer (Phase 2 — chosen over Nginx), `app1`/`app2` containers, `node_exporter`, Grafana Alloy (Docker, log collector — chosen over the now-EOL Promtail), chrony, UFW firewall |
| **sre-node-2** | Core / observability + control node | Prometheus, Grafana, Loki, `node_exporter`, dnsmasq (Phase 5 — chosen over bind9), Grafana Alloy (native), chrony, Ansible control node (Phase 8), UFW firewall |

Rationale for this split: it mirrors a real minimal production topology — one node facing
"traffic" (edge), one node facing "operations" (observability + control) — and it's small
enough to fully explain node-by-node in an interview. Every tool named above is a real,
verified decision recorded in `DECISIONS.md`, not the open options this table originally
listed in Phase 1.

## 4. Fallback mode

If two VMs turn out to be impractical on this laptop (RAM ceiling, hypervisor conflicts,
time pressure), fall back to **Option B (1 Ubuntu VM + Docker Compose)**:
- All services from both nodes run as containers on a single VM, on a Docker bridge
  network (`sre-lab`, `172.20.0.0/24`).
- Container names (`lb`, `app1`, `app2`, `prometheus`, `grafana`, `loki`, `node-exporter`)
  replace `sre-node-1`/`sre-node-2` as the addressable units.
- The interview story becomes "I designed for 2 nodes, and also built a single-host
  fallback for resource-constrained environments" — itself a legitimate SRE skill
  (graceful degradation / resource-aware design).

Full topology diagrams for both modes: [ascii-diagram.md](ascii-diagram.md).
Hostnames/IPs/ports for both modes: [network-plan.md](network-plan.md).
Step-by-step VM creation (not yet executed): [../docs/setup-vm.md](../docs/setup-vm.md).
