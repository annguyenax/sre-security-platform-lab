# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

1. Install VirtualBox (fallback: Multipass) and confirm it coexists with the Hyper-V
   platform already enabled by Docker Desktop's WSL2 backend.
2. Create `sre-node-1` and `sre-node-2` Ubuntu VMs per `docs/setup-vm.md` §1–3
   (host-only + NAT adapters, static IPs, hostnames, `/etc/hosts` fallback).
3. Run the Phase 1 verification commands (`ip a`, `ip route`, `ping`, `ss -tulnp`) on both
   VMs and save real output under `screenshots/phase-01/`.
4. Update `AGENT_PROGRESS.md` Phase 1 → DONE once VMs are verified; note if the fallback
   single-VM mode had to be used instead.
5. Start Phase 2 (Docker app + HAProxy/Nginx load balancer) — decide HAProxy vs Nginx in
   DECISIONS.md before implementing.
