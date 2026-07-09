#!/usr/bin/env bash
#
# health-check.sh — Phase 7 top-level health check for the SRE lab.
#
# What this does: re-runs the same manual verification commands used by hand in
# Phases 2-5, over SSH, and prints one PASS/FAIL line per check. Exits 0 if everything
# passed, non-zero if anything failed.
#
# Runs from the Windows host (Git Bash), using the SSH aliases already set up in
# ~/.ssh/config since Phase 2B. Read-only: no sudo, no destructive commands. Safe to
# re-run any number of times.

set -u  # treat unset variables as errors - catches typos in this script itself

# --- Configuration: SSH aliases (edit here if ~/.ssh/config ever changes) ---
NODE1="sre-node-1"
NODE2="sre-node-2"

# --- SSH flags used on every remote call ---
# ConnectTimeout=5 : fail fast instead of hanging if a node is unreachable.
# BatchMode=yes    : never sit at an interactive password/host-key prompt - a hang
#                    ConnectTimeout alone would not catch, since the TCP connection
#                    itself would already have succeeded.
# Deliberately NOT using the generic `timeout` command here - it can behave
# inconsistently on Windows/Git Bash (see troubleshooting/case-05-automation-script-failure.md).
SSH="ssh -o ConnectTimeout=5 -o BatchMode=yes"

FAILURES=0

pass() { echo "PASS - $1"; }
fail() { echo "FAIL - $1"; FAILURES=$((FAILURES + 1)); }

echo "=== health-check.sh - $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="

# --- Phase 2: HAProxy + app1 + app2 on sre-node-1 ---
# Why this check exists: Phase 2's whole point was proving HAProxy load-balances
# across two real backends. Checking container state alone isn't enough - we also
# confirm it's actually answering traffic.
echo
echo "--- Phase 2: Docker app + HAProxy ---"
OUTPUT=$($SSH "$NODE1" "cd ~/sre-lab/phase-02 && docker compose ps" 2>&1)
UP_COUNT=$(echo "$OUTPUT" | grep -cE "sre-(lb|app1|app2).*Up")
if [ "$UP_COUNT" -eq 3 ]; then
  pass "Phase 2: sre-lb, sre-app1, sre-app2 all Up"
else
  fail "Phase 2: not all of sre-lb/sre-app1/sre-app2 are Up ($UP_COUNT of 3)"
  echo "$OUTPUT"
fi

OUTPUT=$($SSH "$NODE1" "curl -s --max-time 5 http://localhost/" 2>&1)
# NOTE: this pattern is deliberately anchored and case-sensitive ("^Hostname:", not a
# bare case-insensitive "hostname"). An earlier version used `grep -qi "hostname"`,
# which produced a real false PASS: when the SSH call itself failed (e.g. a broken
# alias), SSH's own error message - "ssh: Could not resolve hostname ..." - also
# contains the word "hostname" and matched. Anchoring to the start of a line with a
# capital H matches only traefik/whoami's real "Hostname: <id>" response line, not an
# SSH error message. Found and fixed during Phase 7B's own deliberate failure testing -
# see troubleshooting/case-05-automation-script-failure.md Symptom F.
if echo "$OUTPUT" | grep -q "^Hostname:"; then
  pass "Phase 2: HAProxy serving real traffic (curl http://localhost/)"
else
  fail "Phase 2: HAProxy did not return an expected response"
  echo "$OUTPUT"
fi

# --- Phase 3: Prometheus + Grafana + node_exporter ---
# Why: confirms the native-systemd services from Phase 3B are still active, and that
# the Docker-based node_exporter on sre-node-1 is still Up.
echo
echo "--- Phase 3: Prometheus + Grafana + node_exporter ---"
OUTPUT=$($SSH "$NODE2" "systemctl is-active prometheus grafana-server prometheus-node-exporter" 2>&1)
ACTIVE_COUNT=$(echo "$OUTPUT" | grep -c "^active$")
if [ "$ACTIVE_COUNT" -eq 3 ]; then
  pass "Phase 3: prometheus, grafana-server, prometheus-node-exporter all active on $NODE2"
else
  fail "Phase 3: one or more of prometheus/grafana-server/prometheus-node-exporter is not active"
  echo "$OUTPUT"
fi

OUTPUT=$($SSH "$NODE1" "cd ~/sre-lab/phase-03 && docker compose ps" 2>&1)
if echo "$OUTPUT" | grep -qE "sre-node-exporter.*Up"; then
  pass "Phase 3: node_exporter container Up on $NODE1"
else
  fail "Phase 3: node_exporter container not Up on $NODE1"
  echo "$OUTPUT"
fi

# --- Phase 4: Loki + Grafana Alloy ---
# Why: confirms the logging pipeline's two halves (native Loki+Alloy on sre-node-2,
# Dockerized Alloy on sre-node-1) are both still running.
echo
echo "--- Phase 4: Loki + Grafana Alloy ---"
OUTPUT=$($SSH "$NODE2" "systemctl is-active loki alloy" 2>&1)
ACTIVE_COUNT=$(echo "$OUTPUT" | grep -c "^active$")
if [ "$ACTIVE_COUNT" -eq 2 ]; then
  pass "Phase 4: loki, alloy both active on $NODE2"
else
  fail "Phase 4: loki and/or alloy not active on $NODE2"
  echo "$OUTPUT"
fi

OUTPUT=$($SSH "$NODE1" "cd ~/sre-lab/phase-04 && docker compose ps" 2>&1)
if echo "$OUTPUT" | grep -qE "sre-alloy.*Up"; then
  pass "Phase 4: sre-alloy container Up on $NODE1"
else
  fail "Phase 4: sre-alloy container not Up on $NODE1"
  echo "$OUTPUT"
fi

# --- Phase 5: dnsmasq + chrony ---
# Why: confirms the DNS/time-sync foundation is still up on both nodes - a silent
# failure here would make .lab hostname checks (check-dns-time.sh) fail for a
# different reason than the service they're nominally testing (see case-05 Symptom C).
echo
echo "--- Phase 5: DNS (dnsmasq) + time sync (chrony) ---"
OUTPUT=$($SSH "$NODE2" "systemctl is-active dnsmasq chrony" 2>&1)
ACTIVE_COUNT=$(echo "$OUTPUT" | grep -c "^active$")
if [ "$ACTIVE_COUNT" -eq 2 ]; then
  pass "Phase 5: dnsmasq, chrony both active on $NODE2"
else
  fail "Phase 5: dnsmasq and/or chrony not active on $NODE2"
  echo "$OUTPUT"
fi

OUTPUT=$($SSH "$NODE1" "systemctl is-active chrony" 2>&1)
if [ "$OUTPUT" = "active" ]; then
  pass "Phase 5: chrony active on $NODE1"
else
  fail "Phase 5: chrony not active on $NODE1"
  echo "$OUTPUT"
fi

# --- Summary ---
echo
echo "=== Summary: $FAILURES check(s) failed ==="
if [ "$FAILURES" -eq 0 ]; then
  echo "ALL CHECKS PASSED"
  exit 0
else
  echo "SOME CHECKS FAILED"
  exit 1
fi
