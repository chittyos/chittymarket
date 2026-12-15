#!/usr/bin/env bash
# Prose-is-a-projection-of-execution gate (canonical rule:
# nb-development-defaults, "Prose Is a Projection of Execution").
# Generalizes the per-skill pins of #281/#283 (test-forbidden-skills-paths.sh,
# evidence-egress + market only) to every canonical skill: a file reference
# asserted in skill prose must resolve to a file that actually ships.
#
# SCOPE — what is scanned. The BODY of each canonical/skills/<name>.md
# (frontmatter excluded, see below), read on continuation-joined lines (a
# backslash-newline is deleted, exactly as a reader/shell sees it). Three
# reference forms are extracted:
#   CPR   ${CLAUDE_PLUGIN_ROOT}/skills/<skill>/(scripts|assets)/<path>,
#         braced or unbraced ($CLAUDE_PLUGIN_ROOT/skills/...)
#         -> resolved exactly: plugins/<plugin-of-skill>/skills/<skill>/<path>.
#         An anchor skill that is not a canonical skill FAILS: the
#         reference resolves nowhere, so it is drift, not a skip.
#   LIT   plugins/<plug>/skills/<skill>/(scripts|assets)/<path>
#         -> resolved exactly, as written.
#   BARE  (scripts|assets)/<path> at a token boundary (not preceded by a
#         path character, $, ~, { or }; a leading ./ is a boundary, not
#         a path continuation) -> resolved against, in order:
#         the skill's own projection dir, the repo root, then any other
#         skill's projection dir. A bare reference is a claim that the
#         file exists SOMEWHERE it could plausibly mean; it fails only
#         when it exists nowhere — the #283 phantom class.
# Existence is checked against the claude-code projection
# (plugins/<plug>/skills/<name>/), the only projection that ships
# executables (#213).
#
# SCOPE — what is deliberately NOT scanned, and why:
#   - Frontmatter. Only source_links are covered elsewhere —
#     scripts/check-source-freshness.sh resolves source_links and
#     nothing else; this gate owns body prose claims, not metadata.
#   - canonical/agents/, canonical/commands/, canonical/workflows/.
#     Only canonical/skills bodies are scanned; references asserted in
#     those trees are outside this gate's scope.
#   - ~/.claude and other home/config paths. They never match: a
#     (scripts|assets)/ token preceded by / (or $/~/{/}) is not BARE, and
#     only the two anchored forms above are checked exactly.
#   - Placeholder paths (skills/<id>/..., /workers/scripts/{name}/...).
#     <, > and braces are not path characters here, so a placeholder
#     token never forms. Generic layout descriptions are safe by
#     construction.
#   - data/, references/ and other prefixes. The defect class this gate
#     exists for is asserted executables/assets; widening the prefix set
#     is a separate, deliberate change, not a drive-by.
#   - Code fences are NOT exempt. A fenced command is still an
#     instruction an agent will run (capability-governor's fenced
#     invocations are its real scripts). An example genuinely aimed at
#     another system resolves via the cross-skill/repo-root checks, or
#     takes an allowlist entry below — scoped and dated, never silent.
#
# ALLOWLIST. A hit that is pre-existing and homed outside this repo is
# carried as one line: skill|reference|YYYY-MM-DD|reason. Entries are
# ratcheted: an entry that matches no current hit FAILS the gate (the
# reference now resolves, or is gone — remove the entry). Nothing else
# may be allowlisted; a new phantom reference is drift and gets deleted
# or built, per the canonical rule.
#
# BOUNDARY. This gate checks that referenced files EXIST. Whether a
# shipped script parses or runs is a different defect class — see #286
# (check-neon.sh) — and is not absorbed here.
set -euo pipefail
ROOT="${PROSE_EXECUTION_TEST_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
CANON="$ROOT/canonical/skills"

FAILS=0
ok()   { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILS=$((FAILS + 1)); }

ALLOWLIST=(
  "fc-lease-compile|scripts/field_model_to_schema.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/lease_rules.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/validate_lease_record.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/compile_lease.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/check_attachments.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/add_signer.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/assemble_package.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|scripts/tag_esign.py|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "fc-lease-compile|assets/f-canonical-mark.svg|2026-12-14|implementation homed outside this repo in furnished-condos/ChittyPro-Compile (declared in the skill); reference is relative to that home"
  "wrangler-audit|scripts/observability-off.mjs|2026-12-14|reference explicitly names CHITTYOS/chittyentity as its home; the file is not shipped by this repo"
)
declare -A ALLOW_USED=()

