# Phase 7 Plan — Bash/Python Automation Layer

Status: **Phase 7A (planning) done. Phase 7B (implementation) done** — all scripts
written, run for real from the Windows host, and verified. See `automation/README.md`
and `AGENT_PROGRESS.md` for the real results; the rest of this document is preserved as
the original design record.

**Folder boundary — plan vs. what actually happened:** this planning document originally
said the actual scripts would go in **`scripts/`** — the folder Phase 0's skeleton had
reserved for "Bash and Python automation scripts" (see `scripts/README.md`) — while
`automation/` would hold only the plan and rationale. When Phase 7B was actually
implemented, the explicit instruction for that round named `automation/scripts/`
instead, and that is where the real, working scripts live today (see `automation/scripts/`,
not the top-level `scripts/` folder). This is recorded here as a deliberate, explicit
correction — the newer, more specific instruction overrode this plan's original path —
not a silent deviation. Every `scripts/...` path referenced below (§3, §4, §6, §7) should
be read as `automation/scripts/...` in light of that correction. Same "plan doc vs. what
got built" split as `docker/phase-02-plan.md` describing what ended up deployed on the VM,
or `monitoring/phase-03-plan.md` describing `monitoring/grafana-dashboard.json` — the plan
document and the thing it produces aren't always identical, and any gap is called out
explicitly rather than quietly edited away.

## 1. Why automation matters in this lab

- **Reduces repeated manual commands.** Every phase so far (2 through 5) ended with a
  multi-step, multi-SSH-session verification pass — `docker compose ps` on 3 projects,
  `systemctl is-active` for 7 services, `dig` for 6 DNS names, `chronyc tracking` on both
  nodes, a Prometheus targets query, a Loki query. Typing all of that by hand every time
  something needs re-checking is slow and error-prone.
- **Makes health checks consistent.** A human re-typing commands from memory might check
  things in a different order, skip one, or phrase a `curl` slightly differently each
  time. A script runs the exact same check the exact same way, every time — the same
  reason Phase 2's health check config (`option httpchk GET /`) is more reliable than a
  human remembering to poke the backend periodically.
- **Collects evidence faster.** Phases 1–5 each ended with several `screenshots/phase-0N/`
  files captured one `ssh`/`curl` at a time. A script that runs the same checks and
  redirects output to the same filenames turns a 10-minute manual evidence-collection pass
  into a single command.
- **Reduces human error.** Manually reading `docker compose ps` output to decide "is
  everything actually Up?" is a judgment call every time; a script that greps for `Up` and
  sets an exit code removes the judgment call and makes the answer reproducible.
- **Demonstrates real Bash/Python operational ability.** This is explicitly a JD keyword
  (`PROJECT_BRIEF.md`: "Bash, Python" under target JD keywords) — a small, honest,
  well-explained set of operational scripts is a stronger interview artifact than a
  single flashy one, because it's easy to walk through line by line.

## 2. Where scripts should run

**Recommendation: the Windows host**, using Git Bash for the Bash scripts and Python
(already available via the same shell used throughout this project) for the Python
scripts, invoking `sre-node-1`/`sre-node-2` over the SSH aliases already configured since
Phase 2B.

