// Constraint-evaluation test for the control layer (#W285): the geometry is pure CoreGraphics, so the same formulas the
// app uses can be checked here without a simulator. Run:
//   swiftc ios/App/ZControlMetrics.swift ios/Tests/test_control_metrics.swift -o /tmp/metrics && /tmp/metrics
import CoreGraphics
import Foundation

var failures = 0

func check(_ name: String, _ actual: CGFloat, _ expected: CGFloat, tolerance: CGFloat = 0.15) {
    let ok = abs(actual - expected) <= tolerance
    print(String(format: "%@ %@: %.2f (expected %.2f)", ok ? "PASS" : "FAIL", name, actual, expected))
    if !ok { failures += 1 }
}

func check(_ name: String, _ condition: Bool) {
    print("\(condition ? "PASS" : "FAIL") \(name)")
    if !condition { failures += 1 }
}

// A landscape phone: 874 pt wide (874 / 1565 = 0.5585).
let phone = ZControlMetrics(screenWidth: 874)
check("scale", phone.scale, 0.55847, tolerance: 0.0005)
check("bar width (collapsed)", phone.barWidth, 5.0)
check("bar width (expanded)", phone.barWidthExpanded, 12.3)
check("bar length", phone.barLength, 63.1)
check("bar radius", phone.barRadius, 2.5)
check("bar margin", phone.barMargin, 8.9)
check("squircle", phone.roundButton, 40.2)
check("squircle radius", phone.roundRadius, 11.7)
check("menu row", phone.menuRowHeight, 41.7)          // ZS review: 246.7 x 263 card, 6 rows
check("menu radius", phone.menuRadius, 16.0)
check("menu title", phone.menuTitleSize, 20.0)
check("panel width", phone.panelWidth, 393.1)
check("panel radius", phone.panelRadius, 15.6)
check("panel title", phone.panelTitleSize, 12.3)
check("section title", phone.sectionTitleSize, 8.4)
check("button title", phone.buttonTitleSize, 9.5)
check("cell width", phone.cellWidth, 117.3)
check("cell height", phone.cellHeight, 39.1)
check("cell radius", phone.cellRadius, 8.4)
check("direction pad width", phone.padWidth, 46.9)
check("direction pad height", phone.padHeight, 39.1)
check("guide width", phone.guideWidth, 346.3)
check("guide height", phone.guideHeight, 279.2)
check("capsule width", phone.capsuleWidth, 52.0)
check("capsule height", phone.capsuleHeight, 52.0)
// The capsule is the same floating control as the collapsed icon: one size, one radius (#W…).
check("capsule and icon share a size",
      phone.capsuleWidth == phone.floatingSquareSize && phone.capsuleHeight == phone.floatingSquareSize)
check("capsule and icon share a radius", phone.capsuleRadius == phone.expandRadius)

// The portrait first frame must never be used for the layout: a 402 pt width would give 0.257 and 18 pt buttons.
let portrait = ZControlMetrics(screenWidth: 402)
check("portrait scale is smaller", portrait.scale < phone.scale)
check("portrait squircle is not the shipped size", portrait.roundButton < 20)
// And the layout code refuses to build while the view is taller than it is wide, then rebuilds when the real width
// arrives; the scale difference here is exactly what triggers that rebuild (rebuildChrome compares these values).
check("portrait -> landscape differs enough to rebuild", abs(portrait.scale - phone.scale) > 0.001)
check("portrait squircle", portrait.roundButton, 18.5)
check("portrait bar", portrait.barWidth, 2.3)

// The bar top uses the same formula layoutBar() uses: margin + offset x (height - length - 2 x margin).
check("bar top (offset 0.5)", phone.barTop(offset: 0.5, screenHeight: 402), 168.85, tolerance: 0.5)
check("bar left (top edge)", phone.barLeft(offset: 0.45, screenWidth: 874), 364.57, tolerance: 0.5)

// The 44 pt band around the hairline: 44 x 63 vertical, 63 x 44 horizontal (never just the middle 44 pt).
let verticalBar = CGRect(x: 860, y: 169.4, width: phone.barWidth, height: phone.barLength)
let verticalBand = phone.hitBand(barFrame: verticalBar, horizontal: false)
check("vertical band width", verticalBand.width, 44)
check("vertical band height", verticalBand.height, 63.1)
let horizontalBar = CGRect(x: 9, y: 9, width: phone.barLength, height: phone.barWidth)
let horizontalBand = phone.hitBand(barFrame: horizontalBar, horizontal: true)
check("horizontal band width", horizontalBand.width, 63.1)
check("horizontal band height", horizontalBand.height, 44)

