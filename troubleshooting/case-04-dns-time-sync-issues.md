# Case 04 — DNS Resolution and Time Sync Issues

Status: **planned runbook — not yet reproduced.** Written during Phase 5A (planning),
before anything is deployed, following the same proactive-runbook approach as
`case-01-502-bad-gateway.md`, `case-02-prometheus-target-down.md`, and
`case-03-loki-alloy-log-pipeline-down.md`. Will be deliberately reproduced with real
evidence in Phase 5B. Nothing in this document is fabricated command output.

This case covers **five related but distinct symptoms** — a DNS name that doesn't
resolve, one that resolves to the wrong answer, a service that works by IP but not by
name, external (non-`.lab`) domains breaking due to a resolver forwarding loop, and a
clock that's drifted. Same triage discipline as every prior case: isolate which layer is
actually broken before changing anything.

```
Client resolver config → dnsmasq (sre-node-2) → correct A record → service by IP
        ①                        ②                      ③               ④

Node clock → chronyd → public NTP pool (over NAT) → agreed-upon time
     ①           ②                ③                        ④
```

---

## Symptom A: DNS name does not resolve

`dig sre-lb.lab` or `nslookup grafana.lab` returns `NXDOMAIN`, a timeout, or "server
can't find" — no answer at all.

### Likely root causes (in order I'd check them)

1. **`dnsmasq` isn't running** on `sre-node-2` — `systemctl status dnsmasq` shows
   inactive/failed.
2. **The querying node's resolver isn't pointed at `sre-node-2`** — e.g. `sre-node-1` is
   still asking its own default resolver (which knows nothing about `.lab`), not
   `192.168.56.12`.
3. **`dnsmasq` is bound to the wrong interface/address** — e.g. it silently failed to
   bind because `systemd-resolved`'s stub resolver already owns `127.0.0.53:53`, and
   `dnsmasq` wasn't explicitly configured to bind `192.168.56.12` instead (see
   `phase-05-dns-time-plan.md` §6).
4. **Typo in the zone/hosts file entry** for that specific name (the other 5 might work
   fine — an isolated single-name failure points here rather than at the whole service).

### Diagnostic commands (planned)

```bash
# 1. Is dnsmasq even running?
systemctl status dnsmasq --no-pager

# 2. What resolver is this node actually configured to use?
resolvectl status   # or: cat /etc/resolv.conf

# 3. Is dnsmasq listening where expected?
ss -tulnp | grep :53

# 4. Query dnsmasq DIRECTLY by IP, bypassing whatever resolver config the client has —
#    isolates "is dnsmasq answering at all" from "is this client even asking it"
dig @192.168.56.12 sre-lb.lab

# 5. Check dnsmasq's own logs for the specific name
journalctl -u dnsmasq --no-pager --since "10 min ago"
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| `dnsmasq` down | `sudo systemctl start dnsmasq` |
| Resolver not pointed at `sre-node-2` | Fix the `/etc/systemd/resolved.conf.d/` drop-in (or equivalent) to set `DNS=192.168.56.12`, `sudo systemctl restart systemd-resolved` |
| Wrong bind address | Set `dnsmasq`'s `listen-address` explicitly to `192.168.56.12` (not a wildcard), restart it |
| Typo in one record | Fix the specific entry in `dnsmasq`'s hosts file, restart/reload `dnsmasq` |

---

## Symptom B: DNS resolves to the wrong IP

A name resolves — no error — but to an IP that isn't the one defined in
`phase-05-dns-time-plan.md` §5.

### Likely root causes (in order I'd check them)

1. **`/etc/hosts` is shadowing the DNS answer.** Ubuntu's `nsswitch.conf` checks `files`
   (`/etc/hosts`) *before* `dns` by default. This lab already has `/etc/hosts` entries
   from Phase 1 (`sre-node-1`, `sre-node-2` — without the `.lab` suffix, so a direct
   collision on the exact `.lab` names is unlikely, but this is the first thing to check
   precisely because it's a real, pre-existing file in this lab, not a hypothetical).
2. **A stale record in `dnsmasq`'s own config** — e.g. an IP was reused/changed and the
   zone/hosts file wasn't updated to match.
3. **DNS caching** — `systemd-resolved`'s cache (or the client's own) still holding an
   old answer from before a record was corrected.

### Diagnostic commands (planned)

```bash
# 1. Check what /etc/hosts says for this exact name (rules out Root Cause 1 quickly)
grep -i lab /etc/hosts

