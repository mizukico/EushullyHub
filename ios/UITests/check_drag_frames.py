#!/usr/bin/env python3
"""Judges the drag smoothness from the app's own drag clock (criteria of 2026-12-07).

`[ZControl] drag frames max=…ms p99=…ms count=…` is the CADisplayLink of the drag itself;
the probe's `frameMaxMs` is a 240-frame window that also contains XCUITest's own probe/AX
snapshots, so it must not be used for the drag criterion.

Criteria:
  1a first drag of a launch (the first sample with count >= 5, which is what the 1.6 s
     long-press-then-drag produces): max <= 33 ms;
  1b every later drag: max <= 33 ms and p99 <= 17 ms.
Missing samples are NODATA, never a pass.
"""

import argparse
import re
import sys

DRAG = re.compile(r"\[ZControl\] drag frames max=([\d.]+)ms p99=([\d.]+)ms count=(\d+)")
PID = re.compile(r"EushullyHub\[(\d+):")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--max-ms", type=float, default=33.0)
    parser.add_argument("--p99-ms", type=float, default=17.0)
    parser.add_argument("--min-count", type=int, default=5)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        with open(args.log, "r", encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    per_launch = {}
    order = []
    for line in lines:
        m = DRAG.search(line)
        if not m:
            continue
        pid = PID.search(line)
        pid = pid.group(1) if pid else "?"
        max_ms, p99, count = float(m.group(1)), float(m.group(2)), int(m.group(3))
        if count < args.min_count:
            continue
        if pid not in per_launch:
            per_launch[pid] = []
            order.append(pid)
        per_launch[pid].append({"max": max_ms, "p99": p99, "count": count, "t": line[:19]})

    report = []
    failures = []
    firsts, laters = [], []
    for pid in order:
        samples = per_launch[pid]
        first = samples[0]
        firsts.append(first["max"])
        report.append(f"pid {pid} first-drag max={first['max']:.1f} p99={first['p99']:.1f} count={first['count']} at {first['t']}")
        if first["max"] > args.max_ms:
            failures.append(f"pid {pid} first drag {first['max']:.1f}ms")
        for sample in samples[1:]:
            laters.append(sample["max"])
            if sample["max"] > args.max_ms or sample["p99"] > args.p99_ms:
                failures.append(f"pid {pid} drag max={sample['max']:.1f} p99={sample['p99']:.1f} count={sample['count']}")

    if not firsts:
        report.append("NODATA no `drag frames` sample with count >= %d" % args.min_count)
    else:
        report.append(
            "first-drag max: worst=%.1fms over %d launches (target <= %.0f); later drags: %d samples, worst=%.1fms (target <= %.0f/%.0f)"
            % (max(firsts), len(firsts), args.max_ms, len(laters), max(laters) if laters else 0.0, args.max_ms, args.p99_ms)
        )
    report.append("VERDICT " + ("GO" if firsts and not failures else ("NO-GO " + "; ".join(failures[:6]) if firsts else "NODATA")))

    text = "\n".join(report) + "\n"
    print(text, end="")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 0 if (firsts and not failures) else 1


if __name__ == "__main__":
    sys.exit(main())
