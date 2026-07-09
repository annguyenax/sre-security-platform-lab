# Case 07 — Hardening Lockout or Service Breakage

Status: **Phase 9E (firewall/UFW implementation) completed successfully on both nodes on
2026-07-09 — no lockout, no service breakage, no rollback needed at any point.** See
"Real results from Phase 9E" below for the full rollout writeup. Phase 9C (SSH
password-auth hardening) was applied successfully to both nodes earlier the same day —
no lockout occurred, but a real, significant implementation bug was found and fixed
mid-rollout (see "Real finding from Phase 9C" below). Phase 9B (read-only audit)
separately found one real correction to this runbook's own firewall-check assumption
(see "Real finding from Phase 9B" below). Scenarios 1–8 below remain the planned
diagnostic/rollback approach for failure modes that were **not** actually encountered
during Phase 9E's real rollout — every check passed on the first attempt, so none of
these scenarios were exercised for real this round, but they remain ready for any future
firewall change.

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

**Specifically for Prometheus scraping `node_exporter`/HAProxy on `sre-node-1`:** this is
a `sre-node-2` → `sre-node-1` direction (Prometheus, the scraper, initiates the
connection *to* `sre-node-1`'s `:9100` and `:8404`). A `ufw` rule enabled on
`sre-node-1` that doesn't allow the host-only subnet (or specifically `sre-node-2`'s IP)
on those ports breaks scraping *from that direction*, even though `curl`ing the same
ports from the Windows host might still work fine if the Windows host's own access
happens to be allowed — the two directions must both be checked, not just one.

### Diagnostic commands (planned)

```bash
# 1. Is the Windows host -> sre-node-2 path affected?
curl -s --max-time 5 http://192.168.56.12:9090/-/healthy
curl -s --max-time 5 http://192.168.56.12:3100/ready

# 2. Is the sre-node-1 -> sre-node-2 cross-host path affected (the one the Windows host
#    can't see directly)?
ssh sre-node-1 "curl -s --max-time 5 http://192.168.56.12:9090/-/healthy"

# 3. Is the sre-node-2 -> sre-node-1 direction affected (Prometheus scraping
#    node_exporter/HAProxy - the opposite direction from #2)?
ssh sre-node-2 "curl -s --max-time 5 http://192.168.56.11:9100/metrics | head -3"
ssh sre-node-2 "curl -s --max-time 5 http://192.168.56.11:8404/metrics | head -3"

# 4. Did Prometheus's own targets API notice sre-node-1 becoming unreachable (a
#    cross-host symptom, distinct from Windows-host-only symptoms)?
curl -s --max-time 5 http://192.168.56.12:9090/api/v1/targets
```

### Fix

| Root cause | Fix |
|---|---|
| Firewall rule only allows the Windows host's source, not `sre-node-1`'s | Scope the `ufw` rule to the whole host-only subnet (`192.168.56.0/24`), not a single source IP, since both the Windows host and `sre-node-1` need to reach `sre-node-2`'s services |
| `sre-node-1`'s firewall doesn't allow `sre-node-2` to reach `:9100`/`:8404` | Same fix, applied on `sre-node-1`'s rule set instead — scrape traffic flows in the opposite direction from most other checks in this scenario, so it needs its own explicit rule and its own explicit test |
| Port genuinely missing from the allow list | Same fix as Scenario 2 — add the specific port, re-test from **both** vantage points (Windows host and the other node), not just one |

---

## Scenario 6: Ansible cannot reach a managed node after a firewall change

`ansible-playbook validate-all.yml`, run from the control node (`sre-node-2`), reports
`UNREACHABLE` for `sre-node-1` after `sre-node-1`'s `ufw` is enabled — while a plain
`curl` to `sre-node-1`'s other services might still work fine.

### Why this needs its own scenario, distinct from Scenario 1

Ansible's SSH traffic to `sre-node-1` originates *from* `sre-node-2` specifically (using
the dedicated `ansible_ed25519` key set up in Phase 8B), not from the Windows host. A
`ufw` rule on `sre-node-1` that allows SSH from the Windows host's IP but not from
`sre-node-2`'s host-only IP would let the Windows host's own SSH sessions keep working
perfectly — masking the fact that Ansible's specific connection path is broken — while
Phase 8's validation silently fails.

### Diagnostic commands (planned)

```bash
# 1. Does Ansible's own connectivity check agree with the playbook failure?
ssh sre-node-2 "cd ~/sre-lab/ansible && ansible sre-node-1 -i inventory.ini -m ping"

# 2. Is this specifically about sre-node-2's source IP, not SSH in general?
ssh sre-node-2 "ssh -o ConnectTimeout=5 -o BatchMode=yes sre-node-1 hostname"

# 3. What does sre-node-1's ufw rule set actually allow for port 22?
ssh sre-node-1 "sudo ufw status verbose | grep 22"
```

