#!/usr/bin/env python3
"""Validate core-operating-defaults §1 rule records.

The canonical skill carries machine-readable rules in YAML front matter
(`operating_principle_rules`) and short §1 prose tied to the same rule IDs.
This gate fails closed when a rule is malformed, lacks an enforcement point,
claims an unbuilt runtime gate is active, or the prose and data disagree.

It does not talk to ChittyTasks or scan the estate for fake data. Runtime
enforcement stays with the owning stores and services.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DOC = ROOT / "canonical" / "skills" / "core-operating-defaults.md"

SCHEMA = "core-operating-defaults.operating-principles.v1"
RECORD_SYSTEM = "chittycanon://core/services/chittyagent-tasks"
CHITTYTASKS_IDS = (
    "COD-OP-01",
    "COD-OP-02",
    "COD-OP-03",
    "COD-OP-04",
    "COD-OP-05",
    "COD-OP-06",
    "COD-OP-07",
    "COD-OP-08",
)
ESTATE_IDS = (
    "COD-OP-09",
    "COD-OP-10",
    "COD-OP-11",
)
REQUIRED_IDS = CHITTYTASKS_IDS + ESTATE_IDS
ALLOWED_POINTS = {
    "chittytasks_write_time",
    "chittytasks_scheduled_audit",
    "data_store_write_time",
    "sandbox_lifecycle",
    "repo_content_scan",
    "repo_ci",
}
UNBUILT_RUNTIME_POINTS = {
    "chittytasks_write_time",
    "chittytasks_scheduled_audit",
    "data_store_write_time",
    "sandbox_lifecycle",
    "repo_content_scan",
}
CHITTYTASKS_POINTS = {
    "chittytasks_write_time",
    "chittytasks_scheduled_audit",
}
ESTATE_POINTS = {
    "data_store_write_time",
    "sandbox_lifecycle",
    "repo_content_scan",
}
ALLOWED_STATUS = {"enforced", "partial", "not_enforced"}
RULE_KEYS = {"id", "statement", "required_fields", "enforcement"}
ENFORCEMENT_KEYS = {"point", "status", "gap"}
ID_RE = re.compile(r"^COD-OP-\d{2}$")
SECTION_RE = re.compile(
    r"^## 1\. Operating principles\n(?P<body>.*?)(?=^## |\Z)",
    re.MULTILINE | re.DOTALL,
)
FRONTMATTER_RE = re.compile(r"^---\n(.*?)\n---\n", re.DOTALL)
ESTATE_PROSE_MARKERS = {
    "COD-OP-09": (
        "NO FAKE DATA",
        "persisted mock data tables",
        "startup-mode.md",
        "not been measured",
        "Existing violations are not precedent",
        "isolated sandbox",
    ),
    "COD-OP-10": (
        "real, identifiable source",
        "Unknown",
    ),
    "COD-OP-11": (
        "canonical source",
        "One canonical authority per concern",
    ),
}


def err(errors: list[str], message: str) -> None:
    errors.append(message)


def load_doc(path: Path) -> tuple[dict, str]:
    text = path.read_text(encoding="utf-8")
    match = FRONTMATTER_RE.match(text)
    if not match:
        raise ValueError(f"{path}: missing YAML frontmatter")
    data = yaml.safe_load(match.group(1)) or {}
    if not isinstance(data, dict):
        raise ValueError(f"{path}: frontmatter is not a mapping")
    return data, text


def section_one(text: str) -> str:
    match = SECTION_RE.search(text)
    if not match:
        raise ValueError("missing §1 Operating principles")
    return match.group("body")


def validate_rule(rule: object, index: int, errors: list[str]) -> str | None:
    prefix = f"rules[{index}]"
    if not isinstance(rule, dict):
        err(errors, f"{prefix}: rule is not a mapping")
        return None
    extra = set(rule) - RULE_KEYS
    missing = RULE_KEYS - set(rule)
    if missing:
        err(errors, f"{prefix}: missing {', '.join(sorted(missing))}")
    if extra:
        err(errors, f"{prefix}: unexpected keys {', '.join(sorted(extra))}")

    rule_id = rule.get("id")
    if not isinstance(rule_id, str) or not ID_RE.match(rule_id):
        err(errors, f"{prefix}: id must match COD-OP-NN")
        rule_id = None
    else:
        prefix = rule_id

    statement = rule.get("statement")
    if not isinstance(statement, str) or not statement.strip():
        err(errors, f"{prefix}: statement must be a non-empty string")

    fields = rule.get("required_fields")
    if not isinstance(fields, list) or not fields:
        err(errors, f"{prefix}: required_fields must be a non-empty list")
    else:
        seen_fields: set[str] = set()
        for field in fields:
            if not isinstance(field, str) or not field.strip():
                err(errors, f"{prefix}: required_fields entries must be non-empty strings")
                continue
            if field in seen_fields:
                err(errors, f"{prefix}: duplicate required field {field}")
            seen_fields.add(field)

    enforcement = rule.get("enforcement")
    if not isinstance(enforcement, list) or not enforcement:
        err(errors, f"{prefix}: lacks an enforcement point")
        return rule_id if isinstance(rule_id, str) else None

    seen_points: set[str] = set()
    for item in enforcement:
        if not isinstance(item, dict):
            err(errors, f"{prefix}: enforcement entry is not a mapping")
            continue
        extra_e = set(item) - ENFORCEMENT_KEYS
        missing_e = ENFORCEMENT_KEYS - set(item)
        if missing_e:
            err(errors, f"{prefix}: enforcement missing {', '.join(sorted(missing_e))}")
        if extra_e:
            err(errors, f"{prefix}: enforcement unexpected keys {', '.join(sorted(extra_e))}")
        point = item.get("point")
        status = item.get("status")
        gap = item.get("gap")
        if point not in ALLOWED_POINTS:
            err(errors, f"{prefix}: unknown enforcement point {point!r}")
        elif point in seen_points:
            err(errors, f"{prefix}: duplicate enforcement point {point}")
        else:
            seen_points.add(str(point))
        if status not in ALLOWED_STATUS:
            err(errors, f"{prefix}: enforcement status must be enforced|partial|not_enforced")
        if not isinstance(gap, str) or not gap.strip():
            err(errors, f"{prefix}: enforcement gap must be a non-empty string")
        if point in UNBUILT_RUNTIME_POINTS and status == "enforced":
            err(
                errors,
                f"{prefix}: {point} cannot be marked enforced; this repository "
                "does not ship that runtime or estate gate",
            )
        if point == "repo_ci" and status != "enforced":
            err(errors, f"{prefix}: repo_ci document contract must be marked enforced")
    if "repo_ci" not in seen_points:
        err(errors, f"{prefix}: repo_ci enforcement point is required")
    if isinstance(rule_id, str) and rule_id in CHITTYTASKS_IDS:
        if not (seen_points & CHITTYTASKS_POINTS):
            err(
                errors,
                f"{prefix}: name a ChittyTasks write-time or scheduled-audit enforcement point",
            )
    if isinstance(rule_id, str) and rule_id in ESTATE_IDS:
        if not (seen_points & ESTATE_POINTS):
            err(
                errors,
                f"{prefix}: name a data-store, sandbox, or content-scan enforcement point",
            )
    return rule_id if isinstance(rule_id, str) else None


def validate(path: Path) -> list[str]:
    errors: list[str] = []
    try:
        data, text = load_doc(path)
        prose = section_one(text)
    except (OSError, ValueError, yaml.YAMLError) as exc:
        return [str(exc)]

    block = data.get("operating_principle_rules")
    if not isinstance(block, dict):
        return ["frontmatter missing operating_principle_rules mapping"]

    if block.get("schema") != SCHEMA:
        err(errors, f"schema must be {SCHEMA}")
    if block.get("record_system") != RECORD_SYSTEM:
        err(errors, f"record_system must be {RECORD_SYSTEM}")
    if block.get("owner_source") != "duty-register":
        err(errors, "owner_source must be duty-register; do not hard-code owners")

    rules = block.get("rules")
    if not isinstance(rules, list) or not rules:
        err(errors, "rules must be a non-empty list")
        return errors

    seen_ids: list[str] = []
    statements: dict[str, str] = {}
    for index, rule in enumerate(rules):
        rule_id = validate_rule(rule, index, errors)
        if not rule_id:
            continue
        if rule_id in seen_ids:
            err(errors, f"duplicate rule id {rule_id}")
        seen_ids.append(rule_id)
        statement = rule.get("statement") if isinstance(rule, dict) else None
        if isinstance(statement, str):
            statements[rule_id] = statement.strip()

    missing_ids = [rule_id for rule_id in REQUIRED_IDS if rule_id not in seen_ids]
    extra_ids = [rule_id for rule_id in seen_ids if rule_id not in REQUIRED_IDS]
    if missing_ids:
        err(errors, "missing required rule ids: " + ", ".join(missing_ids))
    if extra_ids:
        err(errors, "unexpected rule ids: " + ", ".join(extra_ids))

    collapsed_prose = " ".join(prose.split())
    prose_ids = re.findall(r"COD-OP-\d{2}", prose)
    for rule_id in REQUIRED_IDS:
        if rule_id not in prose_ids:
            err(errors, f"§1 prose does not cite {rule_id}")
        statement = statements.get(rule_id)
        if statement:
            collapsed_statement = " ".join(statement.split())
            if collapsed_statement not in collapsed_prose:
                err(errors, f"§1 prose disagrees with {rule_id} statement")
        for marker in ESTATE_PROSE_MARKERS.get(rule_id, ()):
            if marker not in collapsed_prose:
                err(errors, f"§1 prose missing required {rule_id} clause: {marker}")
    extra_prose = sorted({rule_id for rule_id in prose_ids if rule_id not in REQUIRED_IDS})
    if extra_prose:
        err(errors, "§1 prose cites unknown rule ids: " + ", ".join(extra_prose))

    if "not ratified" not in text.lower() and "Proposed amendment" not in text:
        err(errors, "document must state that the amendment is not ratified")
    if "must not weaken governing controls" not in text:
        err(errors, "document must state that domain defaults must not weaken governing controls")
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--doc",
        type=Path,
        default=DEFAULT_DOC,
        help="canonical core-operating-defaults.md path",
    )
    args = parser.parse_args(argv)
    errors = validate(args.doc)
    if errors:
        print("operating-principle rules: FAIL", file=sys.stderr)
        for item in errors:
            print(f"  - {item}", file=sys.stderr)
        return 1
    print(f"operating-principle rules: PASS ({args.doc})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
