"""Tests for check_changelog.py, on the real changelog and on small made-up ones.

Run: python -I -m unittest discover -s tools -p "test_*.py"
"""

from __future__ import annotations

import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

import check_changelog

ROOT = Path(__file__).resolve().parent.parent

RELEASED = """# Revenge changelog

## v0.6.2

- When a friend or guildmate is killed, the chat line ends with a **[Show on map]** link to where
  they died.

## v0.6.1

- Opening the world map during combat no longer sets off "action blocked" errors.
"""


def problems(tag: str, text: str = RELEASED) -> list[str]:
    return check_changelog.check(tag, text)


class CheckTest(unittest.TestCase):
    def test_the_real_changelog_reads_right(self):
        # Between releases its top section is "Unreleased"; renamed, it's what a release ships.
        text = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        top = next(line[3:].strip() for line in text.splitlines() if line.startswith("## "))
        if top == "Unreleased":
            text, top = text.replace("## Unreleased", "## v99.0.0", 1), "v99.0.0"
        self.assertEqual(problems(top, text), [])

    def test_the_tags_version_on_top(self):
        self.assertEqual(problems("v0.6.2"), [])

    def test_still_unreleased(self):
        found = problems("v0.6.3", RELEASED.replace("## v0.6.2", "## Unreleased"))
        self.assertEqual(len(found), 1)
        self.assertIn("'## Unreleased', not '## v0.6.3'", found[0])
        self.assertIn("rename it to the version", found[0])

    def test_the_version_before_on_top(self):
        found = problems("v0.6.3")
        self.assertEqual(len(found), 1)
        self.assertIn("'## v0.6.2', not '## v0.6.3'", found[0])
        self.assertNotIn("rename", found[0])

    def test_an_older_version_on_top_is_named_further_down(self):
        found = problems("v0.6.1")
        self.assertEqual(len(found), 2)
        self.assertIn("'## v0.6.2', not '## v0.6.1'", found[0])
        self.assertIn("'## v0.6.1' is also a heading further down", found[1])

    def test_a_section_without_entries(self):
        empty = "# Revenge changelog\n\n## v0.6.3\n\nNothing yet.\n\n" + RELEASED.split("\n", 2)[2]
        self.assertEqual(problems("v0.6.3", empty), ["the '## v0.6.3' section has no entries"])

    def test_the_only_section_without_entries(self):
        self.assertEqual(problems("v0.1.0", "# Revenge changelog\n\n## v0.1.0\n"),
                         ["the '## v0.1.0' section has no entries"])

    def test_the_only_section_with_entries(self):
        self.assertEqual(problems("v0.1.0", "# Revenge changelog\n\n## v0.1.0\n\n- The first release.\n"), [])

    def test_entries_further_down_dont_count(self):
        bare = RELEASED.replace("- When a friend", "When a friend")
        self.assertEqual(problems("v0.6.2", bare), ["the '## v0.6.2' section has no entries"])

    def test_the_version_twice(self):
        twice = RELEASED + "\n## v0.6.2\n\n- Again.\n"
        self.assertEqual(problems("v0.6.2", twice), ["'## v0.6.2' is also a heading further down"])

    def test_tags_that_arent_versions(self):
        for tag in ("0.6.2", "v0.6", "v0.6.2.1", "release", "v0.6.2 ", "refs/tags/v0.6.2", ""):
            with self.subTest(tag=tag):
                found = problems(tag)
                self.assertEqual(len(found), 1)
                self.assertIn("isn't a version tag", found[0])

    def test_a_beta_on_top_isnt_the_release(self):
        found = problems("v0.6.2", RELEASED.replace("## v0.6.2", "## v0.6.2-beta1"))
        self.assertEqual(len(found), 1)
        self.assertIn("'## v0.6.2-beta1', not '## v0.6.2'", found[0])

    def test_a_tag_with_a_suffix(self):
        self.assertEqual(problems("v0.7.0-beta1", RELEASED.replace("## v0.6.2", "## v0.7.0-beta1")), [])

    def test_windows_line_endings(self):
        self.assertEqual(problems("v0.6.2", RELEASED.replace("\n", "\r\n")), [])

    def test_no_sections(self):
        self.assertEqual(problems("v0.6.2", "# Revenge changelog\n\n- Something.\n"),
                         ["the changelog has no '## ' sections"])

    def test_a_deeper_heading_isnt_a_section(self):
        deeper = RELEASED.replace("## v0.6.2", "### v0.6.2")
        found = problems("v0.6.2", deeper)
        self.assertIn("'## v0.6.1', not '## v0.6.2'", found[0])


class MainTest(unittest.TestCase):
    def run_main(self, argv: list[str]) -> tuple[int, str]:
        out = io.StringIO()
        with redirect_stdout(out):
            code = check_changelog.main(argv)
        return code, out.getvalue()

    def changelog(self, text: str) -> str:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = Path(folder.name) / "CHANGELOG.md"
        path.write_text(text, encoding="utf-8")
        return str(path)

    def test_passes(self):
        code, out = self.run_main(["v0.6.2", self.changelog(RELEASED)])
        self.assertEqual(code, 0)
        self.assertIn("top section is v0.6.2", out)

    def test_fails(self):
        code, out = self.run_main(["v0.6.3", self.changelog(RELEASED)])
        self.assertEqual(code, 1)
        self.assertIn("PROBLEM: the changelog's top section is '## v0.6.2'", out)

    def test_usage(self):
        for argv in ([], ["v0.6.2", "CHANGELOG.md", "extra"]):
            with self.subTest(argv=argv):
                code, out = self.run_main(argv)
                self.assertEqual(code, 2)
                self.assertIn("Usage:", out)


if __name__ == "__main__":
    unittest.main()
