# ansible/

Ansible automation layer for the 2-VM lab — inventory, group variables, and read-only
validation playbooks. See [phase-08-plan.md](phase-08-plan.md) for the full design.

**Phase 8A (planning) done. Phase 8B (implementation) done** — all 5 playbooks written,
copied to the control node, run for real against the live lab, and verified. Evidence
under [`../screenshots/phase-08/`](../screenshots/phase-08/).

## Baseline philosophy

The lab (Phases 2–5) was already healthy, built and verified by hand, before Phase 8
started. Ansible does **not** rewrite those working configs. It implements the safe half
of what Ansible is for: **inventory + read-only validation + drift detection** — proving
Ansible can correctly see and describe the fleet before it would ever be trusted to change
it. Configuration enforcement (installing packages, writing configs, restarting services
via Ansible) remains an explicitly optional, later extension — not part of this baseline,
and nothing in Phase 8B added it.

## Contents (real, verified)

- `ansible.cfg` — sets `timeout = 10` and `ssh_args = -o ConnectTimeout=5 -o
  BatchMode=yes`, the same fail-fast-don't-hang discipline `automation/phase-07-plan.md`
  §5 established for the Bash/Python layer, applied to Ansible's own SSH connections.
- `inventory.ini` — the 2-node inventory: `sre-node-1` (real SSH, a dedicated keypair —
  see below) and `sre-node-2` (`ansible_connection=local`), grouped into `app_nodes`,
  `observability_nodes`, `dns_nodes`, `all_nodes`. Confirmed correct via
  `ansible-inventory --graph` (see evidence).
- `group_vars/all.yml` — shared expected-state variables (4 Prometheus jobs, 6 `.lab`
  DNS records, 5 observability services, 3 Docker Compose projects with expected
  container counts, 4 service URLs) — reused from `automation/phase-07-plan.md` and
  `architecture/network-plan.md` so the two automation layers agree on what "correct"
  means.
- `playbooks/validate-all.yml` — imports the 3 validation playbooks below in sequence,
  the Ansible equivalent of `automation/scripts/health-check.sh`.
- `playbooks/validate-docker.yml` — Phase 2/3/4 Docker Compose state on `sre-node-1`
  (container Up counts per project) + a reachability check of node_exporter's own
  `:9100/metrics` endpoint.
