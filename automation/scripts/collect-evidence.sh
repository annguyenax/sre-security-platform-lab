#!/usr/bin/env bash
#
# collect-evidence.sh — runs every Phase 7 check and saves real output under
# screenshots/phase-07/, replacing a manual multi-command evidence-collection pass
# like the ones done by hand in Phases 1-5.
#
# Run from anywhere - this script locates the repo root relative to its own path.
# Read-only: no sudo, no destructive commands. Safe to re-run any number of times
# (each run overwrites the previous evidence files with fresh, current output).

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
EVIDENCE_DIR="$REPO_ROOT/screenshots/phase-07"
mkdir -p "$EVIDENCE_DIR"

# Prefer python3 if present, otherwise fall back to python (both are the same
# standard-library-only scripts either way).
PYTHON="python3"
command -v python3 >/dev/null 2>&1 || PYTHON="python"

echo "=== collect-evidence.sh - $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="
echo "Evidence directory: $EVIDENCE_DIR"
echo "Using Python: $PYTHON ($($PYTHON --version 2>&1))"

echo
echo "--- Running health-check.sh ---"
bash "$SCRIPT_DIR/health-check.sh" | tee "$EVIDENCE_DIR/health-check-output.txt"

echo
echo "--- Running check-dns-time.sh ---"
bash "$SCRIPT_DIR/check-dns-time.sh" | tee "$EVIDENCE_DIR/dns-time-check.txt"

echo
echo "--- Running check_prometheus_targets.py ---"
"$PYTHON" "$SCRIPT_DIR/check_prometheus_targets.py" | tee "$EVIDENCE_DIR/prometheus-target-check.txt"

echo
echo "--- Running check_loki_query.py ---"
"$PYTHON" "$SCRIPT_DIR/check_loki_query.py" | tee "$EVIDENCE_DIR/loki-query-check.txt"

echo
echo "--- Running generate_status_report.py ---"
"$PYTHON" "$SCRIPT_DIR/generate_status_report.py"

echo
echo "Evidence collection complete: $EVIDENCE_DIR"
