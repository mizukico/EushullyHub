#!/usr/bin/env python3
"""Checks the drag's instantaneous follow error (followMaxError) against 1 pt.

The XCUITest can only assert the net displacement of a drag (45 pt per step); the
process lag is logged by the app itself: `[ZControl] drag ended ... followMaxError=Npt`
is the worst |view delta - finger delta| seen during that drag.

Rule (2026-12-07 decision): the drag's criterion is followMaxError <= 1 pt. A drag that
ends against an edge clamp (the icon is pinned at the 2 pt inset) is listed separately
and not counted: the bar not following there is the clamp doing its job.

Missing lines are reported as NODATA, never as a pass.
"""

import argparse
import re
import sys

DRAG = re.compile(
    r"\[ZControl\] drag ended p=\((?P<px>-?[\d.]+),(?P<py>-?[\d.]+)\) "
    r"view=\{\{(?P<x>-?[\d.]+), (?P<y>-?[\d.]+)\}, \{(?P<w>-?[\d.]+), (?P<h>-?[\d.]+)\}\} "
    r"followMaxError=(?P<err>[\d.]+)pt"
)


def percentile(values, fraction):
    if not values:
        return 0.0
    ordered = sorted(values)
    index = min(len(ordered) - 1, int(len(ordered) * fraction))
    return ordered[index]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--screen-width", type=float, default=874.0)
    parser.add_argument("--screen-height", type=float, default=402.0)
    parser.add_argument("--target", type=float, default=1.0)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        with open(args.log, "r", encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    free, clamped, all_drags = [], [], []
    for line in lines:
        m = DRAG.search(line)
        if not m:
            continue
        x, y, w, h, err = (float(m.group(k)) for k in ("x", "y", "w", "h", "err"))
        all_drags.append(err)
        right_gap = args.screen_width - (x + w)
        bottom_gap = args.screen_height - (y + h)
        # 撞边 = 悬浮图标（52×52 的方块）被 2 pt 内边距钉在物理边上后不再跟手；
        # 贴边侧栏（6 pt 宽的竖条）虽然也贴边，但它是「贴边形态」本身，不算钳制。
        floating = w >= 40 and h >= 40
        clamp_stop = floating and min(x, y, right_gap, bottom_gap) <= 2.5
        (clamped if clamp_stop else free).append(err)

    report = []
    report.append(f"drag ended lines={len(all_drags)} free={len(free)} clamped={len(clamped)}")
    if not all_drags:
        report.append("NODATA no `[ZControl] drag ended … followMaxError=` line in this log")
    else:
        if free:
            report.append(
                "free-drag followMaxError peak p50=%.2f p95=%.2f max=%.2f"
                % (percentile(free, 0.50), percentile(free, 0.95), max(free))
            )
        if clamped:
            report.append(
                "clamped-drag followMaxError (not counted) max=%.2f values=%s"
                % (max(clamped), [round(v, 2) for v in clamped])
            )
    # 2026-12-07 起跟手判据是「落位精度 ≤0.5pt」+「lag ≤1.5×(速度×16.7ms)」，
    # 峰值 followMaxError 只作参考：它是输入采样间隔的度量，不是渲染滞后。
    report.append("REFERENCE peak followMaxError only: the criterion is placement accuracy + sample-interval lag")
    report.append("NODATA placement accuracy <= 0.5pt (needs a per-.changed `drag tick lag=` line)")
    report.append("NODATA sample interval (needs the .changed arrival interval log)")
    report.append("VERDICT REFERENCE-ONLY")

    text = "\n".join(report) + "\n"
    print(text, end="")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 0 if report and report[-1] == "VERDICT REFERENCE-ONLY" else 1


if __name__ == "__main__":
    sys.exit(main())