- `playbooks/validate-observability.yml` — `prometheus`/`grafana-server`/`loki`/`alloy`/
  `prometheus-node-exporter` active via `service_facts` on `sre-node-2`, plus data-level
  checks (Prometheus's `/api/v1/targets`, Loki's `/ready`, Grafana's `/api/health`).
- `playbooks/validate-dns-time.yml` — `dnsmasq` active (`sre-node-2`), `chrony` active +
  `Leap status: Normal` (both nodes), all 6 `.lab` records resolve correctly (both
  nodes), external DNS (`ubuntu.com`) still resolves, and all 4 service URLs reachable by
  `.lab` hostname (both nodes).
- `playbooks/collect-facts.yml` — informational OS/memory/disk snapshot for both nodes,
  no pass/fail verdict (the Ansible equivalent of
  `automation/scripts/generate_status_report.py`).

## Control node (real, verified)

**`sre-node-2`**, exactly as planned in Phase 8A — reuses the "Ansible control node" role
reserved for it in `architecture/network-plan.md` since Phase 1. Ansible 2.10.8 was
installed via `sudo apt install -y ansible`, run manually since it requires interactive
privilege escalation; no `sudo` was used anywhere else in this phase.
`sre-node-1` is managed over real SSH using a **new** ed25519 keypair
(`~/.ssh/ansible_ed25519`) generated directly on `sre-node-2` — not the Windows host's
existing key — with its public half appended to `sre-node-1`'s `~/.ssh/authorized_keys`
(no `sudo` needed for either step, both are plain user-home-directory operations).
`sre-node-2` manages itself via `ansible_connection=local`, avoiding an unnecessary
self-SSH hop.

**Real finding during setup:** the first `ansible all_nodes -m ping` attempt failed with
`Host key verification failed` for `sre-node-1`, even though a manual SSH test with the
same key had already succeeded. Cause: the manual test connected using the hostname alias
`sre-node-1` (resolved via `/etc/hosts`/dnsmasq), which added a `known_hosts` entry keyed
to that name — but `inventory.ini`'s `ansible_host` is the IP `192.168.56.11`, a
*different* `known_hosts` entry Ansible had never seen. Fixed by connecting once directly
to the IP with `-o StrictHostKeyChecking=accept-new` to record that entry properly (host
key checking was kept **on** — this recorded the real host key for the IP, it did not
disable verification). Re-verified with `ansible all_nodes -m ping`: both hosts `SUCCESS`.

## Repo source of truth

The Windows repo remains authoritative. `ansible.cfg`/`inventory.ini`/`group_vars/`/
`playbooks/` are written and version-controlled here, then copied via `scp` to
`~/sre-lab/ansible/` on `sre-node-2` (the control node) for execution — the same
"config lives in the repo, runs on the VM" pattern used for every Docker/config file
since Phase 2.

## Verified (real evidence, see `../screenshots/phase-08/`)

- `ansible-version.txt` — Ansible 2.10.8, Python 3.10.12, installed via `apt` on
  `sre-node-2`.
- `ansible-inventory-graph.txt` — confirms the 4 groups parse exactly as designed:
  `app_nodes` (`sre-node-1`), `observability_nodes` + `dns_nodes` (`sre-node-2`),
  `all_nodes` (both).
- `validate-docker-output.txt` — all 3 Compose projects report their expected container
  count `Up` (`phase-02`: 3, `phase-03`: 1, `phase-04`: 1); node_exporter's `:9100/metrics`
  answered 200. `ok=4 failed=0` for `sre-node-1`.
- `validate-observability-output.txt` — all 5 services active; all 4 Prometheus jobs
  `up`; Loki `/ready`; Grafana `database: ok`. `ok=7 failed=0` for `sre-node-2`.
- `validate-dns-time-output.txt` — `dnsmasq` active; `chrony` active + `Leap status:
  Normal` on both nodes; all 6 `.lab` records resolve to the correct IP from **both**
  nodes; `ubuntu.com` still resolves from both; all 4 service URLs reachable by `.lab`
  hostname from both nodes. `ok=10`/`ok=12`, `failed=0` on both hosts.
- `validate-all-output.txt` — the umbrella run of all 3 validation playbooks in sequence,
  same real results, `failed=0` on both hosts.
- `collect-facts-output.txt` — real OS/memory/disk snapshot for both nodes. **Real
  finding, not fabricated:** `sre-node-2` has only **0.9 GB** of root filesystem space
  free (`sre-node-1`: 2.89 GB free) — both nodes share the same 9.75 GB root filesystem
  size. Worth watching, since `sre-node-2` hosts Prometheus/Loki/Grafana's on-disk data;
  not an immediate failure, but flagged here rather than silently noticed and dropped.
- `case06-symptomB-wrong-ip-test.txt` — the deliberate, safe reproduction of
  `troubleshooting/case-06`'s Symptom B (wrong IP in the inventory), using a throwaway
  inventory copy (`inventory-broken-test.ini`, deleted after the test) with
  `sre-node-1`'s IP changed to a nonexistent address. Correctly failed fast
  (`UNREACHABLE`, ~9.6 seconds total, not a hang) with a clear `No route to host` message.
  **This test also surfaced a real, undocumented-until-now Ansible behavior**: running
  the same broken inventory from `/tmp` first produced a confusing, unrelated-looking
  error (`'docker_compose_projects' is undefined`) instead of the expected connectivity
  failure — because Ansible's `group_vars/` auto-loading resolves relative to the
  inventory file's own directory, and `/tmp` has no `group_vars/`. Moving the throwaway
  inventory copy into `ansible/` itself (alongside the real `group_vars/`) fixed this and
  produced the intended, clean `UNREACHABLE` result. Documented in `case-06`'s Symptom B
  section as a real finding, not silently worked around.
- Phase 2/3/4/5/7 confirmed healthy before and after all of Phase 8B's testing (`health-
  check.sh` reported `ALL CHECKS PASSED` both times; container/service uptimes unchanged).

## What Phase 8B deliberately did not do

No `become: true` anywhere, no playbook restarts/stops/reconfigures any Phase 2–5
service, no config file was overwritten. Configuration enforcement remains a later,
optional extension (see `DECISIONS.md`'s "Phase 8 baseline: read-only validation before
configuration enforcement" entry).

See [`../troubleshooting/case-06-ansible-validation-failure.md`](../troubleshooting/case-06-ansible-validation-failure.md)
for the full failure-mode runbook, now updated with Symptom B's real reproduction.