# 2. Query dnsmasq directly, bypassing any local cache
dig @192.168.56.12 grafana.lab +noall +answer

# 3. Check nsswitch order (confirms whether /etc/hosts is even consulted first)
cat /etc/nsswitch.conf | grep hosts

# 4. Flush the local resolver cache and re-query
sudo resolvectl flush-caches
dig grafana.lab
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| `/etc/hosts` shadowing | Remove/correct the conflicting `/etc/hosts` entry, or rely on it deliberately if that's actually the intent (but then it's not really "using DNS") |
| Stale `dnsmasq` record | Correct the record, reload `dnsmasq` (`sudo systemctl reload dnsmasq` or restart) |
| Stale cache | `sudo resolvectl flush-caches`, re-query |

---

## Symptom C: Service reachable by IP but not by DNS name

`curl http://192.168.56.12:3000` works; `curl http://grafana.lab:3000` fails.

### Likely root causes (in order I'd check them)

1. **This is actually Symptom A or B**, just noticed via a failed `curl` instead of a
   failed `dig` — the fix is: run the Symptom A/B diagnostics first, don't assume this is
   an application-layer problem.
2. **The service itself only listens/binds correctly when addressed a certain way** —
   unlikely for plain HTTP services like Grafana/Prometheus/Loki (they don't usually care
   what hostname was used to reach them at the TCP level), but worth a direct `curl -v` to
   rule out a redirect or Host-header-based rejection.

### Diagnostic commands (planned)

```bash
# 1. Confirm DNS resolves correctly first (don't skip straight to the app layer)
dig grafana.lab +short

# 2. Compare behavior directly
curl -v http://192.168.56.12:3000/api/health
curl -v http://grafana.lab:3000/api/health
# Any difference in the two outputs (beyond the obvious address) points at the
# application/Host-header layer rather than DNS.
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| Really Symptom A/B | Follow that section's fix, not this one |
| App rejects the Host header / hostname | Check the specific service's config for any hostname allow-list (rare for this lab's simple defaults, but worth ruling out explicitly rather than assumed) |

---

## Symptom D: Time sync not active, or drift suspected

`chronyc tracking` shows "Not synchronised," a large offset, or `chronyd` isn't running
at all.

### Likely root causes (in order I'd check them)

1. **`chronyd` isn't running** — `systemctl status chronyd` inactive/failed.
2. **Outbound UDP 123 is blocked** — unlikely on this lab's NAT adapter (already proven to
   allow outbound HTTPS in Phase 1), but NTP uses a different port/protocol (UDP 123) that
   hasn't specifically been tested yet.
3. **The VM was suspended/powered off and hasn't resynced yet** — directly relevant given
   this lab's real history (Phase 4B found both VMs powered off); `chrony` should
   re-converge automatically after being back online, but "automatically" isn't
   instantaneous — check `chronyc tracking`'s offset rather than assuming it's already
   fixed just because the VM is running again.

### Diagnostic commands (planned)

```bash
# 1. Is chronyd running?
systemctl status chronyd --no-pager

# 2. What's the current sync state and offset?
chronyc tracking

# 3. Which NTP servers is it actually using, and are they reachable?
chronyc sources -v

