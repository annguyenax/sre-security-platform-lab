#!/usr/bin/env python3
"""
check_loki_query.py — Phase 7 data-level check for the logging pipeline (Alloy -> Loki).

Queries Loki's /loki/api/v1/query_range API directly by IP with a known-good query
(the same one proven to return real data in Phase 4B - see
screenshots/phase-04/loki-query-docker-logs.txt) and confirms at least one log line
comes back. This proves the whole pipeline is alive end-to-end - not just that the
Loki process is running, but that Alloy is still shipping real logs into it.

Standard library only: urllib.request, urllib.parse, json, sys. No external packages.
Safe to re-run any number of times - read-only GET request.
"""

import json
import sys
import urllib.parse
import urllib.request

# Configurable: Loki's stable host-only IP (see architecture/network-plan.md). Not a
# hostname, on purpose - see automation/phase-07-plan.md §2.
LOKI_URL = "http://192.168.56.12:3100"
TIMEOUT_SECONDS = 5

# A query proven to return real data in Phase 4B.
QUERY = '{compose_project="phase-02", service="lb"}'


def fetch_logs():
    """Fetch and parse a Loki query_range response. Raises on any network/HTTP problem."""
    params = urllib.parse.urlencode({
        "query": QUERY,
        "limit": "5",
        "since": "1h",
    })
    url = f"{LOKI_URL}/loki/api/v1/query_range?{params}"
    with urllib.request.urlopen(url, timeout=TIMEOUT_SECONDS) as response:
        return json.loads(response.read())


def main():
    print(f"=== check_loki_query.py - querying {LOKI_URL} ===")
    print(f"Query: {QUERY}")
    try:
        data = fetch_logs()
    except Exception as exc:
        print(f"FAIL - could not reach Loki at {LOKI_URL}: {exc}")
        sys.exit(1)

    streams = data.get("data", {}).get("result", [])
    total_lines = sum(len(s.get("values", [])) for s in streams)

    if total_lines > 0:
        print(f"PASS - Loki returned {total_lines} real log line(s) across {len(streams)} stream(s)")
        # Print one real sample line as evidence, not just a count.
        sample = streams[0]["values"][0][1]
        print(f"Sample line: {sample}")
        sys.exit(0)
    else:
        print("FAIL - Loki query returned zero log lines (pipeline may be down, or no recent traffic)")
        sys.exit(1)


if __name__ == "__main__":
    main()
