#!/usr/bin/env bash
# Guard for #281: the same defect class #239 fixed for chitty-autonomy —
# canonical skill body prose referencing the skill's own bundled scripts /
# assets via a ~/.claude/skills/<name>/ install path, which is forbidden
# (centralized registration) and does not exist on operator hosts. The
# scripts ship inside the owning plugin, so the correct reference is
# plugin-root-relative: ${CLAUDE_PLUGIN_ROOT}/skills/<name>/...
#
# Per-reference verification done for this gate (not blind substitution):
#   evidence-egress (plugin chittyos-legal): the claude-code projection
#     ships skills/evidence-egress/scripts/{discover,audit,report}.sh and
#     assets/config.json. Its scripts derive SKILL_DIR from their own
#     location. (An earlier revision also carried a STATE_FILE pointing
#     at assets/state.json; #283 Part 2 removed it — nothing consumed
#     it — and the Part 2 pins below keep it out.)
#   market (plugin chittymarket-manager): the claude-code projection
#     ships skills/market/market.sh next to its SKILL.md.
#   Codex projections of both skills carry SKILL.md only — the reference
#     is inert there until #213 projects executables; that is pre-existing
#     and not a regression (the old path resolved nowhere).
#
# Deliberately NOT pinned as forbidden:
#   - market.md's source_links entry `local://~/.claude/skills/market`
#     (frontmatter source link, the warn-only class left by #239). The
#     scan below drops `local://` source-link lines before matching, so
#     this entry is out of the gate's scope by construction, and
#   - market.md Key File Paths `~/.claude/skills/<id>/SKILL.md`, a
#     description of the managed local install layout (with parallel
#     generic lines for agents and hooks). market.sh operates on that
#     layout via the paths it does read — MANIFEST, SETTINGS and
#     BLOCKLIST under ~/.claude — not via SKILLS_DIR: market.sh defines
#     SKILLS_DIR="$HOME/.claude/skills" (market.sh:36) but never uses it.
#     The line names arbitrary artifact ids (<id>), not this skill's
#     bundled script, so the per-skill-scoped patterns below (which
#     require the skill's own name right after …/skills/) never match it.
#   The forbidden patterns are therefore scoped to each skill's own
#   name (…/skills/evidence-egress and …/skills/market), never the
#   generic …/skills/ prefix.
#
# Why no existing gate caught it: check-source-freshness.sh resolves
# source_links only, and the dispatch audit proves canonical ==
# projection. The bad paths were canonical body prose, faithfully
# projected — both gates green while the instructions pointed at paths
# that cannot exist.
#
# Checks (per skill):
#   T1 TEXT. The canonical skill references none of its own bundled
#      scripts/assets via a ~/.claude/skills/<name> path in any spelling
#      (~, $HOME, ${HOME}), in any form: followed by /, by a non-name
#      character, or by end-of-line (the bare directory form, e.g.
#      `cd ~/.claude/skills/<name>`), or split across a backslash
#      continuation. The scan therefore runs on a continuation-joined
#      copy of the file (a backslash-newline is deleted, exactly as the
#      shell reads it) with `local://` source-link lines dropped.
#   T2 EXISTENCE. Each referenced script exists and is executable in the
#      claude-code plugin projection.
#   T3 PROJECTION. No file under the owning plugin references the
#      forbidden ~/.claude/skills/<name> path — same joined scan, same
#      spellings and forms as T1.
set -euo pipefail
ROOT="${FORBIDDEN_PATHS_TEST_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"

FAILS=0
ok()   { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }

# scan_forbidden <file> <skill>: print the logical lines of <file> that
# reference the forbidden ~/.claude/skills/<skill> path. Lines are
# continuation-joined first (trailing backslash deleted, next line
# concatenated with no added separator — the shell's reading), and
# `local://` source-link lines are dropped (warn-only class, see header).
# The skill name must be followed by /, a character that cannot be part
# of a skill name, or end-of-line, so the bare directory form counts but
# a longer name that merely starts with the skill's (…/skills/market…)
# does not.
scan_forbidden() {
  local file="$1" skill="$2"
  local re="(~|\\\$HOME|\\\$\\{HOME\\})/\\.claude/skills/$skill(/|[^A-Za-z0-9_-]|\$)"
  awk '
    {
      buf = buf $0
      if (buf ~ /\\[[:space:]]*$/) { sub(/\\[[:space:]]*$/, "", buf); next }
      print buf; buf = ""
    }
    END { if (buf != "") print buf }
  ' "$file" | grep -v 'local://' | grep -E "$re" || true
}

