#!/usr/bin/env bash
# lint-plugins.sh — Detect conflicts across ChittyMarket plugins
# Checks for: duplicate skill triggers, overlapping agent names, hook conflicts, missing deps

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
PLUGINS_DIR="$REPO_DIR/plugins"
PROFILES="$REPO_DIR/profiles.json"
ERRORS=0
WARNINGS=0

red() { printf '\033[0;31m%s\033[0m\n' "$1"; }
yellow() { printf '\033[0;33m%s\033[0m\n' "$1"; }
green() { printf '\033[0;32m%s\033[0m\n' "$1"; }
dim() { printf '\033[0;90m%s\033[0m\n' "$1"; }

echo "=== ChittyMarket Plugin Lint ==="
echo ""

# --- 1. Check for duplicate skill names across plugins ---
echo "Checking skill names..."
declare -A SKILL_OWNERS
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  if [ -d "$plugin_dir/skills" ]; then
    for skill_dir in "$plugin_dir"/skills/*/; do
      [ -d "$skill_dir" ] || continue
      skill_name=$(basename "$skill_dir")
      if [ -n "${SKILL_OWNERS[$skill_name]+x}" ]; then
        red "  ERROR: Skill '$skill_name' defined in both '${SKILL_OWNERS[$skill_name]}' and '$plugin_name'"
        ERRORS=$((ERRORS + 1))
      else
        SKILL_OWNERS[$skill_name]="$plugin_name"
        dim "  ok: $skill_name ($plugin_name)"
      fi
    done
  fi
done
echo ""

# --- 2. Check for duplicate agent names ---
echo "Checking agent names..."
declare -A AGENT_OWNERS
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  if [ -d "$plugin_dir/agents" ]; then
    for agent_file in "$plugin_dir"/agents/*.md; do
      [ -f "$agent_file" ] || continue
      agent_name=$(basename "$agent_file" .md)
      if [ -n "${AGENT_OWNERS[$agent_name]+x}" ]; then
        red "  ERROR: Agent '$agent_name' defined in both '${AGENT_OWNERS[$agent_name]}' and '$plugin_name'"
        ERRORS=$((ERRORS + 1))
      else
        AGENT_OWNERS[$agent_name]="$plugin_name"
        dim "  ok: $agent_name ($plugin_name)"
      fi
    done
  fi
done
echo ""

# --- 3. Check for missing SKILL.md in skill directories ---
echo "Checking skill files..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  if [ -d "$plugin_dir/skills" ]; then
    for skill_dir in "$plugin_dir"/skills/*/; do
      [ -d "$skill_dir" ] || continue
      skill_name=$(basename "$skill_dir")
      if [ ! -f "$skill_dir/SKILL.md" ] && [ ! -f "$skill_dir/SKILL.md.disabled" ]; then
        red "  ERROR: Skill '$skill_name' in $(basename "$plugin_dir") has no SKILL.md"
        ERRORS=$((ERRORS + 1))
      else
        dim "  ok: $skill_name/SKILL.md"
      fi
    done
  fi
done
echo ""

