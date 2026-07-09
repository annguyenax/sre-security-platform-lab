#!/usr/bin/env python3
"""
check_prometheus_targets.py — Phase 7 data-level check for Prometheus.

Queries Prometheus's /api/v1/targets API directly by IP (no SSH needed - HTTP APIs
don't care what hostname was used to reach them, and the Windows host already has
direct network access to sre-node-2 over the host-only network, confirmed since
Phase 1). This proves the actual scrape data is healthy, not just that the process
is running.

Standard library only: urllib.request, json, sys. No external packages, no pip install.
Safe to re-run any number of times - read-only GET request.
"""

import json
import sys
import urllib.request

# Configurable: Prometheus's stable host-only IP (see architecture/network-plan.md).
# Not a hostname, on purpose - the Windows host does not resolve .lab names (see
# automation/phase-07-plan.md §2).
PROMETHEUS_URL = "http://192.168.56.12:9090"
TIMEOUT_SECONDS = 5

# The 4 scrape jobs this lab expects, per monitoring/phase-03-plan.md.
EXPECTED_JOBS = ["prometheus", "node_sre_node_1", "node_sre_node_2", "haproxy"]


def fetch_targets():
    """Fetch and parse Prometheus's targets API. Raises on any network/HTTP problem."""
    url = f"{PROMETHEUS_URL}/api/v1/targets"
    with urllib.request.urlopen(url, timeout=TIMEOUT_SECONDS) as response:
        return json.loads(response.read())


def main():
    print(f"=== check_prometheus_targets.py - querying {PROMETHEUS_URL} ===")
    try:
        data = fetch_targets()
    except Exception as exc:
        # Any network problem (timeout, connection refused, etc.) lands here. Fail
        # loudly with a clear message rather than a raw traceback, so this is usable
        # as an automation check, not just an interactive debugging tool.
        print(f"FAIL - could not reach Prometheus at {PROMETHEUS_URL}: {exc}")
        sys.exit(1)

    active_targets = data.get("data", {}).get("activeTargets", [])
    seen_jobs = {}
    for target in active_targets:
        job = target.get("labels", {}).get("job", "<unknown>")
        health = target.get("health", "<unknown>")
        seen_jobs[job] = health

    failures = 0
    for job in EXPECTED_JOBS:
        health = seen_jobs.get(job)
        if health == "up":
            print(f"PASS - job '{job}' is up")
        else:
            print(f"FAIL - job '{job}' is '{health}' (expected 'up')")
            failures += 1

    print()
    if failures == 0:
        print("ALL CHECKS PASSED")
        sys.exit(0)
    else:
        print(f"SOME CHECKS FAILED ({failures} job(s) not up)")
        sys.exit(1)


if __name__ == "__main__":
    main()
