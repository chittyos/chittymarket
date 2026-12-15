#!/usr/bin/env bash
# Guard for #239: the chitty-autonomy skills told the agent the Phase 0
# preflight lives at ~/.claude/skills/chitty-autonomy/scripts/preflight.sh.
# That is a local-skills install path — forbidden by the global CLAUDE.md
# (centralized registration) — and it does not exist on the operator's
# hosts, so an autobot run reported the script "missing from expected
# installation path" and proposed restoring the forbidden install.
#
# Why no existing gate caught it: check-source-freshness.sh resolves the
# source_links (local://...) of generated records, and the dispatch audit
# proves canonical == projection. The bad path was body prose in the
# canonical, faithfully projected everywhere — both gates were green while
# the instruction pointed at a path that cannot exist.
#
# Checks:
#   T1 TEXT. Neither canonical autobot skill that names the preflight
#      (chitty-autonomy, chitty-autonomy-affirm) references a
#      ~/.claude/skills/ path in either spelling (~ or $HOME), and both
#      reference the script relative to the plugin root:
#      ${CLAUDE_PLUGIN_ROOT}/skills/chitty-autonomy/scripts/preflight.sh
#   T2 EXISTENCE. The referenced script exists in the plugin projection
#      at plugins/chittyagent-autobot/skills/chitty-autonomy/scripts/preflight.sh
#      (and is executable).
#   T3 PROJECTION. No file under plugins/chittyagent-autobot/ references
#      ~/.claude/skills/chitty-autonomy in either spelling (~ or $HOME)
#      — the projections carry the fix.
set -euo pipefail
ROOT="${AUTOBOT_TEST_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
CANON_A="$ROOT/canonical/skills/chitty-autonomy.md"
CANON_B="$ROOT/canonical/skills/chitty-autonomy-affirm.md"
SCRIPT="$ROOT/plugins/chittyagent-autobot/skills/chitty-autonomy/scripts/preflight.sh"
REF='${CLAUDE_PLUGIN_ROOT}/skills/chitty-autonomy/scripts/preflight.sh'

FAILS=0
ok()   { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }

# Forbidden-path patterns cover both spellings of the home directory:
# ~/.claude/skills/ and $HOME/.claude/skills/ (and ${HOME}). The trailing
# slash after "skills" is required, so prose like the canonical's own
# "# ~/.claude/skills install; that path is forbidden" comment (no slash)
# does not trip the gate.
FORBIDDEN_ANY='(~|\$HOME|\$\{HOME\})/\.claude/skills/'
FORBIDDEN_AUTO='(~|\$HOME|\$\{HOME\})/\.claude/skills/chitty-autonomy'

for f in "$CANON_A" "$CANON_B"; do
  [[ -f "$f" ]] || { fail "canonical skill not found: $f"; continue; }
  if grep -qE "$FORBIDDEN_ANY" "$f"; then
    fail "$(basename "$f") references a forbidden ~/.claude/skills/ path (either spelling)"
  else
    ok "$(basename "$f") has no ~/.claude/skills/ reference (either spelling)"
  fi
  if grep -qF "$REF" "$f"; then
    ok "$(basename "$f") references the preflight via CLAUDE_PLUGIN_ROOT"
  else
    fail "$(basename "$f") does not reference $REF"
  fi
done

if [[ -x "$SCRIPT" ]]; then
  ok "preflight.sh exists and is executable in the plugin projection"
else
  fail "preflight.sh missing or not executable: $SCRIPT"
fi

if grep -rqE "$FORBIDDEN_AUTO" "$ROOT/plugins/chittyagent-autobot/" 2>/dev/null; then
  fail "a chittyagent-autobot projection still references ~/.claude/skills/chitty-autonomy (either spelling)"
else
  ok "no chittyagent-autobot projection references ~/.claude/skills/chitty-autonomy (either spelling)"
fi

[[ "$FAILS" -eq 0 ]] || { echo "$FAILS check(s) failed" >&2; exit 1; }
echo "All autobot preflight-path checks passed"
