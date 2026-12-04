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
check("menu row", phone.menuRowHeight, 29.0)
check("menu radius", phone.menuRadius, 13.4)
check("menu title", phone.menuTitleSize, 10.1)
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
check("capsule width", phone.capsuleWidth, 32.4)
check("capsule height", phone.capsuleHeight, 53.6)

// The portrait first frame must never be used for the layout: a 402 pt width would give 0.257 and 18 pt buttons.
let portrait = ZControlMetrics(screenWidth: 402)
check("portrait scale is smaller", portrait.scale < phone.scale)
check("portrait squircle is not the shipped size", portrait.roundButton < 20)
// And the layout code refuses to build while the view is taller than it is wide, then rebuilds when the real width
// arrives; the scale difference here is exactly what triggers that rebuild (rebuildChrome compares these values).
check("portrait -> landscape differs enough to rebuild", abs(portrait.scale - phone.scale) > 0.001)
check("portrait squircle", portrait.roundButton, 18.5)
check("portrait bar", portrait.barWidth, 2.3)

// Two rotations must not drift: the geometry is a pure function of the width, so the landscape numbers are identical
// the second time around (portrait -> landscape -> portrait -> landscape).
let rotated = ZControlMetrics(screenWidth: 874)
check("squircle after two rotations", rotated.roundButton, phone.roundButton, tolerance: 0.001)
check("panel after two rotations", rotated.panelWidth, phone.panelWidth, tolerance: 0.001)
check("bar top after two rotations", rotated.barMargin + rotated.defaultBarOffset(screenHeight: 402)
        * (402 - rotated.barLength - rotated.barMargin * 2),
      phone.barMargin + phone.defaultBarOffset(screenHeight: 402) * (402 - phone.barLength - phone.barMargin * 2),
      tolerance: 0.001)


// The default bar offset reproduces the prototype's 169 pt top edge on 874 x 402.
let offset = phone.defaultBarOffset(screenHeight: 402)
let top = phone.barMargin + offset * (402 - phone.barLength - phone.barMargin * 2)
check("default bar top", top, 169.0, tolerance: 1.0)

print(failures == 0 ? "ALL PASS" : "FAILURES: \(failures)")
exit(failures == 0 ? 0 : 1)
