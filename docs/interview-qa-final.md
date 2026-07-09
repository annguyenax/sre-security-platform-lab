# Final Interview Q&A

## Why did you choose HAProxy (over Nginx)?

Both are valid per the target JD. HAProxy is a purpose-built load balancer, not a
general-purpose web server that also happens to load balance — that keeps the "one job
per component" story simple. It ships with a built-in stats page and a built-in
Prometheus exporter, giving immediate, visual evidence of backend health and request
distribution without extra tooling. Its health-check configuration (`option httpchk`,
`rise`/`fall` thresholds) is explicit and easy to explain line by line, which matters
more here than Nginx's broader feature set (TLS termination, static file serving) that
this lab doesn't need.

## Why Prometheus and Grafana?

They're the JD's named tools and the standard pairing for pull-based metrics collection
plus visualization in this space. Prometheus scrapes each service's own `/metrics`
endpoint on an interval; Grafana turns that time-series data into dashboards a human
can actually read. I used HAProxy's built-in Prometheus exporter rather than a separate
sidecar exporter, since it's a one-line config change to a tool already deployed,
instead of adding a second tool whose only job is translating the first tool's stats
page.

## Why Loki/Alloy instead of ELK?

Loki only indexes labels, not full log text, so its disk footprint is far smaller than
Elasticsearch's full inverted index — a real constraint on lab VMs with limited disk.
It also reuses the Grafana instance already deployed for metrics, instead of
introducing a second query UI (Kibana). Elasticsearch and Logstash are both JVM
processes that typically want multiple GB of heap even at small scale — heavier than
this lab's constrained VMs comfortably support. For the log collector specifically, I
used Grafana Alloy rather than the more commonly-tutorialed Promtail, because Promtail
is end-of-life as of 2026 and Alloy is Grafana Labs' current, supported replacement —
building a portfolio project around an already-deprecated tool is a weak position in an
interview.

## Why dnsmasq instead of bind9?

`dnsmasq` is the simplest tool that still counts as a real, running DNS server, which is
the actual point of that phase — versus the static `/etc/hosts` bootstrap used before
it. `bind9`'s zone-file model and feature set (DNSSEC, zone transfers, split-horizon)
solve problems a 2-node lab doesn't have; using it would mean explaining machinery that
adds no real value here.

## Why chrony instead of systemd-timesyncd?

`chrony` is the tool the target JD names explicitly, and it re-converges after a clock
gap better than `timesyncd`'s simpler algorithm — directly relevant since this lab's own
VMs were found powered off partway through the project and had to resync after being
restarted.

## What did Ansible add beyond the Bash/Python scripts?

Bash and Python (Phase 7) are suited to jobs reachable directly: SSH for Docker/systemd
state, direct HTTP calls for Prometheus/Loki's own APIs. Ansible (Phase 8) adds a
structured way to describe *which hosts, grouped how* (an inventory with
`app_nodes`/`observability_nodes`/`dns_nodes` groups) and to check state using
purpose-built modules (`service_facts`, `uri`) instead of hand-rolled `grep`/`curl`
parsing. It's a different tool for a related job, not a replacement — I kept both
layers because they demonstrate distinct, real skills the JD lists separately.

## What was the hardest bug you ran into?

The SSH hardening config-ordering bug (`rca/incident-05-ssh-hardening-config-order.md`):
a new SSH drop-in file was supposed to override a cloud-init-managed setting, and it
silently didn't — the file existed, the syntax was valid, nothing errored, but the
setting never took effect on one node. The cause was OpenSSH's file-loading order
combined with "first value wins" semantics. It's the hardest one because it's the kind
of bug that looks like success at a glance; I only caught it by checking the *effective*
configuration (`sshd -T`) before ever reloading the live service, and by comparing two
nodes' results side by side instead of assuming they'd behave identically. A close
second is the automation false positive
(`rca/incident-04-automation-false-positive.md`) — a health-check script that lies is
arguably more dangerous than one that crashes, since people trust a green check mark.

## How did you avoid locking yourself out during SSH/UFW hardening?

Three rules, followed without exception: never close the current SSH session until a
brand-new one is confirmed working; apply the change to one node at a time, fully
verifying the first before touching the second; and for SSH specifically, check the
effective configuration (`sshd -T`) before ever reloading the live daemon, not just a
syntax check (`sshd -t`). For the firewall, the SSH allow rule always went in and got
confirmed before the firewall was ever enabled — never the other way around. See
`troubleshooting/case-07-hardening-lockout-or-service-breakage.md` for the full runbook
this was based on.

## What would you improve if this were production?

I'd say "production-style, not production-ready" clearly up front. Concretely, I'd add
redundancy for DNS/NTP instead of a single point of failure on one node, scope the
observability services that currently bind to all interfaces down to the host-only
interface specifically, resolve the one Docker/UFW interaction question my firewall
rollout left open rather than assumed safe, and move from a single shared admin account
to a proper least-privilege multi-user model. None of these were oversights — they're
documented tradeoffs in `docs/project-retrospective.md`, made deliberately to keep this
project's scope explainable in the time available.