# 4. Compare the two VMs' clocks directly against each other (not just against NTP)
date -u   # run on both nodes, compare output
```

### Fix (per root cause)

| Root cause | Fix |
|---|---|
| `chronyd` down | `sudo systemctl start chronyd` |
| UDP 123 blocked | Check NAT adapter / any firewall rules (none configured until Phase 9 hardening, so unlikely before then, but worth ruling out) |
| Recently resumed from suspend, still converging | `chronyc makestep` can force an immediate correction instead of chrony's normal gradual slew, if the offset is large and waiting isn't acceptable |

---

## Symptom E: External (non-`.lab`) domains stop resolving — resolver forwarding loop

`dig sre-lb.lab` and the other 5 `.lab` names resolve fine, but `dig ubuntu.com` (or
`github.com`, `apt.grafana.com`) times out, returns `SERVFAIL`, or hangs for an unusually
long time. `apt update`/`apt install` and external `curl`s start failing on both nodes at
the same time this starts happening.

This is a distinct symptom from Symptom A because **only the non-`.lab` half of DNS is
broken** — `dnsmasq` itself is up and correctly answering the names it owns directly; the
problem is specifically in how it forwards everything else upstream. See
`phase-05-dns-time-plan.md` §6a for the design intent this symptom violates.

### Likely root cause

**`dnsmasq`'s upstream `server=` directive points back at something that itself points
back at `dnsmasq`** — most likely `127.0.0.53` (`systemd-resolved`'s local stub on
`sre-node-2`), after `systemd-resolved` has *also* been reconfigured to use `dnsmasq`
(`192.168.56.12`) as its own DNS server. The result is a loop:
`systemd-resolved → dnsmasq → 127.0.0.53 (systemd-resolved) → dnsmasq → ...` — which either
times out slowly (looks like "DNS is just slow") or fails outright, depending on how each
resolver handles the repeated query.

This is the one root cause to check here, precisely because it's the specific mistake
`phase-05-dns-time-plan.md` §6a calls out as easy to make by accident (e.g. by assuming
"let systemd-resolved handle the upstream" without checking what systemd-resolved's own
upstream has been pointed at).

### Diagnostic commands (planned)

```bash
# 1. Confirm .lab names still work (isolates this as an upstream-only problem)
dig sre-lb.lab +short

# 2. Confirm external domains are the ones failing
dig ubuntu.com
curl -v https://ubuntu.com

# 3. Inspect dnsmasq's configured upstream — look for 127.0.0.53 or its own address
grep -n '^server=' /etc/dnsmasq.conf /etc/dnsmasq.d/*.conf 2>/dev/null

# 4. Inspect what systemd-resolved's own upstream is set to, on the same node
resolvectl status

# 5. Query dnsmasq's upstream resolver directly, bypassing dnsmasq, to confirm it
#    actually answers external names on its own
dig @8.8.8.8 ubuntu.com   # (or whichever address dnsmasq is meant to forward to)
```

### Fix

Point `dnsmasq`'s `server=` directive at a real external resolver that does **not** route
back through `dnsmasq` or `systemd-resolved`'s stub — e.g. a public resolver (`8.8.8.8`,
`1.1.1.1`) or the DNS address handed out over the NAT adapter, reachable independently of
the host-only network's resolver chain. Restart `dnsmasq` after the change, then re-run
the diagnostic commands above to confirm both `.lab` and external names resolve together.

---

## How this will be deliberately reproduced (Phase 5B, real evidence)

Simplest, most honest reproduction for each symptom, mirroring cases 01–03:
```bash
# Symptom A: stop dnsmasq, confirm dig fails, restart, confirm recovery
sudo systemctl stop dnsmasq
dig sre-lb.lab            # expect failure
sudo systemctl start dnsmasq
dig sre-lb.lab            # expect recovery

# Baseline check to run alongside Symptom A/E verification, every time — both halves
# of DNS must work together, not just the .lab half:
dig sre-lb.lab
dig grafana.lab
dig ubuntu.com
curl https://ubuntu.com

# Symptom D: stop chronyd, observe tracking state degrade over time, restart
sudo systemctl stop chronyd
chronyc tracking           # expect stale/last-known state, not live
sudo systemctl start chronyd
chronyc tracking           # expect re-sync
```
Evidence would be saved as `screenshots/phase-05/dns-resolution.txt` and
`time-sync-status.txt` (before/after), following the same never-fabricate rule as
cases 01–03 — this file will be updated with the real output and outcome once Phase 5B
actually runs this, not before.

## Interview talking point

"DNS and time sync are both 'invisible infrastructure' — nobody notices them until
they're wrong, and then everything built on top looks broken in confusing ways. My
approach is the same as every other troubleshooting case in this project: figure out
which specific layer failed before touching anything, because 'DNS is broken' and 'time
is wrong' produce symptoms that look like unrelated application failures if you don't
check the foundation first."