# --- 3b. Check SKILL.md frontmatter has name: and description: ---
echo "Checking SKILL.md frontmatter..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  skills_dir="$plugin_dir/skills"
  [ -d "$skills_dir" ] || continue
  for sd in "$skills_dir"/*/; do
    [ -d "$sd" ] || continue
    skill_name=$(basename "$sd")
    sm="$sd/SKILL.md"
    [ -f "$sm" ] || continue
    # Must start with --- frontmatter delimiter
    # (No `| grep -q` pipelines anywhere in this script — see #233: under
    # pipefail, grep -q exiting early SIGPIPEs the writer and flips the check.)
    first_line=""
    IFS= read -r first_line < "$sm" || true
    if [ "$first_line" != "---" ]; then
      red "  ERROR: $plugin_name/$skill_name/SKILL.md missing YAML frontmatter (must start with ---)"
      ERRORS=$((ERRORS + 1))
      continue
    fi
    # Find frontmatter end (second --- within first 30 lines)
    fm_end=$(head -30 "$sm" | grep -n -x -- "---" | sed -n "2p" | cut -d: -f1)
    if [ -z "$fm_end" ]; then
      red "  ERROR: $plugin_name/$skill_name/SKILL.md frontmatter not closed within 30 lines"
      ERRORS=$((ERRORS + 1))
      continue
    fi
    # Extract frontmatter and check for required fields
    fm=$(head -n "$fm_end" "$sm")
    missing=""
    # Here-strings, not `echo "$fm" | grep -q` (#233): grep -q exits on first
    # match, echo takes SIGPIPE, and pipefail reports the pipeline as failed —
    # a present field was intermittently reported missing.
    grep -qE "^name\s*:" <<< "$fm" || missing="$missing name"
    grep -qE "^description\s*:" <<< "$fm" || missing="$missing description"
    if [ -n "$missing" ]; then
      red "  ERROR: $plugin_name/$skill_name/SKILL.md frontmatter missing fields:$missing"
      ERRORS=$((ERRORS + 1))
    else
      dim "  ok: $plugin_name/$skill_name SKILL.md frontmatter"
    fi
  done
done
echo ""

# --- 4. Check plugin.json validity ---
echo "Checking plugin.json files..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  pj="$plugin_dir/.claude-plugin/plugin.json"
  if [ ! -f "$pj" ]; then
    red "  ERROR: $plugin_name missing .claude-plugin/plugin.json"
    ERRORS=$((ERRORS + 1))
  else
    # Validate JSON
    if ! python3 -c "import json; json.load(open('$pj'))" 2>/dev/null; then
      red "  ERROR: $plugin_name/plugin.json is invalid JSON"
      ERRORS=$((ERRORS + 1))
    else
      # Check required fields
      missing=$(python3 -c "
import json
d = json.load(open('$pj'))
missing = [f for f in ['name','version','description'] if f not in d]
print(','.join(missing) if missing else '')
")
      if [ -n "$missing" ]; then
        red "  ERROR: $plugin_name/plugin.json missing fields: $missing"
        ERRORS=$((ERRORS + 1))
      else
        dim "  ok: $plugin_name/plugin.json"
      fi
    fi
  fi
done
echo ""

# --- 4b. Check for non-canonical plugin.json at plugin top-level ---
echo "Checking plugin.json location..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  if [ -f "$plugin_dir/plugin.json" ]; then
    red "  ERROR: $plugin_name has plugin.json at top-level — canonical location is .claude-plugin/plugin.json"
    ERRORS=$((ERRORS + 1))
  fi
done
echo ""

# --- 5. Check dependency resolution ---
echo "Checking dependencies..."
declare -A AVAILABLE_PLUGINS
for plugin_dir in "$PLUGINS_DIR"/*/; do
  pj="$plugin_dir/.claude-plugin/plugin.json"
  [ -f "$pj" ] || continue
  name=$(python3 -c "import json; print(json.load(open('$pj'))['name'])")
  AVAILABLE_PLUGINS[$name]=1
done

