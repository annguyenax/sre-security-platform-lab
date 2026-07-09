# Case 05 — Automation Script Failure

Status: **planned runbook — not yet reproduced.** Written during Phase 7A (planning),
before any script exists, following the same proactive-runbook approach as
`case-01-502-bad-gateway.md` through `case-04-dns-time-sync-issues.md`. Will be
deliberately reproduced with real evidence in Phase 7B. Nothing in this document is
fabricated command output.

This case covers **six related but distinct symptoms** a health-check/automation script
can hit — and, critically, the difference between "the script is broken" and "the script
correctly detected something real is broken." Same triage discipline as every prior case:
figure out which layer actually failed before assuming the script itself is at fault.

```
Script invocation → SSH alias resolution → SSH connection → remote command → real result
         ①                    ②                    ③                ④              ⑤

Python script → network request to Prometheus/Loki IP:port → real result
      ①                        ②                                  ③
```

---

## Symptom A: SSH alias missing or broken

The script fails immediately with something like `ssh: Could not resolve hostname
sre-node-1` or `Permission denied (publickey)`, before any real check even runs.

### Likely root causes (in order I'd check them)

1. **`~/.ssh/config` doesn't define the alias** — e.g. running the script from a
   different machine/user account than the one Phase 2B set up SSH keys on.
2. **The SSH key itself is missing or not loaded** — the config references a key file
   (`~/.ssh/sre_lab_ed25519`) that isn't present on this machine.
3. **The alias is defined but the target IP changed** — e.g. the VM was recreated with a
   different IP and `~/.ssh/config` wasn't updated to match.

### Diagnostic commands (planned)

```bash
# 1. Does the alias even exist?
grep -A3 "Host sre-node-1" ~/.ssh/config

# 2. Does a plain, manual SSH attempt work at all (isolates the script from the problem)?
ssh -o BatchMode=yes -o ConnectTimeout=8 sre-node-1 "hostname"

# 3. Is the key file actually present and readable?
ls -la ~/.ssh/sre_lab_ed25519
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Alias missing | Re-add the `Host sre-node-1`/`sre-node-2` blocks to `~/.ssh/config` (see `docs/phase-02-commands.md` §0 for the original setup) |
| Key missing | Restore/regenerate the key, re-add the public half to both VMs' `authorized_keys` |
| IP changed | Update `~/.ssh/config`'s `HostName` to match the VM's real current IP (check `architecture/network-plan.md`) |

---

## Symptom B: A monitored service is genuinely down

The script reports `FAIL` for a specific check, and that's **correct** — the underlying
service really is down, not a script bug.

### How to tell this apart from a script bug

This is the "good" failure mode — it's the whole point of writing the script. The way to
confirm it's real, not a script bug: **manually run the exact same command the script
ran**, by hand, and see if it agrees.

```bash
# Whatever the script's FAIL line says it checked, run that exact command yourself
ssh sre-node-2 "systemctl is-active prometheus"   # example
```

If the manual command agrees with the script, the script did its job correctly — this
isn't a script problem, it's a real incident, and the fix is whatever `case-01`/`case-02`/
`case-03`/`case-04` says for that specific service, not anything about the automation
layer.

---

## Symptom C: DNS is broken, so `.lab`-dependent checks fail

A check that depends on `.lab` name resolution (see `phase-07-plan.md` §2's DNS caveat)
fails — but the *actual* problem is DNS (`case-04`'s Symptom A territory), not the service
the check was nominally testing.

### How to tell this apart from Symptom B

```bash
# 1. Does the .lab name resolve at all right now?
ssh sre-node-1 "dig sre-lb.lab +short"

# 2. If it doesn't, is the underlying service still fine when addressed by IP?
ssh sre-node-1 "curl -s http://192.168.56.11/"
```

If step 1 fails but step 2 succeeds, the service is healthy and DNS is the real problem —
follow `case-04`'s Symptom A, not whatever runbook matches the service name in the
script's `FAIL` output. This is exactly why `check-dns-time.sh` exists as a *separate*
script from `check-docker-stack.sh` — so a DNS problem doesn't get misdiagnosed as an
application problem.

---

## Symptom D: Timeout — script hangs or fails slowly instead of failing fast

A check takes much longer than expected before reporting `FAIL`, or appears to hang
entirely.

### Likely root causes (in order I'd check them)

1. **A timeout wasn't actually set on a specific call** — e.g. a `curl` or `ssh` in the
   script missing its `--max-time`/`-o ConnectTimeout` flag (see `phase-07-plan.md` §5 —
   every network call is supposed to have one; a missing one is a real script bug).
2. **An SSH call is missing `-o BatchMode=yes`** — even with `ConnectTimeout` set, SSH can
   still sit indefinitely at an interactive password or "authenticity of host" prompt if
   key auth isn't working for some reason, since `ConnectTimeout` only bounds the initial
   connection, not an interactive prompt afterward. This is a distinct root cause from #1
   — a call can have `ConnectTimeout` set and still hang for this reason.
3. **The script (or something it wraps) used the generic Bash `timeout` command** instead
   of each tool's own timeout flag — on Windows/Git Bash, `timeout` can behave
   inconsistently or collide with Windows' own `timeout.exe`, since every Phase 7 script
   runs from the Windows host (`phase-07-plan.md` §2). This isn't a hypothetical: it's
   exactly why the plan standardized on `curl --max-time`, `ssh -o ConnectTimeout`, and
   Python's `urlopen(timeout=...)` instead, and a future edit that reaches for `timeout ...`
   out of habit would reintroduce this exact problem.
4. **The target VM is unreachable** (powered off, network issue) — this lab has a real
   history of VMs being found powered off (Phase 4B); a script without a timeout would
   hang indefinitely instead of failing within a few seconds.
5. **The target host is up but the specific service is hung** (not dead, not responding)
   — a slower, "worse than down" failure mode that a naive check might not distinguish
   from success if it doesn't also check the response content, not just that a connection
   opened.

### Diagnostic commands (planned)

```bash
# 1. Confirm the VM is actually reachable at all, independent of the script
ping -n 2 192.168.56.11

