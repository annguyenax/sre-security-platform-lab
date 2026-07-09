# Phase 11 Plan — Final Packaging for Recruiters, CV, and Interviews

Status: **Phase 11A (planning) — design only.** No file's final content has been
written, the top-level `README.md` has not been rewritten, no `sudo` has been used, and
no live service has been touched. The six `docs/*.md` outline files created alongside
this plan are **structural skeletons** (section headers + guidance notes on what goes in
each and why) — not the final CV copy, not the final README text, not the final
interview answers. Everything below is a plan for **Phase 11B**, which writes the real
content using only what this project has already built and documented across Phases
0–10.

## 1. Why Phase 11 matters

- **Recruiters may only read the README and CV bullets.** Every phase of this project
  (0 through 10) produced real, verified technical work — but none of it does any good
  for a job application if the first thing a recruiter sees is a wall of phase logs. The
  README and CV bullets are the actual "front door" most readers will use.
- **Interviewers need a clear architecture story**, not a phase-by-phase replay. Someone
  screening this project in an interview needs to understand the shape of the whole
  system — two nodes, what runs where, why — in the first couple of minutes, before any
  deep-dive into a specific incident or decision.
- **Technical work must be translated into job-relevant impact.** "I configured
  Prometheus" is a task description. "I built a monitoring stack that detects a real
  service failure and confirms automatic recovery, with evidence" is the same fact,
  phrased as something relevant to an SRE/Security Platform role. Phase 11 is where that
  translation happens — not by changing what was built, but by changing how it's
  described.
- **The project must be explainable in 2 minutes, 5 minutes, and deep-dive mode.** A
  screening call, a technical interview, and a take-home follow-up all want different
  depths of the same story. Having none of these prepared means improvising under
  pressure; having all three prepared means choosing the right depth on purpose.

## 2. Final deliverables (Phase 11B writes these; Phase 11A only outlines them)

| File | Purpose | This round's status |
|---|---|---|
| `README.md` (rewrite) | The actual front door — recruiter-first, scannable, links to everything else | **Not touched this round** — planned in §3 below, rewritten in 11B |
| `docs/final-project-summary.md` | The fuller narrative version of the project story — more technical depth than the README, still recruiter-readable, not phase-log verbose | Outline only |
| `docs/cv-bullets.md` | Three tiers of CV/resume bullet text (one-liner, 2–3 bullets, detailed portfolio version) | Outline only |
| `docs/interview-demo-script.md` | What to actually say/show live in an interview, at three depths | Outline only |
| `docs/interview-qa-final.md` | The consolidated, final answer to the specific questions this role is likely to ask | Outline only |
| `docs/skills-mapping.md` | A direct table: JD keyword → real evidence in this repo | Outline only |
| `docs/project-retrospective.md` | Honest self-assessment: what went well, what surprised, what's not production-grade | Outline only |

**Why `docs/final-project-summary.md` is a separate file from the README, not the same
thing twice:** the README has to stay short enough that a recruiter reads the whole
thing (§3's structure targets this directly). The summary document is where the fuller
version lives — someone who wants more than the README but isn't ready to read every
phase log yet. Same underlying facts, different compression level.

## 3. Planned README structure (Phase 11B rewrites; not touched in 11A)

1. **Project title** — one line, names the role target directly (SRE & Security
   Platform lab).
2. **One-paragraph summary** — what this is, in language a non-specialist recruiter
   understands: two real Linux VMs, a load-balanced web service, full observability,
   automation, hardening, and documented incidents — built and verified, not simulated.
3. **Architecture diagram** — reuse/update `architecture/ascii-diagram.md`'s real
   2-VM topology (noting it needs a refresh pass in 11B: it still shows `bind9`,
   `promtail`, and `Nginx` as open options rather than the tools actually chosen —
   HAProxy, dnsmasq, Grafana Alloy — a real "plan vs. final build" gap to correct then,
   not silently now).
4. **What the lab demonstrates** — 5–8 concrete capabilities (HA web service, metrics +
   dashboards, centralized logs, DNS/NTP, automation via Bash/Python/Ansible, OS/network
   hardening, incident RCA), each a link to the relevant phase.
5. **Tech stack** — a flat, scannable list (Ubuntu 22.04, VMware Workstation, Docker
   Compose, HAProxy, Prometheus, Grafana, Loki, Grafana Alloy, dnsmasq, chrony, Bash,
   Python, Ansible, UFW) — matches `docs/skills-mapping.md`'s left column exactly, so the
   two documents don't quietly drift apart.
6. **Phase-by-phase highlights** — one line per phase (2 through 10), not the full log —
   linking to `AGENT_PROGRESS.md` for anyone who wants the complete real history.
7. **Evidence and RCA links** — direct links to `rca/README.md` and
   `screenshots/README.md` (or the relevant folders), so "where's the proof" has one
   obvious answer.
8. **How to verify the lab** — the exact commands a technical reviewer could run
   themselves if they had access (`automation/scripts/health-check.sh`,
   `ansible-playbook validate-all.yml`) — makes the "evidence-based" claim checkable, not
   just asserted.
9. **Key incidents and lessons learned** — a short version of `rca/incident-summary-table.md`,
   3–4 lines, linking to the full RCA reports for depth.
10. **Skills demonstrated** — links to `docs/skills-mapping.md` rather than repeating
    the full table inline, keeping the README itself short.
11. **Limitations and future work** — drawn directly from `docs/project-retrospective.md`
    §8's honest content (no Kubernetes, no public cloud, single-admin-account model,
    the still-open Docker/UFW interaction question from Phase 9E, etc.) — stated
    plainly, not hidden.

