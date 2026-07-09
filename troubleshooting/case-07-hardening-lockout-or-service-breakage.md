# Case 07 — Hardening Lockout or Service Breakage

Status: **Phase 9B (read-only audit) found one real, worth-documenting correction to this
runbook's own assumptions — see "Real finding from Phase 9B" below.** No SSH lockout or
service breakage has actually happened (Phase 9C, the only sub-phase that could cause
one, has not started) — the scenarios and fixes below remain the planned diagnostic and
rollback approach, not yet exercised for real, same as the untested scenarios in cases
01–06 before their first real reproduction.

**This case is different in severity from every prior one.** Cases 01–06 covered
application/observability/automation failures that could always be diagnosed and fixed
over the same SSH session that was already open. Some scenarios here — specifically SSH
lockout — could mean **no SSH session can be opened at all**, on a lab with no console
access. That's why `hardening/phase-09-plan.md` treats "keep a working session open while
testing a change" as a hard rule, not a suggestion, and why this runbook leads with
lockout, not with a symptom-numbering scheme matching the other cases.

```
Hardening change applied → SSH/firewall/service state changes → next connection attempt
         ①                              ②                              ③
                                                                          │
                                                                          ▼
                                                        succeeds (safe) or fails (incident)
                                                                    ④
```

---

## Scenario 1: SSH lockout risk (highest severity — plan for this first)

Applying an SSH hardening change (`PasswordAuthentication no`, `PermitRootLogin no`, a
`ufw` rule set) results in **no new SSH connection succeeding** to one or both nodes.

### Why this is the scenario every other precaution in Phase 9 exists to prevent