# 2. Check the script's own source for a missing timeout flag on the specific call that hung
grep -n "ssh \|curl " scripts/health-check.sh
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Missing timeout flag | Add `--max-time 5` (curl) or `-o ConnectTimeout=5` (SSH) to the specific call, per `phase-07-plan.md` §5 |
| Missing `-o BatchMode=yes` | Add it to the SSH call — without it, `ConnectTimeout` doesn't help if the hang is at an interactive prompt rather than during connection setup |
| Generic `timeout` command used | Replace it with the specific tool's own timeout flag (`curl --max-time`, `ssh -o ConnectTimeout`, `urlopen(timeout=...)`) — don't reach for Bash's `timeout` wrapper on this project, since it runs from Windows/Git Bash |
| VM actually unreachable | Not a script bug — power the VM back on (same fix as this lab's real Phase 4B incident) |
| Service hung, not dead | Check the specific service's own logs, same as any other troubleshooting case — the script did its job by timing out instead of hanging forever |

---

## Symptom E: Python dependency missing

A Python script fails with `ModuleNotFoundError` or similar before it even makes a
network call.

### Likely root causes (in order I'd check them)

1. **Wrong Python interpreter invoked** — e.g. a `python` that resolves to a different
   installation than expected, missing something assumed present.
2. **An actual third-party dependency was introduced against the policy in
   `phase-07-plan.md` §8** — the plan commits to standard-library-only for the two
   required scripts specifically to avoid this failure mode; if a future script violates
   that without documenting why (a new DECISIONS.md entry, per the plan), this is the
   predictable result.

### Diagnostic commands (planned)

```bash
# 1. Which Python is actually running, and what's importable?
python3 --version
python3 -c "import urllib.request, json; print('stdlib OK')"

# 2. If a real third-party import is involved, is it installed?
python3 -c "import requests" 2>&1
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Wrong interpreter | Invoke the specific Python the script was written/tested against explicitly (e.g. `python3` not `python`) |
| Real missing dependency | Either remove the dependency in favor of the standard library (preferred, per policy), or document the `pip install` step explicitly if it's genuinely justified |

---

## Symptom F: Script reports a false positive or false negative

The script says `PASS` when something is actually wrong, or `FAIL` when everything is
actually fine — the most dangerous symptom, because it erodes trust in the whole
automation layer if it happens more than once.

### Likely root causes (in order I'd check them)

1. **Too lenient a check** — e.g. a check that only confirms a TCP connection opened, not
   that the response actually contained the expected content (a "false PASS": HAProxy
   answering with a 503 would still open a TCP connection).
2. **Too strict a check** — e.g. a check that fails on a single transient blip (a health
   endpoint that took 6 seconds to respond against a 5-second timeout) and reports `FAIL`
   even though the system recovered a moment later (a "false FAIL").
3. **A parsing bug** — e.g. `grep`ing for the wrong string, or a Python script reading the
   wrong JSON key, so the check's actual logic doesn't match what it's supposed to verify.

### Diagnostic approach (planned)

The general method: **compare the script's verdict against the real, manual command,
side by side**, for the specific check in question — if they disagree, the bug is in the
script's logic, not the system being checked.

```bash
# Run the script's check
scripts/check-docker-stack.sh

# Immediately run the exact same underlying command by hand and compare
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps"
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Too lenient | Check response *content*, not just connectivity (e.g. `curl` + `grep` for expected text, not just exit code) |
| Too strict | Loosen the timeout slightly, or retry once before declaring `FAIL`, rather than failing on the first blip |
| Parsing bug | Fix the specific `grep`/JSON-key logic, re-test against a known-good state and a known-bad state (both, not just one) |

---

## How this will be deliberately reproduced (Phase 7B, real evidence)

Simplest, most honest reproduction for the symptoms that are safe to induce without
touching production-like state:
```bash
# Symptom A: temporarily rename the SSH config to simulate a missing alias, confirm the
# script fails clearly, restore it
mv ~/.ssh/config ~/.ssh/config.bak
scripts/health-check.sh   # expect a clear SSH resolution failure, not a hang
mv ~/.ssh/config.bak ~/.ssh/config

# Symptom B/C: reuse the real, already-proven case-01/02/03/04 outages (e.g. stop
# dnsmasq again briefly) and confirm the Phase 7 scripts correctly report FAIL for the
# right reason, cross-checked against the manual diagnostic commands from that case
```
Evidence would be saved under `screenshots/phase-07/`, following the same never-fabricate
rule as cases 01–04 — this file will be updated with the real output and outcome once
Phase 7B actually runs this, not before.

## Interview talking point

"An automation script is only as trustworthy as its failure modes are understood. Before
I even finished writing the check logic, I planned out what happens when the *script*
itself is broken — wrong SSH alias, missing dependency, a timeout that never fires — versus
when the script is working perfectly and correctly reporting a real problem. That
distinction matters a lot in practice: the worst outcome for a monitoring script isn't
that it fails, it's that it lies — reports healthy when something's actually wrong, or
cries wolf on something that's actually fine. So I designed the verification method (compare
against the manual command, every time) before writing the first check."
