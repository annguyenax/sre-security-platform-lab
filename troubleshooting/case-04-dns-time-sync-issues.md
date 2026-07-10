# Case 04 — DNS Resolution and Time Sync Issues

Status: **Reproduced for real on 2026-07-09 (Phase 5B).** Symptom A (DNS down) and
Symptom D (time sync down) were both deliberately induced and confirmed end-to-end with
real evidence — see "How this was actually reproduced" below, including two real findings
that correct assumptions made during planning. Symptoms B, C, and E were **not**
separately broken this session (real verification found DNS and forwarding working
correctly throughout), so their sections remain planned runbooks, not yet reproduced —
same reasoning as case-02/case-03's untested symptoms. Real evidence:
`screenshots/phase-05/dns-down-test.txt` and `time-sync-down-test.txt`.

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

## How this was actually reproduced (Phase 5B, real evidence)

`systemctl stop`/`start` require `sudo`, which is never run through remote automation
in this project — all four commands (`dnsmasq` stop/start, `chrony` stop/start) were run
manually, directly on `sre-node-2`, and the before/during/after state was verified
independently via SSH (no `sudo`, read-only checks only).

### DNS-down (Symptom A) — real result

```bash
# Run manually on sre-node-2 (sudo-gated):
sudo systemctl stop dnsmasq

# Verified afterward via SSH (read-only, no sudo):
dig sre-lb.lab            # from sre-node-1
dig ubuntu.com             # from sre-node-1
```

**Real result** (`screenshots/phase-05/dns-down-test.txt`):
- `sre-lb.lab` → `NXDOMAIN`, exactly as predicted — nothing else knows about `.lab`.
- `curl http://sre-lb.lab/` → `curl: (6) Could not resolve host: sre-lb.lab`.
- **`ubuntu.com` kept resolving correctly the whole time `dnsmasq` was down** — a real
  finding that differs from the original assumption that all resolution would break
  together. Root cause, confirmed by directly querying `192.168.77.2` (the VMware NAT
  gateway's DNS proxy): `systemd-resolved` keeps `ens33`'s **per-link** DNS server
  (`192.168.77.2`, assigned by DHCP over NAT) active as a parallel resolver alongside the
  **global** `DNS=192.168.56.12` setting — it is not merely a stale cache. When the global
  resolver (`dnsmasq`) stops answering, `systemd-resolved` falls back to the per-link
  resolver, which correctly knows `ubuntu.com` (real public domain) but correctly returns
  `NXDOMAIN` for `sre-lb.lab` (not a real public domain). Verified directly:
  `dig @192.168.77.2 ubuntu.com` → real answer; `dig @192.168.77.2 sre-lb.lab` →
  `NXDOMAIN`. This means the initial assumption in this file ("DNS is just slow/broken"
  is Symptom E) needs a caveat: a `dnsmasq` outage on this lab is **less disruptive** than
  planned for external domains specifically, because of this pre-existing per-link
  fallback — but `.lab` names still fail immediately and correctly, which is what actually
  matters for detecting the outage.
- After `sudo systemctl start dnsmasq` (run manually) and re-verification: `sre-lb.lab`
  resolved correctly again on both nodes, `curl http://sre-lb.lab/` succeeded, and
  `ubuntu.com` continued to work throughout — full recovery confirmed.

### Time-sync-down (Symptom D) — real result

```bash
# Run manually on sre-node-2 (sudo-gated):
sudo systemctl stop chrony

# Verified afterward via SSH (read-only, no sudo):
chronyc tracking
chronyc sources -v
```

**Real result** (`screenshots/phase-05/time-sync-down-test.txt`):
- `chronyc tracking` did **not** show a "stale/last-known" state as originally assumed —
  it returned `506 Cannot talk to daemon`, since `chronyd` itself wasn't running to answer
  the control-socket query at all. This is actually a clearer, more direct failure signal
  than "stale data" would have been — a real correction to this file's original
  assumption, worth noting rather than silently fixing.
- `sre-node-1`'s `chrony` was completely unaffected throughout (`systemctl is-active` →
  `active`, `chronyc tracking` showing live, normal sync) — confirming the outage was
  correctly isolated to `sre-node-2` alone, not lab-wide.
- After `sudo systemctl start chrony` (run manually): `chronyc tracking` showed `Leap status:
  Normal` again and `chronyc sources -v` showed real NTP sources being re-contacted
  (reachability register climbing back up) — full recovery confirmed.

### Final sanity check

After both reproductions, a full health check confirmed: Phase 2
(`sre-lb`/`sre-app1`/`sre-app2`, round-robin still alternating correctly), Phase 3
(all 4 Prometheus scrape targets `up`), Phase 4 (`loki`/`alloy` both nodes `active`), and
Phase 5 (`dnsmasq`/`chrony` both `active`, all 6 `.lab` names + `ubuntu.com` resolving)
were all healthy together — see `screenshots/phase-05/final-health-check-phase05.txt`.

### Additional interview talking point — the real finding

"I assumed stopping dnsmasq would break all DNS resolution together. It didn't —
external domains kept resolving because systemd-resolved was still using the NAT
adapter's own per-link DNS server as a parallel resolver, independent of the global
dnsmasq setting. I confirmed that by querying that per-link resolver directly rather than
guessing, and it changed my read of the failure mode: the outage was still real and still
detectable (`.lab` names failed immediately), just less disruptive to external traffic
than I'd planned for. I'd rather report that nuance accurately than claim the simpler
story I originally wrote down."

## Interview talking point

"DNS and time sync are both 'invisible infrastructure' — nobody notices them until
they're wrong, and then everything built on top looks broken in confusing ways. My
approach is the same as every other troubleshooting case in this project: figure out
which specific layer failed before touching anything, because 'DNS is broken' and 'time
is wrong' produce symptoms that look like unrelated application failures if you don't
check the foundation first."
