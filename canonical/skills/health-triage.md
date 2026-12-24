---
name: health-triage
description: |
  Each day, read registry and fleet health from the existing reads named in this skill and file one task row per classified health failure.

  This is a method on those existing reads. It is not an agent and it does not create a worker.
canon_uri: chittycanon://core/services/chittymarket#skills/health-triage
kind: skill
classification:
  - governance
  - discovery
runtimes: []
plugin: chittyos-governance
boundary_class: business
identity_status: HOLD
---

# Health triage

Each day, read registry and fleet health from the existing reads named in this skill and file one task row per classified health failure.

That is the whole method. The only write is that task row. A health failure stays a health failure until some later, separate change repairs the service, the worker, or the node.

This is not an agent. Do not name it `chittyagent-healthtriage`. Do not give it a `projection_id`. Do not create a worker, a Bot, or a runtime projection. The health reads already belong to the registry, the health skill, the monitor worker, the fleet caretaker, and the scheduled checks named below.

Nothing in this skill is a copy of the estate. Counts, rosters, addresses, owners, tiers, binding names, platform lists, and routes are read at use time. If a source does not contain the fact, the fact is `Unknown`.

`identity_status: HOLD` means this skill stays authored and must not be published into the overlay until a real capability reference exists. `canon_uri` on this file is this file's Market definition id. It is not a capability id, not a registry record, and not an address.

`plugin` is the `plugin` value of `canonical/skills/capability-governor.md`, so the method lands with the existing-first skill. It does not install a worker.

## Job

Each day, read registry and fleet health from the existing reads named below and file one task row per classified health failure.

A second job would be a second proposal.

### Sources

Read each source at use time. Do not cache a roster here. If two sources disagree, record both readings and both sources. Do not pick a winner here.

| Source class | Where it is resolved |
|---|---|
| Canon for agents | `docs/architecture/chittyagent-fabric.md`, `docs/canon/agent-roles.md`, and `docs/canon/agent-discovery-api.md` in the repository those paths belong to. |
| Canonical registry | The registry host and the agent discovery route named by `docs/canon/agent-discovery-api.md`. When that route is absent, also read the catalog route the registry skill names, and record both results. Last-known `health`, `status`, `last_health_check`, and `last_health_error` live on the catalog records that carry those fields. |
| Service health skill | `canonical/skills/chitty-health.md`. Its service table is not copied. |
| Platform health worker | The monitor actor directory in the repository the Fabric document places executable actors in, plus the portal record Market keeps for that worker. The platform list inside the health tool is not copied. |
| Fleet caretaker | `canonical/agents/chittyagent-serv.md` and the serv actor charter in the repository the Fabric document places executable actors in. |
| Scheduled health check | The Health Check job on the scheduled workflow the entity repository names for that check. |
| Binding drift audits | The Binding Drift Audit workflows in that same repository, and the audit script those workflows run. |

The discovery document says registry `status` is last-known view, not a live probe. A live `{url}/health` read is a separate source. When those two disagree, both readings stand.

### Classification, and the row

One classified health failure is one task row. The row names the sources that reported it and the class. It does not quote legal or evidence text.

A finding is a classified health failure only when the read that produced it actually reached the worker, the service, or the node, and that target itself reported unhealthy, down, or an equivalent failure the source defines.

These classes are not health failures. Do not file a health task row, and do not file a drift task row, for them:

- a probe that never reached the worker, including Cloudflare Access, an HTTP redirect to an Access login, HTTP 401, HTTP 403, or a missing credential on the probe
- a registry record whose `health` is `unverifiable`, `excluded`, or `unknown`
- a Binding Drift Audit whose script exits with the fetch-or-config failure that script defines, including HTTP 401 from the Cloudflare API
- a scheduled Health Check whose own fail step attributes the status to Access or to a missing response from the runner, rather than to the worker
- a fleet read that could not run because a dependency was unbound, or because the probe itself returned 401 or 503

A Binding Drift Audit that exits with the drift code that script defines is binding drift, not a health failure. This method does not file that row. The audit workflow already owns that finding.

A fleet finding that `chittyagent-serv` already filed as a task row is not filed again.

An identity mismatch between an actor directory, a registry record, and a Market definition is `canonical/agents/chittyagent-parity.md`. This method does not file that row again.

An instruction or config drift item is `canonical/skills/config-drift.md`. This method does not file that row again.

