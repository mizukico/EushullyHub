import CoreGraphics

/// The control layer's geometry, free of UIKit so it can be checked by a unit test on any platform.
///
/// Every value is written in the prototype's design space (1565 x 720). `scale` converts to screen points:
/// an iPhone reports 874 pt of width, and 874 / 1565 = 0.5585.
struct ZControlMetrics {
    /// The design canvas width every number below is relative to.
    static let designWidth: CGFloat = 1565
    static let designHeight: CGFloat = 720

    /// Screen width / design width. A portrait first frame must not be used — the game enters landscape and the
    /// chrome is rebuilt when the real width arrives.
    static func scale(forScreenWidth width: CGFloat) -> CGFloat {
        width > 1 ? width / designWidth : 0.5585
    }

    let scale: CGFloat

    init(scale: CGFloat) { self.scale = scale }
    init(screenWidth: CGFloat) { scale = ZControlMetrics.scale(forScreenWidth: screenWidth) }

    func pt(_ design: CGFloat) -> CGFloat { design * scale }

    // Side bar
    var barWidth: CGFloat { pt(9) }                 // 5.0
    var barWidthExpanded: CGFloat { pt(22) }        // 12.3
    var barLength: CGFloat { pt(113) }              // 63.1
    var barRadius: CGFloat { pt(4.5) }              // 2.5
    var barRadiusExpanded: CGFloat { pt(11) }       // 6.1
    var barMargin: CGFloat { pt(16) }               // 8.9

    // The two columns
    var roundButton: CGFloat { pt(72) }             // 40.2
    var roundRadius: CGFloat { pt(21) }             // 11.7
    var roundSpacing: CGFloat { pt(12) }            // 6.7
    var expandedGap: CGFloat { pt(12) }             // 6.7

    // Long-press menu
    var menuWidthMin: CGFloat { pt(300) }
    var menuWidthMax: CGFloat { pt(430) }
    var menuRowHeight: CGFloat { pt(52) }           // 29.0
    var menuRadius: CGFloat { pt(24) }              // 13.4
    var menuPadding: CGFloat { pt(10) }
    var menuTitleSize: CGFloat { pt(18) }           // 10.1

    // Control panel
    var panelWidth: CGFloat { pt(704) }             // 393.1
    var panelRadius: CGFloat { pt(28) }             // 15.6
    var panelPadding: CGFloat { pt(18) }            // 10.1
    var panelTitleSize: CGFloat { pt(22) }          // 12.3
    var sectionTitleSize: CGFloat { pt(15) }        // 8.4
    var buttonTitleSize: CGFloat { pt(17) }         // 9.5
    var cellWidth: CGFloat { pt(210) }              // 117.3
    var cellHeight: CGFloat { pt(70) }              // 39.1
    var cellRadius: CGFloat { pt(15) }              // 8.4
    var cellGap: CGFloat { pt(10) }                 // 5.6
    var gridColumns: Int { 3 }
    var padWidth: CGFloat { pt(84) }                // 46.9
    var padHeight: CGFloat { pt(70) }               // 39.1

    // Guide
    var guideWidth: CGFloat { pt(620) }             // 346.3
    var guideHeight: CGFloat { pt(500) }            // 279.2
    var guideRadius: CGFloat { pt(22) }             // 12.3
    var guideHeader: CGFloat { pt(40) }             // 22.3
    var capsuleWidth: CGFloat { pt(58) }            // 32.4
    var capsuleHeight: CGFloat { pt(96) }           // 53.6
    var capsuleRadius: CGFloat { pt(29) }           // 16.2
    var guideSideWidth: CGFloat { pt(734) }         // 409.9: 41% of 874, flush to the right edge

    /// A hairline is impossible to hit; every control gets at least this touch band.
    static let minimumHit: CGFloat = 44

    /// Where the bar sits by default: the prototype's bar top is 169 pt on a 874 x 402 screen.
    func defaultBarOffset(screenHeight: CGFloat) -> CGFloat {
        let along = screenHeight - barLength - barMargin * 2
        guard along > 0 else { return 0.5 }
        return min(1, max(0, (pt(303) - barMargin) / along))
    }
}
