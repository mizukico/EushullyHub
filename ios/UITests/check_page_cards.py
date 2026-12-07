#!/usr/bin/env python3
"""Checks that every secondary page card opens, closes and does not crash (2026-12-07).

A page-card launch is `-ZControlSelfTest -ZPageCardSelfTest <kind>`; the app opens the card by itself
and logs:
    [ZControl] page card selftest <kind>
    [ZControl] card open title=… frame=… content=… first=…ms cards=1
    [ZControl] card closed reason=outside consumed=1 cards=0   (when the tap outside closes it)

A crash is a product red (`unexpected termination`), everything else that is missing is a hook or
driver problem. Missing lines are NODATA, never a pass.
"""

import argparse
import re
import sys

SELFTEST = re.compile(r"\[ZControl\] page card selftest (\w+)")
OPEN = re.compile(r"\[ZControl\] card open title=(\S+) .*cards=(\d+)")
CLOSED = re.compile(r"\[ZControl\] card closed reason=(\w+) consumed=(\d+) cards=(\d+)")
CRASH = re.compile(r"unexpected termination|SIGABRT|Fatal error")
CARD_FAILED = re.compile(r"\[ZControl\] card failed")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        text = open(args.log, encoding="utf-8", errors="replace").read()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        return 2

    report = []
    failures = []
    kinds = SELFTEST.findall(text)
    opens = OPEN.findall(text)
    closes = CLOSED.findall(text)
    crashes = CRASH.findall(text)
    card_failed = CARD_FAILED.findall(text)

    report.append(f"lines: selftest={len(kinds)} open={len(opens)} closed={len(closes)} crash={len(crashes)} card-failed={len(card_failed)}")
    for kind in dict.fromkeys(kinds):
        report.append(f"page card selftest kind={kind}")
    for title, cards in opens:
        report.append(f"card open title={title} cards={cards}")
        if int(cards) != 1:
            failures.append(f"{title} cards={cards} (期望 1)")
    for reason, consumed, cards in closes:
        report.append(f"card closed reason={reason} consumed={consumed} cards={cards}")
        if reason != "outside" or int(consumed) != 1 or int(cards) != 0:
            failures.append(f"close reason={reason} consumed={consumed} cards={cards}")
    if card_failed:
        failures.append(f"card failed ×{len(card_failed)}（卡片没进 window，就是真机 0.5.15 的症状，产品红）")
    if crashes:
        failures.append(f"unexpected termination ×{len(crashes)}（崩了就是产品红）")
    if not kinds:
        report.append("NODATA no `page card selftest` line：两条 page-card 用例没跑（或钩子没生效）")
    if kinds and not closes:
        report.append("NODATA no `card closed` line：关闭路径没被驱动")
    verdict = "NODATA" if not kinds else ("GO" if not failures else "NO-GO " + "; ".join(failures))
    report.append(f"VERDICT {verdict}")
    out = "\n".join(report) + "\n"
    print(out, end="")
    if args.out:
        open(args.out, "w", encoding="utf-8").write(out)
    return 0 if verdict == "GO" else 1


if __name__ == "__main__":
    sys.exit(main())
