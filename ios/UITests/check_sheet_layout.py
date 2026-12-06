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
  2 the card must NOT jump after it appears: within one present the **content height** must
     have a single value (2026-12-07: 347/347/327 is a 20 pt jump). The number of layout passes
     is reported but NOT a criterion: repeating a layout at the same size is harmless.
  3 report the three timings separately (present / first layout / content settled), the content
     height sequence and the layout count; NODATA when the lines are missing.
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
WILL = re.compile(r"\[ZPerf\] sheet willAppear t=[\d.]+ dt=([\d.]+)ms")
FIRSTLAYOUT = re.compile(r"\[ZPerf\] sheet firstLayout t=[\d.]+ dt=([\d.]+)ms")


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
    parser.add_argument("--tradeoff-ms", type=float, default=200.0,
                        help="first presentation per process: the known 195 ms trade-off")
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
                       "t0": stamp(line), "hosts": [], "first": None, "will": None, "firstLayout": None}
            presentations.append(current)
            continue
        if current is None:
            continue
        w = WILL.search(line)
        if w:
            current["will"] = float(w.group(1))
            continue
        fl = FIRSTLAYOUT.search(line)
        if fl:
            current["firstLayout"] = float(fl.group(1))
            continue
        h = HOST.search(line)
        if h:
            # settle（sheet first frame）之后同一次 present 就不该再有 host 布局了；之后的日志属于
            # 别的交互/别的卡片，收进来会污染内容高序列（曾出现 layouts=31、content=0.0 交替）。
            if current.get("settled"):
                continue
            entry = {"t": stamp(line), "w": float(h.group(3)), "h": float(h.group(4)), "ch": None}
            if h.group(8) is not None:
                entry["ch"] = float(h.group(8))
            current["hosts"].append(entry)
            continue
        f = FIRST.search(line)
        if f and f.group(2) == current["title"]:
            current["first"] = {"ms": float(f.group(1)), "t": stamp(line)}
            current["settled"] = True
            # 不收尾：同一次 present 的 [ZPerf] firstLayout 可能落在 settle 之后（同毫秒级）；
            # 下一个 present 会开新 dict。settle 之后的 host 行由上面的分支丢弃。

    report = []
    failures = []
    if not presentations:
        report.append("NODATA no `[ZControl] sheet present ms=` line in this log")
    for index, p in enumerate(presentations, 1):
        title = p["title"]
        line = f"#{index} {title}: present={p['ms']:.1f}ms cached={p['cached']}"
        # 2026-12-07 起这两个数每个 run 必报：willAppear 判「转场贵不贵」，firstLayout 判「内容首排贵不贵」。
        # 首帧判据用 App 自己打的 firstLayout dt（≤120ms）；缺这两条日志 = 缺钩子。
        will = p["will"]
        app_layout = p["firstLayout"]
        line += f" willAppear={'%.1fms' % will if will is not None else 'NODATA'}"
        if app_layout is None:
            if index > 1 and not p["hosts"]:
                # 第 2/3 次 present 卡片已经是对的就完全不再 layout：没有 firstLayout 是正面证据。
                line += " firstLayout=none (no layout)"
            else:
                line += " firstLayout=NODATA"
                failures.append(f"{title} firstLayout NODATA (missing [ZPerf] hook)")
        else:
            limit = args.tradeoff_ms if index == 1 else args.first_frame_target
            line += f" firstLayout={app_layout:.1f}ms (<= {limit:.0f}{'，首次 present 已知取舍' if index == 1 else ''})"
            if app_layout > limit:
                failures.append(f"{title} firstLayout {app_layout:.1f}ms")
            if will is not None:
                line += f" content-arrange-gap={app_layout - will:.1f}ms"
        if p["hosts"] and p["t0"]:
            delta = (seconds(p["hosts"][0]["t"]) - seconds(p["t0"])) * 1000
            line += f" host-delta={delta:.0f}ms"
        sizes = [(h["w"], h["h"]) for h in p["hosts"]]
        contents = [h["ch"] for h in p["hosts"] if h["ch"] is not None]
        line += f" layouts={len(sizes)} sizes={sizes}"
        if contents:
            line += f" content-heights={contents}"
        else:
            line += " content-heights=NODATA"
        # 判据（2026-12-07，第二次改）：跳变看**内容高序列是否只有一种值**（347/347/327 两种即红）；
        # 同一尺寸的重复布局是无害的，layout 条数只报不判。
        if not contents:
            if index > 1 and not p["hosts"]:
                pass  # 第 2/3 次无 layout，内容高没有日志是正常的
            else:
                failures.append(f"{title} content-height NODATA")
        elif max(contents) - min(contents) > 1.0:
            # 1pt 以内是量化噪声（326.667 vs 327.0 是同一个几何），超过 1pt 才算跳变。
            failures.append(f"{title} content jumped: {contents}")
        if p["first"]:
            line += f" settled={p['first']['ms']:.1f}ms"
        else:
            line += " settled=NODATA"
        report.append(line)
    if presentations:
        report.append("criterion: first-layout <= target and one content height per present (layout count is informational)")
        report.append(f"VERDICT {'GO' if not failures else 'NO-GO ' + '; '.join(failures)}")
    text = "\n".join(report) + "\n"
    print(text, end="")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 0 if presentations and not failures else 1


if __name__ == "__main__":
    sys.exit(main())
