# Case 03 — Loki/Alloy Log Pipeline Down

Status: **Reproduced for real on 2026-07-09 (Phase 4B).** The Alloy-down scenario
(closest to Symptom A) was deliberately induced end-to-end with real evidence — see
"How this was actually reproduced" below for the real result, including one finding that
differs from the original plan. Symptoms B, C, and D were **not** separately broken this
session (the pipeline worked correctly throughout Phase 4B verification), so their
sections below remain planned runbooks, not yet reproduced — kept for the same reason
case-02's Symptom B stayed planned: no real failure of that kind occurred to capture
evidence from. Real evidence: `screenshots/phase-04/pipeline-down-test.txt`.

This case covers **four related but distinct symptoms** in the logging pipeline
(`container/journal → Alloy → Loki → Grafana`), since they have different root causes and
are easy to confuse with each other. Diagnosing which layer is actually broken is the
first step — same triage logic as case-01 and case-02: check dependencies in order,
don't guess.

```
Container/journal logs → Alloy (collects + labels) → Loki (stores) → Grafana (queries)
         ①                        ②                       ③              ④
```

---

## Symptom A: Alloy cannot reach Loki

Alloy is running and reading logs locally, but can't deliver them — its own logs show
push failures to Loki's endpoint.

### Likely root causes (in order I'd check them)

1. **Loki itself is down** — `systemctl status loki` shows inactive/failed on `sre-node-2`.
2. **Wrong Loki URL in Alloy's `loki.write` config** — typo'd IP/port, or still pointing
   at `localhost` on `sre-node-1`'s Alloy (which is wrong — `sre-node-1`'s Alloy must point
   at `192.168.56.12:3100`, not `localhost`, since Loki is on the other node).
3. **Network path blocked** — host-only network issue between `sre-node-1` and
   `sre-node-2` (unlikely given Phase 1 network is already verified, but worth ruling out
   with a plain `curl` before assuming it's Alloy's fault).
4. **Loki rejecting pushes** — e.g. hitting a configured ingestion limit (see
   `phase-04-plan.md` §7), visible in Loki's own logs as `429` rate-limit responses.

### Diagnostic commands (planned)

```bash
# 1. Is Loki even up?
curl -s http://192.168.56.12:3100/ready   # from sre-node-1, cross-host
systemctl status loki --no-pager          # on sre-node-2, locally

# 2. What does Alloy itself think is happening? (its own UI/API)
curl -s http://localhost:12345/-/ready
# Alloy's component graph will show the loki.write component's health/last error

# 3. Rule out a plain network problem, independent of Alloy/Loki entirely
curl -v http://192.168.56.12:3100/ready   # from sre-node-1 — connection refused vs timeout
                                            # vs a real HTTP response tells you which layer

# 4. Check Loki's own logs for rejected pushes (rate limiting, bad request, etc.)
journalctl -u loki --no-pager --since "10 min ago"
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Loki down | `sudo systemctl start loki` |
| Wrong URL in Alloy config | Correct `/etc/alloy/config.alloy`'s `loki.write` endpoint, `sudo systemctl restart alloy` |
| Network path blocked | Re-verify with the same `ping`/`curl` checks from Phase 1 — this would be a regression in already-proven infrastructure, worth escalating, not just patching around |
| Loki rejecting due to limits | Check `journalctl -u loki` for the exact rejection reason before touching limits — don't just raise them blindly |

---

## Symptom B: Loki is up but Grafana shows no logs

Loki itself answers `curl .../ready` fine, but Grafana's Explore view (or a dashboard log
panel) shows nothing.

### Likely root causes (in order I'd check them)

1. **Wrong datasource URL in Grafana** — should be `http://localhost:3100` (Loki and
   Grafana are on the same host, `sre-node-2` — no network hop needed, similar to the
   Prometheus datasource in Phase 3).
2. **No data actually reached Loki yet** — this is really Symptom A or C manifesting as a
   Grafana-level symptom; test Loki directly (bypass Grafana) before assuming Grafana is
   at fault.
3. **Wrong label selector in the query** — e.g. querying `{service="app1"}` when the real
   label value is `sre-app1` (container name) — a mismatch between what you assume the
   label value is and what Alloy actually set it to.
4. **Time range in Grafana excludes the log window** — a very mundane but common cause;
   worth checking before anything else if logs *did* exist at some point.

