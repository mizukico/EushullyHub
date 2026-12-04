"""Static check: no two `let`/`var` declarations with the same name in one block.

Catches the class of error that slipped past the single-file metrics check (`invalid redeclaration of 'band'`):
a duplicate local is invisible to a syntax-only pass but stops the Xcode build.

Usage: py -3 ios/Tests/check_duplicate_locals.py [--repo <path>]
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

DECLARATION = re.compile(r"^\s*(?:let|var)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?::[^=]+)?=")


def scan(path: Path) -> list[str]:
    problems: list[str] = []
    # One stack entry per open brace: the names declared directly in that block.
    stack: list[dict[str, int]] = [{}]
    line_numbers: list[int] = [0]
    pending = ""

    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        stripped = line.strip()
        if stripped.startswith("//"):
            continue
        # Declarations only count when they start a statement inside the current block.
        match = DECLARATION.match(line) if not pending else None
        if match:
            name = match.group(1)
            block = stack[-1]
            if name in block:
                problems.append(f"{path.name}:{number}: '{name}' is declared twice in the same block "
                                f"(first at line {block[name]})")
            else:
                block[name] = number
        # Each case of a switch is its own scope: two cases may reuse a name.
        if stripped.startswith('case ') or stripped.startswith('default:'):
            stack[-1] = {}
        # Track braces (good enough for this code base: no brace-bearing string literals in declarations).
        for character in line:
            if character == "{":
                stack.append({})
            elif character == "}":
                if len(stack) > 1:
                    stack.pop()
    return problems


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=str(Path(__file__).resolve().parents[2]))
    arguments = parser.parse_args()
    app = Path(arguments.repo) / "ios" / "App"

    problems: list[str] = []
    for path in sorted(app.glob("*.swift")):
        problems.extend(scan(path))

    for problem in problems:
        print("DUPLICATE", problem)
    print(f"duplicate locals: {'PASS' if not problems else 'FAIL'} ({len(problems)} problem(s))")
    return 0 if not problems else 1


if __name__ == "__main__":
    raise SystemExit(main())