// Column order: the exit column (4) sits nearest the bar whatever edge it is docked to.
let dockedRight = phone.columnX(side: "left", blockX: 700, blockWidth: 87, columnWidth: 40.2, gap: 6.7)
check("dock right: control is outermost", dockedRight.control, 700)
check("dock right: exit is nearest the bar", dockedRight.exit, 700 + 40.2 + 6.7)
let dockedLeft = phone.columnX(side: "right", blockX: 9, blockWidth: 87, columnWidth: 40.2, gap: 6.7)
check("dock left: exit is nearest the bar", dockedLeft.exit, 9)
check("dock left: control is outermost", dockedLeft.control, 9 + 40.2 + 6.7)

// Guide: the side panel is 41% and flush right; the capsule defaults to the bar's opposite side at (11.2, 215).
check("guide side width", phone.guideSideWidth(screenWidth: 874), 358.3, tolerance: 0.2)
let capsuleRight = phone.capsuleOrigin(barOnLeft: false, screenWidth: 874, screenHeight: 402)
check("capsule x (bar on the right)", capsuleRight.x, 11.2, tolerance: 0.2)
check("capsule y", capsuleRight.y, 215.0, tolerance: 0.3)
let capsuleLeft = phone.capsuleOrigin(barOnLeft: true, screenWidth: 874, screenHeight: 402)
check("capsule x (bar on the left)", capsuleLeft.x, 874 - 52.0 - 11.2, tolerance: 0.3)

// Collapsed is a thin capsule with no glyph (#W358): 6.0 x 64.0 docked, 7.0 x 74.0 floating.
check("collapsed docked width", phone.collapsedSideWidth, 6.0, tolerance: 0.1)
check("collapsed docked length", phone.collapsedSideLength, 64.3, tolerance: 0.3)
// The floating collapsed form is a 52 pt square with a gamepad glyph (ZS screenshot #2), not a pill.
check("floating square", phone.floatingSquareSize, 52.0, tolerance: 0.5)
check("collapsed capsule is a pill", phone.collapsedSideWidth < phone.collapsedSideLength)

// Expanded: seven 52 pt squircles, 60.3 pitch, with the 22 x 111.3 handle 11.7 pt to their right and its own right
// edge 76.7 pt in from the screen edge. Both are vertically centred on each other.
let cluster = phone.expandedCluster(screenWidth: 874, screenHeight: 402)
check("cluster has seven buttons", cluster.buttons.count == 7)
if let first = cluster.buttons.first, let last = cluster.buttons.last {
    check("button is 52 pt wide", first.width, 52.0, tolerance: 0.2)
    check("button is 52 pt tall", first.height, 52.0, tolerance: 0.2)
    check("squircle radius", phone.expandRadius, 22.7, tolerance: 0.2)
    // Seven 52 pt buttons do not fit 402 pt at the measured 60.3 pitch, so the pitch is reduced just enough and every
    // button stays inside the screen with an 8 pt margin (#W367 P1-2).
    check("pitch fits the screen", cluster.buttons[1].minY - first.minY, phone.effectivePitch(screenHeight: 402),
          tolerance: 0.2)
    check("pitch is at most the measured one", phone.effectivePitch(screenHeight: 402) <= 60.3)
    check("first button is inside", first.minY >= 8.0 - 0.5)
    check("last button is inside", last.maxY <= 402.0 - 8.0 + 0.5)
    check("buttons share one x", cluster.buttons.allSatisfy { abs($0.minX - first.minX) < 0.01 })
    check("buttons do not overlap", zip(cluster.buttons, cluster.buttons.dropFirst()).allSatisfy { $0.maxY <= $1.minY + 0.01 })
    check("touch target at least 44", first.width >= 44)
    check("handle is to the right of the buttons", cluster.handle.minX > last.maxX)
    check("gap between button and handle", cluster.handle.minX - last.maxX, 11.7, tolerance: 0.3)
    check("handle width", cluster.handle.width, 22.0, tolerance: 0.2)
    check("handle height", cluster.handle.height, 110.7, tolerance: 0.3)
    check("handle right inset", 874 - cluster.handle.maxX, 76.7, tolerance: 0.3)
    check("handle and column share a centre", abs(cluster.handle.midY - (first.midY + last.midY) / 2), 0.2,
          tolerance: 0.6)
}