### Diagnostic commands (planned)

```bash
# 1. Confirm Loki is healthy
curl -s http://localhost:3100/ready

# 2. Query Loki DIRECTLY, bypassing Grafana entirely — isolates "is there data in Loki
#    at all" from "is Grafana asking Loki the right question"
curl -s -G http://localhost:3100/loki/api/v1/query_range \
  --data-urlencode 'query={node="sre-node-1"}' --data-urlencode 'limit=5'

# 3. List actual label values Loki has seen (confirms exact label spelling/values)
curl -s http://localhost:3100/loki/api/v1/label/service/values

# 4. Check Grafana's datasource health via its own API (same pattern as Phase 3's
#    Prometheus datasource check)
curl -s -u admin:admin http://localhost:3000/api/datasources/uid/<loki-uid>/health
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Wrong datasource URL | Correct to `http://localhost:3100` in Grafana |
| No data in Loki | Fix Symptom A or C first — Grafana can't show what was never delivered |
| Wrong label value assumed | Use `/loki/api/v1/label/<name>/values` to see real values, adjust the query |
| Time range issue | Widen the time range in Grafana Explore before assuming anything is broken |

---

## Symptom C: Docker container logs not collected

Journal logs show up fine, but `sre-lb`/`sre-app1`/`sre-app2` logs never appear in Loki.

### Likely root causes (in order I'd check them)

1. **Alloy's container doesn't have the Docker socket mounted** — `/var/run/docker.sock`
   missing from its `docker-compose.yml`, so Alloy's `discovery.docker` component can't
   see any containers at all.
2. **Permission denied reading the socket** — the Alloy container's user can't access
   `docker.sock` (ownership/group mismatch).
3. **Wrong relabeling rules** — Alloy discovers the containers fine, but the relabel rules
   that set `compose_project`/`service` are misconfigured, so the logs get dropped or
   mislabeled rather than truly "not collected."
4. **The containers' log driver isn't `json-file`** — if a future change altered
   `docker/docker-compose.yml`'s logging driver (e.g. to `none` or a remote driver),
   Alloy's Docker log reading would have nothing to read regardless of socket access.

### Diagnostic commands (planned)

```bash
# 1. Confirm the socket is actually mounted into Alloy's container
docker inspect sre-alloy --format '{{ range .Mounts }}{{ .Source }} -> {{ .Destination }}{{ "\n" }}{{ end }}'

# 2. Check Alloy's own logs for docker discovery errors (permission denied, etc.)
docker logs sre-alloy --tail 50

# 3. Confirm Docker itself still has logs for these containers (independent of Alloy)
docker logs sre-lb --tail 5

# 4. Confirm the containers' logging driver hasn't changed
docker inspect sre-lb --format '{{ .HostConfig.LogConfig.Type }}'
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Socket not mounted | Add `/var/run/docker.sock:/var/run/docker.sock:ro` to the Alloy service in `docker-compose.yml`, `docker compose up -d` |
| Permission denied | Adjust the mount/group so Alloy's process can read the socket (exact fix depends on the real error seen in Phase 4B — not guessed here) |
| Bad relabel rules | Fix `config.alloy`'s `discovery.relabel` block, restart Alloy |
| Log driver changed | Revert `docker/docker-compose.yml` back to `json-file` (or whatever is standard) for the affected service |

---

## Symptom D: Too many labels / bad labels causing noisy queries

Loki/Grafana technically works, but queries are slow, label dropdowns are cluttered with
huge lists of values, or Loki logs show cardinality warnings.

### Likely root causes (in order I'd check them)

1. **A high-cardinality field was accidentally turned into a label** — e.g. container ID,
   client IP, or request ID ended up as a label instead of staying in the log line body
   (see `phase-04-plan.md` §6 for the intended label set — this symptom is what happens
   when that plan isn't followed).
2. **Dynamic values inside relabeling rules** — a relabel rule that copies something
   inherently variable (like a Docker container's ephemeral ID) into a label.
3. **Too many distinct `job`/`service` values over time** — e.g. if labels aren't reused
   consistently across container recreations, each recreation looks like a "new" series.

### Diagnostic commands (planned)

```bash
# 1. See how many distinct values a suspect label actually has
curl -s http://localhost:3100/loki/api/v1/label/<suspect-label>/values | python3 -m json.tool

