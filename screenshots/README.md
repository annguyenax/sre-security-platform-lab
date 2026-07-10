# screenshots/

Real, saved command output captured during every phase of this project — the evidence
behind every claim in this repo's documentation. Nothing here is simulated; every file
is the actual output of a real command run against the live lab.

## Layout

One folder per phase, named `phase-0N/`. Each file's name describes what it captures
(e.g. `target-down-test.txt`, `ufw-node1-verification.txt`). The most notable files —
the ones that surfaced a real, documented finding — are cited directly from the
relevant [`rca/`](../rca/) report or [`troubleshooting/`](../troubleshooting/) case, so
you don't need to browse this folder blindly to find the interesting evidence.

- `phase-00/`–`phase-01/` — initial environment and network verification.
- `phase-02/` — HAProxy load balancing, failover, and the real 503 finding.
- `phase-03/` — Prometheus/Grafana, including the target-down-and-recovery test.
- `phase-04/` — Loki/Alloy logging pipeline, including the pipeline-down test.
- `phase-05/` — DNS/time sync, including the deliberate `dnsmasq`/`chrony` outage tests.
- `phase-07/` — Bash/Python automation, including the false-positive bug reproduction.
- `phase-08/` — Ansible validation runs.
- `phase-09/` — SSH hardening and UFW firewall rollout, including the config-ordering
  bug and the allow/deny validation.
- `phase-10/`–`phase-11/` — RCA/documentation verification and final packaging checks.

`screenshots/raw/` and `screenshots/unreviewed/` are gitignored (see `.gitignore`) —
only reviewed, final evidence lives directly under this folder's phase subfolders.
