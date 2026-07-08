# Interview Notes

Talking points, likely questions, and answers, organized by phase. Add entries as each
phase completes — write them while the work is fresh, in plain spoken language you'd
actually use in an interview.

---

## How to use this file

For each phase, capture:
- **What I built** (1-2 sentences, no jargon dump).
- **Why I made this choice** (ties back to DECISIONS.md).
- **What broke and how I fixed it** (ties back to troubleshooting/ if applicable).
- **Likely interviewer question → your answer.**

---

## Phase 0 — Repo bootstrap

- **What I built:** A structured repo with project-management files (progress log,
  decisions log, interview notes) before writing any infrastructure code.
- **Why:** Mirrors how real SRE work is tracked — documented, phased, reviewable — rather
  than a pile of scripts with no rationale.
- **Likely question:** "Why does a lab project need a progress log and decisions log?"
  **Answer:** "Because in a real SRE team, the reasoning behind an incident fix or an
  architecture choice matters as much as the fix itself — this repo is set up to make
  that reasoning traceable from day one."

*(Further phases: add entries here as they complete.)*

---

## Phase 1 — VM/network design

- **What I built:** A design doc comparing three ways to run the lab (2 VMs, 1 VM +
  Compose, WSL2-only), a chosen topology (2 Ubuntu VMs with a private host-only network
  plus per-VM NAT for internet), an IP/hostname/port plan, and a documented fallback for
  low-resource environments — before creating anything.
- **Why:** Designing on paper first avoids rework and forces me to justify every choice
  (hypervisor, IP range, DNS bootstrap method) instead of accepting tool defaults blindly.
- **Likely question 1:** "Why two VMs instead of just Docker Compose on one machine?"
  **Answer:** "The role expects real VM/systemd/network experience — two independent
  Linux hosts that have to route to each other, resolve names, and sync clocks is a much
  closer simulation of a real small production environment than containers sharing one
  kernel. I also designed a single-VM Compose fallback in case the laptop can't sustain
  two VMs, so the design degrades gracefully instead of blocking the whole project."
- **Likely question 2:** "Why a Host-only adapter plus a separate NAT adapter per VM,
  instead of just one adapter?"
  **Answer:** "It separates 'lab data-plane traffic' from 'internet/control-plane access
  for package installs' — so lab traffic I'm trying to observe and troubleshoot never
  gets mixed up with unrelated internet traffic, and it mirrors how real environments
  separate management/internet access from internal service traffic."
- **Likely question 3:** "Why static `/etc/hosts` instead of building DNS right away?"
  **Answer:** "I sequenced the project so each phase builds on a stable base — DNS is its
  own phase later on. `/etc/hosts` is a legitimate, common way small real environments
  bootstrap name resolution before central DNS exists, so it's not a shortcut I need to
  hide, it's a deliberate phase boundary."
- **Likely question 4:** "What would you do differently if this were production?"
  **Answer:** "I'd want redundant DNS/NTP (not a single node holding both), TLS between
  nodes, and probably infrastructure-as-code for VM provisioning itself, not just
  configuration — but for a 7–10 day lab whose goal is demonstrating core SRE skills, that
  level of redundancy would be over-engineering relative to what I need to explain and
  defend in an interview."
- **Likely question 5:** "Why VMware Workstation instead of VirtualBox?"
  **Answer:** "I already run VMware Workstation for other security labs on this machine,
  so it's a tool I know well and don't need to newly install or debug — reusing it removes
  a variable without changing the design at all. The architecture is identical either way:
  2 Ubuntu VMs, a private host-only network for lab traffic, and a NAT network for
  internet access. Only the implementation changed — VMware's VMnet1 (host-only) and
  VMnet8 (NAT) instead of VirtualBox's Host-only/NAT adapters. I kept the original
  VirtualBox decision in DECISIONS.md marked as superseded rather than deleting it, so
  there's a record of why the switch happened."
- **Likely question 6:** "How did you get a fixed `192.168.56.0/24` subnet in VMware,
  since that's not its default?"
  **Answer:** "VMware's out-of-the-box host-only subnet isn't guaranteed to be
  `192.168.56.0/24` — I set that explicitly in VMware's Virtual Network Editor by editing
  VMnet1's subnet IP and mask, and disabled its built-in DHCP since I'm assigning static
  IPs to each VM directly. That's different from VirtualBox, where `192.168.56.0/24`
  happens to be the tool's own default."

### Phase 1B — VM creation and network verification (evidence-based)

- **What I built:** Actually created the two designed VMs and proved the network design
  works, with real command output saved as evidence rather than just trusting the plan on
  paper.
- **Likely question 7:** "What evidence do you have that the two-VM network actually
  works, not just that you designed it?"
  **Answer:** "Three things. First, both VMs can ping each other by IP and by hostname
  with 0% packet loss — the hostname ping proves the `/etc/hosts` fallback resolves
  correctly, not just that routing works. Second, the Windows host itself can ping both
  VMs over the host-only network, confirming VMnet1 is wired correctly end-to-end, not
  just VM-to-VM. Third, both VMs successfully reach the public internet
  (`curl https://ubuntu.com` returns HTTP 200) over the separate NAT adapter, which proves
  the two-adapter design — lab traffic on one adapter, internet/package access on the
  other — actually functions as designed, not just on a diagram."
- **Likely question 8:** "Did everything go exactly as planned?"
  **Answer:** "Mostly, with two honest gaps I chose not to paper over. I originally
  planned to test the load balancer with `curl` at this stage, but there's no load
  balancer yet — so testing that would only prove an already-known failure. I swapped it
  for a curl to an external site, which actually proves the thing this phase needed to
  prove: that the NAT adapter gives real internet access for package installs later. And
  I ran `ss -tulnp` without `sudo`, so I can see *that* `sshd` is listening on port 22, but
  not the process name/PID directly — a minor gap I'm noting rather than hiding, and I'd
  redo it with `sudo` if process-level evidence mattered for a later phase."
- **Likely question 9:** "Why didn't you test DNS yet?"
  **Answer:** "Because there's no DNS server yet — that's Phase 5. Running `dig` now would
  either fail in a way that tells me nothing, or I'd have to fake a result, and I don't
  fabricate evidence. It's explicitly listed as 'not done' rather than skipped silently."