A domain the read did not evaluate is `Unknown`. An empty finding list from a verb that did not look is `Unknown`. A source that reports `unhealthy` while another source reports an Access or credential failure is two readings. File a health row only when a read that reached the target classified it as a health failure. Otherwise the class stays `Unknown` or the non-health class above.

A legal-only or evidence repository is recorded by name and is not opened. A health record that names an evidence service is named and then skipped.

## Existing-first

Disposition: branch of the existing health reads. No new agent and no new worker.

| Source | What is kept | What is left out |
|---|---|---|
| Registry catalog health fields | Last-known health, last check, and last error on records that carry those fields. | Treating `unverifiable`, `excluded`, or `unknown` as a health failure. Writing the registry. |
| `canonical/skills/chitty-health.md` | The `/health` read and the status interpretation that skill already states. | The hardcoded service table. Deploy and wrangler troubleshooting. Filing nothing is the gap this method fills. |
| Monitor worker health read | The platform health read (`get_health_status` and the ping route the worker source names). | The kill-switch write. The portal inventory, the worker tool module, and the empty manifest tool list disagree on which tools exist. All three readings stand. The platform list is not copied. |
| `chittyagent-serv` | The fleet read: reachability, address drift, and cluster state. | Remediation, node mutation, and the Market definition's write verbs. The Market definition remediates within policy. The actor charter is read-only. Both readings stand. This method keeps the read. |
| Scheduled Health Check | The probe result and the fail step that already separates Access from the worker. | Treating that job's failure as proof the worker is down. |
| Binding Drift Audit | The distinction the audit script and workflow already make: fetch failure is not drift. | Filing a health row, or a drift row, for a fetch failure. |
| `chittyos-compliance` monitor mode | Nothing beyond the same `/health` read. | Compliance certification. |
| `chitty-registry` status command | The record's own status and health fields. | Treating mock stats routes as health. |

`reuse` does not fit. None of those reads files one task row per classified health failure, after separating a probe or credential failure from an unhealthy target. `new` does not fit. The health reads already exist.

Searched, and not this method: `chittyagent-parity` (estate identity), `canonical/skills/config-drift.md` (instruction and config drift), `chittyagent-monitor` kill-switch writes, `chittyagent-serv` remediation, `chittyagent-heartbeat` (task leases), Binding Drift Audit issue filing, `canonical/skills/chitty-health.md` as a filer of task rows, and `gate.yaml` (pass-condition shape).

No Market skill named `health-triage` and no Market agent named `chittyagent-healthtriage` existed on the main commit read for this proposal. The registry catalog read for this proposal returned no record under either name. The agent discovery route named by the plan of record returned HTTP 404 on that same read.

## Inputs

Resolve the collaborator and any binding at use time. Binding names only. Discovery did not return a binding name. Each binding is `Unknown`.

| Canon role | What this method may do | Binding |
|---|---|---|
| Registry read | Read what is already registered, including last-known health fields. | `Unknown` |
| GitHub read | Read the organization the plan of record names, including the scheduled Health Check and Binding Drift Audit results. Legal-only and evidence trees contribute names only. | `Unknown` |
| Health read | Read the health skill, the monitor health read, the fleet caretaker read, and a live `/health` when a source names one. Do not call a kill switch, a deploy, or a fleet mutation. | `Unknown` |
| Tasks | File one task row per classified health failure on the tasks role the Fabric document names (`chittycanon://core/services/chittyagent-tasks`). Do not invent an assignee. | `Unknown` |

No merge, no deploy, no registry write, no credential, no infrastructure change, no Bot, no kill-switch write, and no fleet mutation.

## Boundary

`business`. A legal-only repository or an evidence tree is named and then skipped.

## Cadence and retirement

Cadence: daily.

Retirement: this method ends when the existing health reads named above file one task row per classified health failure, on this cadence, after separating a probe or credential failure from an unhealthy target, and do not remediate. Enacting that is a later pull request.

## Unknowns

- Capability URI. Do not invent one.
- Binding names for Registry read, GitHub read, Health read, and Tasks.
- Addresses for the registry, the monitor worker, the fleet caretaker, and the tasks role, from the registry. Do not invent them.
- The assignee a tasks-role create requires.
- Whether the monitor worker currently serves `get_health_status`, the kill-switch tools, or both. Read the live worker at use time.
- Whether `chittyagent-serv` currently files a task row for a fleet finding. Read the live caretaker at use time.
- The agent discovery route (`GET /api/v1/agents` was HTTP 404 on the read above).
