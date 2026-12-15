---
name: market
canon_uri: chittycanon://core/services/chittymarket#skills/market
description: ChittyMarket artifact manager — list, enable, disable, sync, and configure install mode for skills, agents, MCP servers, plugins, and hooks via the /market command.
kind: skill
plugin: chittymarket-manager
runtimes:
  - claude-code
  - codex
classification:
  - marketplace
  - discovery
canonical_capability_ref: "chittycanon://capability/market/chittymarket-manager"
overlay:
  title: "ChittyMarket Manager"
  capability_group: "market"
  group_assignment_source: "name-rule"
  execution_class: "@chitty/connectors"
  canonical_version: "1.0.0"
  projection_version_policy: "inherit-canonical"
  ontology:
    primary:
      - "T"
    secondary:
      - "A"
      - "E"
  authority:
    requires_chittyid: true
  execution:
    default_surface: "ch1tty"
    local_allowed: false
    context_cost: "medium"
    mutation_risk: "medium"
  discovery:
    indexable: true
    session_index: "hidden"
    ambient_by_intent: false
    verbs:
      - "market"
      - "install"
      - "enable"
      - "disable"
    fallback_search: true
  auth_flow:
    mode: "service-token"
    stores_credentials_in: "ChittyConnect"
    fail_closed_if_unavailable: true
  runtime_exclusions: {}
  phase0_audit:
    job_to_be_done: "verify"
    environmental_footprint: "write-capable"
    evidentiary_risk: "none"
    advisory_disposition: "skill"
  legacy_category: "ecosystem"
  deprecated_aliases:
    - "skill-market"
  visibility: "recommended"
  access: "readwrite"
  compatible_channels:
  - claude_code
  - claude_ai
  - claude_desktop
  - chatgpt
  - codex
  - openclaw
  source_links:
  - local://~/.claude/skills/market
---

# /market — ChittyMarket Artifact Manager

Manage all Claude Code artifacts (MCP servers, skills, plugins, agents, hooks) from a single interface.

## Triggers

- User types `/market`
- User mentions "marketplace", "market list", "market enable", "market disable"

## Arguments

- `/market` or `/market list` — List all artifacts grouped by type
- `/market list --type=<type>` — Filter by type (mcp-server, skill, plugin, agent, hook)
- `/market list --category=<cat>` — Filter by category (ecosystem, code, search, legal, etc.)
- `/market list --enabled` — Show only enabled artifacts
- `/market list --disabled` — Show only disabled artifacts
- `/market enable <id>` — Enable an artifact
- `/market disable <id>` — Disable an artifact
- `/market info <id>` — Show artifact details (incl. provenance status)
- `/market verify [<id>|--all]` — Verify capability-record provenance (content_hash)
- `/market mode <id> ch1tty|standalone` — Switch install mode
- `/market sync` — Scan filesystem and reconcile manifest with actual state
- `/market standardize` — Cross-org packaging standardization, run by the remote `chittyagent-market` service (see below)

## Provenance (verify-on-enable)

Every capability has a content-addressed record in `capabilities.generated.json`
(SHA-256 `content_hash`; see `docs/architecture/CAPABILITY_PROVENANCE.md`).
`enable` is **fail-closed**: if an artifact's record fails its `content_hash`
(tampered/stale), activation is blocked unless `MARKET_SKIP_VERIFY=1`. `verify`
audits one or all records; `info` shows provenance status. Signatures
(`signer_chittyid`) are surfaced when present — pending Layer 2 they read
"unsigned — signature pending".

## Standardize (cross-org, remote)

Packaging standardization is a remote service, not a `market.sh` command. The
`chittyagent-market` MCP server runs it as a durable workflow.

**Availability.** The two tools below exist only once a `chittyagent-market`
build that includes them is deployed. If neither tool is present in the session,
say that standardize is not available yet and stop; do not fall back to
`market.sh`, which has no `standardize` command.

Tools:

- `standardize` — start a run. Optional `orgs`, `only` (`org/repo`), `standard_ref`. Returns a `workflow_id`.
- `standardize_status` — status for a `workflow_id`; when finished, the output lists per-repo findings and the exact file each automatic remediation would add.

This repository owns the standard the service evaluates, in `standard/`:
`targets.yaml` (orgs to look in), `gate.yaml` (checks by repo class) and
`remediate.yaml` (remediation per check). Change the standard here by pull
request; the service reads it at run time and holds no copy.

Rules when running this for the user:

- The run is read-only. It opens no pull requests; report the proposed remediations and let the user decide.
- A secret finding names the file and pattern only.
- `status: incomplete` means an org could not be listed, a repo errored, or a check could not be evaluated. Say so; do not present it as a clean result.
- A clean gate is a packaging fact. It is not canonical registration and not runtime verification.

## Manifest Location

The single source of truth is: `~/.claude/marketplace.json`
(Symlinked from `/Users/nb/Desktop/Projects/github.com/CHITTYOS/chittymarket/marketplace.json`)

## Shell Actuator

A shell script at `${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh` handles every command except `standardize`, which is remote (see above). **Use this script for those operations** instead of manually reading/editing JSON files.

