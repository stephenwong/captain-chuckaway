"""ADR integrity: numbering, required sections, status/date formats, and index sync."""

import datetime
import re
import unittest
from pathlib import Path

ADR_DIR = Path(__file__).resolve().parent.parent / "docs" / "adr"
README = ADR_DIR / "README.md"
TEMPLATE = ADR_DIR / "000-template.md"
HEADINGS = ("Status", "Date", "Context", "Decision", "Rationale", "Consequences")
STATUS = re.compile(r"Proposed|Accepted|Deprecated|Superseded by ADR-\d{3}")
ROW = re.compile(
    r"^\|\s*\[(\d{3}-[^\]]+\.md)\]\(([^)]+)\)\s*\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|\s*([^|]+?)\s*\|$",
    re.MULTILINE,
)


def adr_files():
    return sorted(p for p in ADR_DIR.glob("[0-9][0-9][0-9]-*.md") if p != TEMPLATE)


def section(content, heading):
    match = re.search(rf"^## {heading}[ \t]*\n(.*?)(?=^## |\Z)", content, re.MULTILINE | re.DOTALL)
    return match.group(1).strip() if match else ""


class AdrIntegrityTest(unittest.TestCase):
    def test_readme_and_template_exist(self):
        self.assertTrue(README.is_file())
        self.assertTrue(TEMPLATE.is_file())

    def test_numbered_sequentially_without_gaps(self):
        numbers = [int(p.name[:3]) for p in adr_files()]
        self.assertTrue(numbers, "no ADRs found")
        self.assertEqual(numbers, list(range(1, len(numbers) + 1)))

    def test_required_headings_status_and_date(self):
        for path in adr_files():
            with self.subTest(adr=path.name):
                content = path.read_text(encoding="utf-8")
                for heading in HEADINGS:
                    self.assertRegex(content, rf"(?m)^## {heading}[ \t]*$")
                self.assertTrue(STATUS.fullmatch(section(content, "Status")), "invalid status")
                date = section(content, "Date")
                self.assertRegex(date, r"\A\d{4}-\d{2}-\d{2}\Z")
                datetime.date.fromisoformat(date)

    def test_index_matches_files(self):
        rows = ROW.findall(README.read_text(encoding="utf-8"))
        self.assertEqual(sorted(row[0] for row in rows), [p.name for p in adr_files()])
        for name, link, title, status, date in rows:
            with self.subTest(adr=name):
                self.assertEqual(link, name)
                content = (ADR_DIR / name).read_text(encoding="utf-8")
                self.assertEqual(content.splitlines()[0].strip(), f"# ADR {name[:3]}: {title}")
                self.assertEqual(section(content, "Status"), status)
                self.assertEqual(section(content, "Date"), date)


if __name__ == "__main__":
    unittest.main()