| | Windows host (recommended) | A Linux node (e.g. `sre-node-2`) |
|---|---|---|
| Matches how every phase 1–5 was actually operated | Yes — every verification command in this whole project so far has been run from here | No — would be a new operating pattern introduced this late |
| New setup required | None — SSH key auth, Git Bash, and Python are already in place on this machine | Would need Python installed on a node that has deliberately stayed minimal (`sre-node-2` has no Docker; adding a Python toolchain there is the same "why add a new footprint" question raised in every prior phase's placement decision) |
| Can reach Prometheus/Loki HTTP APIs directly | Yes — the Windows host is already on the host-only network (`192.168.56.1`) and has `curl`'d these services directly by IP in earlier phases | Also yes, but no advantage over the Windows host doing it |
| Can run Docker/systemd checks | Only via SSH (Docker/systemd state is inherently host-local, so this is true regardless of where the *orchestrating* script lives) | Directly, but still needs SSH (or to itself) for the *other* node's state either way |

**One real technical detail this choice surfaces, flagged now rather than discovered in
Phase 7B:** the Windows host's own DNS resolver was **not** pointed at `dnsmasq` in Phase
5 (that was explicitly listed as an *optional* convenience, not done) — so a script
running directly on the Windows host cannot resolve `.lab` hostnames locally. Any check
that needs `.lab` resolution (DNS check, or a `curl` to a `.lab` URL) must run **over SSH
on a node that already has working `.lab` resolution** (either `sre-node-1` or
`sre-node-2`), not natively on Windows. This shapes the script design in §3/§4 below:
Bash scripts that check Docker/systemd/DNS/time run their actual commands *inside* an SSH
session; Python scripts that hit Prometheus/Loki's HTTP APIs do so **directly by IP**
from Windows (no hostname, no SSH needed — those APIs don't care what name was used to
reach them, and the Windows host already has direct network access to
`192.168.56.11`/`192.168.56.12`, confirmed reachable since Phase 1).

## 3. Bash scripts (planned)

**Every SSH call in every script below uses the same two flags, consistently, not just
`ssh sre-node-1 "..."` on its own** — per §5's Windows/Git Bash compatibility rule:
```bash
ssh -o ConnectTimeout=5 -o BatchMode=yes sre-node-1 "..."
```
(shown abbreviated as `ssh sre-node-1 "..."` in the tables below purely for readability —
the real script text always includes both flags on every call).

### `scripts/health-check.sh`

Top-level "is everything OK" script. Calls out over SSH to check every phase's real
running state, prints one `PASS`/`FAIL` line per check, and a final summary.

| Checks | How |
|---|---|
| Phase 2: `sre-lb`/`sre-app1`/`sre-app2` all `Up` | `ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps"`, grep for `Up` per container |
| Phase 2: HAProxy actually serving traffic | `ssh sre-node-1 "curl -s --max-time 5 http://localhost/ \| grep -i hostname"` |
| Phase 3: `prometheus`/`grafana-server`/`prometheus-node-exporter` active | `ssh sre-node-2 "systemctl is-active prometheus grafana-server prometheus-node-exporter"` |
| Phase 3: `node_exporter` container `Up` on `sre-node-1` | `ssh sre-node-1 "cd ~/sre-lab/phase-03 && docker compose ps"` |
| Phase 4: `loki`/`alloy` active on `sre-node-2`, `sre-alloy` container `Up` on `sre-node-1` | `ssh sre-node-2 "systemctl is-active loki alloy"`, `ssh sre-node-1 "cd ~/sre-lab/phase-04 && docker compose ps"` |
| Phase 5: `dnsmasq`/`chrony` active on `sre-node-2`, `chrony` active on `sre-node-1` | `ssh sre-node-2 "systemctl is-active dnsmasq chrony"`, `ssh sre-node-1 "systemctl is-active chrony"` |

### `scripts/collect-evidence.sh`

Runs `health-check.sh` + `check-dns-time.sh` + `check-docker-stack.sh` + both Python
checks in sequence, and saves each one's real output under `screenshots/phase-07/` with
the exact filenames in §7 — the "give me a fresh, complete evidence bundle right now"
script, replacing a manual multi-command capture session like the ones done by hand in
Phases 1–5.

### `scripts/check-dns-time.sh`

| Checks | How |
|---|---|
| All 6 `.lab` names resolve to the correct IP, from both nodes | `ssh sre-node-1 "dig <name> +short"` / same on `sre-node-2`, compare against the table in `architecture/phase-05-dns-time-plan.md` §5 |
| `ubuntu.com` still resolves (dnsmasq's upstream forwarding still works) | `ssh sre-node-1 "dig ubuntu.com +short"` |
| `chronyc tracking` shows `Leap status: Normal` on both nodes | `ssh sre-node-1 "chronyc tracking"` / same on `sre-node-2`, grep for `Normal` |

### `scripts/check-docker-stack.sh`

Focused specifically on `sre-node-1`'s three Compose projects (`phase-02`, `phase-03`,
`phase-04`) — a narrower, faster check than the full `health-check.sh` when only the
Docker side needs re-verifying.

## 4. Python scripts (planned)

### `scripts/check_prometheus_targets.py`

Queries `http://192.168.56.12:9090/api/v1/targets` **directly by IP** (no SSH, no
hostname — see §2's DNS caveat), parses the JSON, and checks that all 4 known jobs
(`prometheus`, `node_sre_node_1`, `node_sre_node_2`, `haproxy`) report `"health": "up"`.
Prints a `PASS`/`FAIL` line per job, exits non-zero if any job isn't `up`.

### `scripts/check_loki_query.py`

Queries `http://192.168.56.12:3100/loki/api/v1/query_range` directly by IP with a
known-good query (`{compose_project="phase-02", service="lb"}`, the same query proven to
return real data in Phase 4B) and confirms at least one result stream comes back — this
proves the *whole* logging pipeline is alive end-to-end (Alloy is still shipping,
Loki still has recent data), not just that the Loki process itself is running.

### `scripts/generate_status_report.py` (optional)

Runs the Bash/Python checks above (via `subprocess`) and renders one Markdown status
report — a single "here's the state of the whole lab right now" artifact, timestamped.
Optional — not required for Phase 7B's definition of done, but a natural next step once
the individual checks exist.

## 5. Expected behavior (all scripts)

- **Clear `PASS`/`FAIL` output** per check, plus a final summary line.
- **Non-zero exit code on any failure** — standard Unix convention (`0` = all checks
  passed), so scripts compose (e.g. `health-check.sh && echo "safe to proceed"`).
- **No `sudo`, anywhere.** Every check planned above is read-only status/health
  information (`systemctl is-active`, `docker compose ps`, `dig`, `curl` to a health
  endpoint, `chronyc tracking`) — none require root.
- **No destructive actions.** No script stops/restarts/deletes anything — these are
  observability tools, not remediation tools. (A future phase could add a *separate*,
  clearly-labeled remediation script, but that's explicitly out of scope here.)
- **Timeout handling** on every network call — a hung check must fail loudly within a
  few seconds, not hang indefinitely (relevant given this lab's real history of VMs being
  found powered off). **Concrete rule, decided now rather than discovered mid-Phase 7B:**
  do **not** rely on the generic Bash `timeout` command to wrap other commands — on
  Windows/Git Bash it can behave inconsistently or collide with Windows' own
  `timeout.exe`, since the scripts run from the Windows host (§2). Instead, use each
  tool's **own built-in timeout flag**, which behaves the same regardless of host OS:
  - SSH: `ssh -o ConnectTimeout=5 -o BatchMode=yes ...` — `ConnectTimeout` bounds how long
    connection setup can take, and `BatchMode=yes` is just as important: it guarantees SSH
    fails immediately instead of silently sitting at an interactive password/host-key
    prompt if key auth isn't working for some reason (a hang that `ConnectTimeout` alone
    would not catch, since the connection itself succeeded — it's the auth prompt that
    would hang).
  - `curl`: `curl --max-time 5 ...`.
  - Python: `urllib.request.urlopen(url, timeout=5)`.
- **Evidence saved under `screenshots/phase-07/`** — see §7.

## 6. What each script checks, mapped to phases

| Phase | Checked by |
|---|---|
| Phase 2 (HAProxy/app) | `health-check.sh`, `check-docker-stack.sh` |
| Phase 3 (Prometheus/Grafana/`node_exporter`) | `health-check.sh` (service-level), `check_prometheus_targets.py` (data-level) |
| Phase 4 (Loki/Alloy) | `health-check.sh` (service-level), `check_loki_query.py` (data-level) |
| Phase 5 (DNS/chrony) | `check-dns-time.sh` |
| Service URLs via `.lab` hostnames | `check-dns-time.sh` (resolution) + `health-check.sh`'s HAProxy `curl` check (which already runs over SSH on `sre-node-1`, where `.lab` resolution works) |

## 7. Evidence files — save under `screenshots/phase-07/`

| File | Produced by |
|---|---|
| `health-check-output.txt` | `scripts/health-check.sh` |
| `prometheus-target-check.txt` | `scripts/check_prometheus_targets.py` |
| `loki-query-check.txt` | `scripts/check_loki_query.py` |
| `dns-time-check.txt` | `scripts/check-dns-time.sh` |
| `generated-status-report.md` | `scripts/generate_status_report.py` (optional script, if built) |

## 8. Python dependency policy

**Standard library only — exactly these five modules, nothing else:**

| Module | Used for |
|---|---|
| `urllib.request` | The HTTP GET itself, with `timeout=5` passed to `urlopen()` — the standard-library equivalent of `curl --max-time 5` |
| `json` | Parsing Prometheus/Loki's JSON responses |
| `sys` | Reading arguments, setting the process exit code (`sys.exit(1)` on failure) |
| `pathlib` | Building the `screenshots/phase-07/` evidence file paths in an OS-independent way (works the same whether the interpreter is native Windows Python or Git Bash's) |
| `datetime` | Timestamping evidence output (e.g. in `generate_status_report.py`) |

That's sufficient for everything both required scripts need to do: an HTTP GET against
Prometheus/Loki's API, parsing the JSON response, and writing timestamped evidence. No
`pip install` step, no version pinning, no dependency drift to manage — a real advantage
for a lab where disk space is limited and every prior phase has been careful about adding
new footprint.

**`requests` is deliberately not used.** It would make the HTTP-calling code marginally
more concise, but the actual need here (one GET, one JSON parse, a timeout parameter) is
exactly what `urllib.request` already does without any extra library. Introducing
`requests` would mean documenting a `pip install requests` step and depending on
PyPI being reachable — for two scripts that don't need anything `requests` offers over
the standard library, that's an avoidable dependency, not a necessary one.

**If a future script genuinely needs something the standard library doesn't do well**
(e.g. complex multipart requests, connection pooling across many hosts), that would be
the moment to introduce `requests` — and it would get the same kind of DECISIONS.md entry
every other tool choice in this project has gotten, not a silent `import requests`.

## 9. Script style

- **Readable, beginner-friendly code** — no clever one-liners where a few plain lines
  are clearer. This project has consistently favored explainability over cleverness
  (CLAUDE.md rule 10); scripts follow the same rule.
- **Comments explain *why* a check exists**, not just what the command does — e.g. not
  `# run dig` but `# confirm sre-lb.lab still resolves — this is the exact regression
  case-04's Symptom A covers`.
- **Safe commands only** — every command in §3/§4 is one already run by hand, verified
  safe, in Phases 1–5.
- **No hardcoded passwords.** None are needed: SSH uses the key-based auth already set
  up since Phase 2B; Prometheus/Loki's health/query endpoints checked here
  (`/api/v1/targets`, `/loki/api/v1/query_range`, `/ready`) don't require authentication.
  (Grafana's API *does* need the `admin:admin` credential used in Phases 3B/4B — Phase 7's
  checks deliberately go straight to Prometheus/Loki instead of through Grafana, which
  sidesteps needing any credential in these scripts at all.)
- **Configurable hostnames/IPs at the top of each script**, not scattered through the
  body:
  - Bash scripts use the SSH aliases (`sre-node-1`, `sre-node-2`) already defined in the
    Windows host's `~/.ssh/config` — one source of truth, already established, no need to
    re-derive IPs in the scripts themselves.
  - Python scripts define `PROMETHEUS_URL`/`LOKI_URL` constants near the top of the file
    (Python doesn't read `~/.ssh/config`, so the IP:port needs to live somewhere explicit
    in the script).

## 10. Troubleshooting case to prepare

See `troubleshooting/case-05-automation-script-failure.md` — covers: a missing/broken
SSH alias, a genuinely down service, DNS being broken (cross-referencing case-04), a
network timeout, a missing Python dependency, and a script producing a false
positive/negative.

## 11. For a beginner: how automation fits into this lab (Vietnamese)

### Vì sao cần tự động hóa?

Ở các Phase trước (2 đến 5), mỗi lần muốn kiểm tra "hệ thống có ổn không," bạn phải tự tay
gõ rất nhiều lệnh: `docker compose ps` ở 3 project khác nhau, `systemctl is-active` cho
7 service, `dig` cho 6 tên miền, `chronyc tracking` ở 2 máy... Tự động hóa nghĩa là gói
tất cả các lệnh đó vào 1 script — bạn chạy 1 lệnh, script tự làm hết phần còn lại và cho
bạn biết ngay "cái gì đang PASS, cái gì đang FAIL."

### Bash và Python khác nhau ở đâu trong kế hoạch này?

- **Bash** dùng để **điều khiển từ xa qua SSH** — vì trạng thái Docker/systemd chỉ có thể
  xem được khi bạn thực sự đứng trên máy đó (hoặc SSH vào), Bash script sẽ tự SSH vào
  `sre-node-1`/`sre-node-2` để chạy các lệnh kiểm tra.
- **Python** dùng để **gọi thẳng API qua mạng** — Prometheus và Loki đều có "cửa API"
  (HTTP endpoint) trả về dữ liệu dạng JSON, Python chỉ cần gửi 1 request HTTP thẳng tới
  đó (không cần SSH), rồi đọc JSON để biết mọi thứ có "khỏe" không.

### Vì sao chạy script từ máy Windows, không phải từ VM Linux?

Vì suốt từ Phase 1 tới giờ, mọi thao tác kiểm tra đều đã được thực hiện **từ máy Windows**
(qua SSH) — máy Windows đã có sẵn key SSH, đã quen thuộc là "trạm điều khiển." Không có lý
do phải cài thêm Python lên một VM vốn đang cố giữ tối giản (`sre-node-2` không có Docker,
không nên có thêm công cụ không cần thiết).

### Điều gì có thể "gãy" khi tự động hóa mà cần lưu ý?

Máy Windows **chưa** được cấu hình để tự phân giải tên `.lab` (đây là bước "tùy chọn" đã
bỏ qua ở Phase 5). Vì vậy, bất kỳ kiểm tra nào cần dùng tên `.lab` đều phải chạy **qua SSH
vào 1 trong 2 VM** (nơi tên `.lab` đã phân giải đúng), chứ không thể chạy thẳng trên máy
Windows.
