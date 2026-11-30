"""Check that CHANGELOG.md's top section is the version being tagged.

Usage: python -I tools/check_changelog.py TAG [CHANGELOG]

The packager ships the whole changelog as the release notes on GitHub and CurseForge
(.pkgmeta's manual-changelog), so the top section has to be the version being released.
CHANGELOG defaults to CHANGELOG.md. Exit code 1 if:
- TAG isn't a version tag (v1.2.3, or one with a suffix such as v1.3.0-beta1);
- the changelog's first "## " heading isn't "## TAG": still "## Unreleased", say, or the
  version before;
- that section has no entries ("- " lines) before the next heading;
- "## TAG" is also a heading further down.

CI runs it first on every pushed version tag, so the run stops before anything is published
(.github/workflows/build.yml). Run it before tagging too (docs/RELEASING.md).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

TAG = re.compile(r"v\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?")


def check(tag: str, text: str) -> list[str]:
    """The problems with releasing `text` as the changelog of `tag`; empty if there are none."""
    if not TAG.fullmatch(tag):
        return [f"{tag!r} isn't a version tag such as v1.2.3"]
    lines = text.splitlines()
    headings = [(i, line[3:].strip()) for i, line in enumerate(lines) if line.startswith("## ")]
    if not headings:
        return ["the changelog has no '## ' sections"]
    start, top = headings[0]
    problems = []
    if top != tag:
        hint = ": rename it to the version before tagging" if top.lower() == "unreleased" else ""
        problems.append(f"the changelog's top section is '## {top}', not '## {tag}'{hint}")
    else:
        end = headings[1][0] if len(headings) > 1 else len(lines)
        if not any(line.startswith("- ") for line in lines[start + 1:end]):
            problems.append(f"the '## {tag}' section has no entries")
    if any(name == tag for _, name in headings[1:]):
        problems.append(f"'## {tag}' is also a heading further down")
    return problems


def main(argv: list[str]) -> int:
    if not 1 <= len(argv) <= 2:
        print("Usage: python -I tools/check_changelog.py TAG [CHANGELOG]")
        return 2
    tag = argv[0]
    path = Path(argv[1] if len(argv) > 1 else "CHANGELOG.md")
    problems = check(tag, path.read_text(encoding="utf-8"))
    for problem in problems:
        print(f"PROBLEM: {problem}")
    if not problems:
        print(f"{path.name}'s top section is {tag}, so the release notes will be right.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
