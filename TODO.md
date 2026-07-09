# TODO — Next 5 tasks only

Keep this list short. Do not dump the full backlog here — see AGENT_PROGRESS.md for the
full phase plan.

Phase 8A (Ansible planning) is DONE — see `ansible/phase-08-plan.md` and
`ansible/README.md`. Phase 8B (implementation) has not started.

1. User manually installs Ansible on `sre-node-2` (`sudo`-gated — agent does not run
   `sudo`), then generates a new SSH keypair on `sre-node-2` and adds its public half to
   `sre-node-1`'s `authorized_keys` (per `ansible/phase-08-plan.md` §3).
2. Phase 8B: write `ansible/inventory.ini` and `ansible/group_vars/all.yml` exactly per
   `ansible/phase-08-plan.md` §3–§4 (4 groups: `app_nodes`, `observability_nodes`,
   `dns_nodes`, `all_nodes`); verify with `ansible-inventory --graph` before writing any
   playbook.
3. Phase 8B: write the read-only validation playbooks (`validate-docker.yml`,
   `validate-observability.yml`, `validate-dns-time.yml`, `collect-facts.yml`,
   `validate-all.yml`) per §4–§6 — no `become`, no restarts, no config writes,
   `changed_when: false` on every check task.
4. Phase 8B: run every playbook for real from `sre-node-2`, save evidence under
   `screenshots/phase-08/` per §7, then deliberately reproduce at least one symptom from
   `troubleshooting/case-06-ansible-validation-failure.md` safely (a throwaway
   inventory/key change, not touching the real one).
5. Update `AGENT_PROGRESS.md`, `DECISIONS.md`, `INTERVIEW_NOTES.md`, and `TODO.md` once
   Phase 8B is verified; mark Phase 8 DONE, then decide the next phase (OS hardening per
   PROJECT_BRIEF, Phase 9).
