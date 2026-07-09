# Phase 8 Plan — Ansible Automation Layer

Status: **Phase 8A (planning) — design only.** No Ansible has been installed, no
inventory or playbook has been run. No `sudo` has been used. Phase 2/3/4/5/7 services and
scripts are untouched. Everything below is a plan for Phase 8B, not something already
applied.

**Baseline philosophy, stated up front:** the lab is already healthy — Phases 2 through 5
were built by hand (with the user running every `sudo`-gated step) and Phase 7 already
gives fast, repeatable read-only health checks in Bash/Python. Phase 8 does **not** start
by having Ansible immediately rewrite/enforce the configs those phases already got
working. It starts with the safe half of what Ansible is for: **inventory + read-only
validation + drift detection** — proving Ansible can see and describe the fleet correctly
before it's ever trusted to change it. Configuration enforcement (installing packages,
writing config files, restarting services via Ansible) is an explicitly **optional, later
extension**, out of scope for Phase 8's baseline.

---

## 1. Why Ansible matters here

- **Manage multiple Linux nodes consistently.** Phases 2–5 each involved manually running
  near-identical commands on `sre-node-1` and `sre-node-2` (`systemctl is-active ...`,
  `docker compose ps`, `dig ...`) — Phase 7 already automated *checking* this via Bash/
  Python, but each script hardcodes its own node list and check logic. Ansible expresses
  "which nodes, which groups, which facts" once, in an inventory, instead of repeating
  `NODE1=`/`NODE2=` variables across every script.
- **Reduce manual SSH commands.** This project has depended on manual and Phase-7-scripted
  SSH commands from the Windows host since Phase 2B. Ansible doesn't eliminate SSH (it
  still uses it under the hood) — it replaces *hand-written* per-check SSH commands with a
  declarative, reusable task list that already knows how to target the right hosts.
- **Document infrastructure as code.** Right now, "what's installed where" lives in prose
  across `AGENT_PROGRESS.md`, `DECISIONS.md`, and each folder's `README.md`. An Ansible
  inventory + playbook is executable documentation — the fact that `prometheus` "should"
  be active on `sre-node-2` becomes a line of YAML that can actually be checked, not just
  a claim in a Markdown file that could silently drift out of date.
- **Verify package/service/config state.** This is exactly what Phase 8's baseline
  (validation playbooks) does — using Ansible's own built-in modules (`service_facts`,
  `package_facts`, `stat`, `command` with `changed_when: false`) to ask each node "is the
  thing that should be running, actually running" in a structured, machine-readable way,
  rather than `grep`ing free-text command output like Phase 7's Bash scripts do.
- **Prepare for repeatable rebuilds.** `PROJECT_BRIEF.md`'s success criterion #6 explicitly
  calls for "Ansible playbook(s) that can reproduce VM configuration from scratch." Phase 8
  doesn't attempt that yet (see the baseline philosophy above) — but building the
  inventory and validation layer first is the necessary foundation: you can't safely
  automate *building* a node's config until you can reliably *observe* its current state.

## 2. Where Ansible should run (the control node question)

**One real constraint drives this comparison, stated honestly before recommending
anything:** Ansible's control node has to be a POSIX-like system (Linux, macOS, or a
Linux environment on Windows) — there is no supported way to run the Ansible engine
directly on native Windows. Windows can only ever be an Ansible *target* (via WinRM),
which isn't relevant here since every managed node in this lab is Ubuntu. So "run Ansible
directly on the Windows host, the way Phase 7's scripts do" is not actually an option —
it's ruled out by what Ansible itself supports, not a preference.

That leaves two real options:

