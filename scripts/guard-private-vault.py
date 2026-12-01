#!/usr/bin/env python3
"""GUARD 1 for the portfolio auto-deploy.

Refuses to deploy if any note inside a *private* vault tree has
`publish: true` **in its YAML frontmatter**. Body text is ignored on purpose:
notes that document the publishing convention legitimately contain the string
`publish: true` in a code sample (e.g. 2-Areas/Perso/Portfolio.md), and matching
those would block every deploy for no reason.

Added 2026-12-01 after a near-miss: five weekly security-audit reports (real
10.10.x IPs, open HIGH findings), a model benchmark and a personal sale listing
were sitting on `publish: true` one sync away from the public site.

Exit codes: 0 = clean, 1 = private note is publishable (deploy must abort).
Output is one offending path per line, for the caller to log.
"""

from __future__ import annotations

import pathlib
import re
import sys

PRIVATE_TREES = [
    "3-Resources/HomeLab/Rapports",
    "3-Resources/HomeLab/Hermes",
    "2-Areas",
]

PUBLISH_TRUE = re.compile(r"^publish:\s*true\s*$", re.MULTILINE)


def frontmatter(text: str) -> str | None:
    if not text.startswith("---"):
        return None
    parts = text.split("---", 2)
    if len(parts) < 3:
        return None
    return parts[1]


def main(vault: str) -> int:
    root = pathlib.Path(vault)
    offenders: list[str] = []
    for tree in PRIVATE_TREES:
        area = root / tree
        if not area.is_dir():
            continue
        for note in sorted(area.rglob("*.md")):
            try:
                text = note.read_text(encoding="utf-8", errors="ignore")
            except OSError as exc:  # unreadable note must not silently pass
                print(f"GUARD ERROR: cannot read {note}: {exc}")
                return 2
            fm = frontmatter(text)
            if fm and PUBLISH_TRUE.search(fm):
                offenders.append(str(note))

    if offenders:
        print("GUARD ABORT: publish:true in the frontmatter of a private vault note — nothing synced, built or pushed:")
        for path in offenders:
            print(f"   {path}")
        print("Fix: set publish: false on those files, or move them out of the private trees.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