for plugin_dir in "$PLUGINS_DIR"/*/; do
  pj="$plugin_dir/.claude-plugin/plugin.json"
  [ -f "$pj" ] || continue
  plugin_name=$(python3 -c "import json; print(json.load(open('$pj'))['name'])")
  deps=$(python3 -c "import json; r=json.load(open('$pj')).get('requires',[]); print(' '.join(r))")
  for dep in $deps; do
    if [ -z "${AVAILABLE_PLUGINS[$dep]+x}" ]; then
      red "  ERROR: $plugin_name requires '$dep' but it's not in plugins/"
      ERRORS=$((ERRORS + 1))
    else
      dim "  ok: $plugin_name -> $dep"
    fi
  done
done
echo ""

# --- 6. Check hooks.json validity ---
echo "Checking hooks files..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  hooks_file="$plugin_dir/hooks/hooks.json"
  if [ -f "$hooks_file" ]; then
    if ! python3 -c "import json; json.load(open('$hooks_file'))" 2>/dev/null; then
      red "  ERROR: $plugin_name/hooks/hooks.json is invalid JSON"
      ERRORS=$((ERRORS + 1))
    else
      dim "  ok: $plugin_name/hooks/hooks.json"
    fi
  fi
done
echo ""

# --- 7. Check MCP configs ---
echo "Checking MCP configs..."
for plugin_dir in "$PLUGINS_DIR"/*/; do
  plugin_name=$(basename "$plugin_dir")
  mcp_file="$plugin_dir/.mcp.json"
  if [ -f "$mcp_file" ]; then
    if ! python3 -c "import json; json.load(open('$mcp_file'))" 2>/dev/null; then
      red "  ERROR: $plugin_name/.mcp.json is invalid JSON"
      ERRORS=$((ERRORS + 1))
    else
      servers=$(python3 -c "import json; print(len(json.load(open('$mcp_file')).get('mcpServers',{})))")
      dim "  ok: $plugin_name/.mcp.json ($servers servers)"
    fi
  fi
done
echo ""

