# VM Setup Guide (Phase 1 output — not yet executed)

Status: **documentation only**. Nothing in this file has been run yet. This is the
step-by-step reference for the follow-up action of actually creating the VMs (tracked in
TODO.md), so that when it happens it's reproducible and not ad hoc.

## 0. Prerequisites already confirmed (Phase 0 evidence)

From `screenshots/phase-00/local-env-versions.txt`:
- Docker Desktop 27.5.1 + Docker Compose v2.32.4 already installed.
- A `docker-desktop` WSL distro exists (state: Stopped) — meaning the Windows Hypervisor
  Platform / WSL2 backend is already enabled on this machine.
- Windows 10 Pro, build 10.0.26100.1, x64.
- VMware Workstation is already installed and used for other (security) labs on this
  machine — chosen as the hypervisor for this project too, so there is no new tool to
  install (see [DECISIONS.md](../DECISIONS.md)).

**Caveat to be aware of (not expected to block anything):** because Hyper-V/WSL2 is
already active (required by Docker Desktop), VMware Workstation runs its VMs through the
Windows Hypervisor Platform integration (VMware Workstation 16+/17 supports this
side-by-side mode). Since VMware Workstation is already in daily use on this machine for
other labs, this coexistence is presumably already validated — if a VM unexpectedly fails
to start or is unusably slow after enabling something new, that's the first thing to
check, not assumed working by default.

## 1. Configure VMware Workstation networking (not yet done)

VMware Workstation is already installed, so this step is networking configuration only,
via **Edit → Virtual Network Editor** (run as Administrator):

1. Select **VMnet1** (the default Host-only network) and set:
   - Subnet IP: `192.168.56.0`, Subnet mask: `255.255.255.0`.
   - Leave "Connect a host virtual adapter to this network" checked (gives the Windows
     host `192.168.56.1`).
   - Disable "Use local DHCP service" — IPs are assigned statically inside each guest
     (§2), so there's no ambiguity about which address a VM gets.
2. Confirm **VMnet8** (the default NAT network) exists and is enabled with its own DHCP —
   this is only used for internet/`apt`/Docker pulls, left at VMware's default settings.

Do not create additional custom VMnets unless troubleshooting — VMnet1 (host-only) +
VMnet8 (NAT) is the full network footprint needed for this lab.

## 2. Create the two VMs (not yet done)

Target spec for both `sre-node-1` and `sre-node-2`:
- Ubuntu 22.04 LTS Server (minimal ISO, no desktop environment).
- 2 vCPU, 2 GB RAM, 20 GB disk each (adjust down if laptop RAM is tight — 2×2GB + host
  overhead should fit on a laptop with 16 GB RAM; on 8 GB RAM, prefer the fallback mode).
- Two network adapters each, added via VM Settings → Network Adapter:
  1. **Network Adapter** → Custom: **VMnet1 (Host-only)** → static IP per
     [network-plan.md](../architecture/network-plan.md) (`192.168.56.11` / `192.168.56.12`),
     configured inside the guest via netplan (not DHCP, since VMnet1 DHCP is disabled).
  2. **Network Adapter 2** → **NAT (VMnet8)** → DHCP, internet access for `apt`/Docker only.
- Hostnames set to `sre-node-1` / `sre-node-2` respectively during install or via
  `hostnamectl set-hostname`.
- A non-root sudo user with SSH key auth (password auth to be disabled later in the
  hardening phase, not now).

## 3. Apply the `/etc/hosts` fallback (not yet done)

On **both** VMs, append the block from
[network-plan.md](../architecture/network-plan.md#etchosts-fallback-used-before-real-dns-exists-ie-phases-14):

```
192.168.56.11   sre-node-1  sre-node-1.lab
192.168.56.12   sre-node-2  sre-node-2.lab
```

## 4. Verification commands (run once VMs exist — do not fabricate output before then)

These are the standard SRE network-diagnostic commands. Run each on both VMs and save the
real output as evidence (§5). `curl`/`dig` checks marked "forward-looking" won't produce
meaningful output until later phases (LB in Phase 2, DNS in Phase 5) — they're listed here
for completeness of the diagnostic toolkit, not because they're expected to pass yet.

| Command | Run on | Purpose | Expected at this phase |
|---|---|---|---|
| `ip a` | both VMs | Confirm both interfaces (host-only + NAT) are up with correct IPs | Host-only shows `.11`/`.12`; NAT shows a DHCP-assigned address |
| `ip route` | both VMs | Confirm default route goes out the NAT adapter, not the host-only one | Default via NAT adapter; host-only network has no default route |
| `ping -c 4 192.168.56.12` (from node-1) / `ping -c 4 192.168.56.11` (from node-2) | both VMs | Confirm the two VMs can reach each other over the host-only network | 4/4 packets received, low latency (<1ms, same hypervisor) |
| `ss -tulnp` | both VMs | Confirm no unexpected listening services yet (should be minimal: sshd only, at this phase) | Only `sshd` on `:22` listening at this point |
| `curl -v http://192.168.56.11` | from node-2 or host | *Forward-looking* — will fail/refuse now (no LB yet); meaningful from Phase 2 onward | Connection refused (expected, not an error) |
| `dig sre-node-2.lab @192.168.56.12` | from node-1 | *Forward-looking* — will fail now (no DNS server yet); meaningful from Phase 5 onward | `dig` reports connection refused/timeout (expected, not an error) |

## 5. Evidence to save

Save real command output (not summaries) under `screenshots/phase-01/`, one file per
command/host, e.g.:

```
screenshots/phase-01/
  ip-a-node1.txt
  ip-a-node2.txt
  ip-route-node1.txt
  ip-route-node2.txt
  ping-node1-to-node2.txt
  ping-node2-to-node1.txt
  ss-tulnp-node1.txt
  ss-tulnp-node2.txt
  curl-node1-forward-looking.txt   # expected-fail, documents the "before LB exists" state
  dig-node2-forward-looking.txt    # expected-fail, documents the "before DNS exists" state
```

When redirecting PowerShell output to a file, use `-Encoding utf8` (or pipe through
`Out-File -Encoding utf8`) to avoid the UTF-16 mangling seen in
`screenshots/phase-00/local-env-versions.txt`.

## 6. When this is actually done

Once §2–§5 have really been executed and evidence saved, update:
- `AGENT_PROGRESS.md` — Phase 1 status → DONE, with the real commands run and verification
  results.
- `TODO.md` — drop the completed items, add the next 5 (start of Phase 2).
