# ansible/

Ansible automation layer for the 2-VM lab — inventory, group variables, and read-only
validation playbooks. See [phase-08-plan.md](phase-08-plan.md) for the full design.

**Phase 8A (planning) done.** **Phase 8B (implementation) not started** — nothing in this
folder has been installed, run, or tested yet. This README describes the *plan*; it will
be rewritten with real, verified results once Phase 8B actually runs.

## Baseline philosophy

The lab (Phases 2–5) is already healthy, built and verified by hand. Phase 8 does **not**
start by having Ansible rewrite those working configs. It starts with the safe half of
what Ansible is for: **inventory + read-only validation + drift detection** — proving
Ansible can correctly see and describe the fleet before it's ever trusted to change it.
Configuration enforcement (installing packages, writing configs, restarting services via
Ansible) is an explicitly optional, later extension — not part of this baseline.

## Planned contents (see `phase-08-plan.md` for full rationale)

- `inventory.ini` — the 2-node inventory: `sre-node-1`, `sre-node-2`, grouped into
  `app_nodes`, `observability_nodes`, `dns_nodes`, `all_nodes` (mirroring the real,
  asymmetric service placement recorded in `architecture/network-plan.md` since Phase 1).
- `group_vars/all.yml` — shared expected-state variables (Prometheus scrape jobs, `.lab`
  DNS records, expected active services) reused from `automation/phase-07-plan.md` and
  `architecture/network-plan.md` so the two automation layers don't quietly disagree.
- `playbooks/validate-all.yml` — runs every validation playbook below in sequence, the
  Ansible equivalent of `automation/scripts/health-check.sh`.
- `playbooks/validate-docker.yml` — Phase 2/3/4 Docker Compose state on `sre-node-1`.
- `playbooks/validate-observability.yml` — Prometheus/Grafana/Loki/Alloy on `sre-node-2`.
- `playbooks/validate-dns-time.yml` — dnsmasq/chrony/`.lab` DNS on both nodes.
- `playbooks/collect-facts.yml` — informational OS/disk/memory snapshot, no pass/fail
  verdict (the Ansible equivalent of `automation/scripts/generate_status_report.py`).

## Control node decision (see `phase-08-plan.md` §2 for the full comparison)

**`sre-node-2`** — reuses the "Ansible control node" role already reserved for it in
`architecture/network-plan.md` since Phase 1, rather than introducing a new environment
(Ansible cannot run natively on Windows; the only alternative would have been WSL, a third
Linux environment this project has never used).

## Phase 8B will need (not done yet)

- The user to manually install Ansible on `sre-node-2` (`sudo`-gated — the agent never
  runs `sudo`, same pattern as every native-systemd install since Phase 3).
- A new SSH keypair generated on `sre-node-2` itself, so it can reach `sre-node-1` (the
  Windows host's existing key is not reused, since Ansible runs from `sre-node-2`, not the
  Windows host).
- Real evidence saved under `../screenshots/phase-08/` once playbooks actually run — see
  `phase-08-plan.md` §7 for the exact file list.

See [`../troubleshooting/case-06-ansible-validation-failure.md`](../troubleshooting/case-06-ansible-validation-failure.md)
for the planned failure modes this layer needs to handle correctly.