| | WSL on the Windows host | `sre-node-2` as the control node |
|---|---|---|
| Matches this project's established pattern | No — introduces a **third** operating environment (Windows host, `sre-node-1`, `sre-node-2`) for a project that has deliberately kept to two VMs plus the Windows host as an orchestrator, never a third Linux environment | Yes — `sre-node-2` was already named "Ansible control node" in `architecture/network-plan.md`'s service-placement table since **Phase 1**, before Ansible was ever discussed in detail; this reuses a role reserved from day one instead of inventing a new one |
| New setup required | Installing/enabling WSL (if not already present), installing a Linux distro image, installing Ansible inside it, and re-establishing SSH key trust from *that* environment to both VMs | Installing Ansible via apt (Ubuntu 22.04 ships it, or the official PPA) — one `sudo`-gated install, same shape as every native-systemd install in Phases 3–5 — plus generating one new SSH keypair *on* `sre-node-2` so it can reach `sre-node-1` (see §3) |
| Can reach both managed nodes over the network Ansible needs | Yes, via the same host-only network the Windows host already uses | Yes — `sre-node-2` already has a live host-only IP (`192.168.56.12`) and has reached `sre-node-1` indirectly before (e.g. cross-host `curl`/LogQL checks in Phases 2–5) |
| Adds new footprint to a node this project has kept minimal | N/A (WSL's footprint is on the Windows host, not the VMs) | Yes, but a bounded, expected one — `sre-node-2` already accumulates "core node" services under the Phase 1 plan (Prometheus, Grafana, Loki, dnsmasq, chrony); Ansible is one more, not a new category of change |
| Survives a Windows host reboot/reinstall independent of the lab itself | No — WSL and its Ansible install live entirely inside the Windows host's own environment | Yes — the control node lives inside the lab itself, on a VM whose state is otherwise being tracked and snapshotted the same way as everything else in this project |

**Recommendation: `sre-node-2` as the Ansible control node.** It's the simplest safe
option specifically *for this lab*, because it reuses a role already decided in Phase 1
rather than adding a brand-new kind of environment (WSL) this project has never used
before. The tradeoff being accepted: `sre-node-2` gains one more piece of software, and
Phase 8B will need one more `sudo`-gated install step handed to the user (same pattern as
every native-systemd install since Phase 3).

## 3. Phase 8 baseline

- **Ansible control node:** `sre-node-2`.
- **Managed nodes:** `sre-node-1` and `sre-node-2` (the control node manages itself too —
  a normal Ansible pattern, not a special case).
- **Connection method, per node:**
  - `sre-node-1`: SSH, key-based auth. This requires a **new** SSH keypair generated *on*
    `sre-node-2` (not reusing the Windows host's existing `sre_lab_ed25519` key, which
    lives on a machine Ansible itself never runs from) — its public half gets added to
    `sre-node-1`'s `~/.ssh/authorized_keys`, the same mechanism already used since
    Phase 2B, just with `sre-node-2` as the new client instead of the Windows host.
  - `sre-node-2` (managing itself): `ansible_connection=local` in the inventory, not SSH
    to its own IP. This is standard Ansible practice for a control node that is also a
    managed node — it runs modules directly on the local filesystem instead of adding an
    unnecessary SSH hop to itself, while still appearing in the inventory and getting
    checked by the same playbooks as `sre-node-1`.
- **Inventory groups** (see `ansible/inventory.ini` in §4):
  - `app_nodes` — `sre-node-1` (Docker/HAProxy/app layer, Phase 2).
  - `observability_nodes` — `sre-node-2` (Prometheus, Grafana, Loki, Phase 3/4).
  - `dns_nodes` — `sre-node-2` (dnsmasq, chrony, Phase 5).
  - `all_nodes` — both, for checks that apply everywhere (e.g. "is `chrony` active,"
    which runs on both nodes per `network-plan.md`).
  - Note `sre-node-2` belongs to three groups (`observability_nodes`, `dns_nodes`,
    `all_nodes`) and `sre-node-1` belongs to two (`app_nodes`, `all_nodes`) — this mirrors
    the real, asymmetric service placement recorded in `network-plan.md` since Phase 1,
    not an arbitrary grouping.

## 4. Planned repository structure

```
ansible/
├── README.md                              # what's here, what's verified (updated in 8B)
├── phase-08-plan.md                        # this file
├── inventory.ini                           # the 2-node inventory, 4 groups
├── group_vars/
│   └── all.yml                             # shared variables (see below)
└── playbooks/
    ├── validate-all.yml                    # runs every validation playbook below, in order
    ├── validate-docker.yml                 # app_nodes: Phase 2/3/4 Docker Compose state
    ├── validate-observability.yml          # observability_nodes: Prometheus/Grafana/Loki/Alloy
    ├── validate-dns-time.yml               # dns_nodes + all_nodes: dnsmasq/chrony/.lab DNS
    └── collect-facts.yml                   # all_nodes: disk/memory/OS facts, no pass/fail verdict
```

- **`ansible/inventory.ini`** — plain INI-style inventory (simplest format, easiest to
  read/explain in an interview, no need for the more complex YAML inventory format at this
  scale). Defines the 4 groups from §3, each host's `ansible_host` IP
  (`192.168.56.11`/`192.168.56.12` — the same stable host-only IPs Phase 7's Python
  scripts already use directly, for the same DNS-caveat reason as `phase-07-plan.md` §2),
  and per-host connection variables (`ansible_connection=local` for `sre-node-2`,
  `ansible_ssh_private_key_file` pointing at the new key from §3 for `sre-node-1`).
- **`ansible/group_vars/all.yml`** — variables shared across every playbook: the 4
  expected Prometheus scrape jobs (reused from `automation/phase-07-plan.md` §4's list, so
  the two automation layers don't quietly disagree on what "correct" means), the 6
  `.lab` DNS names + expected IPs (reused from `architecture/network-plan.md`'s table),
  expected active services per group. Centralizing these here means a future change (e.g.
  a 7th `.lab` record) is a one-line edit, not a hunt through multiple playbook files.
- **`ansible/playbooks/validate-docker.yml`** — targets `app_nodes`. Checks: the 3 Compose
  projects (`phase-02`, `phase-03`, `phase-04`) each report all containers `Up`, using
  `community.docker.docker_compose_v2` in check-only fashion or a plain `command: docker
  compose ps` with `changed_when: false` (final module choice recorded in the Phase 8B
  entry once actually written — see §9 on why this isn't decided yet).
- **`ansible/playbooks/validate-observability.yml`** — targets `observability_nodes`.
  Checks: `prometheus`/`grafana-server`/`loki`/`alloy` systemd units all active (via
  Ansible's built-in `service_facts` module, which reads systemd state without shelling
  out to `systemctl` manually), plus the same "does the API answer" checks Phase 7's
  Python scripts already do (`/api/v1/targets`, `/loki/api/v1/query_range`) via Ansible's
  `uri` module — reusing the exact expected-value lists from `group_vars/all.yml`.
- **`ansible/playbooks/validate-dns-time.yml`** — targets `dns_nodes` for
  `dnsmasq`/`chrony` service state, and `all_nodes` for the 6 `.lab` name lookups (`dig`,
  wrapped in `command` + `changed_when: false`, since Ansible has no built-in DNS-lookup
  module suited to querying a specific internal resolver) and `chronyc tracking`'s `Leap
  status: Normal` check, plus one check that `ubuntu.com` still resolves (proves upstream
  forwarding, same reasoning as `check-dns-time.sh`).
- **`ansible/playbooks/collect-facts.yml`** — targets `all_nodes`. Deliberately not a
  pass/fail validation playbook — just runs Ansible's built-in `setup` module (gathers
  facts: OS version, memory, disk usage, network interfaces) and prints/saves a summary.
  This is the Ansible equivalent of Phase 7's optional `generate_status_report.py`: an
  informational snapshot, not a health check.
- **`ansible/playbooks/validate-all.yml`** — an umbrella playbook that simply `import_playbook`s
  the three validation playbooks above in sequence (Docker → observability → DNS/time),
  giving one command for "check everything," the same role `health-check.sh` plays for
  Phase 7's Bash checks.

## 5. Keeping playbooks safe (baseline constraints)

- **Read-only checks first.** Every task in the Phase 8 baseline either gathers facts
  (`setup`, `service_facts`, `package_facts`) or runs a read-only shell command (`docker
  compose ps`, `dig`, `chronyc tracking`, `curl`-equivalent via `uri`) — nothing installs,
  writes, restarts, or deletes anything.
- **No destructive commands, anywhere in the baseline.** No `service` module with
  `state: restarted/stopped`, no `apt`/`package` module with `state: present` doing a real
  install, no `copy`/`template` module overwriting a live config file. Those are explicitly
  the "later, optional extension" mentioned in the baseline philosophy above, not part of
  Phase 8.
- **No service restarts in the baseline.** Even a routine-seeming `service: name=X
  state=restarted` is out of scope here — restarting a live Phase 2–5 service to satisfy a
  validation playbook would violate the same "don't modify live services" rule this
  planning round was given.
- **No config overwrite in the baseline.** Nothing in `validate-*.yml` ever runs
  `template`/`copy` against `/etc/prometheus/prometheus.yml`, `/etc/dnsmasq.conf`, or any
  other live config path from Phases 3–5.
- **`changed_when: false` on every validation `command`/`shell` task.** Ansible normally
  assumes any `command`/`shell` task "changed" something (since it can't inspect the
  command's effect); for pure read-only checks (`dig`, `docker compose ps`, `chronyc
  tracking`) this is factually wrong and would make `ansible-playbook`'s summary claim
  changes were made when none were. Setting `changed_when: false` explicitly on each one
  keeps the playbook run's own reporting honest — directly the same principle as this
  project's "never fabricate output" rule, applied to Ansible's own change-tracking.
- **Fail clearly when a required service/package/check is missing.** Using Ansible's
  `assert` module (with a clear `fail_msg`) after each fact-gathering step, rather than
  letting a missing service silently produce an empty/ambiguous result — mirrors Phase 7's
  `PASS`/`FAIL` line convention, translated into Ansible's own idiom.

## 6. What Ansible should validate (mapped to phases)

| Target | Validated by | What "good" looks like |
|---|---|---|
| Docker services on `sre-node-1` (Phase 2/3/4) | `validate-docker.yml` | `sre-lb`/`sre-app1`/`sre-app2` (Phase 2), `sre-node-exporter` (Phase 3), `sre-alloy` (Phase 4) all report `Up` per their Compose project |
| `node_exporter` on both nodes (Phase 3) | `validate-observability.yml` (native, `sre-node-2`) + `validate-docker.yml` (container, `sre-node-1`) | `:9100/metrics` reachable, `prometheus-node-exporter` systemd unit active on `sre-node-2` |
| Prometheus/Grafana/Loki/Alloy on `sre-node-2` (Phase 3/4) | `validate-observability.yml` | `prometheus`, `grafana-server`, `loki`, `alloy` all `active` via `service_facts`; Prometheus's `/api/v1/targets` shows all 4 jobs `up` (reusing the exact job list from `automation/phase-07-plan.md` §4) |
| Alloy Docker collector on `sre-node-1` (Phase 4) | `validate-docker.yml` | `sre-alloy` container `Up`, same as the other Docker checks |
| `dnsmasq` on `sre-node-2` (Phase 5) | `validate-dns-time.yml` | `dnsmasq` systemd unit active |
| `chrony` on both nodes (Phase 5) | `validate-dns-time.yml` | `chrony` active on both; `chronyc tracking` shows `Leap status: Normal` on both |
| DNS `.lab` resolution (Phase 5) | `validate-dns-time.yml` | All 6 `.lab` names (`architecture/network-plan.md`'s table) resolve to their expected IP, from both nodes |
| External DNS still works (Phase 5) | `validate-dns-time.yml` | `ubuntu.com` resolves from both nodes (proves `dnsmasq`'s upstream forwarding to `192.168.77.2`, same check `check-dns-time.sh` already does) |
| Service URLs reachable by hostname (Phase 2–5) | `validate-dns-time.yml` (resolution) + `validate-observability.yml`/`validate-docker.yml` (the actual `curl`-equivalent via `uri`) | `http://sre-lb.lab/`, `http://prometheus.lab:9090/-/healthy`, `http://grafana.lab:3000/api/health`, `http://loki.lab:3100/ready` all reachable |
| Basic disk/memory facts (all nodes) | `collect-facts.yml` | Informational only — no pass/fail verdict, just a saved snapshot (root filesystem usage, memory usage, OS/kernel version) |

## 7. Evidence files — save under `screenshots/phase-08/`

| File | Produced by |
|---|---|
| `ansible-version.txt` | `ansible --version` (run once, on `sre-node-2`, to confirm what got installed) |
| `ansible-inventory-graph.txt` | `ansible-inventory --graph` (or `--list`) — proves the inventory groups from §3 are parsed as intended, before trusting any playbook run against them |
| `validate-all-output.txt` | `ansible-playbook playbooks/validate-all.yml` |
| `validate-docker-output.txt` | `ansible-playbook playbooks/validate-docker.yml` |
| `validate-observability-output.txt` | `ansible-playbook playbooks/validate-observability.yml` |
| `validate-dns-time-output.txt` | `ansible-playbook playbooks/validate-dns-time.yml` |
| `collect-facts-output.txt` | `ansible-playbook playbooks/collect-facts.yml` |

## 8. Troubleshooting case to prepare

See `troubleshooting/case-06-ansible-validation-failure.md` — covers: SSH authentication
failure from `sre-node-2` to `sre-node-1`, a wrong IP/hostname in `inventory.ini`, Python
missing on a managed node (Ansible's modules need a Python interpreter on the target, not
just the control node), `become`/`sudo` accidentally required by a task that should have
stayed read-only, a genuinely down service (the "good" failure — Ansible correctly
reporting reality), and a false positive/negative in a validation task (the Ansible
equivalent of Phase 7's Symptom F, found for real in `case-05`).

## 9. Phase 8B implementation boundaries

- **The user manually installs Ansible** on `sre-node-2` if it requires `sudo` (it does —
  `apt install ansible` or the official PPA) — same handoff pattern as every native-systemd
  install since Phase 3. The agent does not run `sudo`, on either node, at any point in
  Phase 8.
- **The agent may create playbooks/inventory/group_vars in this repo** (on the Windows
  host, as with every other phase's config files) — these are just YAML/INI text files,
  no execution involved in writing them.
- **The agent may copy those files to the control node (`sre-node-2`) without `sudo`** —
  same as `scp`ing `dnsmasq.conf` or `loki/config.yml` in Phases 4–5, since a user's own
  home directory (or a `~/sre-lab/ansible/` path, matching the `~/sre-lab/phase-0N/`
  convention already used) doesn't need elevated permissions to write to.
- **The agent may run read-only `ansible`/`ansible-playbook` commands without `sudo`** —
  the validation playbooks in this plan never need `become: true`, since every check they
  perform (`service_facts`, `docker compose ps`, `dig`, `curl`-equivalent `uri` calls) is
  something Phase 2–7 already proved doesn't require root.
- **The agent must save real evidence** under `screenshots/phase-08/` per §7, generated by
  actually running the commands — no fabricated output, per this project's standing rule.
- **The agent must not restart, stop, or modify any existing Phase 2/3/4/5/7 service or
  script** while implementing or testing Phase 8B — if a failure-mode reproduction is
  needed for `case-06`, it must use the same kind of safe, non-destructive simulation Phase
  7B used for Symptom A (a throwaway copy/deliberately-wrong test value, not touching the
  real inventory or real credentials).
- **The exact Ansible module choice for the Docker checks** (`community.docker.*` module,
  which is a separate collection not in Ansible's default install, vs. a plain `command:
  docker compose ps` with `changed_when: false`) is deliberately left open here rather than
  decided in 8A — it depends on what's actually available once Ansible is installed in
  8B, and forcing a collection install (`ansible-galaxy collection install community.docker`)
  is an extra dependency this plan isn't committing to without first checking whether the
  simpler `command`-based approach is sufficient (it likely is, for read-only `ps` output).

## 10. For a beginner: how Ansible fits into this lab (Vietnamese)

### Ansible là gì?

Ansible là một công cụ **tự động hóa cấu hình nhiều máy chủ cùng lúc**. Khác với các
script Bash/Python ở Phase 7 (mỗi script tự viết logic SSH, tự viết cách kiểm tra), Ansible
cung cấp sẵn một "khung" chuẩn: bạn khai báo "những máy nào" (inventory) và "muốn kiểm
tra/làm gì trên đó" (playbook), Ansible tự lo phần kết nối SSH và chạy lệnh, bạn không cần
tự viết vòng lặp SSH cho từng máy nữa.

### Bash script và Ansible playbook khác nhau ở đâu?

- **Bash script** (Phase 7): bạn tự viết từng dòng lệnh `ssh sre-node-1 "..."`, tự kiểm tra
  kết quả bằng `grep`, tự cộng biến đếm PASS/FAIL. Cách này rất trực quan, dễ hiểu từng
  dòng, nhưng khi số máy tăng lên, bạn phải tự nhân bản logic đó cho từng máy.
- **Ansible playbook** (Phase 8): bạn khai báo "trên nhóm máy `observability_nodes`, kiểm
  tra xem `prometheus` có đang chạy không" — Ansible tự áp dụng điều đó cho **mọi máy**
  trong nhóm, dùng chung 1 "module" đã được viết sẵn (`service_facts`) để đọc trạng thái
  service qua systemd, thay vì bạn tự `grep` output của `systemctl is-active`. Ansible cũng
  có khái niệm "nhóm máy" (inventory groups) ngay từ đầu, trong khi Bash script phải tự
  khai báo biến `NODE1`/`NODE2` thủ công.

### Inventory nghĩa là gì?

Inventory là "danh bạ" — một file liệt kê: có những máy chủ nào, địa chỉ IP là gì, thuộc
nhóm nào (ví dụ nhóm `app_nodes` gồm `sre-node-1`, nhóm `dns_nodes` gồm `sre-node-2`), và
kết nối bằng cách nào (SSH key nào, hay chạy cục bộ nếu Ansible và máy đích là cùng 1 máy).
Playbook không cần biết địa chỉ IP cụ thể — nó chỉ nói "chạy trên nhóm `app_nodes`", còn
việc "nhóm đó gồm máy nào" là việc của inventory.

### Idempotent nghĩa là gì?

Idempotent nghĩa là: **chạy lại nhiều lần cho kết quả giống hệt nhau, không gây thêm thay
đổi ngoài ý muốn**. Ví dụ, một task Ansible "đảm bảo package X đã được cài" — nếu package
đã có sẵn, task đó không làm gì cả và báo "không có gì thay đổi" (`changed: false`); nếu
chưa có, nó cài rồi báo "đã thay đổi" (`changed: true`). Đây là lý do các task kiểm tra ở
Phase 8 baseline luôn có `changed_when: false` — vì chúng chỉ **đọc** trạng thái, không bao
giờ nên báo "đã thay đổi" khi thực ra không thay đổi gì.

### Vì sao kiểm tra chỉ-đọc (read-only) phải làm trước, chưa vội để Ansible "sửa" cấu hình?

Vì hệ thống hiện tại **đang chạy tốt** — Phase 2 đến Phase 5 đã được dựng và xác minh kỹ
bằng tay. Nếu để Ansible ngay lập tức ghi đè cấu hình, mà cấu hình đó viết sai một chi tiết
nhỏ, nó có thể làm hỏng một dịch vụ đang chạy ổn định chỉ để "tự động hóa cho có." Cách an
toàn hơn: trước tiên dùng Ansible để **quan sát** (inventory, đọc trạng thái) và **so sánh**
(có đúng như kỳ vọng không) — chỉ khi bước quan sát này đáng tin cậy, sau đó mới nên cân
nhắc để Ansible **thay đổi** cấu hình.

### Ansible giúp gì khi phỏng vấn?

"Tôi không chỉ biết viết script Bash/Python kiểm tra hệ thống — tôi còn biết dùng công cụ
chuẩn ngành (Ansible) để quản lý nhiều máy chủ có tổ chức hơn: nhóm máy theo vai trò, tách
biệt 'kiểm tra' và 'thay đổi cấu hình', và cố tình bắt đầu bằng phần an toàn (read-only)
trước khi tin tưởng để nó tự động sửa gì đó. Đây đúng là cách một SRE thực tế nên tiếp cận
automation — không nhảy thẳng vào tự động hóa việc thay đổi hệ thống production."