// Long press: 1.06 s, 1.16x growth, 56 pt slide.
check("long press threshold", ZControlMetrics.longPressDuration, 1.06, tolerance: 0.001)
check("long press growth", ZControlMetrics.longPressScale, 1.16, tolerance: 0.001)
check("long press slide", phone.longPressSlide, 56.0, tolerance: 0.3)

// The expanded column is vertical unless a docked bar sits on the top or bottom edge (#W376 1).
check("docked right is vertical", phone.columnIsHorizontal(form: "sidebar", edge: "right") == false)
check("docked left is vertical", phone.columnIsHorizontal(form: "sidebar", edge: "left") == false)
check("docked top is horizontal", phone.columnIsHorizontal(form: "sidebar", edge: "top") == true)
check("docked bottom is horizontal", phone.columnIsHorizontal(form: "sidebar", edge: "bottom") == true)
check("floating is vertical", phone.columnIsHorizontal(form: "floating", edge: "right") == false)
check("floating top stays vertical", phone.columnIsHorizontal(form: "floating", edge: "top") == false)

// And the docked-right frames really do stack vertically: same x, increasing y.
let rightCluster = phone.expandedCluster(screenWidth: 874, screenHeight: 402)
if let a = rightCluster.buttons.first, let b = rightCluster.buttons.dropFirst().first {
    check("docked right buttons share x", abs(a.minX - b.minX) < 0.01)
    check("docked right buttons step down", b.minY > a.minY)
}

// Seven buttons stay 52 x 52 and inside the screen at any of the heights the devices report (#W400 P0).
for height in [CGFloat(390), 402, 430] {
    let frames = phone.expandedCluster(screenWidth: 874, screenHeight: height).buttons
    check("7 buttons at \(Int(height))", frames.count == 7)
    check("all 52 wide at \(Int(height))", frames.allSatisfy { abs($0.width - 52) <= 0.5 })
    check("all 52 tall at \(Int(height))", frames.allSatisfy { abs($0.height - 52) <= 0.5 })
    check("no overlap at \(Int(height))", zip(frames, frames.dropFirst()).allSatisfy { $0.maxY <= $1.minY + 0.01 })
    if let first = frames.first, let last = frames.last {
        check("first inside at \(Int(height))", first.minY >= 7.5)
        check("last inside at \(Int(height))", last.maxY <= height - 7.5)
    }
    let pitch = phone.effectivePitch(screenHeight: height)
    check("pitch fits at \(Int(height))", pitch <= 60.3 && pitch >= 52)
}

// The docked expanded form is two columns (#W482 1): seven buttons whose x values cluster into exactly two groups,
// with the group centres at least one button apart. A single column has one cluster and must fail this.
let dock = phone.twoColumnFrames(screenWidth: 874, screenHeight: 402)
check("docked button total", dock.left.count + dock.right.count == 8)
check("docked left column", dock.left.count == 4)
check("docked right column", dock.right.count == 4)
let clusters = Set((dock.left + dock.right).map { Int($0.minX.rounded()) })
check("docked buttons form two x clusters", clusters.count == 2)
if let left = dock.left.first, let right = dock.right.first {
    check("column centres are 60 pt apart", abs(left.midX - right.midX), 52 + 8.0, tolerance: 1.5)
    check("right column is nearer the edge", right.minX > left.minX)
}

// Dragging is 1:1 with the finger (#W484): a 100 pt translation moves the view 100 pt, no scale and no offset.
let screen = CGRect(x: 0, y: 0, width: 874, height: 402)
let start = CGPoint(x: 500, y: 150)
let moved = phone.draggedOrigin(start: start, translation: CGPoint(x: 100, y: -40),
                                size: CGSize(width: 6, height: 64), screen: screen)