## 4. CV bullets — three planned tiers

1. **Short version (one CV line):** a single sentence naming the role-relevant
   technologies and the single strongest outcome (e.g., "Built and hardened a
   2-node Linux SRE lab with HA load balancing, full observability, and automated
   validation — see [repo link]"). Drafted in 11B; must fit a real CV line length.
2. **Strong 2–3 bullet version (for SRE/Security Platform applications):** each bullet
   pairs a concrete build with a concrete, evidence-backed outcome — e.g., one bullet on
   the HA/monitoring/logging stack, one on automation (Bash/Python/Ansible), one on
   hardening + incident RCA. Every claim in this tier must trace to a real phase.
3. **Detailed version (GitHub/portfolio README or LinkedIn "Projects" long-form):** the
   fuller narrative, allowed to name specific real findings (the 503-not-502 correction,
   the SSH config-ordering bug, the UFW allow/deny validation) as evidence of depth, not
   just tool familiarity.

All three tiers pull from the same source facts (`AGENT_PROGRESS.md`,
`rca/incident-summary-table.md`, `DECISIONS.md`) — Phase 11B does not invent new claims
that aren't already documented somewhere in the repo.

## 5. Skills mapping — JD keywords to real evidence

`docs/skills-mapping.md`'s outline reserves one row per keyword below; Phase 11B fills
in the real evidence column. Planned keyword list (from `PROJECT_BRIEF.md`'s own JD
keyword list plus this round's explicit additions):

Linux, SSH, Docker Compose, HAProxy/load balancing, Prometheus, Grafana, Loki, Grafana
Alloy, DNS/dnsmasq, NTP/chrony, Bash, Python, Ansible, UFW/OS hardening,
troubleshooting/RCA, monitoring/logging/incident response.

Each row's evidence points at a specific phase folder, `DECISIONS.md` entry, and/or RCA
report — not a vague "yes, used this."

## 6. Interview demo script — three depths

- **2-minute version:** the one-paragraph summary (§3.2) plus the architecture diagram,
  spoken, ending on "and I have real incident reports to back up how I found problems,
  not just that I built things."
- **5-minute version:** adds a live (or screenshot-driven) walk-through of one dashboard
  (Grafana) and one RCA report — enough to show the observability stack and the RCA
  discipline without going phase-by-phase.
- **Deep-dive version:** phase-by-phase, following `AGENT_PROGRESS.md`'s real order,
  pausing at whichever phase the interviewer wants to go deeper on.
- **What to show first:** the architecture diagram, before any command output — orient
  the listener on the shape of the system before drilling into any one piece.
- **What evidence to open:** `rca/incident-summary-table.md` as the single best "here's
  proof I don't just build things, I investigate them" artifact; a live
  `health-check.sh` run as the single best "here's proof this still actually works"
  artifact.
- **How to explain mistakes honestly:** name the specific correction (e.g., "I expected
  502, got 503, and here's why that's actually more precise") rather than a vague "I
  learned a lot" — this project's own RCA reports already model the exact phrasing to
  reuse.

## 7. Interview Q&A — final, consolidated set (Phase 11B writes real answers)

`docs/interview-qa-final.md`'s outline reserves a slot for each question below, each
tagged with where its real answer already lives in this repo (so 11B is consolidation,
not invention):

| Question | Real answer already lives in |
|---|---|
| Why HAProxy? | `DECISIONS.md` — "Load balancer: HAProxy vs Nginx" |
| Why Prometheus/Grafana? | `monitoring/phase-03-plan.md`, `DECISIONS.md` |
| Why Loki/Alloy instead of ELK? | `DECISIONS.md` — "Logging stack" + "Log collector: Grafana Alloy, not Promtail" |
| Why dnsmasq instead of bind9? | `DECISIONS.md` — "Internal DNS: dnsmasq vs bind9" |
| Why chrony instead of systemd-timesyncd? | `DECISIONS.md` — "Time sync: chrony vs systemd-timesyncd" |
| What did Ansible add beyond Bash scripts? | `INTERVIEW_NOTES.md` Phase 8A section, `ansible/phase-08-plan.md` §1 |
| What was the hardest bug? | Candidates: the SSH config-ordering bug (`rca/incident-05`) or the automation false positive (`rca/incident-04`) — 11B picks one primary answer, mentions the other |
| How did you avoid locking yourself out during SSH/UFW hardening? | `troubleshooting/case-07-...md`, `hardening/phase-09-plan.md` §6, `rca/incident-06` |
| What would you improve if this were production? | `docs/project-retrospective.md` §8 (this round's outline) |

## 8. Project retrospective — planned sections

1. **What went well** — the evidence-based discipline itself (never fabricating
   output), the phase-by-phase structure, the proactive troubleshooting-runbook habit.
2. **What surprised you** — pull directly from the project's own real findings: HAProxy
   502→503, Alloy's retroactive log recovery, the `ufw`/`systemctl is-active` gap, the
   SSH config-ordering bug — these already are the project's "surprises," just being
   collected in one retrospective place.
3. **What tradeoffs you made** — e.g., single-admin-account model instead of
   least-privilege multi-user, no redundant DNS/NTP server, accepting `*`-bound
   observability services rather than scoping every listener to the host-only interface.
4. **What is intentionally not production-grade** — no Kubernetes, no public cloud, no
   HA for the observability node itself, no `fail2ban`/`auditd` (deferred per
   `DECISIONS.md`'s own stated reasoning, not an oversight), the still-open Docker/UFW
   deny-side question from Phase 9E.
5. **What you would improve next** — a short, honest list (e.g., scope `*`-bound
   services to the host-only interface, resolve the Loki gRPC allow/deny decision with a
   real use case, add `fail2ban` if real brute-force evidence ever appears).

## 9. Quality rules for Phase 11B

- **Do not exaggerate.** Every claim must trace to a real phase, a real `DECISIONS.md`
  entry, or a real RCA report — the same standing rule this entire project has followed
  since Phase 1.
- **Do not claim Kubernetes/cloud if not used.** This project explicitly and
  deliberately does not use either (`PROJECT_BRIEF.md`'s non-goals) — CV bullets and the
  README must not imply otherwise, even by vague wording.
- **Do not say "production-ready."** Say **"production-style"** or **"lab-scale"**
  instead — this project demonstrates production-relevant patterns and tools at lab
  scale, which is an accurate and still-impressive claim; "production-ready" is not
  accurate and would be the first thing a technical interviewer probes and finds
  overstated.
- **Be honest about limitations.** `docs/project-retrospective.md` exists specifically
  so limitations have a clear, dedicated home instead of being omitted.
- **Use evidence-backed claims.** Every CV bullet and README claim should be traceable
  to a specific phase/file, the same discipline already used throughout
  `INTERVIEW_NOTES.md`.
- **Avoid buzzword stuffing.** Name the specific tools actually used (HAProxy,
  Prometheus, Grafana, Loki, Alloy, dnsmasq, chrony, Ansible, UFW) rather than generic
  category words ("cloud-native," "enterprise-grade") that don't map to anything real in
  this repo.
- **Keep the README recruiter-readable.** Short paragraphs, scannable headers, links out
  to depth rather than inlining everything — per §3's structure.

## 10. Evidence files for Phase 11B — save under `screenshots/phase-11/`

| File | Purpose |
|---|---|
| `final-docs-file-list.txt` | A real `ls`/`find` listing confirming every planned `docs/*.md` file from §2 was actually written in 11B |
| `readme-link-check.txt` | A real check that every link the rewritten README makes to another file in this repo actually resolves to a real, existing file — not a broken/aspirational link |
| `skills-mapping-check.txt` | A real cross-check that every evidence reference in `docs/skills-mapping.md` (a phase folder, a `DECISIONS.md` entry, an RCA report) actually exists — same discipline as Phase 10B's evidence cross-check |
| `final-health-check.txt` | The real, final `automation/scripts/health-check.sh` + `ansible-playbook validate-all.yml` run, proving the lab is still fully functional at the moment the project is packaged for submission |

## 11. Final verification (Phase 11B)

1. Run `automation/scripts/health-check.sh` — confirm `ALL CHECKS PASSED`.
2. Run `ansible-playbook -i ansible/inventory.ini ansible/playbooks/validate-all.yml` —
   confirm `failed=0` on both hosts.
3. Verify every link the rewritten README makes actually resolves (§10's
   `readme-link-check.txt`).
4. Verify CV bullets don't overclaim — manually re-read `docs/cv-bullets.md` against
   §9's quality rules before considering it final, the same kind of self-check already
   used for RCA reports in Phase 10B (`troubleshooting/case-08`).
5. Verify the final Q&A (`docs/interview-qa-final.md`) matches the actual
   implementation — cross-check each answer against the specific `DECISIONS.md`/RCA
   source cited in §7's table, not written from memory.

## 12. For a beginner: what Phase 11 means (Vietnamese)

### Phase 11 khác gì với các phase trước?

Từ Phase 0 đến Phase 10, mục tiêu là **xây dựng và kiểm chứng** hệ thống thật. Phase 11
không xây thêm gì cả — mục tiêu là **đóng gói** những gì đã làm thành tài liệu mà nhà
tuyển dụng và người phỏng vấn thực sự sẽ đọc: README, vài dòng CV, kịch bản demo, câu hỏi
phỏng vấn thường gặp.

### Vì sao không viết lại README ngay bây giờ?

Vì Phase 11A chỉ là **lên khung** — quyết định README sẽ có những phần nào, tài liệu nào
cần viết, quy tắc chất lượng ra sao — trước khi thực sự ngồi viết nội dung cuối cùng ở
Phase 11B. Cùng nguyên tắc "lên kế hoạch trước, thực hiện sau" đã áp dụng suốt dự án.

### "Production-style" khác "production-ready" thế nào?

"Production-ready" (sẵn sàng triển khai thật) là một lời khẳng định mạnh — ngụ ý hệ thống
này có thể chạy thật ngay lập tức cho người dùng thật, có độ dự phòng, có đội vận hành
24/7. Dự án này **không** đạt mức đó (chỉ 2 máy ảo, 1 tài khoản quản trị, không có
Kubernetes hay cloud thật). "Production-style" (theo phong cách sản xuất thật) là cách
nói chính xác hơn: dùng đúng công cụ, đúng tư duy vận hành như môi trường thật, nhưng ở
quy mô phòng lab — đây là điều **thật sự đúng** với những gì đã làm, và vẫn rất ấn tượng.

### Vì sao phải có mục "hạn chế" (limitations) trong README?

Vì một kỹ sư SRE/Security thật sự luôn biết rõ giới hạn của hệ thống mình xây — nói rõ
"tôi chưa làm HA cho node giám sát," "tôi chưa dùng Kubernetes," không phải là điểm yếu
trong hồ sơ, mà là dấu hiệu của sự trung thực và hiểu biết kỹ thuật sâu — chính xác điều
một người phỏng vấn giỏi sẽ đánh giá cao.

### Phase 11 giúp gì khi phỏng vấn?

"Tôi không chỉ mang theo 1 đường link GitHub và hy vọng người phỏng vấn tự đọc hết — tôi
chuẩn bị sẵn 3 mức kể chuyện (2 phút, 5 phút, đào sâu), câu trả lời cho những câu hỏi
'vì sao chọn công cụ này' hay gặp nhất, và một bản tự đánh giá thẳng thắn về những gì
chưa hoàn hảo — tất cả đều bắt nguồn từ bằng chứng thật đã có trong dự án, không phải
'thổi phồng' thêm gì."
