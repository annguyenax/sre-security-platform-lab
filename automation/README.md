# automation/

Planning and rationale for Phase 7 (Bash/Python automation) — see
[phase-07-plan.md](phase-07-plan.md) for the full design.

**Phase 7A (planning) done.**
**Phase 7B (implementation) done** — all scripts written, run for real from the Windows
host, and verified. Evidence under
[`../screenshots/phase-07/`](../screenshots/phase-07/).

## Contents

- `scripts/health-check.sh` — top-level PASS/FAIL check across Phases 2–5, over SSH.
- `scripts/check-docker-stack.sh` — focused check of `sre-node-1`'s 3 Compose projects.
- `scripts/check-dns-time.sh` — verifies all 6 `.lab` DNS records + `chrony` sync on both
  nodes (runs `dig`/`chronyc` **inside** SSH sessions, since the Windows host itself
  doesn't resolve `.lab` — see `phase-07-plan.md` §2).
- `scripts/check_prometheus_targets.py` — queries Prometheus's `/api/v1/targets` API
  directly by IP (`192.168.56.12:9090`), no SSH needed.
- `scripts/check_loki_query.py` — queries Loki's `/loki/api/v1/query_range` API directly
  by IP (`192.168.56.12:3100`), confirms real log data is flowing.
- `scripts/generate_status_report.py` — optional; aggregates the two Python checks into
  one timestamped Markdown report (deliberately does not shell out to the Bash scripts,
  to stay within the project's standard-library-only Python policy — see
  `phase-07-plan.md` §8).
- `scripts/collect-evidence.sh` — runs everything above in sequence and saves real
  output under `../screenshots/phase-07/`.

All scripts: no `sudo`, no destructive commands, PASS/FAIL output, non-zero exit on
failure, `ConnectTimeout=5`/`BatchMode=yes` on every SSH call, `--max-time 5` on every
`curl`, `timeout=5` on every Python `urlopen()` — no generic `timeout` command anywhere
(see `phase-07-plan.md` §5 for why). Safe to re-run any number of times.

## Verified (real evidence, see `../screenshots/phase-07/`)

- `health-check-output.txt` — every Phase 2–5 check `PASS`, run against the real, live
  lab.
- `dns-time-check.txt` — all 6 `.lab` names + `ubuntu.com` resolve correctly from both
  nodes; `chrony` shows `Leap status: Normal` on both.
- `prometheus-target-check.txt` — all 4 Prometheus scrape jobs `up`, queried directly by
  IP from the Windows host with no SSH.
- `loki-query-check.txt` — a real LogQL query returns real log lines, proving the whole
  Alloy → Loki pipeline is alive, not just that the Loki process is running.
- `generated-status-report.md` — the optional aggregated Markdown report, generated for
  real.
- `case05-symptomA-broken-ssh-alias-test.txt` — the deliberate, safe reproduction of
  `troubleshooting/case-05`'s Symptom A (broken SSH alias), which also **found a real bug**
  in `health-check.sh` itself — see that file and `case-05`'s updated Symptom F for the
  full story.
- Phase 2/3/4/5 confirmed still healthy throughout (container/service uptimes unchanged
  before and after all Phase 7B testing).

DNS, NTP, and hardening remain covered by Phases 5/9 respectively — this folder is only
the automation layer on top of what those phases built.
