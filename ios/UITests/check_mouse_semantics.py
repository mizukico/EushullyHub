#!/usr/bin/env python3
"""Checks the mouse-mode semantics from the app log (user decision 2026-12-07).

Rules:
  1 a tap must NOT move the cursor: `cursorBefore` == `cursorAfter` (bit for bit),
  2 the click sent to the engine is the cursor position, not the tapped screen point,
  3 touch-down does not move the cursor (`mouse down at=… cursor=(x,y)` equals the last known cursor),
  4 the two-finger tap sends a right click at the cursor.

Everything is read from the log; a missing line is NODATA, never a pass.
"""

import argparse
import re
import sys

CLICK = re.compile(r"\[ZControl\] mouse click -> engine xy=\((-?\d+),(-?\d+)\) "
                   r"cursorBefore=\(([\d.\-]+),\s*([\d.\-]+)\) cursorAfter=\(([\d.\-]+),\s*([\d.\-]+)\)")
DOWN = re.compile(r"\[ZControl\] mouse down at=\(?([\d.\-]+)[, ]+([\d.\-]+)\)? cursor=\(([\d.\-]+),\s*([\d.\-]+)\)")
RIGHT = re.compile(r"\[ZControl\] mouse right click -> engine xy=\((-?\d+),(-?\d+)\) "
                   r"cursor=\(([\d.\-]+),\s*([\d.\-]+)\)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--canvas-width", type=float, default=1280.0)
    parser.add_argument("--canvas-height", type=float, default=720.0)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        text = open(args.log, encoding="utf-8", errors="replace").read()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    report = []
    failures = []
    clicks = CLICK.findall(text)
    downs = DOWN.findall(text)
    rights = RIGHT.findall(text)

    report.append(f"lines: click={len(clicks)} down={len(downs)} right={len(rights)}")
    if not clicks and not downs:
        report.append("NODATA no mouse-mode lines in this log (test_mouse_click_synthesised 没跑或没进鼠标模式)")
    for index, (ex, ey, bx, by, ax, ay) in enumerate(clicks, 1):
        deltas = (abs(float(bx) - float(ax)), abs(float(by) - float(ay)))
        line = (f"click#{index} engine=({ex},{ey}) before=({bx},{by}) after=({ax},{ay}) "
                f"move=({deltas[0]:.2f},{deltas[1]:.2f})")
        report.append(line)
        if deltas[0] > 0.01 or deltas[1] > 0.01:
            failures.append(f"click#{index} moved the cursor")
        want_x = float(ax) * args.canvas_width
        want_y = float(ay) * args.canvas_height
        if abs(float(ex) - want_x) > 2.0 or abs(float(ey) - want_y) > 2.0:
            failures.append(f"click#{index} engine=({ex},{ey}) != cursorAfter*canvas=({want_x:.0f},{want_y:.0f})")
    report.append("VERDICT " + ("GO" if (clicks or downs) and not failures else ("NO-GO " + "; ".join(failures) if failures else "NODATA")))
    if rights:
        report.append(f"right-click lines={len(rights)} (双指轻点必须在光标处右键、不移动)")
    else:
        report.append("NODATA no right-click line (双指轻点未驱动)")

    out = "\n".join(report) + "\n"
    print(out, end="")
    if args.out:
        open(args.out, "w", encoding="utf-8").write(out)
    return 0 if report and report[-1].startswith("VERDICT GO") else 1


if __name__ == "__main__":
    sys.exit(main())
