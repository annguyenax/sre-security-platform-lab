# Interview Demo Script

## What to show first (before any depth level below)

Open `architecture/ascii-diagram.md` (or draw it on a whiteboard/shared screen). Orient
the listener on the shape of the system — two nodes, edge vs. core — before showing any
command output or drilling into a specific piece.

## 2-minute version

"I built a 2-node Linux lab that reproduces the core work of an SRE/Security Platform
role — a load-balanced web service, full monitoring and logging, DNS and time sync,
two layers of automation, and OS/network hardening, all on two real Ubuntu VMs, no
cloud, no Kubernetes. Everything is backed by real, saved command output, not just
descriptions — I have six full incident reports documenting things that didn't go
exactly as planned, and how I found and fixed each one. For example, I expected HAProxy
to return a 502 when both backends failed; it actually returned 503, which is the more
precise HAProxy behavior — and I kept that correction in my write-up instead of hiding
it."

## 5-minute version

Add to the 2-minute version:
- A live look at a Grafana dashboard (Phase 3) showing real CPU/memory/HAProxy metrics
  from both nodes.
- Open one RCA report — `rca/incident-05-ssh-hardening-config-order.md` is the
  strongest single example: a real bug (an SSH config file silently failing to apply on
  one node) caught before it ever reached the live SSH daemon, by checking the
  effective configuration first.
- End on: "I have five more of these, plus 8 proactive troubleshooting runbooks, all
  linked from the repo's `rca/` and `troubleshooting/` folders."

## Deep-dive version

Follow `AGENT_PROGRESS.md`'s real phase order (2 → 3 → 4 → 5 → 7 → 8 → 9 → 10), pausing
wherever the interviewer wants more depth:
- **SRE-leaning interviewer:** spend more time on Phases 3/4/8 (monitoring, logging,
  Ansible).
- **Security-leaning interviewer:** spend more time on Phase 9 (SSH hardening, UFW) and
  `rca/incident-05`/`incident-06`.
- **Automation-leaning interviewer:** spend more time on Phases 7/8 and
  `rca/incident-04`.

## What evidence to open

1. `rca/incident-summary-table.md` — the single best "here's proof I investigate
   problems, not just build things" artifact.
2. A live `automation/scripts/health-check.sh` run — the single best "here's proof this
   still actually works right now" artifact (it is read-only and safe to run live).
3. `DECISIONS.md` — if asked "why did you choose X over Y" for any tool, this is where
   the real answer already lives; no need to improvise.

## How to explain mistakes honestly

Name the specific correction, not a vague "I learned a lot":

- "I expected a 502, got a 503 — and 503 is actually the more precise HAProxy behavior
  for 'no server available at all.'" (`rca/incident-01`)
- "My own health-check script had a false positive — a case-insensitive `grep` matched
  SSH's own error message instead of the real success response. I found it while
  testing something else, fixed it the same session, and re-verified both directions."
  (`rca/incident-04`)
- "An SSH hardening config silently didn't apply on one node because of how OpenSSH
  loads config files in order — I caught it by checking the effective config before
  ever reloading the live service, so it never caused a real lockout." (`rca/incident-05`)

This pattern — name the expectation, name the real result, name the confirmed
mechanism — is how every RCA report in this project is written; reuse it directly
rather than inventing new phrasing under pressure.
