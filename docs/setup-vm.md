# VM Setup Guide (Phase 1 — §0–3 executed, §4–5 executed with noted deviations)

Status: **§0–3 done** — both VMs exist and are networked as designed. §4–5 (verification
commands + evidence) were executed with the deviations noted inline below; real evidence
lives under `screenshots/phase-01/`. Nothing here is fabricated — where something wasn't
actually run (e.g. `dig`), it's called out as not done rather than assumed.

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

## 1. Configure VMware Workstation networking (done)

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

## 2. Create the two VMs (done)

Target spec for both `sre-node-1` and `sre-node-2`:
- Ubuntu 22.04 LTS Server (minimal ISO, no desktop environment). **Confirmed actual:**
  Ubuntu 22.04.5 LTS, kernel `5.15.0-185-generic`, both report `Virtualization: vmware` /
  `Hardware Vendor: VMware, Inc.` / `Hardware Model: VMware Virtual Platform` via
  `hostnamectl` (see `screenshots/phase-01/sre-node-1-network.txt` and
  `sre-node-2-network.txt`).
- 2 vCPU, 2 GB RAM, 20 GB disk each (adjust down if laptop RAM is tight — 2×2GB + host
  overhead should fit on a laptop with 16 GB RAM; on 8 GB RAM, prefer the fallback mode).
- Two network adapters each, added via VM Settings → Network Adapter:
  1. **Network Adapter** → Custom: **VMnet1 (Host-only)** → static IP per
     [network-plan.md](../architecture/network-plan.md) (`192.168.56.11` / `192.168.56.12`),
     configured inside the guest via netplan (not DHCP, since VMnet1 DHCP is disabled).
     **Confirmed:** this interface came up as `ens34` on both VMs.
  2. **Network Adapter 2** → **NAT (VMnet8)** → DHCP, internet access for `apt`/Docker only.
     **Confirmed:** this interface came up as `ens33` on both VMs, with DHCP-assigned
     addresses `192.168.77.142` (sre-node-1) and `192.168.77.143` (sre-node-2) on subnet
     `192.168.77.0/24` — the exact subnet wasn't predictable in advance since it's
     VMware's own NAT DHCP pool, so it's recorded here now that it's observed.
- Hostnames set to `sre-node-1` / `sre-node-2` respectively during install or via
  `hostnamectl set-hostname`. **Confirmed** via `hostnamectl` output on both VMs.
- A non-root sudo user with SSH key auth (password auth to be disabled later in the
  hardening phase, not now). SSH itself confirmed listening on `:22` on both VMs (§4).

## 3. Apply the `/etc/hosts` fallback (done)

On **both** VMs, append the block from
[network-plan.md](../architecture/network-plan.md#etchosts-fallback-used-before-real-dns-exists-ie-phases-14):

```
192.168.56.11   sre-node-1  sre-node-1.lab
192.168.56.12   sre-node-2  sre-node-2.lab
```

**Confirmed:** both VMs have this exact block in `/etc/hosts`, and hostname-based ping
(`ping sre-node-1` / `ping sre-node-2`) succeeds in both directions (§4).

## 4. Verification commands — actual results

Run on both VMs (`hostnamectl`, `ip a`, `ip route`, `/etc/hosts`, ping by IP and by
hostname, `ss -tulnp`, and an internet reachability check), plus a ping check from the
Windows host. Real output saved as evidence (§5). Two deviations from the original plan,
noted below the table.

| Command | Run on | Result |
|---|---|---|
| `hostnamectl` | both VMs | Confirms hostname, Ubuntu 22.04.5 LTS, kernel 5.15.0-185-generic, VMware virtualization |
| `ip a` | both VMs | `ens33` (NAT/VMnet8) has the DHCP address; `ens34` (Host-only/VMnet1) has the static `.11`/`.12` address — matches plan |
| `ip route` | both VMs | Default route via `ens33` (NAT gateway `192.168.77.2`); `192.168.56.0/24` via `ens34` with no default route on that network — matches plan |
| `ping -c 3` by IP and by hostname, both directions | both VMs | 0% packet loss both ways, both by IP and by hostname (confirms `/etc/hosts` resolution works); RTT 0.25–0.96 ms |
| `ping` from Windows host to `192.168.56.11` and `.12` | Windows host | 4/4 received, 0% loss, <1ms — confirms the host-only network reaches the Windows host too |
| `ss -tulnp` | both VMs | `sshd` `LISTEN` on `0.0.0.0:22` and `[::]:22` confirmed on both. Also visible: `systemd-resolved`'s local stub on `127.0.0.53:53` and the DHCP client on `ens33:68` — both normal Ubuntu Server defaults, not something we configured, and not a real DNS server (that's still Phase 5). **Deviation:** run without `sudo`, so the `Process` column is empty — port/state are confirmed, the exact process name is inferred from the well-known port, not directly observed. Re-run with `sudo ss -tulnp` in a future evidence pass if process attribution matters. |
| `curl` to `https://ubuntu.com` | both VMs | `HTTP/2 200` from both nodes. **Deviation from plan:** the original plan called for `curl http://192.168.56.11` (the internal LB) expecting a connection-refused result, since no LB exists yet. That check was skipped as low-value (it would only prove a known, expected failure). Instead, an external curl was used to prove the *actual* goal of the NAT adapter — that `apt`/Docker package pulls will reach the internet — which is a stronger, more useful confirmation at this phase. |
| `dig` | — | **Not run.** No DNS server exists yet (Phase 5 work), so this check was correctly skipped rather than fabricated. Still pending — do not mark as done until Phase 5. |

## 5. Evidence — actual files saved

Evidence was saved as one consolidated file per host (not one file per command as
originally sketched), plus one cross-host file from the Windows side:

```
screenshots/phase-01/
  sre-node-1-network.txt   # hostnamectl, ip a, ip route, /etc/hosts, ping (IP+hostname
                           # to node-2), ss -tulnp, curl to https://ubuntu.com
  sre-node-2-network.txt   # same set, from sre-node-2's perspective (pings node-1)
  windows-ping-vms.txt     # ping from the Windows host to 192.168.56.11 and .12
```

This is a reasonable deviation from the original per-command-file sketch in §4/§5 — one
file per host is easier to review end-to-end and still contains every command's real
output, clearly delimited by section headers (`--- IP ---`, `--- ROUTE ---`, etc.).

Note: as with the Phase 0 evidence file, these three files were saved as UTF-16 text (each
character separated by a space when viewed as plain UTF-8) — still readable, but confirms
the `-Encoding utf8` reminder from the original plan wasn't applied yet. Apply
`-Encoding utf8` (or `Out-File -Encoding utf8`) for future evidence captures.

## 6. Status

§0–5 above are done for Phase 1. Remaining before Phase 1 is fully closed out: none — see
`docs/final-project-summary.md` for the final Phase 1 status and the Phase 2 work that
followed it.
