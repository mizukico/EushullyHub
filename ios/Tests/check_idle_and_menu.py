"""Guards the two regressions that kept coming back: the menu's text colour and the bar's idle fade.

The menu sits on light glass, so its rows must use the dark ink; the palette is a dark card, so its buttons stay
white. The idle fade must be armed from every path that shows or touches the bar, and an open column must force the
bar to full opacity and cancel the timer.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

SOURCE = Path(__file__).resolve().parent.parent / "App" / "ZControl.swift"


def function_body(text: str, signature: str) -> str:
    start = text.index(signature)
    depth = 0
    for index in range(start, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise SystemExit(f"unbalanced braces after {signature}")


def main() -> int:
    text = SOURCE.read_text(encoding="utf-8")
    problems: list[str] = []

    # 1. menu text uses ink, palette buttons stay white
    menu = function_body(text, "private func rebuildMenu()")
    if "baseForegroundColor = ZGlass.ink" not in menu:
        problems.append("menu text uses ink: rebuildMenu does not set ZGlass.ink")
    if re.search(r"baseForegroundColor = \.white", menu):
        problems.append("menu text uses ink: rebuildMenu still sets .white")
    for name in ("private func panelButton", "private func padButton"):
        body = function_body(text, name)
        if "baseForegroundColor = .white" not in body:
            problems.append(f"{name} keeps white: expected .white on the dark palette")

    # 2. the idle fade is armed from every path
    for signature, label in (
        ("private func layoutBar()", "idle timer started on show"),
        ("@objc private func onBarTap()", "tap resets idle"),
        ("@objc private func holdTimerFired()", "hold resets idle"),
        ("@objc private func onBarDrag(", "drag resets idle"),
    ):
        body = function_body(text, signature)
        if "markBarActive()" not in body:
            problems.append(f"{label}: {signature.split('(')[0].split()[-1]} does not call markBarActive()")

    # 3. an open column forces alpha 1 and cancels the timer
    idle = function_body(text, "private func markBarActive()")
    if "bar.alpha = 1" not in idle:
        problems.append("expanded forces alpha 1: markBarActive does not set alpha to 1")
    if "guard !expanded else { return }" not in idle:
        problems.append("expanded forces alpha 1: markBarActive does not stop when the column is open")
    if "idleTimer?.invalidate()" not in idle:
        problems.append("expanded forces alpha 1: markBarActive does not cancel the running timer")

    for problem in problems:
        print("VIOLATION", problem)
    print(f"{'FAIL' if problems else 'PASS'} ({len(problems)} problem(s))")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
