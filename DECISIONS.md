# Decisions Log

Architecture and tooling decisions with rationale. Add a new entry whenever a non-obvious
choice is made (e.g., "why HAProxy over Nginx", "why Loki over ELK"). Do not log routine
implementation details — only decisions with tradeoffs.

Format:

```
## YYYY-MM-DD — Decision title
**Options considered:**
**Decision:**
**Why:**
**Revisit if:**
```

---

## 2026-07-07 — Repo bootstrap approach

**Options considered:** Build everything in one pass vs. phase-by-phase with explicit
memory files.

**Decision:** Phase-by-phase, with dedicated project memory files (this file,
AGENT_PROGRESS.md, PROJECT_BRIEF.md, TODO.md, INTERVIEW_NOTES.md) maintained continuously.

**Why:** Keeps the project interview-explainable at every step, avoids over-engineering,
and produces a verifiable trail of what was actually built vs. planned.

**Revisit if:** The phase boundaries turn out to be too coarse or too fine once VM/network
design (Phase 1) is underway.

---

## 2026-07-07 — Environment: 2 Ubuntu VMs vs 1 VM+Compose vs WSL2-only

**Options considered:** (A) 2 Ubuntu VMs, (B) 1 Ubuntu VM + Docker Compose, (C) WSL2 +
Docker Desktop only (no VM).

**Decision:** Option A (2 Ubuntu VMs) is the primary target, with Option B as an explicit
documented fallback if the laptop can't handle two VMs comfortably. Option C is rejected
as the primary environment.

**Why:** The JD explicitly calls out VM, systemd, TCP/IP, DNS, and NTP/chrony — all best
demonstrated with two real, independent Linux hosts that must route to each other, not
containers on one kernel. Two real hosts also make the troubleshooting/RCA phase (Phase
10) more credible (real network partitions, real per-host resource exhaustion).

**Revisit if:** Laptop RAM/CPU can't sustain 2 VMs + Docker Desktop simultaneously, or
setup time eats too far into the 7–10 day budget — in that case, switch to the fallback
single-VM mode already documented in architecture/architecture.md §4.

---

## 2026-07-07 — Hypervisor: VirtualBox (primary) vs Multipass (fallback)

**Options considered:** VirtualBox, Multipass, Hyper-V directly.

**Decision:** VirtualBox is the default hypervisor; Multipass is the named fallback if
VirtualBox conflicts with the Hyper-V platform.

**Why:** VirtualBox gives explicit, manual control over two separate network adapters per
VM (Host-only for the private lab network, NAT for internet-only access) — this level of
control matters for the network-design, DNS, and NTP phases where predictable static IPs
are required. The caveat: this laptop's Docker Desktop already uses a WSL2 backend, which
requires the Windows Hypervisor Platform to be enabled — so VirtualBox will run in
Hyper-V-compatible mode with a performance penalty rather than its faster native mode.
Multipass uses Hyper-V natively on Windows, so it's the fallback if that penalty or a
conflict becomes a real problem.

**Revisit if:** VirtualBox fails to create/start VMs on this machine, or performance is
unacceptably slow — switch to Multipass and update this entry with the real outcome.

---

## 2026-07-07 — Private lab network range: 192.168.56.0/24

**Options considered:** VirtualBox default Host-only range (`192.168.56.0/24`) vs a custom
private range (e.g. `10.10.10.0/24`).

**Decision:** Use VirtualBox's default Host-only range, `192.168.56.0/24`.

**Why:** It's VirtualBox's documented default, so it needs no extra adapter
configuration, and it's visibly distinct from typical home/office LANs (usually
`192.168.0.0/24` or `192.168.1.0/24`), reducing the chance of confusing lab traffic with
the host's regular home network traffic when reading `ip a`/`ip route` output.

**Revisit if:** The host's own LAN happens to already use `192.168.56.0/24` (unlikely but
checkable with `ip route` on the Windows host before VM creation).

---

## 2026-07-07 — Name resolution before Phase 5: static `/etc/hosts`

**Options considered:** Stand up DNS immediately (pull Phase 5 forward) vs use static
`/etc/hosts` entries on both VMs until Phase 5.

**Decision:** Use static `/etc/hosts` entries for Phases 1–4; build real DNS (dnsmasq or
bind9) only in Phase 5 as originally planned.

**Why:** Keeps phases independent and in the planned order (rule: don't build everything
at once). `/etc/hosts` is itself a legitimate, common bootstrap technique in small real
environments before central DNS exists, so it's still an honest interview talking point
rather than a shortcut that has to be hidden.

**Revisit if:** Later phases (2–4) turn out to need dynamic/multi-record DNS behavior that
`/etc/hosts` can't express — would force DNS setup earlier than Phase 5.
