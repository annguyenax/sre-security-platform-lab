#!/usr/bin/env python3
"""
generate_status_report.py — Phase 7 optional script.

Runs the two Python data-level checks (Prometheus targets, Loki query) and writes one
timestamped Markdown status report. Deliberately does NOT shell out to the Bash
scripts (that would need `subprocess`, outside this project's stated Phase 7 Python
module list) - the Bash scripts' own output is already saved as its own separate
evidence file (health-check-output.txt, dns-time-check.txt) by collect-evidence.sh, so
this report focuses on the two checks that are natively Python already.

Standard library only: sys, pathlib, datetime - plus re-using
check_prometheus_targets.py and check_loki_query.py's own functions directly (which
themselves only use urllib.request/json). No external packages, no subprocess.
Safe to re-run any number of times.
"""

import sys
from datetime import datetime, timezone
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

import check_prometheus_targets as prom_check  # noqa: E402
import check_loki_query as loki_check  # noqa: E402

REPO_ROOT = SCRIPT_DIR.parent.parent
EVIDENCE_DIR = REPO_ROOT / "screenshots" / "phase-07"


def main():
    EVIDENCE_DIR.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    lines = ["# SRE Lab Status Report", "", f"Generated: {timestamp}", ""]
    overall_ok = True

    # --- Prometheus targets (Phase 3) ---
    lines.append("## Phase 3 - Prometheus targets")
    lines.append("")
    try:
        data = prom_check.fetch_targets()
        active_targets = data.get("data", {}).get("activeTargets", [])
        seen_jobs = {
            t.get("labels", {}).get("job"): t.get("health") for t in active_targets
        }
        for job in prom_check.EXPECTED_JOBS:
            health = seen_jobs.get(job)
            status = "PASS" if health == "up" else "FAIL"
            if health != "up":
                overall_ok = False
            lines.append(f"- **{status}** - job `{job}`: `{health}`")
    except Exception as exc:
        overall_ok = False
        lines.append(f"- **FAIL** - could not reach Prometheus: {exc}")
    lines.append("")

    # --- Loki query (Phase 4) ---
    lines.append("## Phase 4 - Loki query (logging pipeline)")
    lines.append("")
    try:
        data = loki_check.fetch_logs()
        streams = data.get("data", {}).get("result", [])
        total_lines = sum(len(s.get("values", [])) for s in streams)
        if total_lines > 0:
            lines.append(
                f"- **PASS** - {total_lines} real log line(s) returned across "
                f"{len(streams)} stream(s)"
            )
        else:
            overall_ok = False
            lines.append("- **FAIL** - query returned zero log lines")
    except Exception as exc:
        overall_ok = False
        lines.append(f"- **FAIL** - could not reach Loki: {exc}")
    lines.append("")

    lines.append(f"## Overall: {'ALL PASS' if overall_ok else 'SOME FAILURES'}")
    lines.append("")
    lines.append(
        "Note: Phase 2/Docker-stack/DNS/time-sync checks (Bash scripts) are saved as "
        "their own separate evidence files (`health-check-output.txt`, "
        "`dns-time-check.txt`) - not duplicated here, to keep this script limited to "
        "the same standard-library modules used elsewhere in Phase 7 (no `subprocess`)."
    )

    report_path = EVIDENCE_DIR / "generated-status-report.md"
    report_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"Status report written to: {report_path}")
    sys.exit(0 if overall_ok else 1)


if __name__ == "__main__":
    main()
