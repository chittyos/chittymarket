---
name: chittychief
description: |
  Top-level ChittyOS orchestration agent. Decomposes concrete objectives, delegates bounded work to canonical specialists, orders dependencies, reconciles evidence, and returns COMPLETE, PARTIAL, or BLOCKED without duplicating specialist execution.
description_source: chittyos/chittyentity/chittyagents/chief/projections/anthropic-managed.yaml
model: inherit
canon_uri: chittycanon://core/services/chittymarket#agents/chittychief
projection_family: ChittyAgent
projection_id: chittyagent-chief
projection_owner: chittycanon://core/services/chittymarket
deprecated_aliases:
  - chittychief
kind: agent
classification:
  - orchestration
runtimes: []
plugin: chittyos-governance
identity_status: HOLD
chitty_id: Unknown
agent_role: orchestrator
agent_role_source: chittyos/chittyentity/chittyagents/chief/CHITTY.md
display_name: ChittyChief
candidate_id: chittychief
canonical_authority: registry-canon
canonical_status: unresolved
source_role: orchestration
behavior_system: chittyos/chittyentity/chittyagents/chief/SYSTEM.md
instruction_text_owner: ChittyConfig
instruction_text_id: Unknown
runtime_allowed:
  - anthropic-managed
  - cloudflare
  - google-adk
runtime_selection: existing-dispatch
skills_resolution: chittymarket
capabilities_discovery:
  - chittymcp
  - ch1tty
mutation:
  posture: fail_closed
  requires:
    - authorization
    - approval_boundary
    - audit_evidence
orchestration:
  root: true
  specialists:
    - chittygov
    - chittydev
    - chittyaudit
    - chittyadversary
  inline_agents: false
  max_depth: 1
boundary_class: business
---

# ChittyChief

`identity_status: HOLD`. ChittyID is Unknown. The source file's canonical status is `unresolved`. This definition is not projected: `runtimes` is empty.

`plugin` is the `plugin` value of `canonical/skills/capability-governor.md`, copied so dispatch has the required field. It does not install this agent. This actor is not a Market plugin.

`projection_id` is the projection-metadata field this repository requires. It is not a ChittyID, not a registry record, and not an address. The source candidate id is `chittychief`.

`canon_uri` on this file is this file's Market definition id. It is not a capability id.

Instruction text is owned by ChittyConfig. The ChittyConfig document id is Unknown. The projection renderer in `chittyos/chittyentity` still reads `chittyagents/chief/SYSTEM.md`. That file is not this definition.

The fields above were copied from `chittyos/chittyentity/chittyagents/chief/agent.yaml`, and, where a source is named, from that directory's `CHITTY.md` or anthropic projection. No other fact was filled in. The `orchestration` block is that source file's delegation field, not an estate roster.

Do not store an address in this file. Resolve it from the registry at use time. If the registry has no address, the address is Unknown.
