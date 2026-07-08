# Phase 2B — Commands Actually Run

Status: **executed for real on 2026-07-08**, from the Windows host, via SSH to
`sre-node-1` (SSH alias, key-based auth — see `~/.ssh/config` on the Windows host, not
committed to this repo). This document records what actually ran, in order — it is not a
re-statement of the Phase 2A plan (`docker/phase-02-plan.md`), which was written before
anything existed.

## 0. Access setup (one-time, done with the user)

SSH key-based auth was configured for automation use. Password authentication was not
used by the agent. Sudo still requires an interactive password, so sudo-only actions were
performed manually by the user.

```
ssh-keygen -t ed25519 -f ~/.ssh/sre_lab_ed25519 -N "" -C "sre-lab-windows-host"
# public key appended to ~/.ssh/authorized_keys on sre-node-1 and sre-node-2 by the user
```

`~/.ssh/config` on the Windows host defines aliases `sre-node-1` → `192.168.56.11` and
`sre-node-2` → `192.168.56.12`, both using this key.

## 1. Verify SSH access

```bash
ssh -o BatchMode=yes -o ConnectTimeout=8 sre-node-1 "hostname; whoami; ip a | grep 192.168.56"
```
Real output: `sre-node-1` / `sre` / `inet 192.168.56.11/24 ... ens34`.

## 2. Confirm Docker install (done manually by the user, sudo required)

Docker was installed manually by the user, not by the agent, because `sudo` on
`sre-node-1` requires an interactive password. The agent did not run the installation
command and does not know the exact install steps the user used — an earlier attempt at
`sudo apt install -y docker.io docker-compose-plugin` had failed with "Unable to locate
package docker-compose-plugin", so the actual working install path differed from that and
isn't restated here to avoid implying a command succeeded that wasn't verified.

What was independently verified from the agent side, after the user confirmed the install
was done:

```bash
ssh sre-node-1 "docker --version; docker compose version; groups; docker ps"
```
Real output confirmed:
- `Docker version 29.6.1, build 8900f1d`
- `Docker Compose version v5.3.1`
- `sre` is in the `docker` group (`sre adm cdrom sudo dip plugdev lxd docker`)
- `docker ps` runs without `sudo`

## 3. Deploy path change (user-directed correction)

Original plan (`docker/phase-02-plan.md`) suggested `/opt/sre-lab/phase-02/`, which needs
`sudo` to create. Since `sudo` requires an interactive password the agent won't handle,
the user redirected to **`~/sre-lab/phase-02/`** instead (no `sudo` needed, `sre` already
owns their own home directory). The user created it manually:

```bash
ssh sre-node-1 "mkdir -p ~/sre-lab/phase-02/haproxy"
```

## 4. Copy config files from the Git repo to sre-node-1

```bash
scp docker/docker-compose.yml       sre-node-1:~/sre-lab/phase-02/docker-compose.yml
scp docker/haproxy/haproxy.cfg      sre-node-1:~/sre-lab/phase-02/haproxy/haproxy.cfg
```
The files under `docker/` in this repo are the source of truth; the copies on
`sre-node-1` are the deployed artifact, kept identical.

## 5. Deploy

```bash
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose up -d"
```
Real result: pulled `haproxy:2.8-alpine` and `traefik/whoami`, created network
`phase-02_sre-edge`, created and started containers `sre-app1`, `sre-app2`, `sre-lb`.

## 6. Verification commands actually run (evidence in `screenshots/phase-02/`)

```bash
# Versions
ssh sre-node-1 "docker --version"
ssh sre-node-1 "docker compose version"
# → docker-version.txt

# Container status
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps"
# → compose-ps.txt

# HAProxy's own startup logs
ssh sre-node-1 "docker logs sre-lb --tail 50"
# → haproxy-logs.txt

# Round-robin proof (repeated curl, expect alternating Hostname)
ssh sre-node-1 "for i in \$(seq 1 6); do curl -s http://localhost/ | grep -i hostname; done"
# → curl-roundrobin.txt (real result: alternated ce21af5d0be5 / be766bcf374a, 3/3)

# HAProxy stats page (CSV)
ssh sre-node-1 "curl -s 'http://localhost:8404/stats;csv'"
# → haproxy-stats.txt (real result: both app1 and app2 rows show status UP)

# Listening ports
ssh sre-node-1 "ss -tulnp | grep -E ':80|:8404'"
# → ss-tulnp-phase2.txt (real result: 0.0.0.0:80, 0.0.0.0:8404, and IPv6 equivalents,
#   LISTEN; Process column empty since no sudo — same known limitation as Phase 1)

# Cross-host reachability (from the Windows host AND from sre-node-2)
curl -s http://192.168.56.11/
ssh sre-node-2 "curl -s http://192.168.56.11/"
# → cross-host-curl.txt (real result: both succeeded, each got a different backend
#   Hostname, confirming the LB is reachable over the lab network, not just localhost)

# Failover test
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose stop app2"
ssh sre-node-1 "for i in \$(seq 1 4); do curl -s http://localhost/ | grep -i hostname; done"
ssh sre-node-1 "curl -s 'http://localhost:8404/stats;csv' | grep -E 'app1|app2'"
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose start app2"
ssh sre-node-1 "for i in \$(seq 1 6); do curl -s http://localhost/ | grep -i hostname; done"
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps"
# → failover-test.txt (real result: while app2 stopped, all curls returned app1's
#   Hostname only; stats showed app2 status=DOWN, check_status=L4TOUT; after restart,
#   round-robin resumed alternating between both)

# Deliberate 502-scenario reproduction (see troubleshooting/case-01-502-bad-gateway.md
# for the full write-up — actual result was 503 Service Unavailable, not 502, a real
# and documented correction to the original plan)
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose stop app1 app2"
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps -a"
ssh sre-node-1 "curl -v http://localhost/ 2>&1"
ssh sre-node-1 "docker logs sre-lb --tail 50"
ssh sre-node-1 "curl -s 'http://localhost:8404/stats;csv' | grep -E 'app1|app2'"
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose start app1 app2"
ssh sre-node-1 "curl -v http://localhost/ 2>&1"
ssh sre-node-1 "cd ~/sre-lab/phase-02 && docker compose ps"
# → 502-troubleshooting.txt
```

## 7. Deviations from the Phase 2A plan (all real, none fabricated)

| Planned | Actual | Why |
|---|---|---|
| Deploy under `/opt/sre-lab/phase-02/` | Deployed under `~/sre-lab/phase-02/` | `/opt` needs `sudo` to create; user declined to have the agent use `sudo` (interactive password required, not automatable safely) |
| Docker installed by the agent via SSH | Docker installed manually by the user | Same `sudo` constraint |
| Expected 502 Bad Gateway when both backends down | Got 503 Service Unavailable | HAProxy returns 503 for "no server available," 502 for "server returned invalid HTTP" — these are different failure modes; see `troubleshooting/case-01-502-bad-gateway.md` |
| `ss -tulnp` process column populated | Process column empty | Run without `sudo`, same limitation already noted in Phase 1 |

## 8. Result

All Phase 2B goals met with real evidence: round-robin proven, failover proven, backend
outage (503) reproduced/diagnosed/fixed with real command output throughout.
