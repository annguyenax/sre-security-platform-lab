#!/usr/bin/env bash
#
# check-docker-stack.sh — focused check of sre-node-1's three Docker Compose projects
# (Phase 2 HAProxy/app, Phase 3 node_exporter, Phase 4 Alloy). Narrower and faster than
# health-check.sh when only the Docker side needs re-verifying.
#
# Runs from the Windows host over SSH. Read-only: no sudo, no destructive commands.
# Safe to re-run any number of times.

set -u

NODE1="sre-node-1"
SSH="ssh -o ConnectTimeout=5 -o BatchMode=yes"

FAILURES=0
pass() { echo "PASS - $1"; }
fail() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

echo "=== check-docker-stack.sh - $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="

# Why check all 3 projects here even though health-check.sh already checks parts of
# this: this script prints the FULL docker compose ps table for each project, useful
# when you specifically need to see container uptime/ports, not just a PASS/FAIL line.
for PROJECT in phase-02 phase-03 phase-04; do
  echo
  echo "--- ~/sre-lab/$PROJECT ---"
  OUTPUT=$($SSH "$NODE1" "cd ~/sre-lab/$PROJECT && docker compose ps" 2>&1)
  echo "$OUTPUT"

  TOTAL=$(echo "$OUTPUT" | tail -n +2 | grep -c .)
  UP=$(echo "$OUTPUT" | grep -c "Up")

  if [ "$TOTAL" -gt 0 ] && [ "$UP" -eq "$TOTAL" ]; then
    pass "$PROJECT: all $TOTAL container(s) Up"
  else
    fail "$PROJECT: $UP of $TOTAL container(s) Up"
  fi
done

echo
echo "=== Summary: $FAILURES check(s) failed ==="
if [ "$FAILURES" -eq 0 ]; then
  echo "ALL CHECKS PASSED"
  exit 0
else
  echo "SOME CHECKS FAILED"
  exit 1
fi