check_skill() {
  local label="$1" canon="$2" plugin_dir="$3" skill="$4"; shift 4
  local ref hits f

  [[ -f "$canon" ]] || { fail "$label: canonical skill not found: $canon"; return; }
  hits="$(scan_forbidden "$canon" "$skill")"
  if [[ -n "$hits" ]]; then
    fail "$label: $(basename "$canon") references a forbidden ~/.claude/skills/$skill path (any spelling or form): $hits"
  else
    ok "$label: $(basename "$canon") has no ~/.claude/skills/$skill reference (any spelling or form)"
  fi

  local rel
  for rel in "$@"; do
    ref="\${CLAUDE_PLUGIN_ROOT}/skills/$skill/$rel"
    if grep -qF "$ref" "$canon"; then
      ok "$label: $(basename "$canon") references $rel via CLAUDE_PLUGIN_ROOT"
    else
      fail "$label: $(basename "$canon") does not reference $ref"
    fi
    if [[ -x "$plugin_dir/skills/$skill/$rel" ]]; then
      ok "$label: $rel exists and is executable in the plugin projection"
    else
      fail "$label: $rel missing or not executable: $plugin_dir/skills/$skill/$rel"
    fi
  done

  hits=""
  while IFS= read -r -d '' f; do
    hits="$hits$(scan_forbidden "$f" "$skill")"
  done < <(find "$plugin_dir" -type f -print0 2>/dev/null)
  if [[ -n "$hits" ]]; then
    fail "$label: a $plugin_dir projection still references ~/.claude/skills/$skill (any spelling or form): $hits"
  else
    ok "$label: no projection references ~/.claude/skills/$skill (any spelling or form)"
  fi
}

check_skill "evidence-egress" \
  "$ROOT/canonical/skills/evidence-egress.md" \
  "$ROOT/plugins/chittyos-legal" \
  "evidence-egress" \
  "scripts/discover.sh" "scripts/audit.sh" "scripts/report.sh"

# #283 Part 2 (prose limited to what executes): lib.sh defined
# STATE_FILE="${SKILL_DIR}/assets/state.json" but nothing ever read or
# wrote it — no state file exists and report.sh derives everything by
# globbing the report dir. The definition and the canonical State
# line's run-state claim are deleted; reintroduction waits for a real
# consumer. Likewise assets/config.json carried a dead
# report_retention_days key that nothing reads. Pin all three out.
EG_CANON="$ROOT/canonical/skills/evidence-egress.md"
EG_LIB="$ROOT/plugins/chittyos-legal/skills/evidence-egress/scripts/lib.sh"
EG_CONFIG="$ROOT/plugins/chittyos-legal/skills/evidence-egress/assets/config.json"
if grep -q 'STATE_FILE' "$EG_LIB"; then
  fail "evidence-egress (#283 Part 2): lib.sh still defines STATE_FILE (no consumer exists)"
else
  ok "evidence-egress (#283 Part 2): lib.sh has no STATE_FILE definition"
fi
if grep -q 'report_retention_days' "$EG_CONFIG"; then
  fail "evidence-egress (#283 Part 2): config.json still carries the dead report_retention_days key"
else
  ok "evidence-egress (#283 Part 2): config.json has no report_retention_days key"
fi

# #283: evidence-egress prose pointed at scripts that never shipped —
# scripts/move.sh, scripts/cleanup.sh and assets/neon-source.sh do not
# exist in the evidence-egress projection (and never existed in repo
# history; the prose arrived with the skill in #21), and the "Old
# reports cleaned after 30 days" claim had no cleaner behind it. The
# "separate explicit subcommands" claim was the same class: audit.sh
# accepts only --root/--case/--all and discover.sh/report.sh have no
# ingest/move/delete modes — ingest is the pipeline-submit skill and
# move/delete happen outside this skill. Part 2 adds the State line's
# assets/state.json run-state claim (the file never existed). Pin the
# phantom references out of the canonical skill and its projections.
# Scoped to evidence-egress files only: chitty-cleanup's own
# scripts/cleanup.sh is real and is referenced by its own skill.
for f in "$EG_CANON" \
         "$ROOT/plugins/chittyos-legal/skills/evidence-egress/SKILL.md" \
         "$ROOT/plugins/chittyos-legal/codex-skills/evidence-egress/SKILL.md"; do
  [[ -f "$f" ]] || { fail "evidence-egress (#283): file not found: $f"; continue; }
  hits="$(grep -nE 'scripts/(move|cleanup)\.sh|neon-source\.sh|cleaned after 30 days|separate explicit subcommands|assets/state\.json' "$f" || true)"
  if [[ -n "$hits" ]]; then
    fail "evidence-egress (#283): ${f#$ROOT/} still references a phantom script, the 30-day cleanup claim, the nonexistent-subcommands claim, or the removed run-state file: $hits"
  else
    ok "evidence-egress (#283): no phantom script references in ${f#$ROOT/}"
  fi
done

check_skill "market" \
  "$ROOT/canonical/skills/market.md" \
  "$ROOT/plugins/chittymarket-manager" \
  "market" \
  "market.sh"

[[ "$FAILS" -eq 0 ]] || { echo "$FAILS check(s) failed" >&2; exit 1; }
echo "All forbidden skills-path checks passed (#281)"
