#!/usr/bin/env python3
"""Checks the guide (攻略) log hooks added at 8b7f3fd against a run's app.log.

The XCUITest can assert element frames and probe values, but not the app's NSLog lines.
This script reads the unified log collected by the workflow and turns the four guide
criteria into PASS/FAIL, so a missing hook is reported as NODATA instead of silently
passing. It never replaces a real number: a failing/missing line is a failure here.

Criteria (all scoped to the last launch that opened a PDF):
  1  `[ZGuide] open kind=pdf ... pageCount=N` with N >= 1, and no `kind=images` in that launch.
  2  `[ZGuide] pdf renderer=ZPDFScrollView pages=N` at least once per open.
  3  Every `[ZGuide] pdfScroll ... zoom=Z hScroll=X` sample at zoom 1.00 says hScroll=no.
  4  Capsule: first line after the open is `exists=no ... step=window`; after the collapse
     button there is `exists=yes ... ax=zguide.capsule ... step=collapse`.
Extra: the launch's `[ZControl] mouse mode restore=` line must read restore=off selftest=yes
(the self-test never restores the stored mouse mode; stored=on only means a former case
left the key set, which setUp now clears).
"""

import argparse
import re
import sys

LAUNCH = re.compile(r"\[ZControl\] mouse mode restore=(\w+) selftest=(\w+) stored=(\w+)")
OPEN_PDF = re.compile(r"\[ZGuide\] open kind=pdf url=(\S+) pageCount=(\d+)")
OPEN_ANY = re.compile(r"\[ZGuide\] open kind=(\w+)")
RENDERER = re.compile(r"\[ZGuide\] pdf renderer=ZPDFScrollView pages=(\d+)")
PDF_SCROLL = re.compile(r"\[ZGuide\] pdfScroll content=(.*) bounds=(.*) zoom=([\d.]+) hScroll=(yes|no)")
CAPSULE = re.compile(r"\[ZGuide\] capsule exists=(yes|no) frame=(.*?) ax=(\S+)(?: hidden=(\w+))? step=(\w+)")


def segments(lines):
    """Split the log into launches at the control layer's mouse-restore line."""
    out, current = [], None
    for line in lines:
        m = LAUNCH.search(line)
        if m:
            if current:
                out.append(current)
            current = {"restore": m.group(1), "selftest": m.group(2), "stored": m.group(3), "lines": []}
            continue
        if current is not None:
            current["lines"].append(line)
    if current:
        out.append(current)
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", required=True)
    parser.add_argument("--out")
    args = parser.parse_args()

    try:
        with open(args.log, "r", encoding="utf-8", errors="replace") as handle:
            raw = handle.read().splitlines()
    except OSError as error:
        print(f"NODATA cannot read {args.log}: {error}")
        if args.out:
            with open(args.out, "w", encoding="utf-8") as handle:
                handle.write(f"NODATA cannot read {args.log}: {error}\n")
        return 2

    report = []
    failures = []

    def check(name, ok, detail):
        report.append(f"{'PASS' if ok else 'FAIL'} {name}: {detail}")
        if not ok:
            failures.append(name)

    pdf_segment = None
    for segment in segments(raw):
        if any(OPEN_PDF.search(line) for line in segment["lines"]):
            pdf_segment = segment

    if pdf_segment is None:
        check("open kind=pdf", False, "NODATA no launch line [ZGuide] open kind=pdf in this log")
        report.append("NODATA the guide open hook never fired; check that the PDF case ran")
    else:
        lines = pdf_segment["lines"]
        opens = [OPEN_PDF.search(line) for line in lines]
        opens = [m for m in opens if m]
        images = [m.group(1) for m in (OPEN_ANY.search(line) for line in lines) if m and m.group(1) != "pdf"]
        check("open kind=pdf", bool(opens) and all(int(m.group(2)) >= 1 for m in opens),
              f"opens={[(m.group(1), int(m.group(2))) for m in opens]}")
        check("no images fallback", not images, f"other kinds in this launch={images or 'none'}")

        renderers = [RENDERER.search(line) for line in lines]
        renderers = [m for m in renderers if m]
        check("pdf renderer=ZPDFScrollView", len(renderers) >= len(opens),
              f"renderer lines={len(renderers)} pages={[int(m.group(1)) for m in renderers]} opens={len(opens)}")

        scrolls = [PDF_SCROLL.search(line) for line in lines]
        scrolls = [m for m in scrolls if m]
        if not scrolls:
            check("pdfScroll hScroll", False, "NODATA no [ZGuide] pdfScroll line in this launch")
        else:
            zoom_one = [m for m in scrolls if float(m.group(3)) == 1.0]
            bad = [m for m in zoom_one if m.group(4) != "no"]
            check("pdfScroll hScroll=no at zoom 1", not bad,
                  f"samples={[(m.group(3), m.group(4)) for m in scrolls]}")

        capsules = [CAPSULE.search(line) for line in lines]
        capsules = [m for m in capsules if m]
        if not capsules:
            check("capsule exists=", False, "NODATA no [ZGuide] capsule line in this launch")
        else:
            first = capsules[0]
            collapsed = [m for m in capsules if m.group(5) == "collapse"]
            check("capsule exists=no step=window", first.group(5) == "window" and first.group(1) == "no",
                  f"first=step {first.group(5)} exists={first.group(1)}")
            check("capsule exists=yes step=collapse",
                  bool(collapsed) and collapsed[-1].group(1) == "yes" and collapsed[-1].group(3) == "zguide.capsule",
                  f"collapse lines={[(m.group(1), m.group(3), m.group(4)) for m in collapsed] or 'none'}")

        check("mouse restore=off selftest=yes",
              pdf_segment["restore"] == "off" and pdf_segment["selftest"] == "yes",
              f"restore={pdf_segment['restore']} selftest={pdf_segment['selftest']} stored={pdf_segment['stored']}")

    text = "\n".join(report) + "\n"
    verdict = "GO" if not failures else "NO-GO " + ", ".join(failures)
    text += f"VERDICT {verdict}\n"
    print(text, end="")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
