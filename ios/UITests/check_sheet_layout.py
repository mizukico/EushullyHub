#!/usr/bin/env python3
"""Checks the sheet's three timings and its layout count (criteria of 2026-12-07).

From the app log, one presentation looks like:

    [ZControl] sheet present ms=0.1 cached=yes title=Modifier
    [ZControl] sheet host card={{9, 9}, {856, 384}} … content={…}
    [ZControl] sheet host card=… (again, or the real size)
    [ZControl] sheet first frame ms=204.5 title=Modifier animated=no

Criteria:
  1 card first frame = first `sheet host` line minus the `sheet present` line, target <= 120 ms
     (`sheetFirstFrameMs` is only the "content settled" reference now, not the first frame);
  2 the card must NOT jump after it appears: within one present, the `sheet host` size must
     appear exactly once (2026-12-07: 384/384/364 was a 20 pt content jump, fixed by the detent);
  3 report the three timings separately (present / first layout / content settled) and the
     layout count; NODATA when the lines are missing.
"""

import argparse
import re
import sys

STAMP = re.compile(r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+) ")
PRESENT = re.compile(r"\[ZControl\] sheet present ms=([\d.]+) cached=(\w+) title=(\S+)")
HOST = re.compile(
    r"\[ZControl\] sheet host card=\{\{(-?[\d.]+), (-?[\d.]+)\}, \{(-?[\d.]+), (-?[\d.]+)\}\}"
    r"(?: title=\{\{[^}]*\}, \{[^}]*\}\} content=\{\{(-?[\d.]+), (-?[\d.]+)\}, \{(-?[\d.]+), (-?[\d.]+)\}\})?"
)
FIRST = re.compile(r"\[ZControl\] sheet first frame ms=([\d.]+) title=(\S+)")


def stamp(line):
    m = STAMP.match(line)
    return m.group(1) if m else None


def seconds(value):
    # "2026-12-06 17:12:57.589" -> seconds since midnight, enough for a delta
    clock = value.split(" ")[1]
    h, m, s = clock.split(":")
    return int(h) * 3600 + int(m) * 60 + float(s)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--first-frame-target", type=float, default=120.0)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        with open(args.log, "r", encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    presentations = []
    current = None
    for line in lines:
        m = PRESENT.search(line)
        if m:
            current = {"ms": float(m.group(1)), "cached": m.group(2), "title": m.group(3),
                       "t0": stamp(line), "hosts": [], "first": None}
            presentations.append(current)
            continue
        if current is None:
            continue
        h = HOST.search(line)
        if h:
            entry = {"t": stamp(line), "w": float(h.group(3)), "h": float(h.group(4)), "ch": None}
            if h.group(8) is not None:
                entry["ch"] = float(h.group(8))
            current["hosts"].append(entry)
            continue
        f = FIRST.search(line)
        if f and f.group(2) == current["title"]:
            current["first"] = {"ms": float(f.group(1)), "t": stamp(line)}
            current = None

    report = []
    failures = []
    if not presentations:
        report.append("NODATA no `[ZControl] sheet present ms=` line in this log")
    for index, p in enumerate(presentations, 1):
        title = p["title"]
        line = f"#{index} {title}: present={p['ms']:.1f}ms cached={p['cached']}"
        if p["hosts"] and p["t0"]:
            delta = (seconds(p["hosts"][0]["t"]) - seconds(p["t0"])) * 1000
            line += f" first-layout={delta:.0f}ms (<= {args.first_frame_target:.0f})"
            if delta > args.first_frame_target:
                failures.append(f"{title} first layout {delta:.0f}ms")
        else:
            line += " first-layout=NODATA"
        sizes = [(h["w"], h["h"]) for h in p["hosts"]]
        contents = [h["ch"] for h in p["hosts"] if h["ch"] is not None]
        line += f" layouts={len(sizes)} sizes={sizes}"
        if contents:
            line += f" content-heights={contents}"
        # 判据（2026-12-07）：同一次 present 内布局只该发生一次（尺寸/内容都不再变），
        # 出现多次即判「卡片出现后跳变」，由产品侧用 custom detent / 按最终高度预热修。
        if len(p["hosts"]) > 1:
            failures.append(f"{title} laid out {len(p['hosts'])}x (sizes={sizes}, content={contents})")
        elif len(set(sizes)) > 1:
            failures.append(f"{title} jumped: sizes={sizes}")
        if p["first"]:
            line += f" settled={p['first']['ms']:.1f}ms"
        else:
            line += " settled=NODATA"
        report.append(line)
    if presentations:
        report.append("criterion: first-layout <= target and one layout size per present")
        report.append(f"VERDICT {'GO' if not failures else 'NO-GO ' + '; '.join(failures)}")
    text = "\n".join(report) + "\n"
    print(text, end="")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 0 if presentations and not failures else 1


if __name__ == "__main__":
    sys.exit(main())
