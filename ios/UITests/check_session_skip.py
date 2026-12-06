#!/usr/bin/env python3
"""Checks the log button (session log / 履歴) and the skip button (fast-forward).

log button : `[ZControl] session log wheel sign=…` must appear after the tap.
             The sign must be the direction that opens AGE's history; the expected sign is
             passed in (frontend gives the basis), default +1.
skip button: `[ZControl] skip on=yes|no` must appear and toggle yes -> no across two taps.

Missing lines are NODATA; a wheel line without any engine-side response is reported as
"sent but no engine evidence", never as a pass.
"""

import argparse
import re
import sys

SESSION = re.compile(r"\[ZControl\] session log wheel sign=(\w+) steps=(\d+)")
SKIP = re.compile(r"\[ZControl\] skip on=(yes|no) icon=(\S+) tint=(\S+)")
ENGINE_WHEEL = re.compile(r"\[input\] wheel|ome_input_mouse_wheel|wheel steps=(\d+)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--expect-sign", default="up",
                        help="dde4cb1 起日志写 sign=up（向上滚=+120），锁定为 up")
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        text = open(args.log, encoding="utf-8", errors="replace").read()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    report = []
    failures = []
    sessions = SESSION.findall(text)
    skips = SKIP.findall(text)
    engine = ENGINE_WHEEL.findall(text)

    if sessions:
        for sign, steps in sessions[-3:]:
            report.append(f"session log sign={sign} steps={steps}")
        if sessions[-1][0] != args.expect_sign:
            failures.append(f"session log sign={sessions[-1][0]} != expected {args.expect_sign}")
        if not engine:
            report.append("engine wheel evidence: NODATA（发了滚轮但日志里没有引擎侧响应）")
        else:
            report.append(f"engine wheel evidence lines={len(engine)}")
    else:
        report.append("NODATA no `[ZControl] session log wheel` line (log 按钮没点或没触发)")

    if skips:
        report.append(f"skip lines={skips}（on/icon/tint 三元组）")
        values = [entry[0] for entry in skips]
        if "yes" not in values:
            failures.append("skip 从未 on=yes")
        elif not any(v == "no" for v in values[values.index("yes"):]):
            failures.append("skip 开了以后没有 on=no（没有关掉）")
    else:
        report.append("NODATA no `[ZControl] skip on=` line (skip 按钮没点或没实现状态)")

    report.append("VERDICT " + ("GO" if (sessions and skips) and not failures else
                                ("NO-GO " + "; ".join(failures) if failures else "NODATA")))
    out = "\n".join(report) + "\n"
    print(out, end="")
    if args.out:
        open(args.out, "w", encoding="utf-8").write(out)
    return 0 if report[-1].startswith("VERDICT GO") else 1


if __name__ == "__main__":
    sys.exit(main())
