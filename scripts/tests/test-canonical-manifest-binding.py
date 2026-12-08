#!/usr/bin/env python3
"""A canonical artifact's manifest row must be BOUND to its canonical definition.

WHY THIS EXISTS
---------------
#257 shipped `block-chittyid-generation` as a canonical hook but never updated its
root-manifest row. The row kept `installMode: standalone` pointing at
`~/.claude/hooks/hookify.block-chittyid-generation.local.md` -- a file on no host --
and carried none of `source` / `canon_uri` / `capability`.

No existing gate saw it. Verified by setting the fix aside and re-running:
`market-reconcile.py audit`, `check-overlay-coverage.sh` and
`validate-overlay-schema.py` all returned 0 with the defect present. The cause is
structural: `market-reconcile.py` only APPENDS manifest entries
(`build_new_manifest`) and never reconciles one that already exists, so a row
written before its artifact became canonical is invisible to CI forever.

WHAT IS ENFORCED
----------------
Rows are matched to definitions by IDENTITY (`<kind>-<name>` or bare `name`), not by
`canon_uri`, because the defect being guarded against is precisely a row with no
`canon_uri`.

1. HARD INVARIANT on every row declaring `source: canonical` (45 today):
     - non-empty `canon_uri` and `capability`
     - no `standalone.path`
     - `canon_uri` equals ITS OWN definition's `canon_uri` (or the `canonical_uri`
       alias, which 11 definitions use)
     - `capability` equals ITS OWN definition's `canonical_capability_ref`
   Checking that a URI merely exists somewhere is not enough: a row pointed at
   another artifact's definition is still unbound.

2. IDENTITY RATCHET on the pre-canonical backlog: a row that matches a canonical
   definition but does not declare `source: canonical` must be in KNOWN_UNBOUND
   below. 31 such rows exist. Pinning the SET rather than a count is deliberate --
   an earlier draft capped the number of rows carrying a `standalone.path`, and a
   commit that added one unbound row while converting another passed at net zero.
   Identity has no such hole, and it also catches an unbound row that carries no
   path at all (`neon` and `plugin-skill-creator` are already in that state).

Frontmatter is parsed with yaml.safe_load. A hand-rolled regex kept the surrounding
quotes, and 75 `canonical/mcp-portal/*.md` definitions quote their `canon_uri`,
which would have reddened a correct future PR.
"""
import json
import pathlib
import sys

import yaml

ROOT = pathlib.Path(__file__).resolve().parents[2]

# Row-id prefixes the manifest uses for each canonical kind.
ID_PREFIXES = ("hook-", "skill-", "agent-", "tool-", "workflow-", "mcp-",
               "plugin-", "command-", "job-")

# Rows with a canonical definition that do not yet declare source: canonical.
# Remove an entry when you bind it. NEVER add one: a new entry means a canonical
# artifact shipped with an unbound manifest row, which is the #257 defect.
KNOWN_UNBOUND = {
    'agent-chittyagent-canon',
    'agent-chittyagent-chatgpt',
    'agent-chittyagent-claude',
    'agent-chittyagent-cloudflare',
    'agent-chittyagent-connect',
    'agent-chittyagent-notion',
    'agent-chittyagent-register',
    'neon',
    'plugin-chittyagent-autobot',
    'plugin-skill-creator',
    'skill-checkpoint',
    'skill-chitty-cleanup',
    'skill-chitty-deploy',
    'skill-chitty-health',
    'skill-chitty-pipelines',
    'skill-chitty-registry',
    'skill-chittycontext',
    'skill-chittyos-compliance',
    'skill-chittyxl',
    'skill-dispute',
    'skill-docket',
    'skill-evidence-collect',
    'skill-fact-governance',
    'skill-goal-creator',
    'skill-hygiene',
    'skill-legal-operating-defaults',
    'skill-market',
    'skill-nb-development-defaults',
    'skill-skill-creator',
    'skill-startup-mode',
    'skill-wrangler-audit',
}

# Pre-existing on main, surfaced the first time capability was compared to the
# definition rather than merely required to be non-empty. The row points at the
# PLUGIN's capability while the skill's own definition declares its own:
#   row        chittycanon://capability/market/chittymarket-manager
#   definition chittycanon://capability/market/manifest-forge   (manifest-forge.md)
# Both records exist in capabilities.generated.json. Re-pointing a row's capability
# is an identity change and needs an owner's call, so it is pinned here rather than
# rewritten. Remove this entry when that decision lands.
CAPABILITY_MISMATCH_EXEMPT = {
    "skill-manifest-forge",
}


# Rows carrying a standalone.path whose id matches NO canonical definition. The
# identity ratchet above only sees rows that already match a definition, so without
# this set a path-carrying row with a drifted id (`hookify-block-local-mint`,
# `hook-block-local-mint-local`) is checked by nothing -- a hole the earlier
# path-count ratchet did cover. Matched-or-pinned closes it.
#
# Nine of these 16 are the remaining hookify rules. They have no canonical
# definition at all, so converting one means authoring canonical/hooks/<name>.md
# AND binding its row -- block-chittyid-generation is the worked example.
UNMATCHED_PATH_ROWS = {
    'agent-chittyagent-neon-schema',
    'agent-chittyagent-schema',
    'hook-block-direct-deploy',
    'hook-block-governance-edits',
    'hook-canon-certification-gate',
    'hook-chittyid-accountability',
    'hook-claude-person-not-thing',
    'hook-require-pr-workflow',
    'hook-session-identity-card',
    'hook-suggest-chittyconnect',
    'hook-validate-entity-types',
    'plugin-chittyagent',
    'plugin-chittycommand',
    'plugin-chittyhelper',
    'plugin-github-workflows',
    'plugin-legal-arsenal',
}