### Fix

| Root cause | Fix |
|---|---|
| SSH allow rule scoped too narrowly (e.g. a single source IP that isn't `sre-node-2`'s) | Widen the rule to the host-only subnet (`192.168.56.0/24`), matching this lab's actual topology — the same fix as Scenario 5's subnet-scoping issue, applied to SSH specifically |
| Rule missing entirely for this specific path | `sudo ufw allow from 192.168.56.0/24 to any port 22 proto tcp`, re-test with both Ansible's own `-m ping` and a plain SSH connection from `sre-node-2` |

---

## Scenario 7: A `ufw` rule was applied to the wrong node

A rule intended for `sre-node-2` (e.g. `53/udp` for `dnsmasq`) is accidentally run
against `sre-node-1` instead (or vice versa) — most likely from having two SSH sessions
open to different nodes during Phase 9E's one-at-a-time rollout and losing track of
which terminal is connected to which host.

### Why this is a distinct, real risk in this specific rollout

`hardening/firewall-plan.md` §4 requires applying `ufw` one node at a time, which means
having (at minimum) an old and new session open per node, potentially across two nodes
in overlapping terminal windows — exactly the kind of setup where a command meant for
one host gets typed into the wrong terminal.

### Diagnostic commands (planned)

```bash
# 1. Confirm which host a given terminal is actually connected to before running
#    anything firewall-related
ssh sre-node-1 "hostname" ; ssh sre-node-2 "hostname"

# 2. Compare each node's actual ufw rules against the expected per-node table in
#    firewall-plan.md §3
ssh sre-node-1 "sudo ufw status verbose"
ssh sre-node-2 "sudo ufw status verbose"
```

### Fix

| Root cause | Fix |
|---|---|
| Rule applied to the wrong node | `sudo ufw delete allow <rule>` on the node that shouldn't have it, then add the correct rule to the intended node, re-verify both nodes' rule sets against `firewall-plan.md` §3 |
| Session confusion during one-at-a-time rollout | Always run `hostname` as the first command in any new terminal before a firewall-related command, and prefer closing unrelated sessions to the *other* node while actively working on one — reduces the chance of typing into the wrong window |

---

## Scenario 8: Docker's own `iptables` rules interact with UFW on `sre-node-1`

A port on `sre-node-1` behaves differently than `sudo ufw status` implies — either
reachable when `ufw` shows it as not explicitly allowed, or blocked when `ufw` shows it
as allowed — specifically on this node and not on `sre-node-2`.

### Why this is a distinct, real risk specific to `sre-node-1`

`sre-node-1` runs three Docker Compose projects (Phase 2/3/4). Docker's own daemon
inserts its **own** `iptables` rules (in the `DOCKER`, `DOCKER-USER`, and
`DOCKER-ISOLATION-*` chains) to implement container port publishing — independently of,
and processed at a different point than, whatever `ufw` manages. This is documented
Docker behavior generally, not specific to this lab, but it means **`sudo ufw status`
alone does not necessarily describe what's actually reachable on a Docker host.**
`sre-node-2` has no Docker installed (per the Phase 3 placement decision), so this
scenario does not apply there — `ufw status` alone is expected to be reliable on
`sre-node-2`.

### Likely root causes (in order I'd check them)

1. **Docker's `DOCKER-USER`/`DOCKER` chain rules process a published container port's
   traffic before `ufw`'s own rules are evaluated** — a port `ufw` "denies" can still be
   reachable if Docker's rules already accept it first. This applies to `sre-lb`'s
   published ports (`80`, `8404`) specifically, not to `node_exporter` (`9100`), which
   uses `network_mode: host` and is therefore a more standard, non-Docker-mediated case.
2. **A `ufw` rule that should work interacts unexpectedly with Docker's NAT/
   masquerading rules for the same port** — less common, but not ruled out without
   checking.

### Diagnostic commands (planned)

```bash
# 1. Don't trust ufw status alone on this node - cross-check with real listening state
ssh sre-node-1 "sudo ufw status verbose"
ssh sre-node-1 "ss -tulnp"

# 2. Test real reachability from every angle that matters, not just one
curl -s --max-time 5 http://192.168.56.11/                     # Windows host -> HAProxy
ssh sre-node-2 "curl -s --max-time 5 http://192.168.56.11:9100/metrics | head -3"
ssh sre-node-2 "curl -s --max-time 5 http://192.168.56.11:8404/metrics | head -3"
ssh sre-node-2 "cd ~/sre-lab/ansible && ansible sre-node-1 -i inventory.ini -m ping"

# 3. Inspect Docker's own iptables chains directly, if the above disagree with ufw status
#    (read-only inspection; requires sudo)
ssh sre-node-1 "sudo iptables -L DOCKER-USER -n -v"
ssh sre-node-1 "sudo iptables -L DOCKER -n -v"
```

