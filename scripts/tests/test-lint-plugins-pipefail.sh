#!/usr/bin/env bash
# Guard for #233: lint-plugins.sh runs under `set -euo pipefail`, so any
# `... | grep -q ...` check is a race. grep -q exits as soon as it matches;
# the writer (echo/tr/head) then takes SIGPIPE, exits 141, and pipefail
# reports the whole pipeline as failed — a field that IS present was
# intermittently reported missing in CI ("echo: write error: Broken pipe",
# then "frontmatter missing fields: name" for a file with name: on line 2).
#
# Checks, in order of strength:
#   T1 TEXT (deterministic). No non-comment line of lint-plugins.sh pipes
#      into a quiet grep, and the two frontmatter field checks use
#      here-strings. "Quiet" covers every spelling of the early-exit flag:
#      a short-flag cluster containing q (-q, -qE, -qx, -nq, ...), the long
#      flags --quiet / --silent, via either pipe operator (| or bash's |&),
#      and split across lines (trailing backslash, or a newline right after
#      the pipe — bash continues a pipeline there). The scan therefore runs
#      on a comment-stripped, continuation-joined copy of the script and
#      parses the grep invocation's leading option tokens instead of
#      matching one literal spelling. This is the anti-reintroduction gate:
#      the runtime flake is a scheduling race, so a behaviour-only test
#      cannot be trusted to catch a revert.
#   T2 RUNTIME (positive). The real lint script, copied into a minimal
#      fixture tree whose one SKILL.md has valid frontmatter, passes 25/25
#      runs and never prints "frontmatter missing fields".
#   T3 RUNTIME (negative). The same fixture with description: (then name:)
#      removed must still FAIL with the field named — the fix must not turn
#      a non-match into a pass.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LINT="${LINT_SCRIPT:-$ROOT/scripts/lint-plugins.sh}"
[[ -f "$LINT" ]] || { echo "FAIL - script not found: $LINT" >&2; exit 1; }

FAILS=0
ok()   { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }

# --- T1: no pipe into a quiet grep; frontmatter checks are here-strings ------
# One awk pass: drop full-line comments, join continuation lines (trailing
# backslash, or a trailing | / |& — bash continues the pipeline on the next
# line), then for each logical line look for a pipe operator feeding a grep
# whose leading option tokens spell quiet (-q in any short-flag cluster, or
# --quiet / --silent). "||" is masked first: it is shell OR, not a pipe, and
# its second bar must not be mistaken for one. Option parsing stops at the
# first non-option token (the pattern) or at "--".
piped="$(awk '
  function scan(line,   s, rest, tail, n, toks, i, tok) {
    s = line
    gsub(/\|\|/, "  ", s)
    rest = s
    while (match(rest, /[|]&?[[:space:]]*grep[[:space:]]/)) {
      tail = substr(rest, RSTART + RLENGTH)
      sub(/^[[:space:]]+/, "", tail)
      n = split(tail, toks, /[[:space:]]+/)
      for (i = 1; i <= n; i++) {
        tok = toks[i]
        if (tok == "--") break
        if (tok ~ /^--[a-zA-Z-]+$/) {
          if (tok == "--quiet" || tok == "--silent") { print line; return }
          continue
        }
        if (tok ~ /^-[a-zA-Z0-9]+$/) {
          if (index(tok, "q") > 0) { print line; return }
          continue
        }
        break
      }
      rest = substr(rest, RSTART + 1)
    }
  }
  /^[[:space:]]*#/ { next }
  {
    buf = buf $0
    if (buf ~ /\\[[:space:]]*$/ || buf ~ /[|]&?[[:space:]]*$/) {
      sub(/\\[[:space:]]*$/, "", buf)
      buf = buf " "
      next
    }
    scan(buf)
    buf = ""
  }
  END { if (buf != "") scan(buf) }
' "$LINT")"
if [[ -z "$piped" ]]; then
  ok "no pipeline feeds a quiet grep in lint-plugins.sh"
else
  fail "pipeline(s) into a quiet grep reintroduced (pipefail + SIGPIPE race, #233): $piped"
fi

for field in name description; do
  if grep -Fq "grep -qE \"^$field\\s*:\" <<< \"\$fm\"" "$LINT"; then
    ok "frontmatter '$field' check uses a here-string"
  else
    fail "frontmatter '$field' check is not the here-string form (see #233)"
  fi
done

# --- T2/T3: the real script against a fixture tree ----------------------------
FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT
mkdir -p "$FIX/scripts" "$FIX/plugins/p1/.claude-plugin" "$FIX/plugins/p1/skills/s1" "$FIX/canonical/skills"
cp "$LINT" "$FIX/scripts/lint-plugins.sh"
printf '{"name":"p1","version":"1.0.0","description":"fixture"}\n' > "$FIX/plugins/p1/.claude-plugin/plugin.json"
printf '# s1 canonical\n' > "$FIX/canonical/skills/s1.md"
SKILL="$FIX/plugins/p1/skills/s1/SKILL.md"
write_skill() { # $1 = frontmatter body lines
  printf -- '---\n%s\n---\nbody\n' "$1" > "$SKILL"
}

write_skill $'name: s1\ndescription: fixture skill'
bad=0
for i in $(seq 1 25); do
  if ! out="$(bash "$FIX/scripts/lint-plugins.sh" 2>&1)"; then
    fail "fixture lint run $i exited non-zero on valid frontmatter: $out"; bad=1; break
  fi
  if [[ "$out" == *"frontmatter missing fields"* ]]; then
    fail "fixture lint run $i reported a present field missing: $out"; bad=1; break
  fi
done
(( bad == 0 )) && ok "fixture lint passes 25/25 on valid frontmatter, no false 'missing fields'"

write_skill $'name: s1'
if out="$(bash "$FIX/scripts/lint-plugins.sh" 2>&1)"; then
  fail "fixture lint passed with description: removed — non-match no longer fails"
elif [[ "$out" == *"frontmatter missing fields: description"* ]]; then
  ok "missing description: still fails, field named"
else
  fail "missing description: failed but without the expected message: $out"
fi

write_skill $'description: fixture skill'
if out="$(bash "$FIX/scripts/lint-plugins.sh" 2>&1)"; then
  fail "fixture lint passed with name: removed — non-match no longer fails"
elif [[ "$out" == *"frontmatter missing fields: name"* ]]; then
  ok "missing name: still fails, field named"
else
  fail "missing name: failed but without the expected message: $out"
fi

if (( FAILS > 0 )); then echo "$FAILS lint-plugins pipefail test(s) failed"; exit 1; fi
echo "all lint-plugins pipefail tests passed"
