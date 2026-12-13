---
name: config-drift
description: |
  Each week, compare instruction and config files to the canon sources named in this skill and file one task row per drift item.

  This is a method on ChittyConfig's existing read. It is not an agent and it does not create a worker.
canon_uri: chittycanon://core/services/chittymarket#skills/config-drift
kind: skill
classification:
  - governance
  - discovery
runtimes: []
plugin: chittyos-governance
boundary_class: business
identity_status: HOLD
---

# Config drift

Each week, compare instruction and config files to the canon sources named in this skill and file one task row per drift item.

That is the whole method. The only write is that task row. A drift item stays drift until some later, separate change edits the file.

This is not an agent. Do not name it `chittyagent-configdrift`. Do not give it a `projection_id`. Do not create a worker, a Bot, or a runtime projection. The comparison already belongs to ChittyConfig.

Nothing in this skill is a copy of the estate. Counts, rosters, addresses, owners, tiers, binding names, drive identifiers, and routes are read at use time. If a source does not contain the fact, the fact is `Unknown`.

`identity_status: HOLD` means this skill stays authored and must not be published into the overlay until a real capability reference exists. `canon_uri` on this file is this file's Market definition id. It is not a capability id, not a registry record, and not an address.

`plugin` is the `plugin` value of `canonical/skills/capability-governor.md`, so the method lands with the existing-first skill. It does not install a worker.

## Job

Each week, compare instruction and config files to the canon sources named below and file one task row per drift item.

A second job would be a second proposal.

### Sources

Read each source at use time. Do not cache a roster here. If two sources disagree, record both readings and both sources.

| Source class | Where it is resolved |
|---|---|
| Canon for agents | `docs/architecture/chittyagent-fabric.md`, `docs/canon/agent-roles.md`, and `docs/canon/agent-discovery-api.md` in the repository those paths belong to. |
| Instruction canon | The instruction set the Fabric document assigns to ChittyConfig. |
| Market agent definitions | `canonical/agents/` in the repository that owns this file. |
| Platform projections | The `platforms/` tree in the repository the Fabric document lives in. |
| Repository instruction and config files | Files in the organization the plan of record names, in the classes the song-sheet design and the Fabric document name when those documents are read. |
| AI CONFIGS | The Drive instruction surface the Fabric document and the song-sheet design name. Identifiers stay in those documents. |
| Canonical registry | The registry host and the agent discovery route named by `docs/canon/agent-discovery-api.md`. When that route is absent, also read the catalog route the registry skill names, and record both results. |

One drift item is one task row. The row names the sources that disagree. It does not quote legal or evidence text. Kinds:

- an instruction or config file whose text or hash disagrees with the canon projection that owns it
- a repository instruction file that contradicts the canon document that governs that class
- a platform projection under `platforms/` that disagrees with the canon it was projected from
- an AI CONFIGS copy whose pinned snapshot disagrees with the instruction canon

An identity mismatch between an actor directory, a registry record, and a Market definition is `canonical/agents/chittyagent-parity.md`. This method does not file that row again.

A domain the read did not evaluate is `Unknown`. An empty finding list from a verb that did not look is `Unknown`.

A legal-only or evidence repository is recorded by name and is not opened.

## Existing-first

Disposition: branch of ChittyConfig's read. No new agent and no new worker.

| Source | What is kept | What is left out |
|---|---|---|
| ChittyConfig `compareInstructionProjection` | A read-only hash compare. The result is `in_sync` or `drifted`. Surface edits are not promoted. | Promoting a surface edit. |
| `config_discover` and `config_drift` | Findings for documents the read was given, and the recorded drift list. Unevaluated domains are named. | Crawling a repository from inside the worker. As read for this proposal, discover does not crawl repositories. Re-read it at use time. Recording a sweep into the drift log is not the task row. |
| `config_reconcile` | The comparison of a projection to canon. | Any apply. As read for this proposal the function refuses because no canon document is loaded. A refusal is not a clean result. Re-read the function at use time. |
| `config_implement` and `config_develop` | Nothing. | Both. This method does not stage a write and does not scaffold a file. |
| Song-sheet design, section 8.3 | Report a difference. | Overwrite the copy on the next publish. The status table in that design marks the repository instruction scan as not yet built. Re-read it at use time. |
| `instruction-blueprints/claude/drift-test.sh` | The check that two Claude projections still share the invariant rules that script names. | Using it as the estate scan. |

`reuse` does not fit. None of those reads files one task row per drift item. `new` does not fit. The instruction compare already lives on ChittyConfig.

Searched, and not this method: `chittyagent-monitor` (platform health; its platform list is not copied), `chittyagent-schema` (declared migrations against live database schema), `chittyagent-canon` (pattern audit, including enforce and certify), `chittyagent-parity` (estate identity), `chittyagent-mcp-builder` `report_drift` (federation drift, with a reconcile that can apply), `canonical/skills/hygiene.md`, `canonical/skills/repository-hygiene.md`, `canonical/skills/drift-report.md` (a static note of skill-version line differences), `flow-hash-check` (Workspace Studio flow hashes), and `gate.yaml` (pass-condition shape).

## Inputs

Resolve the collaborator and any binding at use time. Binding names only. Discovery did not return a binding name. Each binding is `Unknown`.

| Canon role | What this method may do | Binding |
|---|---|---|
| Registry read | Read what is already registered. | `Unknown` |
| GitHub read | Read the organization the plan of record names. Legal-only and evidence trees contribute names only. | `Unknown` |
| Config read | Read the instruction compare and the drift list. Do not call implement or develop. | `Unknown` |
| Tasks | File one task row per drift item on the tasks role the Fabric document names (`chittycanon://core/services/chittyagent-tasks`). Do not invent an assignee. | `Unknown` |

No merge, no deploy, no registry write, no credential, no infrastructure change, no Bot, and no edit of an instruction file, a projection, or an AI CONFIGS copy.

## Boundary

`business`. A legal-only repository or an evidence tree is named and then skipped.

## Cadence and retirement

Cadence: weekly.

Retirement: this method ends when the instruction-drift read owned by ChittyConfig files one task row per drift item for the source classes above, on this cadence, and does not edit the files. Enacting that is a later pull request.

## Unknowns

- Capability URI. Do not invent one.
- Binding names for Registry read, GitHub read, Config read, and Tasks.
- Address for ChittyConfig, from the registry. Do not invent one.
- The assignee a tasks-role create requires.
- Drive identifiers and blueprint bodies. They stay in the documents that own them.
- Whether `config_reconcile` is still a refusal. Read the function at use time.