```bash
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh list                    # List all
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh list --type=skill       # Filter by type
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh list --category=code    # Filter by category
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh list --enabled          # Only enabled
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh list --disabled         # Only disabled
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh enable <id>             # Enable artifact
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh disable <id>            # Disable artifact
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh info <id>               # Show details + provenance
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh verify [<id>|--all]     # Verify content_hash provenance
${CLAUDE_PLUGIN_ROOT}/skills/market/market.sh sync                    # Reconcile with filesystem
```

When this skill is triggered, run the appropriate `market.sh` command via Bash. Display the output to the user. `/market standardize` is the exception: call the remote tools, never `market.sh`. For `/market mode`, fall back to the manual instructions below since `market.sh` doesn't implement mode switching yet.

## Manual Instructions (fallback)

If `market.sh` is unavailable, read `~/.claude/marketplace.json` and execute the requested command manually.

### `/market list`

1. Read `~/.claude/marketplace.json`
2. Filter out `_comment` entries
3. Group artifacts by `type`
4. For each artifact, display:
   ```
   [ON]  serena          Read and Write Source Code       mcp-server  code      ch1tty+standalone
   [OFF] plugin-github   GitHub                           plugin      code      standalone
   ```
5. If `--type=X` is provided, only show that type
6. If `--category=X` is provided, only show that category
7. Show summary counts at the bottom

### `/market enable <id>`

1. Read marketplace.json, find artifact by `id`
2. If already enabled, inform user
3. Apply the toggle based on artifact type:

| Type | How to Enable |
|------|--------------|
| `mcp-server` | Read Ch1tty's `servers.json` at `/Users/nb/Desktop/Projects/github.com/CHITTYOS/ch1tty/servers.json`. Find the server entry matching the artifact's `ch1tty.serverId`. Set `"enabled": true`. |
| `skill` | Check if `SKILL.md.disabled` exists at the skill path. If so, rename it to `SKILL.md` using: `mv <path>/SKILL.md.disabled <path>/SKILL.md` |
| `plugin` (official) | Read `~/.claude/settings.json`. In the `enabledPlugins` map, set the plugin ref to `true`. |
| `plugin` (local) | Read `~/.claude/plugins/blocklist.json`. Remove the entry matching this plugin from the `plugins` array. |
| `agent` | Check if `<name>.md.disabled` exists. If so, rename to `<name>.md` |
| `hook` (hookify) | Read the hookify rule `.md` file. In the YAML frontmatter, set `enabled: true` |

4. Update `"enabled": true` in marketplace.json
5. Confirm to user

### `/market disable <id>`

1. Read marketplace.json, find artifact by `id`
2. If already disabled, inform user
3. Apply the toggle based on artifact type:

| Type | How to Disable |
|------|---------------|
| `mcp-server` | In Ch1tty's `servers.json`, set `"enabled": false` for the matching server entry |
| `skill` | Rename `SKILL.md` to `SKILL.md.disabled` at the skill path |
| `plugin` (official) | In `~/.claude/settings.json` `enabledPlugins`, set the ref to `false` |
| `plugin` (local) | Add entry to `~/.claude/plugins/blocklist.json` with reason "disabled-via-market" |
| `agent` | Rename `<name>.md` to `<name>.md.disabled` |
| `hook` (hookify) | In the hookify rule, set `enabled: false` in YAML frontmatter |

4. Update `"enabled": false` in marketplace.json
5. Confirm to user

### `/market info <id>`

1. Find the artifact in marketplace.json
2. Display all fields in a readable format:
   - Name, description, type, category, access
   - Enabled status
   - Install mode (ch1tty / standalone / both)
   - Tags
   - Standalone details (ref or path)
   - Ch1tty details (serverId if applicable)

### `/market mode <id> ch1tty|standalone`

1. Find the artifact in marketplace.json
2. Verify the requested mode is available (check `standalone.available` or `ch1tty.available`)
3. If switching to ch1tty: disable standalone install, enable in Ch1tty servers.json
4. If switching to standalone: disable in Ch1tty servers.json, enable standalone install
5. Update `installMode` in marketplace.json
6. Confirm to user

### `/market sync`

Reconcile marketplace.json with actual filesystem state:

1. **MCP Servers**: Read Ch1tty servers.json, compare `enabled` field
2. **Skills**: Check each skill path — if `SKILL.md` exists it's enabled, if `SKILL.md.disabled` exists it's disabled
3. **Official Plugins**: Read `~/.claude/settings.json` `enabledPlugins` map
4. **Local Plugins**: Check `~/.claude/plugins/blocklist.json`
5. **Agents**: Check if `.md` or `.md.disabled` exists
6. **Hooks**: Check hookify rule frontmatter for `enabled` field

For any discrepancies, update marketplace.json to match actual state. Report what changed.

## Key File Paths

- Marketplace manifest: `~/.claude/marketplace.json`
- Ch1tty servers: `/Users/nb/Desktop/Projects/github.com/CHITTYOS/ch1tty/servers.json`
- Settings: `~/.claude/settings.json`
- Plugin blocklist: `~/.claude/plugins/blocklist.json`
- Skills: `~/.claude/skills/<id>/SKILL.md`
- Agents: `~/.claude/agents/<name>.md`
- Hooks: `~/.claude/hooks/hookify.<name>.local.md`
