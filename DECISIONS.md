# Decisions Log

Architecture and tooling decisions with rationale. Add a new entry whenever a non-obvious
choice is made (e.g., "why HAProxy over Nginx", "why Loki over ELK"). Do not log routine
implementation details — only decisions with tradeoffs.

Format:

```
## YYYY-MM-DD — Decision title
**Options considered:**
**Decision:**
**Why:**
**Revisit if:**
```

---

## 2026-07-07 — Repo bootstrap approach

**Options considered:** Build everything in one pass vs. phase-by-phase with explicit
memory files.

**Decision:** Phase-by-phase, with dedicated project memory files (this file,
AGENT_PROGRESS.md, PROJECT_BRIEF.md, TODO.md, INTERVIEW_NOTES.md) maintained continuously.

**Why:** Keeps the project interview-explainable at every step, avoids over-engineering,
and produces a verifiable trail of what was actually built vs. planned.

**Revisit if:** The phase boundaries turn out to be too coarse or too fine once VM/network
design (Phase 1) is underway.
