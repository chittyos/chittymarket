#!/usr/bin/env python3
"""A canonical artifact's manifest row must be BOUND to its canonical definition.

WHY THIS EXISTS
---------------
#257 shipped `block-chittyid-generation` as a canonical hook but never updated its
root-manifest row. The row kept `installMode: standalone` pointing at
`~/.claude/hooks/hookify.block-chittyid-generation.local.md` -- a file that exists on
no host -- and carried neither `source: canonical`, `canon_uri` nor `capability`.

Every existing gate passed with that defect present. Verified by setting the fix
aside and re-running them: `market-reconcile.py audit`, `check-overlay-coverage.sh`
and `validate-overlay-schema.py` all returned 0. The cause is structural:
`market-reconcile.py` only APPENDS manifest entries (`build_new_manifest`) and never
reconciles one that already exists, so a row written before its artifact became
canonical is invisible to CI forever.

WHAT IS ENFORCED
----------------
1. HARD INVARIANT, on every row declaring `source: canonical`:
     - non-empty `canon_uri` and `capability`
     - no `standalone.path` (no generated canonical row has one)
     - `canon_uri` agrees with the canonical definition's own frontmatter
   True for all 45 such rows as of this commit.

2. RATCHET, on the pre-canonical bulk import: rows still carrying a
   `standalone.path` may only DECREASE. 45 remain (16 skills, 9 agents, 9 hooks,
   6 plugins, 5 in-repo paths). They predate the canonical pipeline and are not
   claimed as canonical, so the hard invariant exempts them -- but a new one must
   never be added, and each conversion must lower the floor. Same idiom as
   scripts/tests/test-map-pairs-cannot-shrink.sh, inverted.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]

# Lower this when rows are converted. Never raise it.
LEGACY_STANDALONE_PATH_CEILING = 45


def frontmatter_field(path, field):
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---\n"):
        return None
    block = text[4:].split("\n---", 1)[0]
    m = re.search(rf"^{field}:\s*(\S.*?)\s*$", block, re.MULTILINE)
    return m.group(1) if m else None


def canonical_defs():
    """name -> path, for every canonical definition on disk."""
    out = {}
    for path in sorted(ROOT.glob("canonical/*/*.md")):
        name = frontmatter_field(path, "name")
        if name:
            out.setdefault(name, path)
    return out


def main():
    rows = json.loads((ROOT / "marketplace.json").read_text(encoding="utf-8"))["artifacts"]
    defs = canonical_defs()
    failures = []

    claimed = [r for r in rows if r.get("source") == "canonical"]
    for row in claimed:
        rid = row.get("id", "<no id>")
        for field in ("canon_uri", "capability"):
            if not row.get(field):
                failures.append(f"{rid}: source=canonical but {field} is missing/empty")
        if "path" in (row.get("standalone") or {}):
            failures.append(
                f"{rid}: source=canonical but carries standalone.path="
                f"{row['standalone']['path']!r}; canonical rows carry no path, and a "
                f"stale one points nowhere"
            )
        # Cross-check against the definition, matched by exact canon_uri only.
        # Never match on a null -- a predicate that matches the null case matches
        # everything, which is how the first draft of this check "found" 109 rows
        # claiming one definition.
        uri = row.get("canon_uri")
        if uri:
            owners = [p for n, p in defs.items() if frontmatter_field(p, "canon_uri") == uri]
            if not owners:
                failures.append(
                    f"{rid}: canon_uri={uri} matches no canonical definition's frontmatter"
                )
            elif len(owners) > 1:
                names = ", ".join(sorted(p.name for p in owners))
                failures.append(f"{rid}: canon_uri={uri} is claimed by {len(owners)} definitions ({names})")

    legacy = [r for r in rows if "path" in (r.get("standalone") or {})]
    if len(legacy) > LEGACY_STANDALONE_PATH_CEILING:
        added = ", ".join(sorted(r.get("id", "?") for r in legacy)[:10])
        failures.append(
            f"{len(legacy)} rows carry standalone.path, ceiling is "
            f"{LEGACY_STANDALONE_PATH_CEILING}. A new unbound row was added. "
            f"Rows: {added}..."
        )

    print(f"canonical rows: {len(claimed)}   legacy standalone.path rows: "
          f"{len(legacy)}/{LEGACY_STANDALONE_PATH_CEILING}")
    if failures:
        print(f"\nFAIL: {len(failures)} manifest binding defect(s)\n")
        for f in failures:
            print(f"  - {f}")
        print("\nmarket-reconcile.py only appends, so it cannot repair an existing "
              "entry: fix the row in marketplace.json, and canon_uri in the "
              "canonical definition's frontmatter.")
        return 1
    print("PASS: every canonical row is bound; legacy backlog has not grown")
    return 0


if __name__ == "__main__":
    sys.exit(main())