# 2. Check Loki's own logs for cardinality/limit warnings
journalctl -u loki --no-pager | grep -i -E 'cardinality|too many|limit'
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| High-cardinality label | Remove it from the label set in `config.alloy`'s relabel rules; keep that data in the log line text instead, searchable with `\|= "..."` |
| Bad relabel rule | Rewrite the rule to use a stable field (e.g. Compose's `service` label, not the container ID) |
| Inconsistent labeling across recreations | Ensure relabel rules derive labels from **stable** Docker Compose metadata (`com.docker.compose.service`), not anything container-instance-specific |

---

## How this was actually reproduced (Phase 4B, real evidence)

```bash
# 1. Stop Alloy on sre-node-1 (Docker container) — lb/app1/app2 untouched
docker compose -f ~/sre-lab/phase-04/docker-compose.yml stop alloy

# 2. Generate a real request through HAProxy WHILE Alloy is down
curl -s http://localhost/ | grep -i hostname

# 3. Query Loki for sre-node-1's lb logs — the request from step 2 is ABSENT
curl -s -G http://192.168.56.12:3100/loki/api/v1/query_range \
  --data-urlencode 'query={compose_project="phase-02", service="lb"}' \
  --data-urlencode 'since=2m' --data-urlencode 'limit=10'

# 4. Restart Alloy
docker compose -f ~/sre-lab/phase-04/docker-compose.yml start alloy

# 5. Generate another real request, then re-query Loki
curl -s http://localhost/ | grep -i hostname
curl -s -G http://192.168.56.12:3100/loki/api/v1/query_range \
  --data-urlencode 'query={compose_project="phase-02", service="lb"}' \
  --data-urlencode 'since=3m' --data-urlencode 'limit=15'
```

**Real result** (full output in `screenshots/phase-04/pipeline-down-test.txt`):

- **Step 2's request (HAProxy log line at `03:15:40.012`, backend `app1`) was confirmed
  written by HAProxy itself** (`docker logs sre-lb` showed it immediately — proving the
  request really happened and was logged locally, independent of Alloy).
- **Step 3's query (while Alloy was still down) did NOT return that line** — the newest
  entry Loki had for `sre-node-1`'s `lb` service was from *before* Alloy was stopped.
  This confirms the pipeline gap: Alloy down → no new logs reach Loki, exactly as
  predicted.
- Phase 2 (`sre-lb`/`sre-app1`/`sre-app2`) was completely unaffected throughout — the
  outage was isolated to Alloy's own container, confirmed via `docker compose ps`.
- **Step 5's re-query (after restarting Alloy) DID return the `03:15:40.012` line that
  was missing in step 3** — a real finding that differs from the original plan's
  assumption. The plan expected a permanent gap for logs generated during the outage;
  what actually happened is that Alloy's Docker log source re-reads Docker's retained
  log file from the beginning of what's currently available when it (re)starts, not just
  new lines going forward — so the missed line was recovered retroactively, not lost.
  This is **not guaranteed to generalize** (e.g., if Docker's own log file had rotated or
  been truncated during the outage window, that older data could still be genuinely
  lost) — it's reported here as the specific, real behavior observed in this test, not
  a general guarantee about Alloy's Docker source.

### Additional interview talking point — the real finding

"I planned for a permanent gap when Alloy goes down, but when I actually tested it, the
missed log line came back once Alloy restarted — because it re-reads Docker's retained
log file on startup rather than only picking up new lines. That's a better outcome than
I assumed, but I was careful not to overclaim it: it depends on Docker not having rotated
or truncated that log file during the outage, which I didn't separately test. I'd rather
report the specific, real behavior I observed than generalize past what I actually
verified."

## Interview talking point

"Logging pipelines have more moving parts than the load balancer or the metrics pipeline —
there's a collector (Alloy), a store (Loki), and a viewer (Grafana), each of which can be
the broken layer, and 'no logs showing up' looks identical from the outside no matter
which one failed. So before I even change anything, I check each layer in dependency
order — is Loki itself healthy, independent of Grafana; did Alloy actually deliver
anything, independent of Loki being healthy; is the container even producing logs at all,
independent of Alloy. That's the same triage discipline as the HAProxy 502/503 case and
the Prometheus target-down case, just with one more hop in the chain."
