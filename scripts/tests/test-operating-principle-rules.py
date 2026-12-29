#!/usr/bin/env python3
"""Regression tests for scripts/check-operating-principle-rules.py.

Malformed cases are derived at run time from the real canonical document.
This file commits no invented names, entities, or figures.
"""
from __future__ import annotations

import importlib.util
import re
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "check-operating-principle-rules.py"
CANON = ROOT / "canonical" / "skills" / "core-operating-defaults.md"


def load_checker():
    spec = importlib.util.spec_from_file_location("check_operating_principle_rules", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


CHECKER = load_checker()


class OperatingPrincipleRulesTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp())
        self.doc = self.tmp / "core-operating-defaults.md"
        shutil.copy(CANON, self.doc)
        self.data, self.text = CHECKER.load_doc(self.doc)
        self.rules = self.data["operating_principle_rules"]["rules"]

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp)

    def write(self, text: str) -> None:
        self.doc.write_text(text, encoding="utf-8")

    def replace_once(self, old: str, new: str) -> None:
        text = self.doc.read_text(encoding="utf-8")
        self.assertIn(old, text)
        self.write(text.replace(old, new, 1))

    def first_rule(self) -> dict:
        rule = self.rules[0]
        self.assertIsInstance(rule, dict)
        return rule

    def test_canonical_document_passes(self) -> None:
        self.assertEqual(CHECKER.validate(CANON), [])

    def test_malformed_frontmatter_fails(self) -> None:
        schema_line = next(
            line for line in self.text.splitlines() if line.strip().startswith("schema:")
        )
        self.replace_once(schema_line, "schema: [unterminated")
        errors = CHECKER.validate(self.doc)
        self.assertTrue(errors)

    def test_missing_enforcement_point_fails(self) -> None:
        rule_id = str(self.first_rule()["id"])
        pattern = re.compile(
            rf"(    - id: {re.escape(rule_id)}\n(?:.*\n)*?      enforcement:\n)(?:        - .*\n(?:          .*\n)*)+",
        )
        text = self.doc.read_text(encoding="utf-8")
        match = pattern.search(text)
        self.assertIsNotNone(match)
        mutated = text[: match.start()] + match.group(1) + "        []\n" + text[match.end() :]
        self.write(mutated)
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any("lacks an enforcement point" in item for item in errors), errors)

    def test_prose_and_data_disagreement_fails(self) -> None:
        statement = str(self.first_rule()["statement"])
        prose = CHECKER.section_one(self.text)
        collapsed_statement = " ".join(statement.split())
        collapsed_prose = " ".join(prose.split())
        self.assertIn(collapsed_statement, collapsed_prose)
        words = statement.split()
        needle = " ".join(words[:4])
        self.assertIn(needle, prose)
        replacement = " ".join(word[::-1] for word in words[:4])
        self.assertNotEqual(needle, replacement)
        prose_start = self.text.index("## 1. Operating principles")
        prefix = self.text[:prose_start]
        section = self.text[prose_start:]
        self.assertIn(needle, section)
        self.write(prefix + section.replace(needle, replacement, 1))
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any("statement" in item for item in errors), errors)

    def test_missing_prose_rule_id_fails(self) -> None:
        rule_id = str(self.rules[2]["id"])
        self.replace_once(f"(`{rule_id}`)", "(rule)")
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any(f"does not cite {rule_id}" in item for item in errors), errors)

    def test_runtime_gate_cannot_be_marked_enforced(self) -> None:
        target = None
        for rule in self.rules:
            for item in rule.get("enforcement") or []:
                if item.get("point") in CHECKER.UNBUILT_RUNTIME_POINTS and item.get("status") != "enforced":
                    target = item
                    break
            if target:
                break
        self.assertIsNotNone(target)
        old = f"point: {target['point']}\n          status: {target['status']}"
        new = f"point: {target['point']}\n          status: enforced"
        self.replace_once(old, new)
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any("cannot be marked enforced" in item for item in errors), errors)

    def test_unknown_enforcement_point_fails(self) -> None:
        point = None
        for rule in self.rules:
            for item in rule.get("enforcement") or []:
                if item.get("point") != "repo_ci":
                    point = item.get("point")
                    break
            if point:
                break
        self.assertTrue(point)
        self.replace_once(f"point: {point}", "point: prose_only")
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any("unknown enforcement point" in item for item in errors), errors)

    def test_missing_required_fields_fails(self) -> None:
        fields = self.first_rule()["required_fields"]
        block = "      required_fields:\n" + "".join(f"        - {field}\n" for field in fields)
        self.replace_once(block, "      required_fields: []\n")
        errors = CHECKER.validate(self.doc)
        self.assertTrue(any("required_fields must be a non-empty list" in item for item in errors), errors)

    def test_estate_rule_requires_estate_gate(self) -> None:
        estate = next(rule for rule in self.rules if rule["id"] == "COD-OP-10")
        points = [item["point"] for item in estate["enforcement"] if item["point"] != "repo_ci"]
        self.assertTrue(points)
        text = self.doc.read_text(encoding="utf-8")
        for point in points:
            text = text.replace(f"point: {point}", "point: repo_ci", 1)
        self.write(text)
        errors = CHECKER.validate(self.doc)
        self.assertTrue(
            any("data-store, sandbox, or content-scan" in item or "duplicate enforcement point" in item for item in errors),
            errors,
        )


if __name__ == "__main__":
    unittest.main()