check("drag x follows the finger", moved.x - start.x, 100, tolerance: 0.5)
check("drag y follows the finger", moved.y - start.y, -40, tolerance: 0.5)
let clamped = phone.draggedOrigin(start: start, translation: CGPoint(x: 1000, y: 0),
                                  size: CGSize(width: 6, height: 64), screen: screen)
check("drag clamps at the edge", clamped.x, 874 - phone.barEdgeInset - 6, tolerance: 0.5)
check("drag never leaves the screen", clamped.x <= 874 - phone.barEdgeInset - 6 + 0.5)

// One clamp for every floating control (the collapsed icon and the guide capsule): the physical screen, inset by the
// bar's 2 pt edge rule, applied on every drag sample — so nothing is dragged out and both stop the same distance in.
let capsuleSize = CGSize(width: phone.capsuleWidth, height: phone.capsuleHeight)
let clampedLeft = phone.clampedFloatingOrigin(CGPoint(x: -500, y: 900), size: capsuleSize, screen: screen)
let clampedRight = phone.clampedFloatingOrigin(CGPoint(x: 5000, y: -900), size: capsuleSize, screen: screen)
check("capsule clamps flush-left to the edge inset", clampedLeft.x, phone.barEdgeInset, tolerance: 0.1)
check("capsule clamps flush-bottom to the edge inset",
      402 - (clampedLeft.y + capsuleSize.height), phone.barEdgeInset, tolerance: 0.1)
check("capsule clamps flush-right to the edge inset",
      874 - (clampedRight.x + capsuleSize.width), phone.barEdgeInset, tolerance: 0.1)
check("capsule clamps flush-top to the edge inset", clampedRight.y, phone.barEdgeInset, tolerance: 0.1)
check("capsule clamp equals the icon clamp",
      phone.draggedOrigin(start: .zero, translation: CGPoint(x: -500, y: 900), size: capsuleSize, screen: screen)
        == clampedLeft)

// ZS spec (#W511): bar 6 x 64.3 at 2 pt from the edge, 52 pt buttons at radius 22.7, two columns at x 652 / 712 with a
// 60 pt pitch and the left column 30 pt lower, the handle 22 x 110.7 with its right edge 77 pt in.
check("ZS bar width", phone.collapsedSideWidth, 6.0, tolerance: 0.5)
check("ZS bar length", phone.collapsedSideLength, 64.3, tolerance: 0.5)
check("ZS bar edge inset", phone.barEdgeInset, 2.0, tolerance: 0.5)
check("ZS button size", phone.expandButton, 52.0, tolerance: 0.5)
check("ZS button radius", phone.expandRadius, 22.7, tolerance: 0.5)
check("ZS pitch", phone.expandPitch, 60.0, tolerance: 1.0)
let zsColumns = phone.twoColumnFrames(screenWidth: 874, screenHeight: 402)
if let right = zsColumns.right.first, let left = zsColumns.left.first {
    check("ZS right column x", right.minX, 712.0, tolerance: 1.0)
    check("ZS left column x", left.minX, 652.0, tolerance: 1.0)
    check("ZS left column is 30 pt lower", left.minY - right.minY, 30.0, tolerance: 1.0)
    check("ZS column gap", right.minX - (left.minX + left.width), 8.0, tolerance: 1.0)
}
let zsHandle = phone.handleFrame(screenWidth: 874, screenHeight: 402)
check("ZS handle width", zsHandle.width, 22.0, tolerance: 0.5)
check("ZS handle height", zsHandle.height, 110.7, tolerance: 0.5)
check("ZS handle right inset", 874 - zsHandle.maxX, 77.0, tolerance: 0.5)
let zsRow = phone.floatingRowFrames(screenWidth: 874, screenHeight: 402,
                                    iconOrigin: phone.floatingDefaultOrigin)
check("ZS floating row has 9 items", zsRow.count == 9)
if zsRow.count == 9 {
    check("ZS floating row spacing", zsRow[1].minX - zsRow[0].minX, 56.5, tolerance: 1.0)
    check("ZS floating square", phone.floatingSquareSize, 52.0, tolerance: 0.5)
}

