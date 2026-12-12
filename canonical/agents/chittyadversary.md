---
name: chittyadversary
description: |
  ChittyOS adversarial review specialist. Challenges assumptions, source quality, canonical ownership, provider/runtime claims, hidden duplication, rollback safety, and incomplete validation before completion is accepted.
description_source: chittyos/chittyentity/chittyagents/adversary/projections/anthropic-managed.yaml
model: inherit
canon_uri: chittycanon://core/services/chittymarket#agents/chittyadversary
projection_family: ChittyAgent
projection_id: chittyagent-adversary
projection_owner: chittycanon://core/services/chittymarket
deprecated_aliases:
  - chittyadversary
kind: agent
classification:
  - adversarial-review
runtimes: []
plugin: chittyos-governance
identity_status: HOLD
chitty_id: Unknown
agent_role: Unknown
display_name: ChittyAdversary
candidate_id: chittyadversary
canonical_authority: registry-canon
canonical_status: unresolved
source_role: adversarial-review
behavior_system: chittyos/chittyentity/chittyagents/adversary/SYSTEM.md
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
  root: false
  nested_multiagent: false
boundary_class: business
---

# ChittyAdversary

`identity_status: HOLD`. ChittyID is Unknown. The source file's canonical status is `unresolved`. This definition is not projected: `runtimes` is empty.

`agent_role` is Unknown. The source file's `role` is `adversarial-review`, which is not a code in the role taxonomy. Do not map it onto that taxonomy here.

`plugin` is the `plugin` value of `canonical/skills/capability-governor.md`, copied so dispatch has the required field. It does not install this agent. This actor is not a Market plugin.

`projection_id` is the projection-metadata field this repository requires. It is not a ChittyID, not a registry record, and not an address. The source candidate id is `chittyadversary`.

`canon_uri` on this file is this file's Market definition id. It is not a capability id.

Instruction text is owned by ChittyConfig. The ChittyConfig document id is Unknown. The projection renderer in `chittyos/chittyentity` still reads `chittyagents/adversary/SYSTEM.md`. That file is not this definition.

The fields above were copied from `chittyos/chittyentity/chittyagents/adversary/agent.yaml` and, where a source is named, from that directory's anthropic projection. No other fact was filled in.

Do not store an address in this file. Resolve it from the registry at use time. If the registry has no address, the address is Unknown.
