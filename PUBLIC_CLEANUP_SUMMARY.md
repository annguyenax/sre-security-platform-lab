# Public Cleanup Summary

This document records the cleanup pass performed to make the current `HEAD` of this
repository suitable for public GitHub visibility, using `PUBLICATION_REVIEW.md` (an
earlier internal audit, not committed, now deleted) as the working guide. Git history
was **not** rewritten — see the note at the end.

## 1. Files removed from current HEAD (`git rm`)

These are staged as deleted. They still exist in git history/reflog; they are removed
from the current tree only, not purged from the repository:

- `CLAUDE.md`, `AGENT_PROGRESS.md`, `TODO.md`, `INTERVIEW_NOTES.md`, `PROJECT_BRIEF.md`
- `docs/cv-bullets.md`, `docs/interview-demo-script.md`, `docs/interview-qa-final.md`,
  `docs/phase-11-plan.md`
- `docs/learning/` (entire folder — became empty after removing its one file)
- `scripts/README.md` (a stale placeholder; the folder became empty and was removed —
  real automation scripts live in `automation/scripts/`, unaffected)

`PUBLICATION_REVIEW.md` itself was deleted directly (plain `rm`, not `git rm`) since it
was never committed — an internal working document, not a tracked file.

## 2. Files kept public

Everything else: `README.md`, `DECISIONS.md`, `architecture/`, `docker/`, `monitoring/`,
`logging/`, `dns-time/`, `automation/`, `ansible/`, `hardening/`, `troubleshooting/`,
`rca/`, `docs/final-project-summary.md`, `docs/skills-mapping.md`,
`docs/project-retrospective.md`, `docs/setup-vm.md`, `docs/phase-02-commands.md`,
reviewed `screenshots/` evidence, and `.gitignore`.

## 3. Wording cleanup performed

**AI-workflow / two-actor framing** rewritten across ~25 files (README.md,
DECISIONS.md, ansible/, architecture/, automation/, docker/, docs/, hardening/,
logging/, monitoring/, rca/, troubleshooting/). Pattern applied consistently:

- "the agent never runs sudo" → "sudo is always run manually, never through remote
  automation"
- "User ran X ... Agent verified Y" (code comments) → "# Run manually (sudo-gated): X"
  / "# Verified afterward via SSH (read-only, no sudo): Y"
- "verified by both the user and the agent" → "verified independently from a
  brand-new/fresh terminal"
- "(user-run ...)" → "(run manually)" / "(manually-run ...)"
- "CLAUDE.md's X guardrail" → "this project's own X guardrail"
- Every dangling citation to a now-removed file (`AGENT_PROGRESS.md`, `TODO.md`,
  `PROJECT_BRIEF.md`, `INTERVIEW_NOTES.md`, `CLAUDE.md`) was either dropped or
  redirected to a still-public file — almost always `docs/final-project-summary.md`
  (history/results) or `DECISIONS.md` (rationale).
- Legitimate technical terms were left untouched: "log agent" / "Grafana Agent" (real
  product/tool name) still appear where accurate.

**Target-company wording** (`GreenNode`, `VNG`) replaced with neutral role-category
language ("SRE/Security Platform roles", "SRE/infrastructure job postings"), primarily
in `docs/final-project-summary.md` and `DECISIONS.md`'s `chrony` rationale.

**Findings and mistakes were preserved, not softened** — HAProxy's 503 (not the
expected 502), the Loki/Alloy recovery deviation, the automation false positive, the SSH
config-order bug, and UFW allow/deny validation all remain, written as real
troubleshooting/RCA content.

## 4. `.gitignore` additions

Added: `id_rsa*`, `id_ed25519*`, `*.ppk`, `.ansible/`, `ansible/*.retry`, `Thumbs.db`,
`desktop.ini`, `notes-local/`, `internal/`, `screenshots/unreviewed/`, `*.draft.md`
(on top of the pre-existing `.env`, `*.pem`, `*.key`, `*.log`, `*.tmp`, etc.).

## 5. README link check result

Every relative link in `README.md` (24 unique targets, including the two links fixed
to point at `docs/final-project-summary.md` instead of the removed `AGENT_PROGRESS.md`)
was checked against the filesystem. **All resolve.** No broken links.

## 6. Skills mapping evidence check result

`docs/skills-mapping.md` contains no citations to removed files. Its 22 evidence-path
references (scripts, configs, RCA reports, screenshot files) were checked against the
filesystem. **All resolve.**

## 7. Sensitive scan result

Searched all tracked files for: `BEGIN OPENSSH PRIVATE KEY`, `PRIVATE KEY`,
`password=`, `token=`, `api_key`, `secret=`, the personal email, the personal phone
number, `D:\DevSecOps`, `C:\Users`. Two files matched, both false positives — plain
references to the phrase "private key" as an SSH concept/file path
(`screenshots/phase-09/hardening-audit-summary.md`,
`troubleshooting/case-06-ansible-validation-failure.md`), no actual key material,
credentials, email, phone number, or local machine path found in any tracked file.

## 8. Remaining manual checks before making GitHub public

- Confirm no `git remote` currently points anywhere unexpected, and decide on repo
  visibility (private → public) deliberately, not by force-push or history rewrite.
- Skim `screenshots/` once more by eye for anything a text grep can't catch (e.g. a
  terminal prompt with a real hostname/username baked into a screenshot image, if any
  image evidence exists alongside the `.txt` captures).
- Confirm the GitHub repo description/topics don't themselves name a target company.
- Optional: squash-merge or otherwise summarize very old commits if their presence in
  `git log` (not the file tree) is a concern — out of scope for this pass, since history
  was intentionally not rewritten.

## 9. Note on git history

Per the operating rule for this cleanup, **git history was intentionally not
rewritten**. No `git filter-repo`, no `BFG`, no rebase, no force-push. Old commits may
still contain earlier versions of the removed files (`CLAUDE.md`,
`AGENT_PROGRESS.md`, etc.) — anyone who checks out an older commit or digs through
`git log -p` can still see them. Only the current `HEAD` tree has been cleaned.
