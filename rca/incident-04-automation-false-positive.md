# Incident 04 — Automation False Positive: `grep` Matched an SSH Error Message

**Date:** 2026-07-09 (Phase 7B)
**Phase:** Phase 7 — Bash/Python health-check automation
**Source case file:** [`troubleshooting/case-05-automation-script-failure.md`](../troubleshooting/case-05-automation-script-failure.md) (Symptom F)
**Status:** Resolved — found during a deliberate test of a *different* symptom, fixed and
re-verified the same session.

## Summary

While deliberately testing a broken-SSH-alias scenario for `automation/scripts/
health-check.sh`, one check reported `PASS` even though the underlying SSH connection
had genuinely failed. The script's own success pattern — a case-insensitive search for
the word "hostname" — accidentally matched SSH's own error message, not just the real
success response it was meant to detect.

## Impact

The bug was in the health-check automation itself, not in any monitored service — but
its effect is exactly the kind of automation risk this project treats most seriously: a
health check that silently lies (reports healthy when something is actually broken)
during an SSH outage affecting `sre-node-1`.

## Detection

A deliberate, safe reproduction of a different symptom (Symptom A — a broken SSH alias),
using a throwaway copy of the script with `NODE1` pointed at a nonexistent hostname —
never touching the real `~/.ssh/config` or the real VMs.

## Timeline

1. A temporary copy of `health-check.sh` was created with `NODE1` set to
   `sre-node-1-typo-does-not-exist`, run once, then discarded.
2. Real first-run result: the "Phase 2: sre-lb/sre-app1/sre-app2 all Up" check correctly
   `FAIL`ed (0 of 3, since the broken alias couldn't connect). But the next check,
   "HAProxy serving real traffic," reported `PASS` — even though the same broken SSH
   alias should have made that check fail too.
3. Investigation traced the false `PASS` to the check's pattern: `grep -qi "hostname"`
   (case-insensitive) against the SSH command's combined output. SSH's own error
   message — `ssh: Could not resolve hostname sre-node-1-typo-does-not-exist: ...` —
   contains the word "hostname" (lowercase), which matched the same pattern meant to
   detect the real success response (`traefik/whoami`'s `Hostname: <container-id>`
   line).
4. Fix applied: the pattern was changed to `grep -q "^Hostname:"` — anchored to the
   start of the line, case-sensitive — so it only matches the real success response.
5. Re-verified two ways: against the real, correct SSH alias (still `PASS`, confirming
   no regression), and against the broken-alias copy again (now correctly `FAIL`s for
   all 5 dependent checks, not 4 of 5).

## Root cause

A case-insensitive, unanchored `grep` pattern intended to detect one specific success
message (`Hostname: <id>`) also matched an unrelated SSH error message that happened to
contain the same word in a different context.

## What worked

The verification method caught the bug: comparing the script's verdict against what
should have happened (a fully failed check, since the SSH connection itself was broken)
surfaced the mismatch immediately, rather than the false `PASS` going unnoticed.

## What surprised us

This bug wasn't found while looking for it — it was discovered incidentally while
testing an unrelated symptom (a broken SSH alias). It's a concrete example of exactly
the failure mode this project's own troubleshooting runbook (`case-05`, before this
incident) flagged as the most dangerous kind: a script that reports success when
something is actually broken.

## Resolution

Changed the check's pattern from `grep -qi "hostname"` to `grep -q "^Hostname:"` in
`automation/scripts/health-check.sh`, then re-verified against both a working and a
broken SSH alias to confirm the fix didn't introduce a new false negative.

## Prevention / follow-up

The fix itself is the prevention — the corrected pattern is committed in
`automation/scripts/health-check.sh`. The broader lesson (compare every automated
result against the manual command, especially during deliberate failure tests, not just
happy-path runs) was written into `case-05`'s existing "how this was actually
reproduced" section and repeated as an explicit principle in later phases' automation
work (Phase 8's Ansible validation, Phase 9's hardening checks).

## Evidence files

- `screenshots/phase-07/case05-symptomA-broken-ssh-alias-test.txt` — the real broken-alias
  reproduction, both before and after the fix, showing the corrected all-`FAIL` result.
- `screenshots/phase-07/health-check-output.txt` — the real, correct all-`PASS` result
  against the live lab, confirming no regression.
- `troubleshooting/case-05-automation-script-failure.md` — Symptom F's full root-cause
  writeup and the broader six-symptom taxonomy for the automation layer.

## Interview talking point

> "I found this bug while testing something else entirely — a broken SSH alias — and
> noticed one check reported PASS when it should have failed. My own health check's
> success pattern, a case-insensitive search for the word 'hostname,' accidentally
> matched SSH's own error message, 'Could not resolve hostname,' not just the real
> success response. I hadn't planned to find a false positive that session, but that's
> exactly why I check every result against the manual command instead of trusting a
> script's own verdict — it caught a real bug in my own code, not just in the system
> being monitored."