### Fix

| Root cause | Fix |
|---|---|
| Docker's rules make a `ufw`-denied port still reachable | **Document the real, observed behavior honestly** in `firewall-rollout-summary.md` — this is a known Docker/`ufw` interaction, not a bug in this lab's specific config. Do **not** hand-write an `iptables`/`DOCKER-USER` rule to force `ufw`'s intended behavior — a manual rule fighting Docker's own rule management is a new, harder-to-explain fragility, and conflicts with this project's "avoid over-engineering" principle |
| A `ufw`-allowed port behaves unexpectedly due to Docker's NAT rules | Same approach — document the real behavior, verify with real connectivity tests (not just `ufw status`), and treat `sre-node-2` (no Docker) as the node where `ufw` alone is trustworthy, scoping expectations for `sre-node-1` accordingly |
| Mismatch severe enough to be a real problem | `sudo ufw disable` on `sre-node-1` as the safe fallback while the finding is written up — same rollback as every other scenario in this file, not an improvised `iptables` patch |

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

## Real finding from Phase 9C: a `99-` prefixed SSH drop-in silently loses to cloud-init

**No lockout happened** — this finding was caught entirely through the pre-reload
verification step (`sudo sshd -T`), before the live `sshd` process was ever touched with
a non-functional change. It's included here because it's exactly the kind of "the change
looks successful but silently isn't" failure mode this runbook exists to catch.

**What happened:** Phase 9C's plan was to create
`/etc/ssh/sshd_config.d/99-lab-hardening.conf` with `PasswordAuthentication no` (among
other directives) on both nodes. On `sre-node-1`, the file that actually got created was
named `01-lab-hardening.conf` instead of `99-`. On `sre-node-2`, the file was created
exactly as planned, `99-lab-hardening.conf`. The two nodes then produced **different real
results** from the identical file *content*: `sre-node-1`'s `sudo sshd -T` immediately
showed `passwordauthentication no` (the override worked); `sre-node-2`'s showed
`passwordauthentication yes` — **unchanged**, despite the file existing and passing
`sudo sshd -t`'s syntax check.

**Root cause:** OpenSSH's `Include /etc/ssh/sshd_config.d/*.conf` (already present in the
main `sshd_config`) expands matching files in **lexical filename order**, and for most
keywords, `sshd_config(5)`'s documented behavior is **"the first obtained value will be
used."** `50-cloud-init.conf` (which sets `PasswordAuthentication yes`) sorts before
`99-lab-hardening.conf` alphabetically, so cloud-init's value was encountered first and
won. `01-lab-hardening.conf` sorts *before* `50-cloud-init.conf`, so on `sre-node-1` the
override's value was encountered first instead, and won correctly. Comparing the two
nodes' genuinely different `sshd -T` results side by side — rather than assuming the
change worked identically everywhere just because the file content was identical — is
what surfaced this.

**How it was caught before any risk:** the verification sequence required by this
phase's rules — create the file, `sudo sshd -t` (syntax only), then `sudo sshd -T`
(effective config) **before ever reloading** — meant the non-functional `99-` version on
`sre-node-2` was discovered while the live `sshd` process still had the *old* (working)
configuration loaded. Nothing was reloaded until the effective config was confirmed
correct. If the reload had been attempted on faith after only a syntax check, the change
would have "succeeded" (valid syntax, service reloaded, no error) while silently not
hardening anything — a false sense of security, not a lockout, but arguably a worse
outcome to discover later during a security review than to catch immediately.

**Fix:** both nodes standardized on `01-lab-hardening.conf` (renamed on `sre-node-2` via
`sudo mv`, no content change, re-verified with `sudo sshd -T` before reloading — still
correct — then `sudo systemctl reload ssh`, then a fresh key-based SSH session confirmed
independently by both the user and the agent). The repo's source-of-truth file
(`hardening/ssh/01-lab-hardening.conf`) documents this finding in its own header comment,
not just here.

**Interview-relevant nuance:** "the file has the right content" and "the file actually
takes effect" are two different claims, and OpenSSH's `Include` + first-match-wins
semantics mean a correctly-written drop-in can be silently ignored based purely on its
filename relative to other files in the same directory — worth checking with `sshd -T`
specifically, not just `sshd -t`, whenever more than one file in `sshd_config.d/` sets
the same directive.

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