# skill -> plugin map, from canonical frontmatter.
MAP="$(mktemp)"
trap 'rm -f "$MAP"' EXIT
plugin_of() { awk -F'\t' -v s="$1" '$1 == s { print $2; exit }' "$MAP"; }
frontmatter_plugin() {
  awk '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { exit }
    fm && /^plugin:/ { print $2; exit }
  ' "$1"
}
for f in "$CANON"/*.md; do
  s="$(basename "$f" .md)"
  p="$(frontmatter_plugin "$f")"
  [[ -n "$p" ]] && printf '%s\t%s\n' "$s" "$p" >> "$MAP"
done

# extract_refs <file>: emit "KIND<TAB>anchor-skill<TAB>literal-plugin<TAB>relpath"
# per reference, on continuation-joined body lines (frontmatter skipped).
extract_refs() {
  awk '
    # c != "" matters: index(charset, "") is 1 in awk, so the empty string
    # (substr past end-of-line) would otherwise read as a path char and the
    # *_len scans below would never terminate on a token that runs to EOL.
    function is_name_char(c) { return (c != "" && index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-", c) > 0) }
    function is_path_char(c) { return (c != "" && index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._/-", c) > 0) }
    function name_len(s, i,   n) { n = 0; while (is_name_char(substr(s, i + n, 1))) n++; return n }
    function path_len(s, i,   n) { n = 0; while (is_path_char(substr(s, i + n, 1))) n++; return n }
    function clean(tok,   t) {
      t = tok
      while (t ~ /[.\/]$/) sub(/[.\/]$/, "", t)
      return t
    }
    function emit(kind, skill, plug, rel,   r) {
      r = clean(rel)
      if (r ~ /^(scripts|assets)\/.+/) print kind "\t" skill "\t" plug "\t" r
    }
    function scan_cpr(s, anchor,   i, j, k, skill, rel) {
      i = 1
      while ((j = index(substr(s, i), anchor)) > 0) {
        k = i + j - 1 + length(anchor)
        skill = substr(s, k, name_len(s, k)); k += length(skill)
        if (substr(s, k, 1) == "/") {
          rel = substr(s, k + 1, path_len(s, k + 1))
          if (rel ~ /^(scripts|assets)\//) emit("CPR", skill, "-", rel)
        }
        i = k
      }
    }
    function scan(s,   i, j, k, skill, plug, rel, pre, tok, anchor) {
      # CPR: ${CLAUDE_PLUGIN_ROOT}/skills/<skill>/<rel>, braced or
      # unbraced. The two anchors are disjoint: the braced form has }
      # where the unbraced form requires /, so neither loop can match
      # the other spelling.
      scan_cpr(s, "${CLAUDE_PLUGIN_ROOT}/skills/")
      scan_cpr(s, "$CLAUDE_PLUGIN_ROOT/skills/")
      # LIT: plugins/<plug>/skills/<skill>/<rel>
      i = 1
      while ((j = index(substr(s, i), "plugins/")) > 0) {
        k = i + j - 1 + length("plugins/")
        plug = substr(s, k, name_len(s, k)); k += length(plug)
        if (substr(s, k, 8) == "/skills/") {
          k += 8
          skill = substr(s, k, name_len(s, k)); k += length(skill)
          if (substr(s, k, 1) == "/") {
            rel = substr(s, k + 1, path_len(s, k + 1))
            if (rel ~ /^(scripts|assets)\//) emit("LIT", skill, plug, rel)
          }
        }
        i = k + 1
      }
      # BARE: (scripts|assets)/<path> at a token boundary
      i = 1
      while (i <= length(s)) {
        j = index(substr(s, i), "scripts/")
        k = index(substr(s, i), "assets/")
        if (j == 0 && k == 0) break
        if (j == 0 || (k > 0 && k < j)) j = k
        j = i + j - 1
        pre = (j == 1) ? "" : substr(s, j - 1, 1)
        # A leading ./ is a token boundary, not a path continuation:
        # "./scripts/x" asserts a path relative to here, so resolve the
        # token (which starts at j, ./ already stripped) as BARE. The
        # ./ itself must sit at a boundary — "foo./scripts" and
        # "../scripts" stay path continuations and are skipped.
        if (pre == "/" && j >= 3 && substr(s, j - 2, 1) == "." && (j == 3 || (substr(s, j - 3, 1) != "" && !is_path_char(substr(s, j - 3, 1)) && substr(s, j - 3, 1) != "$" && substr(s, j - 3, 1) != "~" && substr(s, j - 3, 1) != "{" && substr(s, j - 3, 1) != "}"))) {
          tok = substr(s, j, path_len(s, j))
          emit("BARE", "-", "-", tok)
          i = j + length(tok)
        } else if (pre != "" && (is_path_char(pre) || pre == "$" || pre == "~" || pre == "{" || pre == "}")) {
          i = j + 1
        } else {
          tok = substr(s, j, path_len(s, j))
          emit("BARE", "-", "-", tok)
          i = j + length(tok)
        }
      }
    }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { fm = 0; next }
    fm { next }
    {
      buf = buf $0
      if (buf ~ /\\[[:space:]]*$/) { sub(/\\[[:space:]]*$/, "", buf); next }
      scan(buf); buf = ""
    }
    END { if (buf != "") scan(buf) }
  ' "$1"
}

allowlisted() { # <skill> <rel> -> prints the allowlist line if present
  local entry
  for entry in "${ALLOWLIST[@]}"; do
    if [[ "${entry%%|*}" == "$1" && "$(echo "$entry" | cut -d'|' -f2)" == "$2" ]]; then
      echo "$entry"
      return 0
    fi
  done
  return 1
}

TOTAL_REFS=0
SKILLS_WITH_REFS=0
for f in "$CANON"/*.md; do
  skill="$(basename "$f" .md)"
  plugin="$(plugin_of "$skill")"
  if [[ -z "$plugin" ]]; then
    fail "$skill: no plugin: field in canonical frontmatter — cannot resolve its references"
    continue
  fi
  refs="$(extract_refs "$f" | sort -u)"
  [[ -n "$refs" ]] || continue
  SKILLS_WITH_REFS=$((SKILLS_WITH_REFS + 1))
  skill_fails=0
  while IFS=$'\t' read -r kind askill aplug rel; do
    [[ -n "$kind" ]] || continue
    TOTAL_REFS=$((TOTAL_REFS + 1))
    resolved=""
    case "$kind" in
      CPR)
        tp="$(plugin_of "$askill")"
        if [[ -z "$tp" ]]; then
          fail "$skill: prose references \${CLAUDE_PLUGIN_ROOT}/skills/$askill/$rel (CPR) but $askill is not a canonical skill — the anchor resolves nowhere; delete the claim or fix the skill name"
          skill_fails=$((skill_fails + 1))
          continue
        fi
        [[ -e "$ROOT/plugins/$tp/skills/$askill/$rel" ]] && resolved="plugins/$tp/skills/$askill/$rel"
        ;;
      LIT)
        [[ -e "$ROOT/plugins/$aplug/skills/$askill/$rel" ]] && resolved="plugins/$aplug/skills/$askill/$rel"
        ;;
      BARE)
        if [[ -e "$ROOT/plugins/$plugin/skills/$skill/$rel" ]]; then
          resolved="plugins/$plugin/skills/$skill/$rel"
        elif [[ -e "$ROOT/$rel" ]]; then
          resolved="$rel (repo root)"
        elif find "$ROOT/plugins" -path "*/skills/*/$rel" -print -quit 2>/dev/null | grep -q .; then
          resolved="(another skill's projection)"
        fi
        ;;
    esac
    if [[ -n "$resolved" ]]; then
      continue
    fi
    if entry="$(allowlisted "$skill" "$rel")"; then
      ALLOW_USED["$skill|$rel"]=1
      ok "$skill: $rel unresolved in-repo — allowlisted $(echo "$entry" | cut -d'|' -f3): $(echo "$entry" | cut -d'|' -f4)"
      continue
    fi
    fail "$skill: prose references $rel ($kind) but it does not exist in the skill's plugin projection or anywhere it could resolve — delete the claim or build the file"
    skill_fails=$((skill_fails + 1))
  done <<< "$refs"
  [[ "$skill_fails" -eq 0 ]] && ok "$skill: all asserted scripts//assets references resolve"
done

# Ratchet: an allowlist entry that matched no hit is stale — the reference
# now resolves or is gone, and the entry must be removed with it.
for entry in "${ALLOWLIST[@]}"; do
  s="${entry%%|*}"; r="$(echo "$entry" | cut -d'|' -f2)"
  if [[ -z "${ALLOW_USED["$s|$r"]:-}" ]]; then
    fail "allowlist: stale entry $s|$r — it matched no unresolved reference; remove it"
  fi
done

echo "prose-execution gate: $TOTAL_REFS references across $SKILLS_WITH_REFS canonical skills checked"
[[ "$FAILS" -eq 0 ]] || { echo "$FAILS check(s) failed" >&2; exit 1; }
echo "All prose-reference checks passed"