There is no console, no out-of-band management, no cloud provider "serial console"
fallback for a VMware Workstation VM being managed purely over the network — if SSH
access is lost entirely (both the existing session *and* new connection attempts), the
only recovery path is the VMware Workstation console itself (typing directly into the
VM's own screen, bypassing the network entirely), which is a manual, local action the
user would have to take, not something the agent can do remotely.

### Prevention (planned, not yet exercised for real)

1. **Never close the current SSH session before testing a new one.** Every risky change
   (§4's SSH/firewall candidates in `phase-09-plan.md`) is tested by opening a **second,
   independent** SSH connection while the first stays open — if the second fails, the
   first is still there to undo the change.
2. **Apply SSH/firewall changes one at a time**, not as a batch — `PermitRootLogin`, then
   verify; `PasswordAuthentication`, then verify; `ufw` rules, then verify — never several
   at once, so a failure is traceable to exactly one change.
3. **Confirm key-based auth works *before* disabling password auth** — a redundant-seeming
   check, but the one that directly prevents this scenario's most common real-world cause.

### Diagnostic commands (planned)

```bash
# 1. From a fresh terminal (not the session that made the change), attempt a normal connection
ssh -o ConnectTimeout=5 -o BatchMode=yes sre-node-1 "hostname"

# 2. If that fails, was it the network/VM, or specifically SSH/auth? Check the VM is even up
"/c/Program Files (x86)/VMware/VMware Workstation/vmrun.exe" list

# 3. If the VM is up but SSH refuses the connection, the existing (first) session is the
#    only way in — use it immediately to inspect what changed, do not close it
```

### Rollback (planned)

| What was changed | Rollback, using the still-open first session |
|---|---|
| `PasswordAuthentication no` | Revert to `PasswordAuthentication yes` (or its prior value) in `sshd_config`, `sudo systemctl reload ssh` |
| `PermitRootLogin no`/restricted | Revert to the prior value, `sudo systemctl reload ssh` |
| `ufw` enabled with a missing/wrong SSH rule | `sudo ufw allow 22/tcp`, or `sudo ufw disable` entirely as the fastest full rollback |
| Original session itself lost (worst case) | Use the VMware Workstation console directly on the VM (local, not network-dependent) to fix `sshd_config`/`ufw` from the VM's own screen |

---

## Scenario 2: Firewall blocks a legitimate service

After enabling `ufw` (Phase 9C, planned), a real Phase 2–5 service becomes unreachable
from the network (e.g. Grafana's dashboard stops loading from the Windows host), while SSH
itself still works fine.

### Likely root causes (in order I'd check them)

1. **The service's port simply wasn't included in the `ufw allow` rule set** — an
   omission from `phase-09-plan.md` §5's required-port table when the rules were written.
2. **The rule was written for the wrong protocol** (e.g. only `tcp` allowed for a service
   that also needs `udp` — relevant specifically to DNS, see Scenario 4).
3. **The rule was written for the wrong direction** (e.g. an `ufw` rule accidentally
   scoped to `out` instead of the default `in`, or a source restriction that excludes the
   Windows host's actual IP).

### Diagnostic commands (planned)

```bash
# 1. Is the service itself still running, independent of the firewall?
ssh sre-node-2 "systemctl is-active grafana-server"

# 2. Is the port actually reachable now, from the Windows host?
curl -s --max-time 5 http://192.168.56.12:3000/api/health

# 3. What does the firewall's own rule list say (may need a user-run sudo command)?
ssh sre-node-2 "sudo ufw status verbose"
```

### Fix

| Root cause | Fix |
|---|---|
| Port missing from allow list | `sudo ufw allow <port>/tcp` (or `/udp`), re-test |
| Wrong protocol | Add the missing protocol's rule alongside the existing one |
| Wrong direction/source | Correct the rule's direction/source, re-test with a real `curl`/`dig` from the Windows host, not just `ufw status` looking correct on paper |

---

## Scenario 3: Wrong port allowed

A `ufw` rule opens a port that either doesn't match any real service, or matches the
wrong one — found during a later audit, not because anything is visibly broken yet.

### Likely root causes (in order I'd check them)

1. **A typo in the port number** while writing the `ufw` rule (e.g. `3010` instead of
   `3000` for Grafana) — the intended service stays unreachable (Scenario 2's symptom)
   while an unrelated, unused port opens quietly.
2. **A rule copied from `phase-09-plan.md` §5's table without checking it's still
   accurate** — e.g. a service's port changed since the table was written, and the plan
   itself is now stale (the same "verify, don't assume the plan matches reality" pattern
   already followed in Phases 5 and 8's real audits).

### Diagnostic commands (planned)

```bash
# 1. Cross-check the actual ufw rule list against the plan's port table
ssh sre-node-2 "sudo ufw status verbose"
grep -A10 "sre-node-2" architecture/network-plan.md

# 2. Confirm what's actually listening on any suspicious open port
ssh sre-node-2 "ss -tulnp | grep <port>"
```

### Fix

| Root cause | Fix |
|---|---|
| Typo'd port number | `sudo ufw delete allow <wrong-port>`, add the correct one, re-test |
| Stale plan vs. reality | Update `architecture/network-plan.md`'s port table to match reality first, then correct the `ufw` rule to match the corrected table |

---

## Scenario 4: DNS blocked by firewall

After enabling `ufw`, `.lab` name resolution stops working (from one or both nodes), or
external domains stop resolving — but `dnsmasq` itself is still `active` via
`systemctl`.

### Why this is a distinct scenario from Scenario 2

DNS is the one required service in this lab that needs **both TCP and UDP** on the same
port (53) — a `ufw` rule written for only one protocol will look successful (the rule
exists, `dnsmasq` is running) while still breaking real queries, specifically the larger
ones that fall back to TCP.

### Diagnostic commands (planned)

```bash
# 1. Does .lab resolution still work, isolated from the firewall question?
ssh sre-node-1 "dig sre-lb.lab +short"

# 2. Does the ufw rule cover both protocols on port 53?
ssh sre-node-2 "sudo ufw status verbose | grep 53"

# 3. Cross-reference case-04's existing DNS diagnostic steps — this may be a firewall
#    problem wearing a DNS-outage costume, not a new class of DNS bug
```

### Fix

| Root cause | Fix |
|---|---|
| Only `udp` (or only `tcp`) allowed for port 53 | `sudo ufw allow 53/udp` **and** `sudo ufw allow 53/tcp` — both, not one |
| Rule scoped to the wrong interface/source | Correct the rule to allow from the host-only network (`192.168.56.0/24`), matching where DNS queries actually originate from in this lab |

---

## Scenario 5: Prometheus/Loki/Grafana inaccessible after a firewall change

The observability stack (`sre-node-2`) becomes unreachable from the Windows host or from
`sre-node-1` (cross-host scrape/push traffic) after a `ufw` change — while the services
themselves remain `active`.

### Why this is worth its own scenario, distinct from Scenario 2

This lab has **cross-host** traffic that isn't obvious from the Windows host's point of
view alone: Prometheus on `sre-node-2` scrapes `node_exporter`/HAProxy metrics *from*
`sre-node-1`, and Alloy on `sre-node-1` pushes logs *to* Loki on `sre-node-2`. A firewall
rule tested only from the Windows host could look fine while silently breaking this
node-to-node traffic instead.

### Diagnostic commands (planned)

```bash
# 1. Is the Windows host -> sre-node-2 path affected?
curl -s --max-time 5 http://192.168.56.12:9090/-/healthy
curl -s --max-time 5 http://192.168.56.12:3100/ready

# 2. Is the sre-node-1 -> sre-node-2 cross-host path affected (the one the Windows host
#    can't see directly)?
ssh sre-node-1 "curl -s --max-time 5 http://192.168.56.12:9090/-/healthy"

# 3. Did Prometheus's own targets API notice sre-node-1 becoming unreachable (a
#    cross-host symptom, distinct from Windows-host-only symptoms)?
curl -s --max-time 5 http://192.168.56.12:9090/api/v1/targets
```

### Fix

| Root cause | Fix |
|---|---|
| Firewall rule only allows the Windows host's source, not `sre-node-1`'s | Scope the `ufw` rule to the whole host-only subnet (`192.168.56.0/24`), not a single source IP, since both the Windows host and `sre-node-1` need to reach `sre-node-2`'s services |
| Port genuinely missing from the allow list | Same fix as Scenario 2 — add the specific port, re-test from **both** vantage points (Windows host and the other node), not just one |

---

## General rollback plan (applies across every scenario above)

1. **Use Phase 7 and Phase 8 to detect the problem fast, not just to confirm it exists.**
   `automation/scripts/health-check.sh` and `ansible-playbook validate-all.yml` are run
   immediately after every Phase 9C change (`phase-09-plan.md` §9) — a failure there is
   the trigger to roll back, not a separate investigation to run first.
2. **Roll back the single most recent change, not the entire hardening pass.** Because
   Phase 9C applies changes one at a time (§4 of the plan), the failing change is always
   identifiable — undo that one specific thing.
3. **Re-run the health checks again after rolling back**, to confirm the rollback itself
   actually restored the known-good state, rather than assuming it did.
4. **Only then investigate why the change failed** — restore service first, root-cause
   second, matching real incident-response priority and this project's own established
   troubleshooting-case order.

---

## Real finding from Phase 9B: `systemctl is-active ufw` is not a reliable firewall check

**This doesn't fit neatly under Scenarios 1–5 above** — it's not a lockout or a broken
service, it's a correction to *this runbook's own diagnostic method*, found during the
Phase 9B read-only audit, before Phase 9C had touched anything.

`hardening/phase-09-plan.md` §3 originally proposed `systemctl is-active ufw` as a
no-`sudo` way to answer "is a firewall currently enforced?" Phase 9B's real audit ran
this on both nodes and got `active` on both — which, taken at face value, would have
meant a firewall was already running before Phase 9C ever started, unexpectedly. A
user-run `sudo ufw status verbose` (the actual authoritative check) showed
**`Status: inactive`** on both nodes instead.

**Root cause:** `ufw.service` is a systemd **oneshot** unit — it runs once at boot,
applies whatever `/etc/ufw/ufw.conf`'s `ENABLED=` setting says to do, and then reports
`active (exited)` simply because it *executed without error*. It does **not** mean UFW's
own administrative state is "enabled" — that's a separate question `systemctl is-active`
cannot answer. On both of this lab's nodes, UFW has never actually been enabled
(`ENABLED=no`, the default), so `ufw.service` ran, did nothing, and still reported
`active`.

**Why this matters for every future scenario above:** any diagnostic step in this
runbook that says "check via `systemctl is-active ufw`" should be read as **insufficient
on its own** — the real answer always requires `sudo ufw status` (or reading
`/etc/ufw/ufw.conf` directly). This is now assumed `sudo`-gated from the start in any
future hardening work, not attempted read-only first. `hardening/README.md` and
`screenshots/phase-09/hardening-audit-summary.md` document this finding now;
`hardening/phase-09-plan.md` §3 itself still describes the original (incorrect)
assumption and is flagged here for correction in a future update pass, rather than
silently rewritten.

## Interview talking point

"Hardening is the one phase in this project where a mistake could be effectively
unrecoverable — there's no console access to these VMs, only SSH, and SSH itself is
exactly what a careless hardening change could break. So before writing a single
`sshd_config` line, I planned around that constraint explicitly: never close a working
session before testing a new one, change one thing at a time, and use the health-check
automation I'd already built in Phases 7 and 8 as an immediate, fast tripwire — if a
post-change check fails, the priority is rolling back that one change immediately, not
debugging with a hardening change still live. That ordering — automation before
hardening, so you have a fast way to detect a hardening mistake — was a deliberate choice
in how I sequenced this whole project, not an accident of timing."

### Additional interview talking point — the real finding

"During the read-only audit, before touching anything, `systemctl is-active ufw` told me
a firewall was already active on both nodes — which surprised me, since I hadn't
expected one yet. Rather than trust that and write it into my findings, I asked for the
one command that actually answers the question — `sudo ufw status` — and it said
inactive on both. The systemd unit is a oneshot that reports 'active' just because it ran
at boot, regardless of whether UFW itself is actually enabled. It's a small thing, but
it's exactly the kind of gap that matters in a real audit: the tool that's easiest to
check without elevated privileges isn't always the tool that answers the real question,
and I'd rather catch that during a calm, planned audit than discover it later while
troubleshooting an actual incident under pressure."