### Additional interview talking point — the Phase 9C finding

"When I actually implemented the SSH hardening change, the two nodes gave me genuinely
different results from what I'd intended to be identical configs: one node's password
login was disabled immediately, the other's wasn't, even though I'd written the exact
same file content to both. I didn't just assume the second node needed a reload or more
time — I compared the two nodes' actual directory listings and found the file names
themselves differed, which pointed straight at OpenSSH's include-ordering rules. That's
the kind of bug that's dangerous specifically because it fails quietly: syntax check
passes, the file exists, nothing errors — but the setting you think you applied never
actually takes effect. Catching it with `sshd -T` before ever reloading, on both nodes,
meant I never reloaded a config I hadn't already confirmed was correct."

---

## Real results from Phase 9E: firewall rollout succeeded, no rollback needed

`ufw` was enabled on `sre-node-1` first, fully verified, then on `sre-node-2` — neither
node ever needed the rollback plan in this file. Full detail in
`screenshots/phase-09/firewall-rollout-summary.md`; the key real results:

- **`sre-node-1`:** SSH (`22/tcp`), HAProxy (`80/tcp`), HAProxy stats/metrics
  (`8404/tcp`) allowed from `192.168.56.0/24`; `node_exporter` (`9100/tcp`) allowed from
  `192.168.56.12` only. A brand-new SSH session succeeded (verified independently by
  both the user and the agent). Docker stack, all 4 Prometheus targets, and both health
  checks (Phase 7 + Phase 8) confirmed unaffected.
- **`sre-node-2`:** SSH, dnsmasq (both `53/tcp` and `53/udp`), Grafana, Prometheus,
  `node_exporter`, Loki HTTP allowed from `192.168.56.0/24`. Loki's gRPC port (`9096`)
  deliberately **not** allowed, per `firewall-plan.md` §3a's resolved decision.
- **The most meaningful real evidence, proving `ufw` actually enforces rules rather than
  just reporting a status:** `node_exporter` on `sre-node-1` correctly **rejected** a
  `curl` from the Windows host (HTTP status `000`) — the host isn't in that rule's
  allow-list, only `sre-node-2`'s IP is — while `sre-node-2`'s own real scrape-direction
  traffic succeeded (HTTP 200). Symmetrically, Loki's gRPC port on `sre-node-2` was
  confirmed genuinely blocked (`000`) from the Windows host, confirming the deliberate
  non-allow decision actually took effect, not just that no rule happened to be written.
- **Scenario 8's Docker/UFW risk (real result):** no discrepancy found. HAProxy's
  Docker-published ports behaved exactly as their `ufw` rules describe. This is an
  honest, bounded result — every tested source was already inside the allowed subnet,
  so this rollout didn't (and couldn't safely) test whether Docker's rules would bypass
  a `ufw` *deny* from a genuinely unauthorized source. That question remains open in the
  abstract; it didn't affect this rollout's real outcome.
- **Cross-host and Ansible-specific checks (Scenarios 5 and 6), confirmed working for
  real:** Prometheus's real scrape direction (`sre-node-2` → `sre-node-1`'s
  `node_exporter`/HAProxy metrics) succeeded; Ansible's own path
  (`sre-node-2` → `sre-node-1` over SSH, `ansible sre-node-1 -m ping`) succeeded.
- **DNS (Scenario 4):** both `.lab` internal records and external `ubuntu.com`
  resolution confirmed working from both nodes after `sre-node-2`'s `ufw` was enabled —
  both TCP and UDP allow rules for port 53 were both in place from the start, so this
  scenario's failure mode (only one protocol allowed) was never triggered.
- **Health checks, three checkpoints:** before the rollout, after `sre-node-1`, and after
  `sre-node-2` — `automation/scripts/health-check.sh` and `ansible-playbook
  validate-all.yml` produced identical, all-clear results every time.

### Interview talking point — Phase 9E

"The firewall rollout went cleanly, but I didn't treat 'no errors' as proof it worked —
I specifically tested the *deny* cases, not just the *allow* cases. Confirming that
`node_exporter` correctly rejected a source that wasn't in its allow-list, and that
Loki's gRPC port was genuinely unreachable after I deliberately chose not to allow it,
is real evidence the firewall is enforcing what I intended — a clean rollout with only
happy-path testing wouldn't have told me that. I also didn't claim more than I could
actually prove: I noted honestly that I couldn't fully test the Docker/UFW interaction
risk I'd flagged in planning, because every real test source happened to already be
inside the allowed subnet. Rather than pretend that gap didn't exist, I documented
exactly what was and wasn't tested."