// The review's checklist (#W513): pitch 60, columns at 652/712, first right button at y=12, bar top 90.3,
// palette right edge 800, a six-entry menu and the 52 pt floating square.
check("review pitch", phone.expandPitch, 60.0, tolerance: 1.0)
let reviewColumns = phone.twoColumnFrames(screenWidth: 874, screenHeight: 402)
if let right = reviewColumns.right.first, let left = reviewColumns.left.first {
    check("review right column x", right.minX, 712.0, tolerance: 1.0)
    check("review left column x", left.minX, 652.0, tolerance: 1.0)
    check("review right first button top", right.minY, 12.0, tolerance: 1.0)
}
let mirroredColumns = phone.twoColumnFrames(screenWidth: 874, screenHeight: 402, mirrored: true)
if let right = mirroredColumns.right.first {
    check("mirrored columns flip", right.minX, 874 - 712.0 - 52.0, tolerance: 1.0)
}
let mirroredHandle = phone.handleFrame(screenWidth: 874, screenHeight: 402, mirrored: true)
check("mirrored handle sits at the left edge", mirroredHandle.minX, 77.0, tolerance: 0.5)
check("review bar top", phone.barTop(offset: 0.2646, screenHeight: 402), 90.3, tolerance: 0.5)
check("review palette right edge", phone.panelRightEdge, 800.0, tolerance: 0.5)
check("review menu row height", phone.menuRowHeight, 41.7, tolerance: 0.5)
check("review floating square", phone.floatingSquareSize, 52.0, tolerance: 0.5)

// Top/bottom docked form: two rows of 4 + 4, centred as a pair since 2026-12-07 (60.3 pitch, 30 pt stagger, 58.2 apart).
let topRows = phone.twoRowFrames(screenWidth: 874, screenHeight: 402, fromTop: true)
check("top row one has four", topRows.right.count == 4)
check("top row two has four", topRows.left.count == 4)
if let first = topRows.right.first, let second = topRows.left.first, let last = topRows.right.last {
    check("top row one y", first.minY, 75.0, tolerance: 1.0)
    check("top row two y", second.minY, 133.2, tolerance: 1.0)
    check("row gap", second.minY - first.minY, 58.2, tolerance: 1.0)
    check("row one starts centred", first.minX, 305.55, tolerance: 0.6)
    check("row one pitch", topRows.right[1].minX - first.minX, 60.3, tolerance: 0.6)
    check("row two is offset +30", second.minX - first.minX, 30.0, tolerance: 0.6)
    check("rows are centred", first.minX, 874.0 - (topRows.left.last?.maxX ?? 0), tolerance: 0.6)
    check("rows are centred (mirror)", second.minX, 874.0 - last.maxX, tolerance: 0.6)
    check("row one last right edge", last.maxX, 538.45, tolerance: 0.6)
    let ys = Set((topRows.left + topRows.right).map { Int($0.midY.rounded()) })
    check("two rows, not one", ys.count == 2)
    let bottomRows = phone.twoRowFrames(screenWidth: 874, screenHeight: 402, fromTop: false)
    if let bottomFirst = bottomRows.right.first {
        check("bottom mirrors the top", bottomFirst.minY, 402.0 - last.maxY, tolerance: 1.0)
    }
}
let topHandle = phone.horizontalHandleFrame(screenWidth: 874, screenHeight: 402, fromTop: true)
check("handle is centred", topHandle.midX, 437.0, tolerance: 1.0)
check("handle top", topHandle.minY, 15.3, tolerance: 0.5)
check("handle size", topHandle.width, 112.0, tolerance: 0.5)
check("handle height", topHandle.height, 22.3, tolerance: 0.5)
// The spec lists the handle top at 15.3 and the row at 75.0, which leaves 37.4 pt between them, not the 11.4 it also
// states; the measured positions win, so only they are asserted here (flagged to the reviewer).
check("handle sits above the row", topHandle.maxY < topRows.right.first!.minY)

// The snap follows the measured table: 133.7 pt in 14 steps, each within 2 pt of the recording.
check("snap table length", ZControlMetrics.snapTable.count == 14)
check("snap table starts at 108", ZControlMetrics.snapTable.first ?? 0, 108.0, tolerance: 0.1)
check("snap table ends at zero", ZControlMetrics.snapTable.last ?? 1, 0.0, tolerance: 0.1)
check("snap table never increases", zip(ZControlMetrics.snapTable, ZControlMetrics.snapTable.dropFirst()).allSatisfy { $0 >= $1 })

