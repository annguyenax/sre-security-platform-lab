# Phase 10 Plan — Troubleshooting & RCA Documentation

Status: **Phase 10A (planning) — design only.** No RCA report has been written, no new
infrastructure has been built, no `sudo` has been used, and no live service has been
touched. Everything below is a plan for **Phase 10B**, not something already applied.

**Folder boundary, stated up front to avoid the same confusion Phase 7 hit:**
`troubleshooting/README.md` (Phase 0's skeleton) originally described that folder as
holding "incident scenarios, runbooks, **and RCA reports**." This round's explicit
instruction creates a **separate top-level `rca/` folder** for the final RCA reports
instead, with `troubleshooting/` continuing to hold the proactive, symptom-oriented
runbooks (cases 01–08) it already has. This is recorded here as a deliberate, explicit
correction — the newer, more specific instruction overrides the original skeleton's
plan — not a silent deviation, matching how `automation/scripts/` vs. the originally
planned top-level `scripts/` was handled in Phase 7. `troubleshooting/README.md` itself
is not edited this round (out of this round's file list) — its "...and RCA reports"
line is now slightly stale and flagged here for correction in a future pass.

## 1. Why RCA matters

- **SRE/security work is not only building systems.** Every phase so far (2 through 9)
  built something; this phase is explicitly about the other half of the job —
  investigating what actually happened when something didn't go as planned, which this
  project has done informally in every troubleshooting case already, but never
  consolidated into the format a real post-incident review actually uses.
- **Incidents must be investigated, explained, and prevented — not just fixed.** A fix
  without a written explanation of *why* it happened and what prevents recurrence is half
  the job. This project's own troubleshooting cases already contain root causes and
  fixes; RCA reports add the two things they don't yet have in one place: a clear
  timeline and explicit prevention/follow-up commitments.
- **RCA shows operational maturity.** The ability to say "here's what I expected, here's
  what actually happened, here's why, here's what I changed as a result" is a specific,
  demonstrable skill distinct from "I can deploy a service" — and it's exactly what
  `PROJECT_BRIEF.md`'s success criterion #8 (deliberately induced incidents with RCA
  reports) asks for.
- **Real evidence is stronger than theoretical claims.** This project's central
  discipline since Phase 1 — never fabricate output, always show the real command result
  — is precisely what makes its RCA reports credible in a way a generic "here's how I'd
  handle an incident" interview answer isn't. Phase 10's whole value is turning evidence
  that already exists (screenshots/phase-02 through phase-09) into a narrative format an
  interviewer can actually follow.

## 2. Phase 10A vs. Phase 10B

| Sub-phase | What happens | Status |
|---|---|---|
| 10A (this document) | Plan only: RCA format, case selection, repo structure, quality rules, evidence mapping | **Done — this round** |
| 10B (future) | Write the actual RCA reports (6 full reports + optionally a summary table), using only evidence that already exists under `screenshots/phase-0N/` and the `troubleshooting/case-0N` files — no new incidents induced, no new infrastructure touched | **Not started — requires separate explicit approval** |

Phase 10B does not re-run any deliberate failure — every incident selected below was
**already reproduced for real** in Phases 2–9. Writing the RCA reports is a
documentation task, not a re-test.

## 3. Final RCA report format

Every RCA report in Phase 10B uses the same 11-section structure (see `template.md` for
the reusable skeleton):

| Section | What goes here |
|---|---|
| **Summary** | 2–3 sentences: what broke, what it looked like, in plain language |
| **Impact** | What was actually affected (which service, which users/dependents — in this lab's case, which other phases/services depended on the broken piece) |
| **Detection** | How the problem was actually noticed — a deliberate test, a health check, a curl, not a vague "we noticed" |
| **Timeline** | Real, ordered events with actual commands/timestamps where available — no invented times |
| **Root cause** | The actual, confirmed mechanism — not a guess, and not the first plausible-sounding explanation if a deeper one was found |
| **What worked** | What went according to plan, worth keeping doing |
| **What failed or surprised us** | Explicitly labeled — this project's real corrected assumptions (503 not 502, retroactive log recovery, etc.) go here, front and center, not buried |
| **Resolution** | The actual fix applied, with the real command/evidence that confirmed recovery |
| **Prevention / follow-up** | What changes as a result — a monitoring check, a corrected doc, a design decision — not just "we fixed it and moved on" |
| **Evidence files** | Exact filenames under `screenshots/phase-0N/`, linked, not pasted in full |
| **Interview talking point** | A short, spoken-language version of the story — this project already writes these throughout `INTERVIEW_NOTES.md`, reused/adapted here |

## 4. Strongest real cases considered

Eight real, already-reproduced findings from this project were evaluated as RCA
candidates:

1. HAProxy backend failure — expected `502`, actual `503` (Phase 2B / `case-01`).
2. Prometheus target down and recovery (Phase 3B / `case-02` Symptom A).
3. Loki/Alloy pipeline down — logs recovered differently than expected (Phase 4B /
   `case-03` Symptom A).
4. DNS/time sync findings — `.lab` failed but external DNS kept working via
   `systemd-resolved`'s per-link fallback; `chronyc` returned `506` when the daemon
   stopped (Phase 5B / `case-04` Symptoms A and D).
5. Automation false positive — a case-insensitive `grep` matched SSH's own error text
   (Phase 7B / `case-05` Symptom F).
6. Ansible validation issues — a host-key mismatch between hostname- and IP-based SSH,
   and `group_vars` resolving relative to the inventory file's directory, not the
   playbook's (Phase 8B / `case-06`).
7. SSH hardening ordering issue — `99-lab-hardening.conf` silently lost to
   `50-cloud-init.conf`; `sshd -T` caught it before any reload (Phase 9C / `case-07`
   "Real finding from Phase 9C").
8. UFW firewall rollout — allowed traffic passed, denied traffic was genuinely blocked,
   verified in both directions (Phase 9E / `case-07` "Real results from Phase 9E").

## 5. Which become full RCA reports vs. shorter notes

**Recommendation: 6 full RCA reports** (candidates 1, 2, 3, 5, 7, 8) — at the
upper end of the "4–6 max" guidance, because this project genuinely produced six
distinct, well-evidenced, narratively strong incidents, not because more is
automatically better. **Candidates 4 (DNS/time sync) and 6 (Ansible validation) stay as
shorter troubleshooting notes** — i.e., their existing `case-04` and `case-06` files
remain the authoritative, detailed write-ups, referenced from the optional summary table
(§6) rather than duplicated into a full second document.

**Why these six, specifically:** each has a crisp "expected X, observed Y, here's the
confirmed mechanism" shape that fits the RCA format's "what failed or surprised us"
section naturally, and each maps to a distinct phase/skill area (load balancing,
metrics, logging, automation, SSH hardening, network hardening) — giving a portfolio
reviewer breadth across the project, not six variations on the same theme.

**Why candidates 4 and 6 don't need a full second write-up:** both `case-04` and
`case-06` already contain thorough timelines, root causes, and "additional interview
talking point" sections in their existing form — a full RCA report would substantially
duplicate that content under a different heading structure without adding new
information. Their findings are still real and interview-ready; they just don't need a
second document to prove it. (This is a curation call, not a quality judgment — either
could become a 7th/8th RCA later if a future reviewer specifically wants the RCA format
applied to them.)

## 6. Repository structure

```
rca/
├── phase-10-plan.md                                  # this file
├── README.md                                          # index + status
├── template.md                                        # reusable 11-section skeleton
├── incident-01-haproxy-backend-failure.md             # not yet written (Phase 10B)
├── incident-02-prometheus-target-down.md              # not yet written (Phase 10B)
├── incident-03-logging-pipeline-down.md                # not yet written (Phase 10B)
├── incident-04-automation-false-positive.md            # not yet written (Phase 10B)
├── incident-05-ssh-hardening-config-order.md           # not yet written (Phase 10B)
├── incident-06-firewall-rollout-validation.md          # not yet written (Phase 10B)
└── incident-summary-table.md                          # optional, not yet written (Phase 10B)
```

Only `phase-10-plan.md`, `README.md`, and `template.md` are created in Phase 10A. The
`incident-0N-*.md` files and the optional summary table are Phase 10B's output — listed
here so Phase 10B can execute directly against this structure without re-deriving it.

## 7. Mapping existing troubleshooting cases to RCA reports (no blind duplication)

| RCA report | Source case | What the RCA summarizes vs. what stays in the case file |
|---|---|---|
| `incident-01-haproxy-backend-failure.md` | `case-01-502-bad-gateway.md` | RCA tells the 502→503 story end-to-end in interview-narrative form; the case file keeps the full diagnostic command list and the "other root causes worth knowing" checklist for future reference |
| `incident-02-prometheus-target-down.md` | `case-02-prometheus-target-down.md` Symptom A | RCA covers the real deliberate reproduction (stop/start `node_exporter`) and its timeline; the case file keeps Symptom B's still-planned runbook, not relevant to this specific incident |
| `incident-03-logging-pipeline-down.md` | `case-03-loki-alloy-log-pipeline-down.md` Symptom A | RCA focuses on the Alloy-down test and the retroactive-recovery finding; the case file keeps Symptoms B/C/D's planned diagnostics, not part of this incident |
| `incident-04-automation-false-positive.md` | `case-05-automation-script-failure.md` Symptom F | RCA tells the false-positive discovery-and-fix story; the case file keeps the full six-symptom taxonomy for the automation layer generally |
| `incident-05-ssh-hardening-config-order.md` | `case-07-...md` "Real finding from Phase 9C" | RCA isolates just the config-ordering bug as its own incident; the case file keeps the full lockout-risk runbook (Scenarios 1–8) covering the whole hardening phase |
| `incident-06-firewall-rollout-validation.md` | `case-07-...md` "Real results from Phase 9E" | RCA isolates the firewall rollout's allow/deny verification story; the case file keeps it alongside the SSH hardening finding since they share one runbook |

Each RCA report **links back** to its source case file and evidence directory rather
than re-explaining every diagnostic command — the case files remain the detailed
reference; the RCA reports are the concise, interview-facing summary.

## 8. Evidence sources (real, already captured — confirmed present)

| Phase | Evidence directory | Confirmed files relevant to the 6 selected incidents |
|---|---|---|
| 2 | `screenshots/phase-02/` | `502-troubleshooting.txt`, `failover-test.txt`, `haproxy-logs.txt`, `haproxy-stats.txt` |
| 3 | `screenshots/phase-03/` | `target-down-test.txt`, `target-recovery-test.txt`, `prometheus-targets.txt` |
| 4 | `screenshots/phase-04/` | `pipeline-down-test.txt` |
| 5 | `screenshots/phase-05/` | (Symptom A/D evidence — candidate 4, shorter note only) |
| 7 | `screenshots/phase-07/` | `case05-symptomA-broken-ssh-alias-test.txt` |
| 8 | `screenshots/phase-08/` | `case06-symptomB-wrong-ip-test.txt` (candidate 6, shorter note only) |
| 9 | `screenshots/phase-09/` | `ssh-hardening-node1.txt`, `ssh-hardening-node2.txt`, `ufw-node1-verification.txt`, `ufw-node2-verification.txt`, `firewall-rollout-summary.md` |

All files listed above were confirmed present (`ls`) during Phase 10A planning, not
assumed from memory — see the file listing captured while grounding this plan.

## 9. Quality rules for Phase 10B

- **No fabricated timelines.** If an exact timestamp isn't in the original evidence,
  the RCA says "shortly after" or references the log line's own timestamp — it never
  invents a clock time that wasn't actually captured.
- **No pretending expected behavior happened when actual behavior differed.** Every one
  of the six selected incidents *is* a case where reality differed from the plan — the
  RCA's "What failed or surprised us" section is where that gets stated plainly, not
  smoothed over.
- **Clearly label surprises and corrected assumptions** — using the same explicit
  callout style this project's case files already use ("real finding," "differs from
  the plan"), so a skimming reader can't miss it.
- **Write for recruiter/interviewer readability.** Plain language first, technical
  detail second — a non-specialist reading the Summary and Impact sections should
  understand what happened before hitting any jargon.
- **Keep each RCA concise but specific.** A target length of roughly one screen-page
  per section group (Summary/Impact/Detection together, Timeline/Root cause together,
  etc.) — long enough to be specific, short enough that a recruiter actually reads it.
- **Include real commands/evidence filenames, not huge pasted logs.** Reference
  `screenshots/phase-0N/exact-filename.txt` and quote at most 3–5 lines directly if a
  specific line is the whole point (e.g. the exact 503 response) — the case files
  already hold the full output.

## 10. Evidence files for Phase 10B — save under `screenshots/phase-10/`

| File | Purpose |
|---|---|
| `rca-file-list.txt` | A real `ls`/`find` listing of every file created in `rca/` during Phase 10B, confirming the planned structure (§6) was actually followed |
| `rca-summary-check.txt` | A manual cross-check: for each of the 6 RCA reports, confirm every evidence filename it references actually exists under the relevant `screenshots/phase-0N/` folder — catches a typo'd or invented filename before it ships |
| `final-rca-index.txt` | The final list of all 6 (or 7, if the optional summary table is included) RCA files with a one-line description each — a quick manifest, not a duplicate of `rca/README.md`'s own index |

## 11. Troubleshooting/quality case

See `troubleshooting/case-08-rca-documentation-quality.md` — a proactive runbook
covering the ways an RCA report itself can be wrong or low-quality, written *before* any
report is drafted, same discipline as every prior phase's proactive troubleshooting
case: a timeline that contradicts itself, a root cause the evidence doesn't actually
support, a report that's too verbose to be read, a report that quietly omits a
surprising result, a report that pastes raw logs instead of summarizing them, and a
report that claims "fixed" without a prevention/follow-up commitment.

## 12. For a beginner: RCA concepts (Vietnamese)

### RCA (Root Cause Analysis) là gì?

RCA nghĩa là "phân tích nguyên nhân gốc rễ" — một bản báo cáo viết sau khi 1 sự cố xảy ra
và đã được xử lý xong, trả lời chính xác 3 câu hỏi: **chuyện gì đã xảy ra, vì sao nó xảy
ra (nguyên nhân thật sự, không phải đoán), và làm gì để nó không lặp lại**. Đây không chỉ
là "tôi đã sửa xong" — đó chỉ là nửa câu chuyện.

### Khác nhau giữa "troubleshooting note" và "RCA report"?

- **Troubleshooting note** (những file `case-01` đến `case-08` đã có): viết theo hướng
  "nếu gặp triệu chứng này, kiểm tra theo thứ tự nào, sửa ra sao" — dùng để **chẩn đoán**
  khi có vấn đề, có thể dùng lại nhiều lần cho nhiều tình huống tương tự.
- **RCA report** (sắp viết ở Phase 10B): viết theo hướng kể lại **một sự cố cụ thể đã xảy
  ra thật**, theo mốc thời gian, có bằng chứng thật, kết thúc bằng "sẽ làm gì tiếp theo để
  phòng tránh." Ngắn gọn hơn, tập trung kể chuyện hơn là liệt kê mọi khả năng.

Ví dụ dễ hiểu: troubleshooting note giống như "cẩm nang sửa xe" (mọi lỗi có thể xảy ra và
cách kiểm tra), còn RCA report giống như "biên bản sau tai nạn cụ thể" (xe này, ngày này,
lỗi này, sửa thế này, lần sau sẽ kiểm tra thêm gì).

### Vì sao phải ghi lại trung thực cả những điều bất ngờ?

Vì chính những điều "khác với dự đoán ban đầu" (như HAProxy trả về 503 chứ không phải 502
như đã đoán, hay log bị thiếu lại tự động khôi phục sau khi Alloy khởi động lại) mới là
phần **có giá trị thật nhất** của cả dự án này. Nếu che giấu hoặc sửa lại tài liệu cho
khớp với dự đoán ban đầu, người đọc (hoặc chính mình sau này) sẽ mất đi bài học thật —
và trong phỏng vấn, việc chủ động kể ra "tôi đã đoán sai chỗ này, và đây là bằng chứng cho
thấy thực tế khác" luôn thuyết phục hơn nhiều so với một câu chuyện "mọi thứ đúng như kế
hoạch."

### Vì sao RCA tốt lại có giá trị khi phỏng vấn SRE/Security?

Vì nhà tuyển dụng không chỉ muốn biết bạn *dựng được* hệ thống — họ muốn biết bạn xử lý
thế nào khi hệ thống *không* hoạt động như mong đợi. Một RCA report tốt, có bằng chứng
thật, cho thấy: bạn biết cách điều tra có hệ thống (không đoán mò), bạn trung thực về giới
hạn hiểu biết của mình, và bạn luôn nghĩ đến bước "phòng tránh lần sau" chứ không dừng ở
"đã sửa xong."

### Làm sao nói "tôi đã tìm ra nguyên nhân gốc rễ thật" mà không phóng đại?

Cách an toàn nhất: **luôn gắn nguyên nhân với bằng chứng cụ thể** ("tôi kết luận X vì lệnh
Y cho ra kết quả Z" — không phải "tôi nghĩ chắc là do X"), và **nói rõ giới hạn của những
gì đã kiểm chứng** — ví dụ case-03 nói rõ "phát hiện này chưa chắc đúng nếu log bị xoay
vòng trong lúc sự cố, tôi chưa test riêng trường hợp đó." Nói rõ ranh giới giữa "đã chứng
minh" và "có khả năng nhưng chưa test" là điều làm một RCA đáng tin cậy hơn, không phải
kém chuyên nghiệp hơn.
