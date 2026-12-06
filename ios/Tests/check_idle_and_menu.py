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


def struct_body(text: str, signature: str) -> str:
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

    # 1. one light set (user 2026-12-07): the menu, the palette buttons and the sheet all use the dark ink.
    menu = function_body(text, "private func rebuildMenu()")
    if "baseForegroundColor = ZGlass.ink" not in menu:
        problems.append("menu text uses ink: rebuildMenu does not set ZGlass.ink")
    if re.search(r"baseForegroundColor = \.white", menu):
        problems.append("menu text uses ink: rebuildMenu still sets .white")
    for name in ("private func panelButton", "private func padButton"):
        body = function_body(text, name)
        if "baseForegroundColor = ZGlass.ink" not in body:
            problems.append(f"{name} uses ink: expected ZGlass.ink on the light panel")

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


    # 4. the sheet host: ink title on the light card, light appearance, and no nested navigation view in the sheets
    host = function_body(text, "final class ZGlassSheetHost")
    if "titleLabel.textColor = ZGlass.ink" not in host:
        problems.append("sheet title is ink: the glass host title is not ink")
    if "overrideUserInterfaceStyle = .light" not in host:
        problems.append("sheet uses the light appearance: the glass host does not force the light style")
    # A sheet that pushes anything needs a navigation container, and that container must hide the native bar so the
    # host's white title stays the only one (#W736 2). A sheet with no NavigationLink must not add a container.
    for signature, name in (("private struct ZModifierSheet: View", "modifier"),
                            ("private struct ZGamepadSheet: View", "gamepad")):
        body = struct_body(text, signature)
        code = "\n".join(line for line in body.splitlines() if not line.strip().startswith("//"))
        has_container = "NavigationStack" in code or "NavigationView" in code
        hides_bar = "navigationBarHidden" in code or ".toolbar(.hidden, for: .navigationBar)" in code
        if "GlassReadable()" not in code:
            problems.append(f"sheet content readable: the {name} sheet lost GlassReadable()")
        if "NavigationLink" in code and not has_container:
            problems.append(f"navigation container present: the {name} sheet pushes but has no NavigationStack/View")
        if has_container and not hides_bar:
            problems.append(f"native bar hidden: the {name} sheet shows the system navigation bar")


    # 5. the sheet self-test entry is inert without -ZControlSelfTest
    hook = function_body(text, "func openSheetForSelfTest(")
    if "-ZControlSelfTest" not in hook:
        problems.append("sheet selftest is gated: openSheetForSelfTest does not check -ZControlSelfTest")


    # 6. the sheet host gives the content a real height and logs its frame
    if "greaterThanOrEqualToConstant" not in host:
        problems.append("sheet content has height: the hosting view can collapse to zero height")
    if "sheet host card=%@" not in text:
        problems.append("sheet frames are logged: no [ZControl] sheet host log line")


    # 7. the slot editor is a page inside the card, not a presented sheet
    pad = (SOURCE.parent / "GamepadProfile.swift").read_text(encoding="utf-8")
    for needle, label in (('accessibilityIdentifier("action-editor")', "slot editor is in the card"),
                          ('accessibilityIdentifier("action-editor-back")', "slot editor can go back"),
                          ("editingSlot = SlotEdit(id: slot)", "slot row opens the editor")):
        if needle not in pad:
            problems.append(f"{label}: missing {needle}")
    if ".sheet(item: $editingSlot)" in pad:
        problems.append("slot editor is in the card: it still presents a sheet")


    if "struct SlotEditorPage" not in pad:
        problems.append("slot editor is its own page: SlotEditorPage is missing")
    if '.id(editingSlot?.id ?? "slot-list")' not in pad:
        problems.append("slot editor page switches identity: the explicit .id is missing")
    if "slot editor open id=%@" not in pad:
        problems.append("slot editor logs its branch: the open log line is missing")


    if 'Section("Bindings") { slotRows }' not in pad:
        problems.append("slot rows stay enabled: the bindings section is missing")
    if "configuration.disabled" in pad and "Section(\"Bindings\")" not in pad:
        problems.append("slot rows stay enabled: the bindings are inside the disabled configuration")
    if "slot tap id=%@" not in pad:
        problems.append("slot taps are logged: the immediate tap log is missing")
    if ".contentShape(Rectangle())" not in pad:
        problems.append("slot row is fully tappable: contentShape is missing")


    # 8. the sheet is warmed before its first present, and both the present and the first frame are timed
    if "sheet first frame ms=" not in text:
        problems.append("sheet latency is measured: no first-frame log line")
    if "func warmUp(" not in text:
        problems.append("sheet is warmed: warmUp is missing")

    # 9. the drag is display-link driven, rasterised while dragging, and reports frame intervals
    drag = function_body(text, "@objc private func onBarDrag(")
    if "startDragLink()" not in drag:
        problems.append("drag uses a display link: onBarDrag does not start it")
    if "bar.layer.shouldRasterize = true" not in drag:
        problems.append("drag rasterises: the layer is not rasterised while dragging")
    if "drag frames max=" not in text:
        problems.append("drag frame cost is measured: no frame interval log line")
    if "stepDrag" not in text:
        problems.append("drag uses a display link: stepDrag is missing")

    # 10. the PDF guide is one continuous column with lazy pages
    guide = (SOURCE.parent / "ZGuide.swift").read_text(encoding="utf-8")
    if "ZPDFScrollView(document:" not in guide:
        problems.append("pdf guide scrolls continuously: the page flipper is still in use")
    if "pdfScroll" not in guide:
        problems.append("pdf guide remembers its position: pdfScroll state is missing")


    # 11. hiding the controls hides the pad, never the bar
    hide = function_body(text, "private func hideControls()")
    if "bar.isHidden = true" in hide or "barHit.isHidden = true" in hide:
        problems.append("hide controls keeps the bar: hideControls still hides bar/barHit")
    if "sideRow.isHidden = true" not in hide:
        problems.append("hide controls hides the pad: sideRow is not hidden")
    hit = function_body(text, "override func hitTest(")
    if "if controlsHidden {" not in hit or "barBand().contains(point)" not in hit:
        problems.append("hidden bar stays tappable: hitTest does not route the bar band while hidden")

    for problem in problems:
        print("VIOLATION", problem)
    print(f"{'FAIL' if problems else 'PASS'} ({len(problems)} problem(s))")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
