#!/usr/bin/env python3
"""Bracket balance check for Swift sources.

The machine has no Swift compiler, so a stray or missing bracket is only found by the build. This walks the token stream
with a stack instead: string literals (single-line, multi-line and the interpolations inside them), line comments and
block comments are skipped, then (), [] and {} must close in order. Exit 1 and print the first mismatch per file.

Usage: python check_swift_balance.py [files...]   (default: ios/App/*.swift ios/Tests/*.swift)
"""

from __future__ import annotations

import sys
from pathlib import Path

SOURCE = Path(__file__).resolve().parent.parent
PAIRS = {")": "(", "]": "[", "}": "{"}


def check(text: str):
    """Return the first problem as (line, message) or None."""
    stack = []          # (opening char, line)
    line = 1
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if ch == "\n":
            line += 1
            i += 1
            continue
        # comments
        if ch == "/" and nxt == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            depth = 1
            i += 2
            while i < n and depth:
                if text[i] == "\n":
                    line += 1
                if text[i] == "/" and i + 1 < n and text[i + 1] == "*":
                    depth += 1
                    i += 2
                    continue
                if text[i] == "*" and i + 1 < n and text[i + 1] == "/":
                    depth -= 1
                    i += 2
                    continue
                i += 1
            continue
        # multi-line string
        if ch == '"' and text.startswith('"""', i):
            i += 3
            while i < n and not text.startswith('"""', i):
                if text[i] == "\n":
                    line += 1
                i += 1
            i += 3
            continue
        # single-line string: escapes and interpolations stay inside it
        if ch == '"':
            i += 1
            while i < n:
                if text[i] == "\\" and i + 1 < n:
                    i += 2
                    continue
                if text[i] == '"':
                    i += 1
                    break
                if text[i] == "\n":
                    line += 1
                i += 1
            continue
        if ch in "([{":
            stack.append((ch, line))
            i += 1
            continue
        if ch in ")]}":
            if not stack:
                return line, f"unmatched closing '{ch}'"
            opening, opened_at = stack.pop()
            if opening != PAIRS[ch]:
                return line, f"closing '{ch}' does not match '{opening}' opened on line {opened_at}"
            i += 1
            continue
        i += 1
    if stack:
        opening, opened_at = stack[-1]
        return opened_at, f"'{opening}' opened on line {opened_at} is never closed"
    return None


def main(argv):
    if len(argv) > 1:
        files = [Path(a) for a in argv[1:]]
    else:
        files = sorted(SOURCE.glob("App/*.swift")) + sorted(SOURCE.glob("Tests/*.swift"))
    problems = 0
    for path in files:
        problem = check(path.read_text(encoding="utf-8"))
        if problem:
            line, message = problem
            try:
                label = path.relative_to(SOURCE)
            except ValueError:
                label = path
            print(f"VIOLATION {label}:{line}: {message}")
            problems += 1
    if problems:
        print(f"FAIL ({problems} problem(s))")
        return 1
    print(f"PASS (0 problem(s), {len(files)} file(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
