#!/usr/bin/env bash
# Guard for #277: lint-plugins.sh Section 8b fed its collision-report loop
# with a pipeline —
#
#     echo "$collisions" | while IFS= read -r line; do
#       red "  ERROR: canonical name collision: $line"
#       ERRORS=$((ERRORS + 1))
#     done
#
# A pipeline runs the loop in a subshell, so the ERRORS increments never
# reached the parent shell. A canonical name collision printed ERROR, then
# the green "All clear — no conflicts or issues found." summary, and the
# script exited 0. Verified 2026-12-14 with the fixture below
# (canonical/agents/foo.md + canonical/skills/deep/foo.md): the later
# depth-2 uniqueness check cannot rescue this case, because the deep file
# is outside its mindepth/maxdepth window — only 8b's rglob sees both.
#
# Checks, in order of strength:
#   T1 TEXT (deterministic). No non-comment line of lint-plugins.sh pipes
#      into a loop (while/for/until) — the subshell-counter-loss class, not
#      just the 8b instance — and the collisions loop is fed by the
#      process-substitution form. This is the anti-reintroduction gate:
#      T2 proves today's behaviour, T1 proves the pattern cannot return in
#      a form a fixture might miss.
#   T2 RUNTIME (negative). The real lint script, copied into a fixture
#      tree with a deep-nested canonical name collision, must exit
#      non-zero, name the collision, and NOT print "All clear".
#   T3 RUNTIME (positive). The same fixture without the collision must
#      exit 0 — the fix must not turn the loop into an always-fail.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LINT="${LINT_SCRIPT:-$ROOT/scripts/lint-plugins.sh}"
[[ -f "$LINT" ]] || { echo "FAIL - script not found: $LINT" >&2; exit 1; }

FAILS=0
ok()   { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }

# --- T1: no pipe into a loop; collisions loop uses process substitution -----
# One awk pass: drop full-line comments, join continuation lines (trailing
# backslash, or a trailing | / |& — bash continues the pipeline on the next
# line), then flag any logical line where a pipe operator feeds a loop
# keyword. "||" is masked first: it is shell OR, not a pipe.
piped="$(awk '
  /^[[:space:]]*#/ { next }
  {
    buf = buf $0
    if (buf ~ /\\[[:space:]]*$/ || buf ~ /[|]&?[[:space:]]*$/) {
      sub(/\\[[:space:]]*$/, "", buf)
      buf = buf " "
      next
    }
    s = buf
    gsub(/\|\|/, "  ", s)
    if (s ~ /\|&?[[:space:]]*(while|for|until)([[:space:]]|$)/) print buf
    buf = ""
  }
  END {
    if (buf != "") {
      s = buf
      gsub(/\|\|/, "  ", s)
      if (s ~ /\|&?[[:space:]]*(while|for|until)([[:space:]]|$)/) print buf
    }
  }
' "$LINT")"
if [[ -z "$piped" ]]; then
  ok "no pipeline feeds a loop in lint-plugins.sh (no subshell counter loss)"
else
  fail "pipeline(s) into a loop reintroduced (subshell loses counter increments, #277): $piped"
fi

if grep -Fq 'done < <(printf' "$LINT" && grep -Fq '"$collisions")' "$LINT"; then
  ok "collisions loop is fed by process substitution"
else
  fail "collisions loop is not the process-substitution form (see #277)"
fi

# --- T2/T3: the real script against a fixture tree ---------------------------
FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
mkdir -p "$FIX/scripts" "$FIX/plugins/p1/.claude-plugin" "$FIX/plugins/p1/skills/s1" "$FIX/canonical/skills"
cp "$LINT" "$FIX/scripts/lint-plugins.sh"
printf '{"name":"p1","version":"1.0.0","description":"fixture"}\n' > "$FIX/plugins/p1/.claude-plugin/plugin.json"
printf -- '---\nname: s1\ndescription: fixture skill\n---\nbody\n' > "$FIX/plugins/p1/skills/s1/SKILL.md"
printf '# s1 canonical\n' > "$FIX/canonical/skills/s1.md"

# T3 first (clean tree): must pass.
out="$(bash "$FIX/scripts/lint-plugins.sh" 2>&1)" && rc=0 || rc=$?
if (( rc == 0 )) && [[ "$out" == *"All clear"* ]]; then
  ok "clean fixture exits 0 with 'All clear'"
else
  fail "clean fixture should exit 0 with 'All clear' (exit $rc): $out"
fi

# T2: add the deep-nested collision only 8b can see — agents/foo.md is at
# depth 2, skills/deep/foo.md at depth 3, so the depth-2 uniqueness check
# sees foo once and stays silent; 8b's rglob sees both.
mkdir -p "$FIX/canonical/agents" "$FIX/canonical/skills/deep"
printf '# foo agent\n' > "$FIX/canonical/agents/foo.md"
printf '# foo deep skill\n' > "$FIX/canonical/skills/deep/foo.md"
out="$(bash "$FIX/scripts/lint-plugins.sh" 2>&1)" && rc=0 || rc=$?
if (( rc == 0 )); then
  fail "deep-nested collision fixture exited 0 — collision ERROR cannot fail the script (#277)"
elif [[ "$out" != *"canonical name collision: foo"* ]]; then
  fail "collision fixture failed but without naming the collision: $out"
elif [[ "$out" == *"All clear"* ]]; then
  fail "collision fixture printed 'All clear' alongside the ERROR: $out"
else
  ok "deep-nested collision exits $rc, collision named, no 'All clear'"
fi

if (( FAILS > 0 )); then echo "$FAILS lint-plugins section-8b test(s) failed"; exit 1; fi
echo "all lint-plugins section-8b tests passed"