// The floating row after the handle: seven buttons, no duplicate chevron (#W635 2).
check("floating row has eight", ZControlMetrics.floatingRow.count == 8)
check("floating row starts with exit", ZControlMetrics.floatingRow.first?.id == "exit")
check("floating row has no collapse", !ZControlMetrics.floatingRow.contains { $0.id == "collapse" })
check("floating row keeps fast-forward", ZControlMetrics.floatingRow.contains { $0.id == "fast-forward" })
check("floating row settings uses sliders", ZControlMetrics.floatingRow.first { $0.id == "settings" }?.symbol == "slider.horizontal.3")
check("floating row modifier uses the bug", ZControlMetrics.floatingRow.first { $0.id == "modifier" }?.symbol == "ladybug.fill")
check("floating row has nine cells with the handle", ZControlMetrics.floatingRow.count + 1 == 9)

// The floating row: eight cells with the handle, no repeated glyph, ZS order (#W658 2).
check("floating cells are nine", ZControlMetrics.floatingRow.count + 1 == 9)
let floatingIds = ZControlMetrics.floatingRow.map { $0.id }
check("floating order", floatingIds == ["exit", "session", "fast-forward", "right-click",
                                        "settings", "gamepad", "modifier", "guide"])
check("gamepad slot restored", floatingIds.contains("gamepad"))
check("no collapse button in the row", !floatingIds.contains("collapse"))
let floatingSymbols = ZControlMetrics.floatingRow.map { $0.symbol }
check("no repeated glyph", Set(floatingSymbols).count == floatingSymbols.count)
check("settings is sliders", floatingSymbols.contains("slider.horizontal.3"))
check("modifier is the bug", floatingSymbols.contains("ladybug.fill"))
check("fast-forward is the rewind glyph", floatingSymbols.contains("backward.end.fill"))
check("settings is sliders", floatingSymbols.contains("slider.horizontal.3"))
check("modifier is the bug", floatingSymbols.contains("ladybug.fill"))

// Two rotations must not drift// Two rotations must not drift// Two rotations must not drift: the geometry is a pure function of the width.
let rotated = ZControlMetrics(screenWidth: 874)
check("squircle after two rotations", rotated.roundButton, phone.roundButton, tolerance: 0.001)
check("panel after two rotations", rotated.panelWidth, phone.panelWidth, tolerance: 0.001)
check("bar top after two rotations", rotated.barTop(offset: 0.5, screenHeight: 402),
      phone.barTop(offset: 0.5, screenHeight: 402), tolerance: 0.001)


// The default offset puts the bar at the prototype's 169 pt top edge on 874 x 402 (same formula as layoutBar).
check("default bar top (offset 0.5)", phone.barTop(offset: 0.5, screenHeight: 402), 168.85, tolerance: 0.5)

// The review's four points, as far as they are arithmetic: the bar geometry is one value, the two opacities stay
// apart, and the measured press/fade timings are what the code applies.
check("bar idle opacity", ZControlMetrics.barIdleOpacity, 0.20, tolerance: 0.001)
check("capsule opacity is denser", ZControlMetrics.capsuleOpacity, 0.55, tolerance: 0.001)
check("opacities are separate", ZControlMetrics.capsuleOpacity > ZControlMetrics.barIdleOpacity)
check("pressed scale", ZControlMetrics.pressedScale, 0.923, tolerance: 0.001)
check("press duration is one frame", ZControlMetrics.pressDuration <= 0.05)
check("panel fade", ZControlMetrics.panelFadeDuration, 0.06, tolerance: 0.001)
check("bar is 6.0 pt wide", phone.barThicknessMeasured, 6.0, tolerance: 0.1)
check("bar is 63.3 pt long", phone.barLengthMeasured, 63.3, tolerance: 0.2)
check("bar sits 2 pt from the edge", phone.barEdgeInset, 2.0, tolerance: 0.1)
check("horizontal bar", phone.barHorizontalLength, 73.3, tolerance: 0.3)
check("keyboard row height", phone.keyboardRowHeight, 44.0, tolerance: 0.2)
check("keyboard row width", phone.keyboardRowWidth, 303.3, tolerance: 0.4)
check("dpad gap", phone.dpadGap, 5.0, tolerance: 0.2)

print(failures == 0 ? "ALL PASS" : "FAILURES: \(failures)")
exit(failures == 0 ? 0 : 1)
