#!/usr/bin/env bash
#
# check-dns-time.sh — Phase 5 verification: internal DNS (dnsmasq) + time sync (chrony).
#
# Why every dig runs INSIDE an SSH session: the Windows host's own DNS resolver was
# never pointed at dnsmasq (Phase 5 left that as an optional, undone convenience), so
# .lab names cannot be resolved directly from Windows. Every dig below runs on
# sre-node-1/sre-node-2, where .lab resolution actually works.
#
# Runs from the Windows host over SSH. Read-only: no sudo, no destructive commands.
# Safe to re-run any number of times.

set -u

NODE1="sre-node-1"
NODE2="sre-node-2"
SSH="ssh -o ConnectTimeout=5 -o BatchMode=yes"

# The 6 .lab records this lab defines (architecture/phase-05-dns-time-plan.md §5)
declare -A EXPECTED
EXPECTED["sre-node-1.lab"]="192.168.56.11"
EXPECTED["sre-node-2.lab"]="192.168.56.12"
EXPECTED["sre-lb.lab"]="192.168.56.11"
EXPECTED["prometheus.lab"]="192.168.56.12"
EXPECTED["grafana.lab"]="192.168.56.12"
EXPECTED["loki.lab"]="192.168.56.12"

FAILURES=0
pass() { echo "PASS - $1"; }
fail() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

echo "=== check-dns-time.sh - $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="

for NODE in "$NODE1" "$NODE2"; do
  echo
  echo "--- DNS resolution from $NODE ---"
  for NAME in "${!EXPECTED[@]}"; do
    EXPECTED_IP="${EXPECTED[$NAME]}"
    ACTUAL_IP=$($SSH "$NODE" "dig $NAME +short" 2>&1 | head -1)
    if [ "$ACTUAL_IP" = "$EXPECTED_IP" ]; then
      pass "$NODE: $NAME -> $ACTUAL_IP"
    else
      fail "$NODE: $NAME -> got '$ACTUAL_IP', expected '$EXPECTED_IP'"
    fi
  done

  # Why this check exists: proves dnsmasq's upstream forwarding still works (not just
  # that it answers .lab names) - see architecture/phase-05-dns-time-plan.md §6a.
  ACTUAL=$($SSH "$NODE" "dig ubuntu.com +short" 2>&1 | head -1)
  if [ -n "$ACTUAL" ]; then
    pass "$NODE: ubuntu.com resolves ($ACTUAL) - dnsmasq upstream forwarding OK"
  else
    fail "$NODE: ubuntu.com did not resolve"
  fi

  # Why this check exists: cross-host log/metric correlation (proven in Phase 4) only
  # means anything if both nodes' clocks agree - see architecture/phase-05-dns-time-plan.md §2.
  TRACKING=$($SSH "$NODE" "chronyc tracking" 2>&1)
  if echo "$TRACKING" | grep -q "Leap status.*Normal"; then
    pass "$NODE: chrony Leap status Normal"
  else
    fail "$NODE: chrony Leap status not Normal (or chronyd not reachable)"
    echo "$TRACKING"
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
