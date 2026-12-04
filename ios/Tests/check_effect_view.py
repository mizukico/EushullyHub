"""Static check: never add a subview to a UIVisualEffectView itself — always to its contentView.

Usage: py -3 ios/Tests/check_effect_view.py [--repo <path>]
Exit code 0 when clean, 1 when a direct `effectView.addSubview(` call is found (UIKit throws at runtime otherwise).
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path


def effect_views(text: str) -> set[str]:
    """Names bound to a UIVisualEffectView: the glass factory, an explicit init, or a typed property."""
    names: set[str] = set()
    for match in re.finditer(r"(?:let|var)\s+(\w+)\s*(?::\s*UIVisualEffectView\??\s*)?=\s*(?:ZGlass\.make|UIVisualEffectView)\(", text):
        names.add(match.group(1))
    for match in re.finditer(r"(?:let|var)\s+(\w+)\s*:\s*UIVisualEffectView\??\s*[=!]", text):
        names.add(match.group(1))
    return names


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=str(Path(__file__).resolve().parents[2]))
    arguments = parser.parse_args()
    repo = Path(arguments.repo)
    app = repo / "ios" / "App"

    violations: list[str] = []
    for path in sorted(app.glob("*.swift")):
        text = path.read_text(encoding="utf-8")
        views = effect_views(text)
        for number, line in enumerate(text.splitlines(), 1):
            for name in views:
                if re.search(rf"\b{re.escape(name)}\.addSubview\(", line):
                    violations.append(f"{path.name}:{number}: {line.strip()}")

    for violation in violations:
        print("VIOLATION", violation)
    print(f"effect-view subviews: {'PASS' if not violations else 'FAIL'} ({len(violations)} violation(s))")
    return 0 if not violations else 1


if __name__ == "__main__":
    raise SystemExit(main())