# --- 8. Check profiles reference valid plugins ---
if [ -f "$PROFILES" ]; then
  echo "Checking profiles.json..."
  # Collect all known plugin names (inline + github)
  all_plugins=$(python3 -c "
import json, os, glob
names = set()
for pj in glob.glob('$PLUGINS_DIR/*/.claude-plugin/plugin.json'):
    names.add(json.load(open(pj))['name'])
# GitHub plugins from marketplace
mp = '$REPO_DIR/.claude-plugin/marketplace.json'
if os.path.exists(mp):
    for p in json.load(open(mp))['plugins']:
        names.add(p['name'])
print(' '.join(sorted(names)))
")

  profiles=$(python3 -c "
import json
data = json.load(open('$PROFILES'))
for name, profile in data.get('profiles', {}).items():
    for p in profile.get('plugins', []) + profile.get('mcp', []):
        print(f'{name}|{p}')
")

  for line in $profiles; do
    IFS='|' read -r profile_name plugin_ref <<< "$line"
    if ! grep -qx "$plugin_ref" <<< "${all_plugins// /$'\n'}"; then
      yellow "  WARN: Profile '$profile_name' references unknown plugin '$plugin_ref'"
      WARNINGS=$((WARNINGS + 1))
    fi
  done
  dim "  ok: profiles.json validated"
fi
echo ""

# --- 8b. Cross-kind name collision check (adversarial review #1) ---
# A canonical name must be unique across all kind-subdirs. Without this check,
# `canonical/agents/foo.md` and `canonical/skills/foo.md` would collide silently
# (dispatch.sh's first-match-wins lookup would project the agent and orphan the skill).
echo "Checking canonical name uniqueness across kind-subdirs..."
collisions=$(python3 -c "
import pathlib
from collections import defaultdict
seen = defaultdict(list)
for p in pathlib.Path('$REPO_DIR/canonical').rglob('*.md'):
    if p.name == 'README.md': continue
    seen[p.stem].append(str(p.relative_to('$REPO_DIR')))
for name, paths in seen.items():
    if len(paths) > 1:
        print(name + ': ' + ' '.join(paths))
")
if [ -n "$collisions" ]; then
  # Process substitution, NOT a pipeline (#277): a `... | while` loop runs in
  # a subshell, so the ERRORS increments never reached this shell — a
  # collision printed ERROR, then "All clear", and the script exited 0.
  while IFS= read -r line; do
    red "  ERROR: canonical name collision: $line"
    ERRORS=$((ERRORS + 1))
  done < <(printf '%s\n' "$collisions")
fi
echo ""

# --- 9. Projection-must-have-canonical (Phase E lock) ---
# Every projection file (agent/skill/command/mcp in plugins/) MUST derive
# from a canonical/<kind>/<name>.md or canonical/<name>.md source.
# Exception: pointer agents declaring owner_repo + prompt_url in frontmatter
# (per-service-owned, source elsewhere).
#
# ORPHAN-PROJECTION DETECTION (adversarial review #6b):
#   This section also serves as the orphan-projection check. Because the loop
#   enumerates EVERY projection file under plugins/ and resolves its canonical
#   fresh on each run, deleting canonical/<kind>/<name>.md without also removing
#   the projection will cause this section to error on the orphan projection(s)
#   — the canonical lookup fails and the projection is not a pointer file.
#   No separate section 9b is needed; the error path is the same.
#   Tested: `rm canonical/agents/chittyagent-canon.md && bash scripts/lint-plugins.sh`
#   surfaces ERROR for plugins/chittyos-core/{agents/chittyagent-canon.md,
#   codex-skills/chittyagent-canon/SKILL.md, openclaw-agents/chittyagent-canon.yaml}.
#
# DELIBERATELY EXCLUDED — plugins/<plug>/hooks/hooks.json:
#   The existing hooks.json in chittyos-governance is a manifest of EXTERNAL
#   hookify rule references, not a projection of inline hook bodies. Per-hook
#   canonicalization (canonical/hooks/<name>.md) was planned in Phase C but
#   not yet implemented because the value is low while hooks are external.
#   When hooks move inline, add the check here.
echo "Checking projection ↔ canonical alignment..."
projection_paths=()
while IFS= read -r f; do projection_paths+=("$f"); done < <(
  find "$PLUGINS_DIR" \
    -type f \
    \( -path "*/agents/*.md" \
       -o -path "*/skills/*/SKILL.md" \
       -o -path "*/commands/*.md" \
       -o -path "*/codex-skills/*/SKILL.md" \
       -o -path "*/openclaw-agents/*.yaml" \
       -o -path "*/claude-skills/*.json" \
       -o -path "*/chatgpt-apps/*.json" \
       -o -path "*/workflows/*.js" \
       -o -path "*/nomad-jobs/*.nomad.json" \
       -o -path "*/xai-grok-bot/*.json" \) 2>/dev/null
)
for proj in "${projection_paths[@]}"; do
  # Derive canonical name + expected canonical kind-subdir from the projection path.
  if [[ "$proj" == */agents/*.md ]]; then
    name=$(basename "$proj" .md)
    expected_kind="agents"
  elif [[ "$proj" == */skills/*/SKILL.md ]]; then
    name=$(basename "$(dirname "$proj")")
    expected_kind="skills"
  elif [[ "$proj" == */commands/*.md ]]; then
    name=$(basename "$proj" .md)
    expected_kind="commands"
  elif [[ "$proj" == */codex-skills/*/SKILL.md ]]; then
    name=$(basename "$(dirname "$proj")")
    expected_kind="agents|skills"   # codex-skills accepts either
  elif [[ "$proj" == */openclaw-agents/*.yaml ]]; then
    name=$(basename "$proj" .yaml)
    expected_kind="agents"
  elif [[ "$proj" == */claude-skills/*.json ]]; then
    name=$(basename "$proj" .json)
    expected_kind="tools"
  elif [[ "$proj" == */chatgpt-apps/*.json ]]; then
    name=$(basename "$proj" .json)
    expected_kind="tools"
  elif [[ "$proj" == */workflows/*.js ]]; then
    name=$(basename "$proj" .js)
    expected_kind="workflows"
  elif [[ "$proj" == */nomad-jobs/*.nomad.json ]]; then
    name=$(basename "$proj" .nomad.json)
    expected_kind="jobs"
  elif [[ "$proj" == */xai-grok-bot/*.json ]]; then
    name=$(basename "$proj" .json)
    expected_kind="agents"
  else
    continue
  fi
  # Resolve canonical from kind-subdirs first, then flat-layout fallback.
  found_canonical=""
  for sub in agents skills commands mcp mcp-portal hooks tools workflows jobs; do
    if [ -f "$REPO_DIR/canonical/$sub/${name}.md" ]; then
      found_canonical="$REPO_DIR/canonical/$sub/${name}.md"
      break
    fi
  done
  if [ -n "$found_canonical" ]; then
    continue   # has a canonical source (from kind-subdir)
  fi
  # Pointer-file exception: owner_repo + prompt_url frontmatter
  if grep -qE "^prompt_url:" "$proj" 2>/dev/null && grep -qE "^owner_repo:" "$proj" 2>/dev/null; then
    dim "  ok: $(basename "$(dirname "$(dirname "$proj")")")/$name (pointer; canonical/ not required)"
    continue
  fi
  red "  ERROR: orphan projection $proj — missing canonical/${expected_kind}/${name}.md (not a pointer either)"
  ERRORS=$((ERRORS + 1))
done
echo ""


# Also enforce: every mcpServers entry in plugins/<plug>/.mcp.json must have a canonical source.
for mcp_json in $(find "$PLUGINS_DIR" -maxdepth 3 -name ".mcp.json" 2>/dev/null); do
  while IFS= read -r srv; do
    [ -n "$srv" ] || continue
    canonical=""
    for sub in mcp agents; do  # check mcp/ then fallback to agents/ for old-naming
      if [ -f "$REPO_DIR/canonical/$sub/${srv}.md" ]; then canonical="found"; break; fi
    done
    [ -z "$canonical" ] && [ -f "$REPO_DIR/canonical/${srv}.md" ] && canonical="found"
    if [ -z "$canonical" ]; then
      red "  ERROR: $mcp_json declares mcpServers.${srv} but no canonical/mcp/${srv}.md exists"
      ERRORS=$((ERRORS + 1))
    fi
  done < <(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print('\n'.join((d.get('mcpServers') or {}).keys()))" "$mcp_json" 2>/dev/null)
done

# --- Canonical name unique across kinds ---
# dispatch.sh, pre-commit-drift.sh and this script resolve a name by searching the kind-subdirs in a
# fixed order and taking the FIRST hit. The same basename under two kinds therefore silently shadows
# one of them: `dispatch.sh sync <name>` projects only the first, and the other is never projected
# or drift-checked. LINT_CANONICAL_DIR overrides the root (tests only).
echo "Checking canonical names are unique across kinds..."
CANONICAL_ROOT="${LINT_CANONICAL_DIR:-$REPO_DIR/canonical}"
declare -A CANON_KIND=()
while IFS= read -r f; do
  rel="${f#"$CANONICAL_ROOT"/}"
  kind="${rel%%/*}"
  cname="$(basename "$f" .md)"
  if [ -n "${CANON_KIND[$cname]+x}" ]; then
    red "  ERROR: canonical name '$cname' exists under two kinds: ${CANON_KIND[$cname]}/ and $kind/ (dispatch resolves only the first)"
    ERRORS=$((ERRORS + 1))
  else
    CANON_KIND[$cname]="$kind"
  fi
done < <(find "$CANONICAL_ROOT" -mindepth 2 -maxdepth 2 -name "*.md" -not -name "README.md" -not -path "*/.dispatch-state/*" 2>/dev/null | sort)
echo ""

# --- Summary ---
echo "=== Lint Summary ==="
if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
  green "All clear — no conflicts or issues found."
else
  [ $ERRORS -gt 0 ] && red "Errors: $ERRORS"
  [ $WARNINGS -gt 0 ] && yellow "Warnings: $WARNINGS"
fi

exit $ERRORS
