# Case 06 — Ansible Validation Failure

Status: **Planned runbook only — not yet reproduced.** Written during Phase 8A
(planning), before Ansible has been installed or any playbook has been run. Per this
project's practice (same as cases 01–05 before their first real reproduction), the
symptoms and fixes below are the expected diagnostic approach; they will be updated with
real command output once Phase 8B actually runs `ansible-playbook` against the live lab.

This case covers **six related but distinct symptoms** an Ansible validation layer can
hit — mirroring `case-05`'s structure for the Bash/Python automation layer, but for the
specific ways Ansible itself can fail (control-node-to-managed-node connectivity, the
managed node's own Python interpreter, privilege escalation, and playbook logic bugs) on
top of the same underlying "is the real service actually up" question every prior case
already covers.

```
ansible-playbook invocation → inventory parsing → SSH to managed node → Python on
       ①                              ②                    ③              managed node ④
                                                                                 │
                                                                                 ▼
                                                                   module executes → real result
                                                                          ⑤              ⑥
```

---

## Symptom A: SSH authentication failure from `sre-node-2` to `sre-node-1`

The playbook fails immediately for every task targeting `sre-node-1`, with something like
`UNREACHABLE! => ... Permission denied (publickey)` or a connection timeout — before any
actual validation task runs.

### Likely root causes (in order I'd check them)

1. **The new SSH keypair generated on `sre-node-2` (per `phase-08-plan.md` §3) was never
   added to `sre-node-1`'s `~/.ssh/authorized_keys`** — this is a genuinely new key, not
   the Windows host's existing `sre_lab_ed25519`, so it needs its own trust relationship
   set up once, deliberately, in Phase 8B.
2. **`inventory.ini` points at the wrong private key path** for `sre-node-1`'s
   `ansible_ssh_private_key_file`, or the key file's permissions are too open (SSH
   silently refuses to use a private key that's group/world-readable).
3. **`sre-node-1`'s host key changed** (e.g. the VM was rebuilt) and strict host-key
   checking is blocking the connection — the same class of issue as any first-time SSH
   connection, just surfaced through Ansible instead of a raw `ssh` command.

### Diagnostic commands (planned)

```bash
# 1. Isolate Ansible from the problem: does a plain manual SSH from sre-node-2 work at all?
ssh -i ~/.ssh/ansible_ed25519 -o BatchMode=yes -o ConnectTimeout=5 sre-node-1 "hostname"

# 2. Does Ansible's own connectivity check agree?
ansible sre-node-1 -m ping -i ansible/inventory.ini

# 3. Is the key file present with correct permissions on sre-node-2?
ls -la ~/.ssh/ansible_ed25519
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Public key not in `sre-node-1`'s `authorized_keys` | Append the new key's public half to `sre-node-1`'s `~/.ssh/authorized_keys` (no `sudo` needed — it's the user's own home directory) |
| Wrong key path / bad permissions in inventory | Correct `ansible_ssh_private_key_file` in `inventory.ini`; `chmod 600` the private key |
| Host key mismatch | Remove the stale entry from `sre-node-2`'s `~/.ssh/known_hosts` for `sre-node-1`, reconnect once to re-accept the new host key |

---

## Symptom B: Inventory has a wrong IP/hostname

A task targeting a specific host times out or connects to the wrong machine entirely,
even though SSH keys themselves are fine.

### Likely root causes (in order I'd check them)

1. **`inventory.ini`'s `ansible_host` for a node doesn't match its real current IP** —
   e.g. a VM's host-only IP changed after being recreated, but `inventory.ini` wasn't
   updated to match (the same class of drift `architecture/network-plan.md` already warns
   about for any hardcoded IP).
2. **A host was accidentally added to the wrong group** (e.g. `sre-node-1` mistakenly
   placed in `dns_nodes`) — the playbook runs against the wrong node for that check, not a
   connectivity failure, just a logically wrong target.

### Diagnostic commands (planned)

```bash
# 1. What does Ansible actually think the inventory looks like?
ansible-inventory -i ansible/inventory.ini --graph
ansible-inventory -i ansible/inventory.ini --list

# 2. Cross-check against the source of truth
grep -A2 "sre-node-1\|sre-node-2" architecture/network-plan.md
```

### Fix

| Root cause | Fix |
|---|---|
| Wrong IP | Correct `ansible_host` in `inventory.ini` to match `architecture/network-plan.md`'s current IP table |
| Wrong group membership | Move the host to the correct `[group_name]` section in `inventory.ini`, matching §3's group definitions |

---

## Symptom C: Python missing (or wrong) on a managed node

A task fails with something like `/usr/bin/python3: not found` or a module errors out
immediately on a specific managed node, even though SSH itself succeeded.

### Why this is distinct from Phase 7's Symptom E

Phase 7's Python scripts only needed Python on the **Windows host** (where they run
directly). Ansible is different: most of its modules execute a small Python program *on
the managed node itself*, over the SSH connection already established — so this failure
mode is specific to Ansible and didn't exist in Phase 7's design at all.

### Likely root causes (in order I'd check them)

1. **Ubuntu 22.04 normally ships `python3` by default**, so this is unlikely on a stock
   install — but a minimal/stripped image, or `sre-node-2` specifically (kept intentionally
   minimal per the Phase 3 placement decision), is worth confirming rather than assuming.
2. **Ansible is looking for `/usr/bin/python` (Python 2) instead of `python3`** on an
   older inventory default — modern Ansible auto-detects this correctly in almost all
   cases, but an explicit `ansible_python_interpreter` override in `inventory.ini` is the
   fix if auto-detection ever guesses wrong.

### Diagnostic commands (planned)

```bash
# 1. Does the managed node have Python 3 at all, independent of Ansible?
ssh sre-node-1 "which python3 && python3 --version"

# 2. What interpreter did Ansible actually try to use?
ansible sre-node-1 -m setup -i ansible/inventory.ini -a "filter=ansible_python*"
```

### Fix

| Root cause | Fix |
|---|---|
| Python 3 genuinely missing | This would need a `sudo apt install python3` on the affected node — user-run, per the no-sudo-by-agent rule, same as every package install since Phase 3 |
| Wrong interpreter path guessed | Set `ansible_python_interpreter=/usr/bin/python3` explicitly for that host in `inventory.ini` |

---

## Symptom D: `sudo`/`become` accidentally required by a task that should have stayed read-only

A validation task fails with a permissions error (e.g. `Permission denied` reading a file,
or a module reporting it needs privilege escalation), even though `phase-08-plan.md` §5
committed to a baseline that never needs `become: true`.

### Why this matters more than a normal bug

This is the Ansible-specific version of the project's standing "the agent never runs
`sudo`" rule (see `CLAUDE.md`). If a validation task actually needs `become: true` to
succeed, that's a sign the *check itself* was designed wrong for this project's
constraints — not a case where adding `become: true` and moving on is the right fix.

### Likely root causes (in order I'd check them)

1. **A task reads a file that requires root** (e.g. `/etc/prometheus/prometheus.yml` may
   not be world-readable, depending on how the package set its permissions) — the fix is
   to check something equivalent that doesn't need elevated read access (e.g. query
   Prometheus's own `/api/v1/targets` HTTP endpoint instead of reading its config file
   directly), not to add `become: true`.
2. **`service_facts` or `package_facts` themselves needing elevation** — in practice these
   modules are designed to work without root on Ubuntu's systemd/`dpkg` setup; if one
   genuinely doesn't, that's worth double-checking the module's real requirements before
   assuming `become` is the only path forward.

### Diagnostic commands (planned)

```bash
# 1. Confirm the task actually needs elevation, isolated from Ansible
ssh sre-node-2 "cat /etc/prometheus/prometheus.yml"   # example: does this fail without sudo?

# 2. Check whether an already-open, unauthenticated endpoint gives the same information
curl -s http://192.168.56.12:9090/api/v1/targets   # same data, no file permissions involved
```

### Fix

| Root cause | Fix |
|---|---|
| Task reads a root-only file | Replace it with an equivalent check that doesn't need elevated read access (an API call, a `service_facts` check, a world-readable path) |
| Module genuinely needs elevation for this specific check | Remove that check from the Phase 8 baseline entirely — mark it as a candidate for the later, optional "configuration enforcement" phase where `become` would be deliberately scoped and reviewed, not added quietly to a baseline that promised none |

---

## Symptom E: A monitored service is genuinely down

The playbook reports a task `failed` (via an `assert`), and that's **correct** — the
underlying service really is down, same concept as `case-05`'s Symptom B.

### How to tell this apart from an Ansible bug

Same method as every prior case: **manually run the exact same underlying check** and see
if it agrees.

```bash
# Whatever the failed assert says it checked, verify it directly
ssh sre-node-2 "systemctl is-active prometheus"
```

If the manual command agrees with Ansible's `failed` result, Ansible did its job
correctly — this isn't an automation-layer problem, it's a real incident, and the fix is
whatever `case-01`–`case-05` says for that specific service.

---

## Symptom F: False positive/negative in a validation task

A task reports `ok`/passing when something is actually wrong, or `failed` when everything
is actually fine — the Ansible equivalent of `case-05`'s Symptom F, which was **found for
real** in that phase (a case-insensitive `grep` in `health-check.sh` matched SSH's own
error message). The same risk applies here, in Ansible's own idiom.

### Likely root causes (in order I'd check them)

1. **An `assert` condition checks the wrong fact/field** — e.g. asserting on a module's
   `rc` (return code) when the real signal should be the command's actual output content,
   similar in spirit to `case-05`'s "too lenient" root cause.
2. **A `changed_when: false` task's output is parsed with an overly loose condition** —
   e.g. a `command: dig sre-lb.lab +short` task whose result is checked with something
   that would also match an error message or empty string as if it were a real answer.
3. **Fact-gathering timing** — `service_facts` reflects state at the moment it ran; a
   service that flaps (up, down, up again) between the fact gather and a later task could
   produce a result that looks contradictory but is really just a timing artifact, not a
   logic bug.

### Diagnostic approach (planned)

Same principle as `case-05`: **compare Ansible's verdict against the exact manual
command**, side by side, for the specific task in question.

```bash
# Run the specific validation task in isolation with high verbosity
ansible-playbook ansible/playbooks/validate-dns-time.yml -i ansible/inventory.ini -vvv

# Immediately run the equivalent manual command and compare
ssh sre-node-1 "dig sre-lb.lab +short"
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Wrong field checked in `assert` | Correct the condition to check actual content/state, not just a return code |
| Loose string match on command output | Tighten the match (anchor it, check for the exact expected value) — the direct lesson carried over from `case-05`'s real Symptom F fix |
| Timing artifact | Re-run the playbook once to confirm before treating a single flap as a real incident — same "confirm before you fix" discipline as every prior case |

---

## Interview talking point

"I wrote this runbook before installing Ansible or running a single playbook — the same
discipline as every troubleshooting case in this project. What's specific to Ansible here
is that it introduces failure layers Phase 7's Bash/Python scripts didn't have: the
managed node needs its own Python interpreter, and there's a real temptation to reach for
`become: true` the moment a check needs a file it can't read, rather than asking whether
the check itself was designed correctly for a no-`sudo` constraint. I also explicitly
carried over the exact lesson from Phase 7B's real false-positive bug — compare every
validation result against the manual command, every time — because that's the failure
mode that actually happened last time I built an automation layer for this lab, not just
a hypothetical one."
