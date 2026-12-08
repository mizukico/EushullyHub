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


    # 4. the secondary pages are overlay cards (user 2026-12-07): same light glass as the panel, an ink title, a close
    # button, an outside tap that dismisses them, and a view that is really removed when they close. They are not sheets.
    card = function_body(text, "private func presentPageCard(")
    # static-glass 分支专用：B 版把实时磨砂换成静态素材，卡片因此建在 ZGlassCardView 上。主线 feature/zcontrol 的这份
    # 检查仍断言 ZGlass.make(...lightPanelTint（实时磨砂），两边互不影响；其余三条断言两版一字不动。
    if "ZGlassCardView(tint: ZGlass.lightPanelTint" not in card:
        problems.append("card uses the panel glass: presentPageCard does not build on lightPanelTint")
    if "titleLabel.textColor = ZGlass.ink" not in card:
        problems.append("card title is ink: the card title is not ink")
    if "zcontrol.card.close" not in card:
        problems.append("card close button: no zcontrol.card.close identifier")
    if "layoutPageCard()" not in card:
        problems.append("card is laid out: presentPageCard never places its card")
    if "ZControlSpec.metrics.panelRadiusMeasured" not in function_body(text, "private func layoutPageCard("):
        problems.append("card radius: the card does not use the panel radius")
    dismiss = function_body(text, "private func dismissPageCard(")
    if "content?.removeFromSuperview()" not in dismiss or "card.removeFromSuperview()" not in dismiss:
        problems.append("card leaves no view: dismissPageCard does not remove the card and its controller")
    if "outside" not in text:
        problems.append("card closes on an outside tap: no outside dismissal in hitTest")
    # No page sheet may come back: neither the hosting class nor its presentation call may exist.
    for gone in ("final class ZGlassSheetHost", "private func presentGlassSheet(", "sheetPresentationController"):
        if gone in text:
            problems.append(f"page sheet removed: {gone} is still in the control layer")
    if "sheet host card=%@" in text:
        problems.append("sheet diagnostics removed: the old sheet layout log is still here")


    # 7. the control layer's two pages are native UIKit now (user 2026-12-07): no SwiftUI hosting in that path, and the
    # slot editor is a page inside the card rather than a presented sheet.
    native = (SOURCE.parent / "ZPanelPages.swift").read_text(encoding="utf-8")
    control = (SOURCE.parent / "ZControl.swift").read_text(encoding="utf-8")
    if "UIHostingController(" in native:
        problems.append("pages are native: ZPanelPages.swift still hosts SwiftUI")
    for call in ("content: ZModifierPageView(game: game)", "content: ZGamepadPageView("):
        if call not in control:
            problems.append(f"pages are native: ZControl does not open the native page ({call})")
    for needle, label in (('accessibilityIdentifier = "action-editor"', "slot editor is in the card"),
                          ('row.accessibilityIdentifier = "action-editor-back"', "slot editor can go back"),
                          ("editingSlot = slot", "slot row opens the editor"),
                          ("slot tap id=%@", "slot taps are logged")):
        if needle not in native:
            problems.append(f"{label}: missing {needle}")
    if "ZPanelSectionView(title: HubLanguage.text(\"Bindings\"), rows: slotRows())" not in native:
        problems.append("slot rows stay enabled: the bindings section is missing")
    if "heightAnchor.constraint(greaterThanOrEqualToConstant: ZPanelUI.rowMinHeight)" not in native:
        problems.append("slot row is fully tappable: the row has no minimum touch height")
    if ".sheet(item: $editingSlot)" in native:
        problems.append("slot editor is in the card: it still presents a sheet")

    # 8. the card's open time is measured on the app side (the acceptance reads it as the ≤120 ms first frame)
    if "card open title=%@" not in text or "first=%.1fms" not in text:
        problems.append("card latency is measured: no [ZControl] card open … first= log line")
    if "card closed reason=%@" not in text:
        problems.append("card close is observed: no card closed log line")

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
