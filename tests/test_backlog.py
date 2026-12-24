"""Local backlog integrity: numbering, statuses, detail files, review gates, ADR links."""

import re
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
BACKLOG_DIR = REPO / "working-docs" / "backlog"
INDEX = BACKLOG_DIR / "README.md"
STATUSES = {"idea", "triaged", "planned", "in-progress", "done", "dropped"}
GATED = {"planned", "in-progress", "done"}
SECTIONS = (
    "## 1. Problem", "## 2. Grilling record", "## 3. Scope", "## 4. Plan",
    "## 5. ADR impact", "## 6. Acceptance criteria", "## 7. Rubber-duck review",
)


def field(chunk, name):
    match = re.search(rf"^- {name}: (\S+)", chunk, re.MULTILINE)
    return match.group(1) if match else None


def entries():
    # Fenced blocks hold the entry format example, not real entries.
    text = re.sub(r"(?ms)^[ \t]*```.*?^[ \t]*```", "", INDEX.read_text(encoding="utf-8"))
    result = []
    for chunk in re.split(r"(?m)^### ", text)[1:]:
        number = re.match(r"BL-(\d{3})\b", chunk)
        result.append({
            "id": number.group(1) if number else None,
            "status": field(chunk, "Status"),
            "effort": field(chunk, "Effort"),
            "detail": field(chunk, "Detail"),
            "adr_refs": re.findall(r"docs/adr/\d{3}-[\w-]+\.md", chunk),
        })
    return result


@unittest.skipUnless(INDEX.is_file(), "local-only backlog absent (fresh clone or CI)")
class BacklogIntegrityTest(unittest.TestCase):
    def test_numbered_sequentially_without_gaps(self):
        ids = [e["id"] for e in entries()]
        self.assertNotIn(None, ids, "malformed heading (expected ### BL-NNN · Title)")
        self.assertEqual(sorted(map(int, ids)), list(range(1, len(ids) + 1)))

    def test_status_and_effort(self):
        for e in entries():
            with self.subTest(item=e["id"]):
                self.assertIn(e["status"], STATUSES)
                self.assertIn(e["effort"], {None, "S", "M", "L"})

    def test_detail_files_match_entries_with_no_orphans(self):
        referenced = set()
        for e in entries():
            if not e["detail"]:
                continue
            with self.subTest(item=e["id"]):
                self.assertRegex(e["detail"], rf"\ABL-{e['id']}-[a-z0-9]+(?:-[a-z0-9]+)*\.md\Z")
                self.assertTrue((BACKLOG_DIR / e["detail"]).is_file(), "missing detail file")
            referenced.add(e["detail"])
        orphans = {p.name for p in BACKLOG_DIR.glob("BL-*.md")} - referenced
        self.assertFalse(orphans, f"unindexed detail files: {sorted(orphans)}")

    def test_review_gates(self):
        for e in entries():
            with self.subTest(item=e["id"]):
                gated = e["status"] in GATED
                if not e["detail"]:
                    self.assertFalse(gated, f"{e['status']} but has no Detail file")
                    continue
                content = (BACKLOG_DIR / e["detail"]).read_text(encoding="utf-8")
                self.assertEqual(field(content, "Status"), e["status"], "detail Status differs from index")
                if not gated:
                    continue
                for heading in SECTIONS:
                    self.assertIn(heading, content)
                for header in ("Grilled", "Plan rubber-ducked", "Plan user-approved"):
                    self.assertRegex(content, rf"(?m)^- {header}: ☑")
                match = re.search(r"(?ms)^## 7\..*?(?=^## 8\.|\Z)", content)
                reviews = match.group(0)
                self.assertRegex(reviews, r"(?m)^Plan review:.*(?:APPROVE|n/a)")
                if e["status"] == "done":
                    self.assertIn("## 8. Outcome", content)
                    for header in ("Code rubber-ducked", "Code user-approved"):
                        self.assertRegex(content, rf"(?m)^- {header}: ☑")
                    self.assertRegex(reviews, r"(?m)^Code review:.*(?:APPROVE.*user approved|n/a.*waived by user)")

    def test_linked_adrs_exist(self):
        for e in entries():
            for ref in e["adr_refs"]:
                with self.subTest(item=e["id"]):
                    self.assertTrue((REPO / ref).is_file(), f"links missing {ref}")


if __name__ == "__main__":
    unittest.main()
