# Incident 05 — SSH Hardening Config Ordering: `99-lab-hardening.conf` Silently Lost

**Date:** 2026-07-09 (Phase 9C)
**Phase:** Phase 9 — OS hardening (SSH password-authentication hardening)
**Source case file:** [`troubleshooting/case-07-hardening-lockout-or-service-breakage.md`](../troubleshooting/case-07-hardening-lockout-or-service-breakage.md) ("Real finding from Phase 9C")
**Status:** Resolved — caught before the live SSH daemon was ever reloaded with the
non-functional configuration; no lockout occurred.

## Summary

A new SSH drop-in file (`99-lab-hardening.conf`) was created on both nodes to disable
SSH password authentication. On `sre-node-2`, the setting silently did not take effect —
the file existed and passed syntax validation, but the effective configuration still
showed password authentication enabled. The real cause was OpenSSH's file-ordering
rules interacting with an existing cloud-init-managed file.

## Impact

Isolated to the SSH hardening rollout itself. No lockout occurred on either node, and no
other service was affected — the bug meant a security setting silently didn't apply, not
that access was lost.

## Detection

`sudo sshd -T` (the effective, merged SSH configuration), checked deliberately **before**
ever reloading the live `sshd` process — this is what caught the discrepancy while the
old, working configuration was still active.

## Timeline

1. On `sre-node-1`, a drop-in file was created and named `01-lab-hardening.conf` (not
   `99-lab-hardening.conf` as originally instructed for this round). `sudo sshd -T`
   showed `passwordauthentication no` immediately — the override worked.
2. On `sre-node-2`, the identical procedure was followed but with the literal
   `99-lab-hardening.conf` name. `sudo sshd -T`, checked before any reload, showed
   `passwordauthentication` **still `yes`** — the override had not taken effect, despite
   the file existing and `sudo sshd -t` (syntax check) passing.
3. Comparing the two nodes' different real results (not assuming they'd behave the same
   just because the file content was identical) revealed the cause: OpenSSH's `Include`
   directive resolves `*.conf` files in lexical order, and applies "first obtained value
   wins" per keyword. `50-cloud-init.conf` (which sets `PasswordAuthentication yes`)
   sorts before `99-lab-hardening.conf`, so cloud-init's value won. `01-lab-hardening.conf`
   sorts *before* `50-cloud-init.conf`, which is why `sre-node-1`'s version worked.
4. Both nodes were standardized on the `01-` prefix: renamed on `sre-node-2` (`sudo mv`,
   no content change), re-verified with `sudo sshd -T` **before** reloading (now
   correctly showed `passwordauthentication no`), then `sudo systemctl reload ssh`.
5. A fresh, independent key-based SSH session was verified on both nodes after the
   reload, opened from a brand-new terminal rather than reused from the session that
   made the change.

## Root cause

OpenSSH's `sshd_config` `Include` directive expands matching files in lexical filename
order, and for most directives, the first value encountered wins. The cloud-init-managed
file (`50-cloud-init.conf`) already set `PasswordAuthentication yes`; a new override file
named `99-lab-hardening.conf` sorts *after* it and was therefore ignored for that
directive, even though its own syntax was completely valid.

## What worked

The verification sequence required for this rollout — create the file, check syntax
(`sshd -t`), then check the *effective* configuration (`sshd -T`) **before** ever
reloading — caught this exact class of bug. Because the live `sshd` process was never
reloaded with the non-functional `99-` version, there was no window where a broken
assumption was actually running in production.

## What surprised us

The bug is dangerous specifically because it fails quietly: the file exists, the syntax
is valid, nothing errors — but the setting never takes effect. It was only caught
because the two nodes were compared side by side and gave genuinely different results
from what was assumed to be identical configuration.

## Resolution

Both nodes standardized on `01-lab-hardening.conf` (sorts before the cloud-init file),
confirmed via `sudo sshd -T` to actually apply `PasswordAuthentication no` on both, then
reloaded (`sudo systemctl reload ssh`, not a restart) and verified with fresh SSH
sessions.

## Prevention / follow-up

The repo's source-of-truth file (`hardening/ssh/01-lab-hardening.conf`) documents this
finding directly in its own header comment, so a future reader doesn't repeat the `99-`
naming mistake. The broader lesson — verify the *effective* config (`sshd -T`), not just
syntax (`sshd -t`), whenever more than one file in `sshd_config.d/` could set the same
directive — was written into `case-07` as a standing principle for any future SSH config
change.

## Evidence files

- `screenshots/phase-09/ssh-hardening-node1.txt` — the real, working result on
  `sre-node-1` (via the accidental `01-` naming).
- `screenshots/phase-09/ssh-hardening-node2.txt` — the full real sequence on
  `sre-node-2`: the `99-` attempt's failure to take effect, the rename, and the
  corrected result.
- `troubleshooting/case-07-hardening-lockout-or-service-breakage.md` — the full
  root-cause write-up and the broader SSH-lockout-risk runbook.

## Interview talking point

> "When I actually implemented the SSH hardening change, the two nodes gave me
> genuinely different results from what I'd intended to be identical configs — one
> node's password login was disabled immediately, the other's wasn't. I compared the
> two nodes' actual directory listings and found the file names themselves differed,
> which pointed straight at OpenSSH's include-ordering rules. Catching it with `sshd -T`
> before ever reloading, on both nodes, meant I never reloaded a config I hadn't already
> confirmed was correct."