def frontmatter(path):
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---\n"):
        return {}
    try:
        data = yaml.safe_load(text[4:].split("\n---", 1)[0])
    except yaml.YAMLError:
        return {}
    return data if isinstance(data, dict) else {}


def definition_uri(fm):
    """canon_uri, or the canonical_uri alias that market-reconcile.py:351 accepts."""
    return fm.get("canon_uri") or fm.get("canonical_uri")


def main():
    rows = json.loads((ROOT / "marketplace.json").read_text(encoding="utf-8"))["artifacts"]

    defs = {}
    for path in sorted(ROOT.glob("canonical/*/*.md")):
        fm = frontmatter(path)
        name = fm.get("name")
        if not name:
            continue
        if name in defs:
            print(f"FAIL: two canonical definitions share name {name!r}: "
                  f"{defs[name][0].name} and {path.name}")
            return 1
        defs[name] = (path, fm)

    def owner(row_id):
        if row_id in defs:
            return row_id
        for prefix in ID_PREFIXES:
            if row_id.startswith(prefix) and row_id[len(prefix):] in defs:
                return row_id[len(prefix):]
        return None

    failures = []
    claimed = [r for r in rows if r.get("source") == "canonical"]
    unbound = []

    for row in rows:
        rid = row.get("id") or "<no id>"
        name = owner(rid)
        if name and row.get("source") != "canonical":
            unbound.append(rid)
            continue
        if row.get("source") != "canonical":
            continue

        for field in ("canon_uri", "capability"):
            if not row.get(field):
                failures.append(f"{rid}: source=canonical but {field} is missing/empty")
        if "path" in (row.get("standalone") or {}):
            failures.append(f"{rid}: source=canonical but carries standalone.path="
                            f"{row['standalone']['path']!r}; canonical rows carry none")
        if not name:
            failures.append(f"{rid}: source=canonical but no canonical definition has "
                            f"a matching name (tried bare id and {len(ID_PREFIXES)} prefixes)")
            continue

        _, fm = defs[name]
        want_uri, want_cap = definition_uri(fm), fm.get("canonical_capability_ref")
        if want_uri and row.get("canon_uri") != want_uri:
            failures.append(f"{rid}: canon_uri={row.get('canon_uri')!r} but its own "
                            f"definition ({name}) declares {want_uri!r}")
        if want_cap and row.get("capability") != want_cap:
            if rid in CAPABILITY_MISMATCH_EXEMPT:
                print(f"  known: {rid} capability points at {row.get('capability')}, "
                      f"definition declares {want_cap}")
            else:
                failures.append(f"{rid}: capability={row.get('capability')!r} but its "
                                f"own definition ({name}) declares {want_cap!r}")

    # Matched-or-pinned: every path-carrying row must be accounted for, whether or
    # not its id resolves to a definition.
    for row in rows:
        rid = row.get("id") or "<no id>"
        if "path" not in (row.get("standalone") or {}):
            continue
        if owner(rid) or rid in UNMATCHED_PATH_ROWS:
            continue
        failures.append(
            f"{rid}: carries standalone.path={row['standalone']['path']!r} but its id "
            f"matches no canonical definition and it is not pinned. Either its id "
            f"drifted from the definition name, or a new unbound row was added.")

    added = sorted(set(unbound) - KNOWN_UNBOUND)
    if added:
        failures.append(
            f"{len(added)} row(s) have a canonical definition but do not declare "
            f"source: canonical, and are not in KNOWN_UNBOUND: {', '.join(added)}. "
            f"This is the #257 defect. Bind the row (source/canon_uri/capability, "
            f"drop standalone.path) rather than adding it to the list.")

    print(f"canonical rows: {len(claimed)}   unbound backlog: {len(unbound)}"
          f" (pinned: {len(KNOWN_UNBOUND)})   unmatched path rows: "
          f"{len(UNMATCHED_PATH_ROWS)}")
    if failures:
        print(f"\nFAIL: {len(failures)} manifest binding defect(s)\n")
        for f in failures:
            print(f"  - {f}")
        print("\nmarket-reconcile.py only appends, so it cannot repair an existing "
              "entry: fix the row in marketplace.json, and canon_uri in the "
              "canonical definition's frontmatter.")
        return 1
    bound_now = sorted(KNOWN_UNBOUND - set(unbound))
    if bound_now:
        print(f"NOTE: now bound, remove from KNOWN_UNBOUND: {', '.join(bound_now)}")
    print("PASS: every canonical row is bound to its own definition; "
          "no new unbound row")
    return 0


if __name__ == "__main__":
    sys.exit(main())
