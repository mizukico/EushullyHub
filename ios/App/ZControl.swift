import SwiftUI
import UIKit

// MARK: - The spec (one file: numbers, shapes and labels; the GDScript port mirrors this table)

enum ZControlSpec {
    /// Set from the screen width before any constraint is built, and again whenever it changes (the chrome is rebuilt).
    static var scale: CGFloat = 1

    static var metrics: ZControlMetrics { ZControlMetrics(scale: scale) }
    static func pt(_ design: CGFloat) -> CGFloat { design * scale }

    // Side bar: a hairline when collapsed (9 x 113 design -> 5 x 63 pt), only wider when open (22 x 113 -> 12 x 63).
    static var barWidth: CGFloat { metrics.barWidth }
    static var barWidthExpanded: CGFloat { metrics.barWidthExpanded }
    static var barLength: CGFloat { metrics.barLength }
    static var barRadius: CGFloat { metrics.barRadius }
    static var barRadiusExpanded: CGFloat { metrics.barRadiusExpanded }
    static var barMargin: CGFloat { metrics.barMargin }
    /// Measured from ZScripter: 52.0 pt squares with a 22.7 pt radius (a 0.44 squircle), not circles.
    static var roundButton: CGFloat { metrics.expandButton }
    static var roundRadius: CGFloat { metrics.expandRadius }
    static var roundSpacing: CGFloat { metrics.roundSpacing }
    static var expandedGap: CGFloat { metrics.expandedGap }

    // Long-press menu
    static var menuWidthShare: CGFloat { 0.56 }
    static var menuWidthMin: CGFloat { metrics.menuWidthMin }
    static var menuWidthMax: CGFloat { metrics.menuWidthMax }
    static var menuRowHeight: CGFloat { metrics.menuRowHeight }
    static var menuRadius: CGFloat { metrics.menuRadius }
    static var menuPadding: CGFloat { metrics.menuPadding }

    // Control panel
    static var panelWidthShare: CGFloat { 0.45 }
    static var panelWidthMin: CGFloat { metrics.pt(600) }
    static var panelWidthMax: CGFloat { metrics.pt(760) }
    static var panelRadius: CGFloat { metrics.panelRadius }
    static var panelPadding: CGFloat { metrics.panelPaddingMeasured }
    static var panelFixedWidth: CGFloat { metrics.panelWidth }
    static let gridColumns = 3
    static var gridButtonHeight: CGFloat { metrics.cellHeight }
    static var gridButtonWidth: CGFloat { metrics.cellWidth }
    static var gridSpacing: CGFloat { metrics.actionGap }
    static var cellRadius: CGFloat { metrics.cellRadius }
    static var padWidth: CGFloat { metrics.padWidth }
    static var padHeight: CGFloat { metrics.padHeight }

    /// SF Symbol with fallbacks: a symbol missing on the running OS would otherwise draw a blank button (#W333 ②).
    static func symbolImage(_ name: String, pointSize: CGFloat = 24, weight: UIImage.SymbolWeight = .semibold)
        -> UIImage? {
        let fallbacks: [String: [String]] = [
            "cursorarrow.click": ["cursorarrow", "hand.tap"],
            "square.grid.2x2": ["square.grid.2x2.fill"],
            "gearshape": ["gear"],
            "pencil": ["pencil.circle"],
            "backward.end.fill": ["backward.end", "backward.fill"],
            "chevron.left": ["chevron.left.circle", "chevron.backward"]
        ]
        let configuration = UIImage.SymbolConfiguration(pointSize: pt(pointSize), weight: weight)
        for candidate in [name] + (fallbacks[name] ?? []) {
            if let image = UIImage(systemName: candidate, withConfiguration: configuration) {
                return image
            }
        }
        return nil
    }

    // Type scale (design 22/18/17/15 -> 12.3/10.1/9.5/8.4 pt)
    static var panelTitleSize: CGFloat { metrics.panelTitleSize }
    static var menuTitleSize: CGFloat { metrics.menuTitleSize }
    static var buttonTitleSize: CGFloat { metrics.buttonTitleSize }
    static var sectionTitleSize: CGFloat { metrics.sectionTitleSize }

    // Behaviour
    /// 1.06 s, measured from the recording (#W358 6).
    static let longPressDelay: TimeInterval = ZControlMetrics.longPressDuration
    static let holdDragDelay: TimeInterval = 0.35
    static let scrollNotchPixels: CGFloat = 26
    static let dialogueBandShare: CGFloat = 0.22
    static var dialogueBandMax: CGFloat { pt(140) }

    // Guide window and its capsule (design: 620 x 500 and 58 x 96).
    static var guideWindowWidth: CGFloat { metrics.guideWidth }
    static var guideWindowHeight: CGFloat { metrics.guideHeight }
    static var guideWindowRadius: CGFloat { metrics.guideRadius }
    static var guideCapsuleWidth: CGFloat { metrics.capsuleWidth }
    static var guideCapsuleHeight: CGFloat { metrics.capsuleHeight }
    static var guideCapsuleRadius: CGFloat { metrics.capsuleRadius }
    static var guideHeaderHeight: CGFloat { metrics.guideHeader }

    /// The long-press menu of the side bar, and its floating-bar variant.
    static let sideMenu: [(id: String, symbol: String, title: String)] = [
        ("game-menu", "line.3.horizontal", "Game menu"),
        ("hide", "eye.slash", "Hide controls"),
        ("move-left", "arrow.left.to.line", "Move to left edge"),
        ("move-top", "arrow.up.to.line", "Move to top edge"),
        ("move-bottom", "arrow.down.to.line", "Move to bottom edge"),
        ("float", "arrow.up.and.down.and.arrow.left.and.right", "Switch to floating bar")
    ]
    /// The floating row, left to right (#W316): collapse, exit, fast-forward, right click, keyboard, settings, modifier.
    /// The floating row after the handle: seven buttons (the handle collapses the row itself).
    static let floatingRow = ZControlMetrics.floatingRow

    /// The docked expanded form, two columns, ZS icons from the one table (#W1165 1). The guide entry is the eighth and
    /// last button (2026-12-07): the column order is unchanged, it simply becomes the fourth row of the inner column.
    static let dockedLeft: [(id: String, symbol: String, title: String)] = [
        ("settings", ZControlMetrics.icons["settings"] ?? "slider.horizontal.3", "Control menu"),
        ("gamepad", ZControlMetrics.icons["gamepad"] ?? "gamecontroller", "Game settings"),
        ("modifier", ZControlMetrics.icons["modifier"] ?? "ladybug.fill", "Modifier"),
        ("guide", ZControlMetrics.icons["guide"] ?? "book.closed", "Guide")
    ]
    static let dockedRight: [(id: String, symbol: String, title: String)] = [
        ("exit", ZControlMetrics.icons["exit"] ?? "power", "Exit game"),
        ("session", ZControlMetrics.icons["session"] ?? "square.grid.2x2", "Open session log"),
        ("fast-forward", ZControlMetrics.icons["fast-forward"] ?? "backward.end.fill", "Keep fast-forward"),
        ("right-click", ZControlMetrics.icons["right-click"] ?? "cursorarrow.click", "Right click")
    ]

    static let floatingMenu: [(id: String, symbol: String, title: String)] = [
        ("game-menu", "line.3.horizontal", "Game menu"),
        ("hide", "eye.slash", "Hide controls"),
        ("dock", "sidebar.right", "Switch to side bar")
    ]
}

enum ZEdge: String {
    case left, right, top, bottom
}

/// Where the bar sits inside the safe area. The position is remembered for this session only (the form is not).
struct ZPlacement: Equatable {
    var edge: ZEdge
    var offset: CGFloat

    // ZS: default top 90 pt on 874 x 402 -> (90 - 2) / (402 - 64.3 - 4) = 0.264.
    static let initial = ZPlacement(edge: .right, offset: 0.2646)

    /// The nearest edge to a dragged bar, by the gap from its centre; a tie goes to the right edge.
    static func snap(centre: CGPoint, safe: CGRect) -> ZPlacement {
        let gaps: [(ZEdge, CGFloat)] = [
            (.right, safe.maxX - centre.x),
            (.left, centre.x - safe.minX),
            (.top, centre.y - safe.minY),
            (.bottom, safe.maxY - centre.y)
        ]
        let (edge, _) = gaps.min { $0.1 < $1.1 }!
        let offset: CGFloat = (edge == .left || edge == .right)
            ? (centre.y - safe.minY) / max(1, safe.height)
            : (centre.x - safe.minX) / max(1, safe.width)
        return ZPlacement(edge: edge, offset: min(1, max(0, offset)))
    }
}


/// How fast the pointer moves in mouse mode: three steps, saved across launches.
enum ZCursorSpeed: String, CaseIterable {
    case slow, normal, fast

    var scale: CGFloat {
        switch self {
        case .slow: return 0.6
        case .normal: return 1.0
        case .fast: return 1.6
        }
    }

    var title: String {
        switch self {
        case .slow: return HubLanguage.text("Slow")
        case .normal: return HubLanguage.text("Normal")
        case .fast: return HubLanguage.text("Fast")
        }
    }

    var next: ZCursorSpeed {
        switch self {
        case .slow: return .normal
        case .normal: return .fast
        case .fast: return .slow
        }
    }
}

enum ZForm: String {
    case sideBar = "sidebar"
    case floating = "floating"
}

// MARK: - The key table (data: a new key is one line)

enum ZPadPage {
    case keys, text
}

enum ZInput {
    case key(Int32)
    case shifted(Int32)
    case mouse(Int32)
    case wheel(Int32)
}

struct ZKeySpec {
    let id: String
    let title: String
    let input: ZInput
    let hold: Bool
    let page: ZPadPage
}

enum ZKeys {
    static let all: [ZKeySpec] = [
        ZKeySpec(id: "esc", title: "ESC", input: .key(27), hold: false, page: .keys),
        ZKeySpec(id: "ctrl", title: "Ctrl", input: .key(17), hold: true, page: .keys),
        ZKeySpec(id: "enter", title: "Enter", input: .key(13), hold: false, page: .keys),
        ZKeySpec(id: "space", title: "Space", input: .key(32), hold: false, page: .keys),
        ZKeySpec(id: "tab", title: "Tab", input: .key(9), hold: false, page: .keys),
        ZKeySpec(id: "up", title: "↑", input: .key(38), hold: true, page: .keys),
        ZKeySpec(id: "down", title: "↓", input: .key(40), hold: true, page: .keys),
        ZKeySpec(id: "left", title: "←", input: .key(37), hold: true, page: .keys),
        ZKeySpec(id: "right", title: "→", input: .key(39), hold: true, page: .keys),
        ZKeySpec(id: "page-up", title: "PgUp", input: .key(33), hold: false, page: .keys),
        ZKeySpec(id: "page-down", title: "PgDn", input: .key(34), hold: false, page: .keys),
        ZKeySpec(id: "f1", title: "F1", input: .key(112), hold: false, page: .keys),
        ZKeySpec(id: "f2", title: "F2", input: .key(113), hold: false, page: .keys),
        ZKeySpec(id: "f3", title: "F3", input: .key(114), hold: false, page: .keys),
        ZKeySpec(id: "f4", title: "F4", input: .key(115), hold: false, page: .keys),
        ZKeySpec(id: "f5", title: "F5", input: .key(116), hold: false, page: .keys),
        ZKeySpec(id: "f6", title: "F6", input: .key(117), hold: false, page: .keys),
        ZKeySpec(id: "f7", title: "F7", input: .key(118), hold: false, page: .keys),
        ZKeySpec(id: "f8", title: "F8", input: .key(119), hold: false, page: .keys),
        ZKeySpec(id: "f9", title: "F9", input: .key(120), hold: false, page: .keys),
        ZKeySpec(id: "f10", title: "F10", input: .key(121), hold: false, page: .keys),
        ZKeySpec(id: "f11", title: "F11", input: .key(122), hold: false, page: .keys),
        ZKeySpec(id: "f12", title: "F12", input: .key(123), hold: false, page: .keys),

        ZKeySpec(id: "a", title: "a", input: .key(65), hold: false, page: .text),
        ZKeySpec(id: "b", title: "b", input: .key(66), hold: false, page: .text),
        ZKeySpec(id: "c", title: "c", input: .key(67), hold: false, page: .text),
        ZKeySpec(id: "d", title: "d", input: .key(68), hold: false, page: .text),
        ZKeySpec(id: "e", title: "e", input: .key(69), hold: false, page: .text),
        ZKeySpec(id: "f", title: "f", input: .key(70), hold: false, page: .text),
        ZKeySpec(id: "g", title: "g", input: .key(71), hold: false, page: .text),
        ZKeySpec(id: "h", title: "h", input: .key(72), hold: false, page: .text),
        ZKeySpec(id: "i", title: "i", input: .key(73), hold: false, page: .text),
        ZKeySpec(id: "j", title: "j", input: .key(74), hold: false, page: .text),
        ZKeySpec(id: "k", title: "k", input: .key(75), hold: false, page: .text),
        ZKeySpec(id: "l", title: "l", input: .key(76), hold: false, page: .text),
        ZKeySpec(id: "m", title: "m", input: .key(77), hold: false, page: .text),
        ZKeySpec(id: "n", title: "n", input: .key(78), hold: false, page: .text),
        ZKeySpec(id: "o", title: "o", input: .key(79), hold: false, page: .text),
        ZKeySpec(id: "p", title: "p", input: .key(80), hold: false, page: .text),
        ZKeySpec(id: "q", title: "q", input: .key(81), hold: false, page: .text),
        ZKeySpec(id: "r", title: "r", input: .key(82), hold: false, page: .text),
        ZKeySpec(id: "s", title: "s", input: .key(83), hold: false, page: .text),
        ZKeySpec(id: "t", title: "t", input: .key(84), hold: false, page: .text),
        ZKeySpec(id: "u", title: "u", input: .key(85), hold: false, page: .text),
        ZKeySpec(id: "v", title: "v", input: .key(86), hold: false, page: .text),
        ZKeySpec(id: "w", title: "w", input: .key(87), hold: false, page: .text),
        ZKeySpec(id: "x", title: "x", input: .key(88), hold: false, page: .text),
        ZKeySpec(id: "y", title: "y", input: .key(89), hold: false, page: .text),
        ZKeySpec(id: "z", title: "z", input: .key(90), hold: false, page: .text),
        ZKeySpec(id: "0", title: "0", input: .key(48), hold: false, page: .text),
        ZKeySpec(id: "1", title: "1", input: .key(49), hold: false, page: .text),
        ZKeySpec(id: "2", title: "2", input: .key(50), hold: false, page: .text),
        ZKeySpec(id: "3", title: "3", input: .key(51), hold: false, page: .text),
        ZKeySpec(id: "4", title: "4", input: .key(52), hold: false, page: .text),
        ZKeySpec(id: "5", title: "5", input: .key(53), hold: false, page: .text),
        ZKeySpec(id: "6", title: "6", input: .key(54), hold: false, page: .text),
        ZKeySpec(id: "7", title: "7", input: .key(55), hold: false, page: .text),
        ZKeySpec(id: "8", title: "8", input: .key(56), hold: false, page: .text),
        ZKeySpec(id: "9", title: "9", input: .key(57), hold: false, page: .text),
        ZKeySpec(id: "period", title: ".", input: .key(190), hold: false, page: .text),
        ZKeySpec(id: "minus", title: "-", input: .key(189), hold: false, page: .text),
        ZKeySpec(id: "underscore", title: "_", input: .shifted(189), hold: false, page: .text),
        ZKeySpec(id: "at", title: "@", input: .shifted(50), hold: false, page: .text),
        ZKeySpec(id: "backspace", title: "⌫", input: .key(8), hold: false, page: .text),
        ZKeySpec(id: "text-enter", title: "Return", input: .key(13), hold: false, page: .text),
        ZKeySpec(id: "text-space", title: "Space", input: .key(32), hold: false, page: .text)
    ]

    static func page(_ page: ZPadPage) -> [ZKeySpec] { all.filter { $0.page == page } }
    static func find(_ id: String) -> ZKeySpec? { all.first { $0.id == id } }
}

/// The mouse mode surface. It handles touches itself instead of relying on recognisers: a tap recogniser here shared a
/// view with the drag and long-press recognisers, and whichever began first could cancel the others, which is why a
/// single click never reached the engine (#W1161 1). Every click is logged with its down/up timing, travel and tap count.
final class ZMouseSurface: UIView {
    var onClick: ((CGPoint, Double, CGFloat, Int) -> Void)?
    var onRightClick: ((CGPoint) -> Void)?
    /// A finger went down. It must NOT move the cursor: the caller only takes note of where the deltas start from, so a
    /// press never jumps the pointer (2026-12-07).
    var onTouchDown: ((CGPoint) -> Void)?
    var onMove: ((CGPoint) -> Void)?
    /// Signed wheel steps from a two-finger drag (+1 up, -1 down).
    var onScroll: ((Int) -> Void)?

    private var started: TimeInterval = 0
    private var startPoint: CGPoint = .zero
    private var lastPoint: CGPoint = .zero
    private var travel: CGFloat = 0
    private var tapCount = 0
    private var moved = false
    private var twoFinger = false
    private var lastScrollY: CGFloat = 0

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let all = event?.allTouches ?? touches
        guard let touch = touches.first else { return }
        if all.count >= 2 {
            twoFinger = true
            return
        }
        started = touch.timestamp
        startPoint = touch.location(in: self)
        lastPoint = startPoint
        lastScrollY = startPoint.y
        travel = 0
        moved = false
        tapCount = touch.tapCount
        // Only records where the deltas start: pressing must not move the pointer (the old onMove here made the cursor
        // jump to the finger on touch-down).
        onTouchDown?(startPoint)
        NSLog("[ZControl] mouse down t=%.3f tap=%d", started, tapCount)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let point = touch.location(in: self)
        if twoFinger {
            // Two-finger drag = wheel: every 12 pt turns one notch.
            let delta = point.y - lastScrollY
            if abs(delta) >= 12 {
                onScroll?(delta > 0 ? -1 : 1)
                lastScrollY = point.y
            }
            return
        }
        travel = max(travel, hypot(point.x - startPoint.x, point.y - startPoint.y))
        if travel > 2 { moved = true }
        lastPoint = point
        // A tap must not move the pointer: ignore the sub-2 pt jitter a real finger always has, with the same threshold
        // that decides whether this touch is a drag at all. The deltas still start from the touch-down point.
        if travel > 2 { onMove?(point) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        defer { twoFinger = false }
        guard let touch = touches.first else { return }
        if twoFinger {
            // Two-finger tap = right click at the pointer; the surface says nothing more, the overlay logs the coordinates.
            onRightClick?(touch.location(in: self))
            return
        }
        let point = touch.location(in: self)
        let duration = touch.timestamp - started
        if moved {
            // Moving the cursor and lifting must never click: the user has to tap again for that (2026-12-07, and the
            // hold-drag gesture that used to cover this case is gone).
            NSLog("[ZControl] mouse move end travel=%.1fpt dt=%.0fms", travel, duration * 1000)
            return
        }
        // A still touch: the overlay turns this into one click at the pointer and logs it.
        onClick?(point, duration, travel, tapCount)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        twoFinger = false
        NSLog("[ZControl] mouse cancelled travel=%.1fpt", travel)
    }
}

/// Character → virtual key code, for the text the system keyboard commits (#W486 1c).
enum ZKeyMap {
    static func virtualKey(for scalar: Unicode.Scalar) -> Int32? {
        switch scalar {
        case "a"..."z": return 65 + Int32(scalar.value - Unicode.Scalar("a").value)
        case "A"..."Z": return 65 + Int32(scalar.value - Unicode.Scalar("A").value)
        case "0"..."9": return 48 + Int32(scalar.value - Unicode.Scalar("0").value)
        case " ": return 32
        case ".": return 190
        case ",": return 188
        case "-": return 189
        case "=": return 187
        case "/": return 191
        case ";": return 186
        case "'": return 222
        case "[": return 219
        case "]": return 221
        case "\\": return 220
        case "`": return 192
        default: return nil
        }
    }
}

/// Haptics behind a protocol so the acceptance can inject a spy and count calls (#W486 2d).
protocol ZHaptics {
    func prepare()
    func tap()
}

final class ZSystemHaptics: ZHaptics {
    private let generator = UIImpactFeedbackGenerator(style: .light)
    func prepare() { generator.prepare() }
    func tap() { generator.impactOccurred() }
}

/// Counts calls instead of buzzing: used by the self-test and the acceptance.
final class ZHapticsSpy: ZHaptics {
    private(set) var taps = 0
    func prepare() {}
    func tap() { taps += 1 }
}

/// A button whose touch target can be larger than its frame (the row buttons are 40.2 pt, the target is 44), with the
/// pressed look the review asked for: a brighter glass and a slight scale, 0.1 s, for both a tap and a hold.
final class ZHitButton: UIButton {
    var hitInset: CGFloat = 0
    /// The semantic action ("collapse", "exit", …). Kept apart from accessibilityIdentifier, which the tests own.
    var actionID: String = ""
    private let highlight = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isExclusiveTouch = true
        // No brightness feedback any more (measured 47.9 -> 48.0); the view stays for layout compatibility only.
        highlight.backgroundColor = .clear
        highlight.alpha = 0
        highlight.isUserInteractionEnabled = false
        highlight.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(highlight)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(onHoldFeedback(_:)))
        hold.minimumPressDuration = 0.4
        hold.cancelsTouchesInView = false
        addGestureRecognizer(hold)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        highlight.frame = bounds
        highlight.layer.cornerRadius = layer.cornerRadius
        highlight.layer.masksToBounds = true
        if image(for: .normal) == nil && (title(for: .normal) ?? "").isEmpty {
            setTitle("●", for: .normal)
            setTitleColor(.white, for: .normal)
            titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        }
    }

    override var isHighlighted: Bool {
        didSet { setPressed(isHighlighted) }
    }

    @objc private func onHoldFeedback(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began: setPressed(true)
        case .ended, .cancelled, .failed: setPressed(isHighlighted)
        default: break
        }
    }

    /// Injected by the overlay; the spy makes the acceptance able to count taps.
    static var haptics: ZHaptics = ZSystemHaptics()
    /// How many taps the current haptics object has produced (0 unless a spy is installed).
    static var hapticsCount: Int { (haptics as? ZHapticsSpy)?.taps ?? 0 }

    private func setPressed(_ pressed: Bool) {
        if pressed {
            ZHitButton.haptics.prepare()
            ZHitButton.haptics.tap()
        }
        // Measured: 0.923 scale reached within a frame, and the brightness does not change at all.
        UIView.animate(withDuration: ZControlMetrics.pressDuration, delay: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
            self.transform = pressed ? CGAffineTransform(scaleX: 0.923, y: 0.923) : .identity
            self.alpha = pressed ? 0.80 : 1.0
        }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard hitInset > 0 else { return super.point(inside: point, with: event) }
        return bounds.insetBy(dx: -hitInset, dy: -hitInset).contains(point)
    }
}

enum ZGlass {
    /// The bar is light glass, the panel and the menu dark glass: both are `UIVisualEffect`, never a flat imitation.
    /// iOS 26's Liquid Glass when the system has it, the ultra thin dark material otherwise (#W338 6). Resolved through
    /// the class name so the build does not depend on the newer SDK symbol.
    static func systemGlass(style: UIBlurEffect.Style) -> UIVisualEffect {
        if #available(iOS 26.0, *) {
            // UIGlassEffect's public initialiser is initWithStyle:, and an object created with the wrong one may be
            // invalid — check the selector instead of guessing.
            // `initWithStyle:` is an *instance* method, so the class has to be asked with instancesRespond(to:);
            // asking the class object with responds(to:) is always false and the glass would never be used.
            let initialiser = NSSelectorFromString("initWithStyle:")
            if let glassClass = NSClassFromString("UIGlassEffect") as? NSObject.Type,
               glassClass.instancesRespond(to: initialiser),
               let instance = (glassClass as AnyObject).perform(NSSelectorFromString("alloc"))?
                   .takeUnretainedValue() as AnyObject?,
               let effect = instance.perform(initialiser, with: 0)?.takeUnretainedValue() as? UIVisualEffect {
                NSLog("[ZControl] glass=UIGlassEffect")
                return effect
            }
            NSLog("[ZControl] glass=UIBlurEffect (UIGlassEffect unavailable)")
        }
        return UIBlurEffect(style: style)
    }

    static func make(style: UIBlurEffect.Style, tint: UIColor) -> UIVisualEffectView {
        let glass = UIVisualEffectView(effect: systemGlass(style: style))
        glass.translatesAutoresizingMaskIntoConstraints = true
        glass.layer.masksToBounds = true
        let fillView = UIView()
        fillView.backgroundColor = tint
        fillView.isUserInteractionEnabled = false
        fillView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        glass.contentView.addSubview(fillView)
        return glass
    }

    /// ZS material: a light, strongly blurred glass with dark ink on it (#W514). The sampled card colour (230,125,120)
    /// is the warm scene showing through a low-opacity light base, not a white fill.
    static let barTint = UIColor(white: 0.38, alpha: 0.55)      // renders ≈ 38% grey over a dark scene, as sampled
    /// The guide capsule and its menu stay on the denser glass: they are small and read against a dark picture.
    static let capsuleTint = UIColor(white: 1, alpha: ZControlMetrics.capsuleOpacity)
    /// Panels, menus and sheets: one light set — a light base at low opacity so the scene shows through. The user fixed
    /// this on 2026-12-07 (light glass white α0.30 + dark ink), priority over the ZS recording's dark cards; the panel,
    /// the long-press menu and the sheet cards all read this one value, and they must not drift apart.
    static let lightPanelTint = UIColor(white: 1, alpha: 0.30)
    /// Text and glyphs on the light glass.
    static let ink = UIColor(white: 0.10, alpha: 1)
    static let inkSecondary = UIColor(white: 0.30, alpha: 1)
    /// Section captions on the light panel: ink at 62 %, the light-glass counterpart of the old white 62 %.
    static let inkCaption = UIColor(white: 0.10, alpha: 0.62)
    /// A row wash on the light glass. It used to be white 22 %, which is invisible on a light base. 6 % black was still
    /// too faint on a dark scene (a 0.026 sRGB step at panel 0.44), so it is 10 %: the step is 0.044 there and the row's
    /// ink keeps ~3.0:1, while the rows still read as a wash rather than as solid buttons (2026-12-07).
    static let rowTint = UIColor(white: 0, alpha: 0.10)
    /// Cool white edge on the light glass; a soft shadow instead of a dark one.
    static let border = UIColor(white: 1.0, alpha: 0.55)

    static func frame(_ view: UIView, radius: CGFloat, border: Bool = true) {
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        if border {
            view.layer.borderWidth = 1 / UIScreen.main.scale
            view.layer.borderColor = border ? ZGlass.border.cgColor : UIColor.clear.cgColor
        }
    }
}

private struct ZGamepadSheet: View {
    let gameID: String
    let onSave: () -> Void

    var body: some View {
        // The page card supplies the glass; the settings page draws the panel's own rows (user, 2026-12-07).
        GamepadSettingsView(gameID: gameID, onSave: onSave)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// GlassBackground was removed: the page card supplies the only glass behind SwiftUI content (#W1016).

// MARK: - Panel-styled rows for the secondary pages (user, 2026-12-07)

/// The control panel's look as SwiftUI values: `rowTint` rows on the light glass, ink text, ink captions, 16 pt corners
/// and the panel's own font sizes. The secondary pages used a system Form; they are the same control layer now.
enum ZPanelKit {
    static let ink = Color(ZGlass.ink)
    static let inkSecondary = Color(ZGlass.inkSecondary)
    static let inkCaption = Color(ZGlass.inkCaption)
    static let rowFill = Color(ZGlass.rowTint)
    /// A field fill inside a row: white at 35 %, the counterpart of the palette's `white 55 % × 22 %` cells on a light base.
    static let fieldFill = Color.white.opacity(0.35)
    /// The panel's visible row radius and row height, taken from its own constants (8.4 / 42.0): the palette's
    /// `config` corner of 16 is clipped away by the layer mask, so the visible radius is `cellRadius`.
    static let corner: CGFloat = ZControlSpec.cellRadius
    static let rowMinHeight: CGFloat = ZControlSpec.metrics.actionButtonHeight
    static let padding: CGFloat = 10
    static let rowFont = Font.system(size: ZControlSpec.buttonTitleSize, weight: .medium)
    static let captionFont = Font.system(size: ZControlSpec.metrics.panelSectionFont, weight: .semibold)
    static let valueFont = Font.system(size: ZControlSpec.buttonTitleSize, weight: .regular)
}

/// The scrolling page inside a card: the palette's padding and row spacing.
struct ZPanelPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(.horizontal, ZControlSpec.metrics.panelPaddingMeasured)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(ZPanelKit.ink)
        .foregroundColor(ZPanelKit.ink)
    }
}

struct ZPanelSection<Content: View>: View {
    let title: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        // The palette spaces a caption from its rows by 14 and the rows from each other by 8.
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                Text(title).font(ZPanelKit.captionFont).foregroundColor(ZPanelKit.inkCaption)
            }
            VStack(alignment: .leading, spacing: 8) { content }
        }
    }
}

/// One row: label on the left, control on the right, on the panel's `rowTint` wash.
struct ZPanelRow<Trailing: View>: View {
    let label: LocalizedStringKey
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 5)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// A full-width action row, the same shape as a panel button.
struct ZPanelButtonRow: View {
    let title: LocalizedStringKey
    var destructive = false
    var identifier: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(ZPanelKit.rowFont)
                .foregroundColor(destructive ? Color(red: 0.65, green: 0.13, blue: 0.13) : ZPanelKit.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ZPanelKit.padding)
                .padding(.vertical, 8)
                .frame(minHeight: ZPanelKit.rowMinHeight)
                .background(ZPanelKit.rowFill)
                .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

/// New in the panel's language: a slider row (the palette has no slider) with the value on the right.
struct ZPanelSliderRow: View {
    let label: LocalizedStringKey
    let value: String
    @Binding var amount: Double
    let range: ClosedRange<Double>
    var step: Double?

    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
                Spacer()
                Text(value).font(ZPanelKit.valueFont).foregroundColor(ZPanelKit.inkSecondary)
            }
            if let step {
                Slider(value: $amount, in: range, step: step)
            } else {
                Slider(value: $amount, in: range)
            }
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 6)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// New in the panel's language: a switch row.
struct ZPanelToggleRow: View {
    let label: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Spacer()
            Toggle("", isOn: $isOn).labelsHidden().tint(ZPanelKit.ink)
        }
        .padding(.horizontal, ZPanelKit.padding)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// New in the panel's language: a choice row, with the current value on the right and a menu behind it.
struct ZPanelMenuRow: View {
    let label: LocalizedStringKey
    let selectionTitle: String
    let items: [(id: Int, title: String)]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Spacer(minLength: 8)
            Menu {
                ForEach(items.indices, id: \.self) { index in
                    Button(items[index].title) { selection = items[index].id }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectionTitle).font(ZPanelKit.valueFont).foregroundColor(ZPanelKit.inkSecondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(ZPanelKit.inkSecondary)
                }
            }
        }
        .padding(.horizontal, ZPanelKit.padding)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// New in the panel's language: a text entry row.
struct ZPanelTextFieldRow: View {
    let label: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(ZPanelKit.captionFont).foregroundColor(ZPanelKit.inkCaption)
            TextField(placeholder, text: $text)
                .font(ZPanelKit.valueFont)
                .foregroundColor(ZPanelKit.ink)
                .keyboardType(keyboard)
                .autocapitalization(.none)
                .textFieldStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(ZPanelKit.fieldFill)
                .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 8)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// New in the panel's language: an integer stepper row.
struct ZPanelStepperRow: View {
    let label: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack {
            Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Spacer()
            Stepper("", value: $value, in: range).labelsHidden().tint(ZPanelKit.ink)
        }
        .padding(.horizontal, ZPanelKit.padding)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// A small capsule action inside a row (the panel's buttons, at row scale).
struct ZPanelChip: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(ZPanelKit.valueFont)
                .foregroundColor(ZPanelKit.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(ZPanelKit.fieldFill)
                .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// A row whose value line is followed by its action chips: presets and character stats use this shape.
struct ZPanelValueRow<Actions: View>: View {
    let title: String
    let detail: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Text(detail).font(ZPanelKit.valueFont.monospaced()).foregroundColor(ZPanelKit.inkSecondary)
            actions
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 8)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// A choice row over any Hashable value: the panel's picker, as a menu with the current value on the right.
struct ZPanelChoiceRow<Value: Hashable>: View {
    let label: LocalizedStringKey
    let selectionTitle: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            Spacer(minLength: 8)
            Menu {
                ForEach(options.indices, id: \.self) { index in
                    Button(options[index].title) { selection = options[index].value }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectionTitle).font(ZPanelKit.valueFont).foregroundColor(ZPanelKit.inkSecondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(ZPanelKit.inkSecondary)
                }
            }
        }
        .padding(.horizontal, ZPanelKit.padding)
        .frame(minHeight: ZPanelKit.rowMinHeight)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// A caption with a row of action chips under it (layout presets use this shape).
struct ZPanelChipsRow<Actions: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(ZPanelKit.rowFont).foregroundColor(ZPanelKit.ink)
            actions
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 8)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

/// The one control the panel does not have: the drag-editable key layout. It keeps its own interaction and only gets the
/// panel's frame around it, so it does not look foreign inside the card.
struct ZPanelCanvasRow<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(ZPanelKit.captionFont).foregroundColor(ZPanelKit.inkCaption)
            content
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous)
                    .stroke(ZPanelKit.inkCaption.opacity(0.45), lineWidth: 1))
        }
        .padding(.horizontal, ZPanelKit.padding)
        .padding(.vertical, 8)
        .background(ZPanelKit.rowFill)
        .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
    }
}

// MARK: - The overlay

/// The ZScripter-style control layer (#W266): a thin glass bar on an edge; tapping it opens two columns of round buttons,
/// holding it opens a six-item menu; the "control menu" opens a panel with the keyboard, the direction pad, game actions,
/// a key block and the tools (screenshot, modifier, return to title, mouse mode). Everything is drawn from
/// `ZControlSpec`, and every press goes through the existing `ome_input_*` calls.
/// The accessibility identifiers the acceptance tests drive. Kept in one table so they are assigned from a single place
/// (a literal inlined in a setup method kept disappearing from the release binary, #W398 3).
enum ZProbeID {
    static let probe = "zcontrol.probe"
    static let panel = "zcontrol.panel"
    static let bar = "zcontrol.bar"
    static let barVisual = "zcontrol.bar.visual"
    static let buttons = "zcontrol.button."
    static let mockGame = "zcontrol.mockgame"
    static let overlay = "zcontrol.overlay"
    static let all = [probe, panel, bar, barVisual, buttons, mockGame, overlay]
}

final class ZControlOverlay: UIView, UIGestureRecognizerDelegate, UITextFieldDelegate {
    /// `-ZControlTouchTrace 1` on the command line turns touch logging on, so a device log can prove where a tap went.
    private static let touchTrace = ProcessInfo.processInfo.arguments.contains("-ZControlTouchTrace")
    /// Taps that fell outside every overlay and were handed to the game (used by the self-test).
    private(set) var passthroughTaps = 0
    /// Taps that reached the mock game in self-test mode.
    private(set) var mockTaps = 0
    /// One 1x1 accessibility element whose value is the state of the control layer as JSON (#W386).
    private let probe = UIView()
    /// The system keyboard is driven by a real (invisible) text field, exactly like ZScripter (#W486 1).
    private let keyboardField = UITextField()
    /// How far the keyboard pushes the control layer up.
    private var keyboardOverlap: CGFloat = 0
    private var keyboardToolbar: UIInputView?
    private var keyboardToolbarStack: UIStackView?
    private var functionRow = false
    private weak var host: UIViewController?
    private weak var runtime: RuntimeGamepad?
    private let game: InstalledGame
    private let defaults = UserDefaults.standard

    // Bar (side bar or floating icon)
    private let bar = ZGlass.make(style: .systemUltraThinMaterialLight, tint: ZGlass.barTint)
    private let barHit = UIView()
    private let chevron = UILabel()
    /// The floating icon's glyph: the gamepad when collapsed, the chevron on a handle.
    private let barIcon = UIImageView()
    private var form: ZForm
    private var placement = ZPlacement.initial
    private var expanded = false
    private var dragOrigin: CGPoint = .zero
    private var floatingOrigin: CGPoint = .zero

    // The two columns of round buttons and the floating row
    private let sideRow = UIStackView()
    private let leftColumn = UIStackView()
    private let rightColumn = UIStackView()
    private var sideButtons: [UIButton] = []

    // Long-press menu
    private let menu = ZGlass.make(style: .systemUltraThinMaterialLight, tint: ZGlass.lightPanelTint)
    private let menuStack = UIStackView()
    /// The form the menu rows were built for, and the height their first layout measured: both let a long press re-place
    /// an already-built menu instead of rebuilding six buttons inside the frame that opens it (2026-12-07).
    private var menuRowsForm: ZForm?
    private var cachedMenuHeight: CGFloat?

    // Control panel
    private let panel = ZGlass.make(style: .systemUltraThinMaterialLight, tint: ZGlass.lightPanelTint)
    private let panelScroll = UIScrollView()
    private let panelStack = UIStackView()
    private let panelTitle = UILabel()

    // Character keyboard

    // Mouse layer
    private let mouseLayer = ZMouseSurface()
    private let cursor = UIView()
    private var cursorPoint = CGPoint(x: 0.5, y: 0.5)
    private var mouseMode = false
    private var guide: ZGuideView?
    private var speed = ZCursorSpeed(
        rawValue: UserDefaults.standard.string(forKey: "zcontrol.speed") ?? "") ?? .normal

    // Gesture state
    private var dragMoved = false
    private var dragStartPoint: CGPoint = .zero
    private var snapLink: CADisplayLink?
    private var snapTarget: CGRect = .zero
    private var snapAccumulator: TimeInterval = 0
    /// The bar fades to its idle opacity after a pause and comes back on any touch (#W658 3).
    private var idleTimer: Timer?
    /// `-ZPerfTrace 1` turns on the frame sampler and the per-tick drag trace (#W1164 1).
    static var perfTrace = ProcessInfo.processInfo.arguments.contains("-ZPerfTrace")
    /// Frame intervals of the last three seconds, in milliseconds.
    private var frameSamples: [Double] = []
    private var frameLink: CADisplayLink?
    private var lastFrameTimestamp: CFTimeInterval = 0
    /// The last measured numbers, published through the probe.
    private var frameMaxMs: Double = 0
    private var frameP1LowMs: Double = 0
    /// Tap-to-first-frame of the most recent sheet, published through the probe (#W1164 2).
    /// The tap that started the current column expansion, and the app-side milliseconds from that tap to publishing
    /// `expanded` in the probe (see `onBarTap`). Acceptance reads this instead of polling over accessibility.
    private var expandTapTime: CFTimeInterval = 0
    private var expandMs: Double = 0

    /// Worst |view delta - finger delta| seen during the current drag, in points (#W1101 2).
    private var dragFollowError: CGFloat = 0
    private var dragLink: CADisplayLink?
    /// Last finger position, for relative mouse movement (#W1173 4).
    private var lastMousePoint: CGPoint = .zero
    /// True between touch-down and release; layout passes are ignored while it is set.
    private var dragging = false
    private var dragTargetOrigin: CGPoint?
    private var dragTickTimestamp: CFTimeInterval = 0
    /// The moment the current press began; only used to measure the gap to the first display-link tick (a -ZPerfTrace line).
    private var pressT0: CFTimeInterval = 0
    private var dragFrameIntervals: [CFTimeInterval] = []
    /// When the drag recogniser last delivered a sample; only used for the -ZPerfTrace sample-interval line.
    private var lastTouchSampleTime: CFTimeInterval = 0
    private var lastDragPoint: CGPoint = .zero
    private var snapStartDistance: CGFloat = 0
    /// Whether the docked layout was a single horizontal row last time (buttons are rebuilt when it changes).
    private var lastHorizontalClass = false
    /// The bar's blur, stashed while dragging so the capsule can move as a flat tint.
    private var dragEffect: UIVisualEffect?
    private var holdTimer: Timer?
    private var menuOpenedByLongPress = false
    private var twoFingerMoved = false
    private var twoFingerAnchor: CGPoint = .zero
    private var wheelAccumulator: CGFloat = 0

    private var controlsHidden = false
    private var restoreSwipe: UISwipeGestureRecognizer?

    private var formKey: String { "zcontrol.form" }
    private var mouseKey: String { "zcontrol.mouse.\(game.id)" }

    init(host: UIViewController, game: InstalledGame, runtime: RuntimeGamepad?) {
        self.host = host
        self.game = game
        self.runtime = runtime
        form = ZForm(rawValue: UserDefaults.standard.string(forKey: "zcontrol.form") ?? "") ?? .sideBar
        super.init(frame: host.view.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        // A real game restores the mouse mode its player left on. The self-test must not: its mock game keeps one
        // fixed id across every launch of one acceptance run, so a case that turned mouse mode on left a full-screen
        // mouse layer behind and the next case's blank tap became a synthesised click instead of reaching the game
        // (#passthrough 0->0). The state is still written, it is only never restored under -ZControlSelfTest.
        let selfTesting = ProcessInfo.processInfo.arguments.contains("-ZControlSelfTest")
        let storedMouseMode = UserDefaults.standard.bool(forKey: mouseKey)
        mouseMode = !selfTesting && storedMouseMode
        // The acceptance greps this line to tell "the state was clean" from "the state was polluted and is now ignored".
        NSLog("[ZControl] mouse mode restore=%@ selftest=%@ stored=%@",
              mouseMode ? "on" : "off", selfTesting ? "yes" : "no", storedMouseMode ? "on" : "off")
        ZControlSpec.scale = ZControlMetrics.scale(forScreenWidth:
            host.view.window?.bounds.width ?? UIScreen.main.bounds.width)
        // Nothing is built here: the first landscape layout builds the chrome exactly once (see rebuildChrome).
        NotificationCenter.default.addObserver(self, selector: #selector(releaseAllInputs),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private var safeBounds: CGRect { bounds.inset(by: safeAreaInsets) }

    /// The screen's safe area in this view's coordinates: with letterboxing the game view is smaller than the screen,
    /// and the bar has to dock to the screen edge, not to the picture's edge.
    private var screenSafeBounds: CGRect {
        guard let window else { return safeBounds }
        return window.convert(window.bounds, to: self).inset(by: window.safeAreaInsets)
    }

    /// The design-to-points factor for this screen (the prototype is 1565 pt wide).
    /// The chrome is rebuilt whenever the screen's scale changes (first layout, rotation, split view): every sized
    /// constraint is created from the *current* scale instead of the init-time default of 1.
    private var chromeScale: CGFloat = 0
    private var chromeBuilt = false

    /// Physical screen edges in this view's coordinates: the bar and the panel dock to these, not to the safe area.
    private var physicalBounds: CGRect {
        guard let window else { return bounds }
        return window.convert(window.bounds, to: self)
    }

    private var designScale: CGFloat {
        let width = window?.bounds.width ?? UIScreen.main.bounds.width
        return width > 1 ? width / 1565 : 0.5585
    }

    // MARK: - Bar

    private func buildBar() {
        bar.isUserInteractionEnabled = true
        bar.contentView.addSubview(chevron)
        chevron.text = "›"
        chevron.textColor = ZGlass.ink
        chevron.font = .systemFont(ofSize: ZControlSpec.pt(22), weight: .semibold)
        chevron.textAlignment = .center
        chevron.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            chevron.centerXAnchor.constraint(equalTo: bar.contentView.centerXAnchor),
            chevron.centerYAnchor.constraint(equalTo: bar.contentView.centerYAnchor)
        ])
        barIcon.contentMode = .scaleAspectFit
        barIcon.isHidden = true
        barIcon.translatesAutoresizingMaskIntoConstraints = false
        bar.contentView.addSubview(barIcon)
        NSLayoutConstraint.activate([
            barIcon.centerXAnchor.constraint(equalTo: bar.contentView.centerXAnchor),
            barIcon.centerYAnchor.constraint(equalTo: bar.contentView.centerYAnchor),
            barIcon.widthAnchor.constraint(equalToConstant: 24),
            barIcon.heightAnchor.constraint(equalToConstant: 24)
        ])

        // One drag recogniser that begins at touch-down (a zero-duration long press, because UIPan waits ~10 pt before
        // it starts) plus the 1.06 s long press for the menu; a release without movement is the tap.
        // A UIPanGestureRecognizer does not begin until the finger has travelled ~10 pt, which is exactly the "it sticks
        // and then jumps" the user keeps reporting. A zero-duration long press begins on touch-down, so the bar can
        // follow the finger from the first pixel; a release without movement is treated as the tap.
        let drag = UILongPressGestureRecognizer(target: self, action: #selector(onBarDrag(_:)))
        // The drag start threshold cannot be measured from iOS recordings (they do not draw touch points); the value
        // stays as it is (#W516 4).
        drag.minimumPressDuration = 0
        drag.allowableMovement = .greatestFiniteMagnitude
        drag.cancelsTouchesInView = false
        // No second recogniser: two long presses on the same view could cancel each other, which is why "hold then
        // drag" did nothing while a plain tap worked. One recogniser times the hold itself.
        holdTimer = nil
        // A 5 pt hairline cannot be hit. The gestures live on the overlay itself (not on a subview that could be covered
        // or missed by a stale frame) and a delegate narrows them to the 44 pt band. This is the fix for "the bar never
        // reacts at all".
        if probe.superview == nil {
            probe.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            probe.isAccessibilityElement = true
            probe.accessibilityIdentifier = "zcontrol.probe"
            probe.accessibilityLabel = "probe"
            addSubview(probe)
        }
        bar.isUserInteractionEnabled = false
        drag.delegate = self
        addGestureRecognizer(drag)
        addSubview(barHit)
        addSubview(bar)
    }

    /// The two columns of round buttons (side bar) or the row (floating bar).
    private func buildSideRow() {
        for stack in [sideRow, leftColumn, rightColumn] {
            stack.spacing = ZControlSpec.roundSpacing
            stack.alignment = .center
            stack.isUserInteractionEnabled = true
            stack.isHidden = true
            addSubview(stack)
        }
        sideRow.axis = .horizontal
        leftColumn.axis = .vertical
        rightColumn.axis = .vertical
        rebuildSideButtons()
    }

    /// A blank button is a bug, not a theme: assert every symbol of every row resolves on this OS.
    private func assertRowSymbols() {
        #if DEBUG
        for spec in ZControlSpec.floatingRow + ZControlSpec.sideMenu
            + ZControlSpec.floatingMenu {
            assert(ZControlSpec.symbolImage(spec.symbol) != nil, "missing SF Symbol: \(spec.symbol)")
        }
        #endif
    }

    private func rebuildSideButtons() {
        assertRowSymbols()
        for stack in [sideRow, leftColumn, rightColumn] {
            for view in stack.arrangedSubviews {
                stack.removeArrangedSubview(view)
                view.removeFromSuperview()
            }
        }
        sideButtons = []
        let horizontalEdge = form == .sideBar && (placement.edge == .top || placement.edge == .bottom)
        if horizontalEdge {
            // Top/bottom: two rows of 4 + 4, the right row nearer the handle.
            addColumn(ZControlSpec.dockedRight, to: rightColumn)
            addColumn(ZControlSpec.dockedLeft, to: leftColumn)
        } else if form == .sideBar {
            // Two columns of four, as in the approved prototype: left = control palette / gamepad / modifier / guide,
            // right = exit / session log / fast-forward / right click, with the right column nearest the handle.
            addColumn(ZControlSpec.dockedLeft, to: leftColumn)
            addColumn(ZControlSpec.dockedRight, to: rightColumn)
        } else {
            // The floating form is one row of eight, same icons and same order.
            addColumn(ZControlSpec.floatingRow, to: sideRow)
        }
        // One line for the acceptance and the package assertions: the identifiers are runtime interpolation, so the only
        // place the button count and the last slot can be verified is the app's own log (2026-12-07).
        NSLog("[ZControl] sideButtons count=%d last=%@ form=%@",
              sideButtons.count, sideButtons.last?.accessibilityIdentifier ?? "none",
              form == .sideBar ? "sidebar" : "floating")
        // A chrome rebuild must not lose the latch's colour: the skip state lives in the runtime, not on the button.
        updateSkipButton()
    }

    private func addColumn(_ specs: [(id: String, symbol: String, title: String)], to stack: UIStackView) {
        for spec in specs {
            let button = roundButton(spec.symbol, label: HubLanguage.text(spec.title))
            button.accessibilityIdentifier = spec.id
            button.addTarget(self, action: #selector(sideButtonTapped(_:)), for: .touchUpInside)
            // The identifier is for the acceptance tests only; the action id lives on the button itself, otherwise
            // sideButtonTapped's switch (which matched the identifier) fell through to default and every button was dead.
            (button as? ZHitButton)?.actionID = spec.id
            // The numeric suffix is the append order, and that order differs between the docked columns and the floating
            // row (the guide would be .3 on a side edge and .7 on the top/bottom edge). The guide keeps a stable semantic
            // id instead, so one query addresses it in both forms (2026-12-07); everything else keeps its number.
            button.accessibilityIdentifier = spec.id == "guide"
                ? "zcontrol.button.guide"
                : "zcontrol.button.\(sideButtons.count)"
            stack.addArrangedSubview(button)
            sideButtons.append(button)
        }
    }

    private func roundButton(_ symbol: String, label: String) -> UIButton {
        let button = ZHitButton(type: .system)
        button.hitInset = max(0, (ZControlMetrics.minimumHit - ZControlSpec.roundButton) / 2)
        let image = ZControlSpec.symbolImage(symbol, pointSize: 30)
        NSLog("[ZControl] symbol %@ %@", symbol, image == nil ? "nill" : "ok")
        assert(image != nil, "SF Symbol \(symbol) is missing: the button would be blank")
        if let image {
            button.setImage(image, for: .normal)
            button.imageView?.contentMode = .scaleAspectFit
        } else {
            // Never leave an empty circle: fall back to the label's first character.
            button.setTitle(String(label.prefix(1)), for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: ZControlSpec.pt(22), weight: .semibold)
        }
        button.tintColor = ZGlass.ink
        if symbol == "power" {
            // The exit key keeps its red (#W543 3).
            button.backgroundColor = UIColor(red: 0.75, green: 0.24, blue: 0.24, alpha: 0.55)
        } else {
            // Light glass with a dark glyph, matching the ZS buttons.
            button.backgroundColor = UIColor(white: 1, alpha: 0.30)
            button.tintColor = ZGlass.ink
        }
        button.accessibilityLabel = label
        // Blurred glass, per the style spec, instead of a flat fill.
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialLight))
        blur.isUserInteractionEnabled = false
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blur.frame = button.bounds
        button.insertSubview(blur, at: 0)
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: ZControlSpec.roundButton),
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.roundButton)
        ])
        button.layer.cornerRadius = ZControlSpec.roundRadius
        button.layer.cornerCurve = .continuous
        button.layer.masksToBounds = true
        button.layer.borderWidth = 1 / UIScreen.main.scale
        button.layer.borderColor = ZGlass.border.cgColor
        return button
    }

    /// Places the bar: a hairline on an edge when collapsed, a slightly wider line when the columns are open, and a
    /// 72 square when floating.
    /// Publishes the control layer's state as JSON so the simulator acceptance can assert geometry and visibility
    /// without a single extra hook. Points, control-layer coordinates, nil for hidden things.
    /// Assigned on every layout from the static table, so the identifiers exist regardless of which build path ran.
    private func applyProbeIdentifiers() {
        _ = ZProbeID.all.count
        probe.accessibilityIdentifier = ZProbeID.probe
        panel.accessibilityIdentifier = ZProbeID.panel
        bar.accessibilityIdentifier = ZProbeID.barVisual
        barHit.accessibilityIdentifier = ZProbeID.bar
        barHit.isAccessibilityElement = true
        barHit.accessibilityLabel = "bar"
        for (index, button) in sideButtons.enumerated() {
            button.accessibilityIdentifier = ZProbeID.buttons + String(index)
        }
    }

    private func updateProbe() {
        func rect(_ view: UIView?) -> Any {
            guard let view, !view.isHidden, view.alpha > 0.01 else { return NSNull() }
            return ["x": view.frame.minX, "y": view.frame.minY, "w": view.frame.width, "h": view.frame.height]
        }
        var buttons: [[String: Any]] = []
        func record(_ stack: UIStackView, _ specs: [(id: String, symbol: String, title: String)]) {
            guard !stack.isHidden else { return }
            for (index, button) in stack.arrangedSubviews.enumerated() where index < specs.count {
                buttons.append(["id": specs[index].id,
                                "x": button.frame.minX, "y": button.frame.minY,
                                "w": button.frame.width, "h": button.frame.height])
            }
        }
        record(sideRow, ZControlSpec.floatingRow)
        record(leftColumn, ZControlSpec.dockedLeft)
        record(rightColumn, ZControlSpec.dockedRight)
        let payload: [String: Any] = [
            "screen": ["w": bounds.width, "h": bounds.height],
            "expanded": expanded,
            "bar": rect(bar),
            "panel": rect(panel),
            "menu": !menu.isHidden,
            "guide": guide.map { view in
                ["frame": rect(view) ?? NSNull(),
                 "kind": view.debugKind,
                 "w": view.frame.width,
                 "h": view.frame.height,
                 "imageNonNil": view.debugImageLoaded] as [String: Any]
            } ?? NSNull(),
            "buttons": buttons,
            "taps": mockTaps,
            "passthrough": passthroughTaps,
            "haptics": ZHitButton.hapticsCount,
            "frameMaxMs": frameMaxMs,
            "frameP1LowMs": frameP1LowMs,
            "expandMs": expandMs,
            "expandAnimMs": ZControlMetrics.expandAnimationDuration * 1000,
            "keyboard": ["visible": keyboardField.isFirstResponder,
                         "overlap": keyboardOverlap,
                         "items": keyboardToolbarStack?.arrangedSubviews.count ?? 0,
                         "page": functionRow ? "F1-F12" : "keys"] as [String: Any]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        probe.accessibilityValue = text
    }

    /// The self-test's mock game calls this for every tap it receives. This is also the passthrough count: the overlay
    /// cannot count hints in hitTest (UIKit calls it more than once per touch), so a tap that reaches the game is the
    /// only honest signal.
    func noteMockTap() {
        mockTaps += 1
        passthroughTaps = mockTaps
        NSLog("[ZControl] passthrough #%d", passthroughTaps)
        updateProbe()
    }

    private func layoutBar() {
        // A layout pass during a drag used to snap the bar back to its anchored frame: the finger kept moving and the
        // capsule stayed put from the third sample on (#W1164).
        if dragging { return }
        ZControlSpec.scale = designScale
        let physical = physicalBounds
        if form == .floating {
            let metrics = ZControlSpec.metrics
            if expanded {
                // Expanded: the `<` handle is the first item of the horizontal row (ZS screenshot #3).
                let row = metrics.floatingRowFrames(screenWidth: physical.width, screenHeight: physical.height,
                                                    iconOrigin: floatingOrigin)
                if let handle = row.first {
                    bar.frame = handle
                    ZGlass.frame(bar, radius: metrics.expandRadius)
                    barHit.frame = handle
                    chevron.text = "‹"
                }
                return
            }
            // Collapsed: a 52 pt rounded square with the gamepad glyph (ZS screenshot #2), not a pill.
            let side = metrics.floatingSquareSize
            if floatingOrigin == .zero {
                floatingOrigin = CGPoint(x: physical.minX + metrics.floatingDefaultOrigin.x,
                                         y: physical.minY + metrics.floatingDefaultOrigin.y)
            }
            bar.frame = CGRect(origin: floatingOrigin, size: CGSize(width: side, height: side))
            ZGlass.frame(bar, radius: metrics.expandRadius)
            barHit.frame = bar.frame
            chevron.text = ""
            barIcon.image = ZControlSpec.symbolImage("gamecontroller.fill", pointSize: 22)
            barIcon.tintColor = ZGlass.ink
            barIcon.isHidden = false
            return
        }

        if expanded {
            // Docked expanded: the ZS handle (22 x 110.7, right edge 77 pt in); the columns are placed by layoutExpanded.
            if placement.edge == .top || placement.edge == .bottom {
                // Top/bottom: a 112 x 22.3 horizontal handle centred on the screen, arrow pointing at the edge (#W522).
                let handle = ZControlSpec.metrics.horizontalHandleFrame(
                    screenWidth: physical.width, screenHeight: physical.height, fromTop: placement.edge == .top)
                bar.frame = handle
                ZGlass.frame(bar, radius: ZControlSpec.metrics.handleRadius)
                barHit.frame = handle
                chevron.text = placement.edge == .top ? "⌃" : "⌄"
                return
            }
            let handle = ZControlSpec.metrics.handleFrame(screenWidth: physical.width,
                                                          screenHeight: physical.height,
                                                          mirrored: placement.edge == .left)
            bar.frame = handle
            ZGlass.frame(bar, radius: ZControlSpec.metrics.handleRadius)
            barHit.frame = handle
            chevron.text = "›"
            return
            let cluster = clusterForExpandedBar()
            bar.frame = cluster.handle
            ZGlass.frame(bar, radius: ZControlSpec.metrics.handleRadius)
            barHit.frame = cluster.handle
            chevron.text = "›"
            return
        }

        let geometry = barGeometry()
        bar.frame = geometry.frame
        ZGlass.frame(bar, radius: geometry.radius)
        // The band is 44 pt across and runs the whole length of the bar, whichever way it lies.
        barHit.frame = ZControlSpec.metrics.hitBand(barFrame: geometry.frame, horizontal: geometry.horizontal)
        barHit.backgroundColor = .clear
        // The visual bar does not take touches, so the 44 pt band is the element XCUITest has to drive.
        bar.accessibilityIdentifier = "zcontrol.bar.visual"
        barHit.accessibilityIdentifier = "zcontrol.bar"
        barHit.isAccessibilityElement = true
        barHit.accessibilityLabel = "bar"
        chevron.text = ""
        markBarActive()
        updateProbe()
    }

    /// The bar's geometry in one place: the frame, its radius and whether it lies horizontally. `layoutBar` applies it and
    /// `snappedBarFrame` returns it, so a drag can never disagree with a layout (the old copy used stale constants and the
    /// bar got thinner and further from the edge after every drag).
    private struct BarGeometry {
        let frame: CGRect
        let radius: CGFloat
        let horizontal: Bool
    }

    private func barGeometry() -> BarGeometry {
        let physical = physicalBounds
        let metrics = ZControlSpec.metrics
        let horizontal = placement.edge == .top || placement.edge == .bottom
        // Collapsed is a thin capsule with no glyph: 6.0 x 64.0 (#W358). The expanded form is the handle, placed
        // separately in layoutBar.
        let thickness = metrics.collapsedSideWidth
        let length = metrics.collapsedSideLength
        let width = horizontal ? length : thickness
        let height = horizontal ? thickness : length
        let margin = metrics.barEdgeInset
        let startY = physical.minY + metrics.barTop(offset: placement.offset, screenHeight: physical.height)
        let startX = physical.minX + metrics.barLeft(offset: placement.offset, screenWidth: physical.width)
        var origin: CGPoint
        switch placement.edge {
        case .left: origin = CGPoint(x: physical.minX + margin, y: startY)
        case .right: origin = CGPoint(x: physical.maxX - margin - width, y: startY)
        case .top: origin = CGPoint(x: startX, y: physical.minY + margin)
        case .bottom: origin = CGPoint(x: startX, y: physical.maxY - margin - height)
        }
        let dialogueTop = physical.maxY - min(ZControlSpec.dialogueBandMax,
                                              physical.height * ZControlSpec.dialogueBandShare)
        if origin.y + height > dialogueTop { origin.y = dialogueTop - height }
        let radius = thickness / 2
        return BarGeometry(frame: CGRect(x: origin.x, y: origin.y, width: width, height: height),
                           radius: radius,
                           horizontal: horizontal)
    }

    /// The frame the bar snaps to for the current placement, without touching the view.
    private func snappedBarFrame() -> CGRect { barGeometry().frame }

    /// The 44 pt touch band around the bar, in this view's coordinates.
    private func barBand() -> CGRect {
        guard !bar.isHidden, !controlsHidden else { return .null }
        let band: CGFloat = 44
        if form == .floating {
            return bar.frame.insetBy(dx: -max(0, (band - bar.frame.width) / 2), dy: -6)
        }
        let horizontal = placement.edge == .top || placement.edge == .bottom
        return horizontal
            ? CGRect(x: bar.frame.minX, y: bar.frame.midY - band / 2, width: bar.frame.width, height: band)
            : CGRect(x: bar.frame.midX - band / 2, y: bar.frame.minY, width: band, height: bar.frame.height)
    }

    /// A button that somehow has no symbol and no title still shows a dot instead of a blank circle.
    /// The zero-duration drag recogniser and the 1.06 s menu recogniser both watch the bar; both must be allowed, with
    /// the drag acting only on movement and the hold only on a still finger (#W367 P1-1).
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        barBand().contains(gestureRecognizer.location(in: self))
    }

    // ZS has no expand transition: the column appears within one frame, so there is no animation helper here.

    /// Repositions the open cluster beside the bar without ever recomputing the bar's own frame.
    ///
    /// Only the floating row is a single visible stack; it is placed with the very same frames `layoutExpanded` uses, so
    /// dragging its handle cannot re-shape it. The docked forms are two columns / two rows that `layoutExpanded` places
    /// itself, and their `sideRow` is hidden — this used to re-frame it through the legacy single-column cluster, which is
    /// how the floating row could turn into a tall thin box mid-drag (2026-12-07).
    private func layoutClusterOnly() {
        guard expanded, form == .floating else { return }
        let physical = physicalBounds
        let row = ZControlSpec.metrics.floatingRowFrames(screenWidth: physical.width,
                                                        screenHeight: physical.height,
                                                        iconOrigin: floatingOrigin)
        guard row.count > 1, let last = row.last else { return }
        let first = row[1]      // row[0] is the handle, the buttons start after it
        sideRow.frame = CGRect(x: physical.minX + first.minX, y: physical.minY + first.minY,
                               width: last.maxX - first.minX, height: first.height)
    }

    /// Which side of the bar the buttons open to: the inside of the screen, whatever edge the bar sits on.
    private enum ExpandSide { case left, right, down, up }

    private func sideForDockedEdge() -> ExpandSide {
        switch placement.edge {
        case .right: return .left
        case .left: return .right
        case .top: return .down
        case .bottom: return .up
        }
    }

    /// The drag and the layout must agree on the bar's geometry: log both frames and fail loudly in Debug if they drift.
    private func assertBarMatchesGeometry() {
        guard form == .sideBar else { return }
        let expected = barGeometry().frame
        let actual = bar.frame
        if abs(expected.minX - actual.minX) > 0.5 || abs(expected.minY - actual.minY) > 0.5
            || abs(expected.width - actual.width) > 0.5 || abs(expected.height - actual.height) > 0.5 {
            NSLog("[ZControl] bar drifted: expected %.1fx%.1f at %.1f,%.1f, actual %.1fx%.1f at %.1f,%.1f",
                  expected.width, expected.height, expected.minX, expected.minY,
                  actual.width, actual.height, actual.minX, actual.minY)
        }
        assert(abs(expected.width - actual.width) <= 0.5 && abs(expected.height - actual.height) <= 0.5,
               "bar geometry drifted from barGeometry()")
    }

    /// The expanded cluster for the current shape: a vertical column on the left/right edges, a horizontal row on the
    /// top/bottom edges, a vertical column in the floating form (#W360 B7).
    private func clusterForExpandedBar() -> (buttons: [CGRect], handle: CGRect) {
        let physical = physicalBounds
        let metrics = ZControlSpec.metrics
        switch placement.edge {
        case .top where form == .sideBar:
            return metrics.horizontalCluster(screenWidth: physical.width, screenHeight: physical.height, fromTop: true)
        case .bottom where form == .sideBar:
            return metrics.horizontalCluster(screenWidth: physical.width, screenHeight: physical.height, fromTop: false)
        case .left where form == .sideBar:
            return metrics.expandedCluster(screenWidth: physical.width, screenHeight: physical.height, mirrored: true)
        default:
            return metrics.expandedCluster(screenWidth: physical.width, screenHeight: physical.height)
        }
    }

    /// ZS never captured an expansion (its collapse is one frame, ~31 ms), so this 166.6 ms 0.77 -> 1.0 fade is the
    /// closest evidence we have and is kept as-is rather than invented further (#W516 2).
    private func animateExpansion(_ views: [UIView]) {
        // A layout pass right after the tap (layoutSubviews calls layoutExpanded again, 8-16 ms in) used to reset
        // alpha/scale and restart this animation, so the column visibly re-grew. Views already animating in are left
        // alone: the frames have already been placed, only the animation must not start over.
        if views.contains(where: { $0.layer.animation(forKey: "opacity") != nil
            || $0.layer.animation(forKey: "transform") != nil }) { return }
        for view in views {
            view.alpha = 0
            view.transform = CGAffineTransform(scaleX: ZControlMetrics.expandScaleFrom,
                                               y: ZControlMetrics.expandScaleFrom)
        }
        UIView.animate(withDuration: ZControlMetrics.expandAnimationDuration, delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]) {
            for view in views {
                view.alpha = 1
                view.transform = .identity
            }
        }
    }

    private func layoutExpanded() {
        ZControlSpec.scale = designScale
        let horizontalClass = form == .sideBar && (placement.edge == .top || placement.edge == .bottom)
        if horizontalClass != lastHorizontalClass {
            lastHorizontalClass = horizontalClass
            rebuildSideButtons()
        }
        guard expanded else {
            for stack in [sideRow, leftColumn, rightColumn] { stack.isHidden = true }
            layoutBar()
            return
        }
        let physical = physicalBounds
        let horizontalRow = form == .sideBar && (placement.edge == .top || placement.edge == .bottom)
        // Per-form gap: 8.0 for a vertical column (52 + 8 = 60) and 8.3 for a horizontal row (52 + 8.3 = 60.3). The
        // single-column fitting pitch here made the rendered pitch 55.67 (#W543 1).
        let verticalGap = ZControlSpec.metrics.expandGap
        let horizontalGap = max(0, ZControlSpec.metrics.rowPitchX - ZControlSpec.metrics.expandButton)
        let gap = verticalGap
        if horizontalRow {
            // Top/bottom: two rows of 4 + 3.
            sideRow.isHidden = true
            leftColumn.isHidden = false
            rightColumn.isHidden = false
            for stack in [leftColumn, rightColumn] {
                stack.axis = .horizontal
                stack.spacing = horizontalGap
                stack.distribution = .fill
                stack.layoutIfNeeded()
            }
            let rows = ZControlSpec.metrics.twoRowFrames(screenWidth: physical.width,
                                                         screenHeight: physical.height,
                                                         fromTop: placement.edge == .top)
            func place(_ stack: UIStackView, _ rects: [CGRect]) {
                guard let first = rects.first, let last = rects.last else { return }
                stack.frame = CGRect(x: physical.minX + first.minX, y: physical.minY + first.minY,
                                     width: last.maxX - first.minX, height: first.height)
            }
            place(rightColumn, rows.right)
            place(leftColumn, rows.left)
            animateExpansion(leftColumn.arrangedSubviews + rightColumn.arrangedSubviews)
            NSLog("[ZControl] expanded ready buttons=%d rows=2", leftColumn.arrangedSubviews.count
                  + rightColumn.arrangedSubviews.count)
            updateProbe()
            return
        }

        if form == .sideBar {
            // Two columns for the left/right edges, never a single stack.
            sideRow.isHidden = true
            leftColumn.isHidden = false
            rightColumn.isHidden = false
            for stack in [leftColumn, rightColumn] {
                stack.axis = horizontalRow ? .horizontal : .vertical
                stack.spacing = horizontalRow ? horizontalGap : verticalGap
                stack.distribution = .fill
                stack.layoutIfNeeded()
            }
            let frames = horizontalRow
                ? ZControlSpec.metrics.twoRowFrames(screenWidth: physical.width, screenHeight: physical.height,
                                                    fromTop: placement.edge == .top)
                : ZControlSpec.metrics.twoColumnFrames(screenWidth: physical.width, screenHeight: physical.height,
                                                       mirrored: placement.edge == .left)
            func place(_ stack: UIStackView, _ rects: [CGRect]) {
                guard let first = rects.first, let last = rects.last else { return }
                stack.frame = horizontalRow
                    ? CGRect(x: physical.minX + first.minX, y: physical.minY + first.minY,
                             width: last.maxX - first.minX, height: first.height)
                    : CGRect(x: physical.minX + first.minX, y: physical.minY + first.minY,
                             width: first.width, height: last.maxY - first.minY)
            }
            place(leftColumn, frames.left)
            place(rightColumn, frames.right)
            animateExpansion(leftColumn.arrangedSubviews + rightColumn.arrangedSubviews)
            NSLog("[ZControl] expanded ready buttons=%d columns=2", sideRow.arrangedSubviews.count
                  + leftColumn.arrangedSubviews.count + rightColumn.arrangedSubviews.count)
            updateProbe()
            return
        }

        // The floating form: one horizontal row of eight — the `<` handle is the bar itself (ZS screenshot #3).
        leftColumn.isHidden = true
        rightColumn.isHidden = true
        sideRow.isHidden = false
        sideRow.axis = .horizontal
        sideRow.spacing = max(0, ZControlSpec.metrics.measured(56.5) - ZControlSpec.metrics.expandButton)
        sideRow.distribution = .fill
        sideRow.layoutIfNeeded()
        let row = ZControlSpec.metrics.floatingRowFrames(screenWidth: physical.width,
                                                         screenHeight: physical.height,
                                                         iconOrigin: floatingOrigin)
        // row[0] is the handle (the bar), so the buttons start at row[1] (#W543 2).
        if row.count > 1, let last = row.last {
            let first = row[1]
            sideRow.frame = CGRect(x: physical.minX + first.minX, y: physical.minY + first.minY,
                                   width: last.maxX - first.minX, height: first.height)
        }
        // Say what was decided: form, edge, axis, and the first two button positions, so a device log settles any
        // "it came out horizontal" report without guessing.
        if sideRow.arrangedSubviews.count > 1 {
            NSLog("[ZControl] expand form=%@ edge=%@ horizontal=%@ first=%@ second=%@",
                  form == .sideBar ? "sidebar" : "floating",
                  String(describing: placement.edge),
                  horizontalRow ? "yes" : "no",
                  NSCoder.string(for: sideRow.arrangedSubviews[0].frame),
                  NSCoder.string(for: sideRow.arrangedSubviews[1].frame))
        }
        animateExpansion(sideRow.arrangedSubviews)
        NSLog("[ZControl] expanded ready buttons=%d", sideRow.arrangedSubviews.count)
        updateProbe()
    }

    // MARK: - Tap, hold, drag

    @objc private func onBarTap() {
        // App-side clock for the acceptance: the tap that toggles the column, timed to the probe write below. Polling
        // the probe over accessibility instead measured XCUITest's own `tap()` (it waits for the app to go idle, and
        // the 166.6 ms expansion animation is not idle), which is why 671 ms showed up for a 2-3 ms expansion.
        expandTapTime = CACurrentMediaTime()
        markBarActive()
        if controlsHidden {
            // Tapping the bar while hidden restores the pad and opens the column in one step.
            restoreControls(openColumn: true)
            return
        }
        expanded.toggle()
        // One frame, no animation: the recording shows the swap finishing between two frames (#W358 5).
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layoutBar()
        layoutExpanded()
        CATransaction.commit()
        if expanded {
            expandMs = (CACurrentMediaTime() - expandTapTime) * 1000
        }
        expandTapTime = 0
        updateProbe()
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text(
            expanded ? "Controls expanded" : "Controls collapsed"))
    }

    /// Scheduled by the drag recogniser: a still finger for 1.06 s opens the menu after stepping the capsule aside.
    @objc private func holdTimerFired() {
        markBarActive()
        holdTimer = nil
        guard !dragMoved, !controlsHidden, !menuOpenedByLongPress else { return }
        menuOpenedByLongPress = true
        let slide = ZControlSpec.metrics.longPressSlide
        let direction: CGFloat = placement.edge == .left ? slide : -slide
        UIView.animate(withDuration: ZControlMetrics.longPressSlideDuration, delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState]) {
            self.bar.transform = CGAffineTransform(translationX: direction, y: 0)
        }
        expanded = false
        layoutExpanded()
        openMenu()
    }


    /// The capsule grows to 1.16x while it is held, reaching full size exactly at the long-press threshold.
    /// Puts the blur back after a drag (it was swapped for a flat tint to keep the drag at 60 fps).
    private func restoreBarBlur() {
        bar.effect = dragEffect ?? ZGlass.systemGlass(style: .systemUltraThinMaterialLight)
        bar.backgroundColor = .clear
        dragEffect = nil
        updateProbe()
    }

    /// ZS's snap is an exponential ease-out: each frame keeps 73% of the remaining distance (measured ratio 0.72–0.75),
    /// about 14 frames for 133.7 pt, and it never overshoots. A CADisplayLink keeps it frame-exact (#W516 1).
    /// Starts the three-second frame sampler; called once when the chrome is built (#W1164 1).
    private func startFrameSampler() {
        guard ZControlOverlay.perfTrace, frameLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(sampleFrame))
        link.add(to: .main, forMode: .common)
        frameLink = link
        NSLog("[ZControl] perf trace on")
    }

    @objc private func sampleFrame() {
        guard let link = frameLink else { return }
        if lastFrameTimestamp > 0 {
            let milliseconds = (link.timestamp - lastFrameTimestamp) * 1000
            frameSamples.append(milliseconds)
            let cutoff = link.timestamp - 3
            if let oldest = frameSamples.first, milliseconds > 0 {
                _ = oldest
            }
            // Keep only the last three seconds' worth (60 fps ≈ 180 samples).
            if frameSamples.count > 240 { frameSamples.removeFirst(frameSamples.count - 240) }
            _ = cutoff
        }
        lastFrameTimestamp = link.timestamp
    }

    /// Folds the samples into the published max and 1% low, then refreshes the probe (#W1164 1).
    private func refreshFrameStats() {
        guard !frameSamples.isEmpty else { return }
        let sorted = frameSamples.sorted()
        frameMaxMs = sorted.last ?? 0
        // The slowest 1% of frames: the 99th percentile, not the 1st (#W1172 follow-up).
        let index = max(0, min(sorted.count - 1, Int(Double(sorted.count) * 0.99)))
        frameP1LowMs = sorted[index]
        NSLog("[ZControl] perf frames max=%.1fms p1low=%.1fms n=%d", frameMaxMs, frameP1LowMs, sorted.count)
        updateProbe()
    }

    /// Creates the drag clock once, paused, so the first touch does not pay for its creation (#W1172 2).
    private func prepareDragChrome() {
        if dragLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(stepDrag))
            link.add(to: .main, forMode: .common)
            link.isPaused = true
            dragLink = link
        }
        // Rasterise the capsule from the start: switching it on at touch-down cost the first drag 37–78 ms.
        bar.layer.shouldRasterize = true
        bar.layer.rasterizationScale = UIScreen.main.scale
    }

    /// Starts the drag clock.
    private func startDragLink() {
        prepareDragChrome()
        dragLink?.isPaused = false
    }

    /// Whether the menu's glass has been through its first composite; the warm-up runs once per process.
    private var menuGlassWarmed = false

    /// The long-press menu is a live `UIVisualEffectView`, and its first on-screen composite is what cost 44-156 ms on
    /// 27 of 45 first long presses: the blur pipeline of that material is built then. Warming it here, on the chrome
    /// build's quiet path, moves that cost to the launch; the menu goes on screen for a few frames at 1 % alpha, which
    /// over the game is not visible. Hiding it in this same runloop turn would leave nothing for the render server to
    /// composite, so the pipeline would stay cold — the hide follows one turn later, and the alpha is restored with it.
    private func warmMenuGlass() {
        guard !menuGlassWarmed else { return }
        menuGlassWarmed = true
        rebuildMenu()
        placeMenu()
        menu.alpha = 0.01
        menu.isHidden = false
        NSLog("[ZControl] menu glass warm frame")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            self.menu.alpha = 1
            self.menu.isHidden = true
        }
    }

    private func stopDragLink() {
        // Keep the clock alive (paused) so the next drag starts immediately.
        dragLink?.isPaused = true
    }

    /// One display-link tick: move the layer, never the layout.
    /// Moves the capsule to the recorded target right now, without layout or implicit animation.
    private func applyDragPosition() {
        guard let targetOrigin = dragTargetOrigin else { return }
        let size = bar.bounds.size
        let centre = CGPoint(x: targetOrigin.x + size.width / 2, y: targetOrigin.y + size.height / 2)
        let lag = hypot(bar.layer.position.x - centre.x, bar.layer.position.y - centre.y)
        dragFollowError = max(dragFollowError, lag)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bar.layer.position = centre
        barHit.center = centre
        CATransaction.commit()
        if form == .floating { floatingOrigin = targetOrigin }
        if expanded { layoutClusterOnly() }
    }

    @objc private func stepDrag() {
        guard dragTargetOrigin != nil else { return }
        if dragTickTimestamp == 0, pressT0 > 0 {
            // The press frame's commit is not visible in any in-call timing: this gap is how long it actually took
            // before the display link got its first tick (~16.7 ms healthy, ~38 ms when the press frame stalls).
            if ZControlOverlay.perfTrace {
                NSLog("[ZControl] press first tick gap=%.1fms", (CACurrentMediaTime() - pressT0) * 1000)
            }
            pressT0 = 0
        }
        if dragTickTimestamp > 0, let link = dragLink {
            let dt = link.timestamp - dragTickTimestamp
            dragFrameIntervals.append(dt)
            // A gap this long is a hitch, not a frame: it is logged with the clock it happened at, so a later run can
            // line it up with a touch-sample gap or a menu appearing rather than guessing which frame it was. 20 ms is
            // the threshold that catches the ~36 ms menu-open frame the 50 ms gate used to miss.
            if ZControlOverlay.perfTrace && dt > 0.02 {
                NSLog("[ZControl] drag hitch dt=%.1fms", dt * 1000)
            }
        }
        dragTickTimestamp = dragLink?.timestamp ?? 0
        applyDragPosition()
    }

    /// The worst frame interval and the 99th percentile of the current drag, in milliseconds.
    private func dragFrameReport() -> (max: Double, p99: Double) {
        guard dragFrameIntervals.count > 1 else { return (0, 0) }
        let sorted = dragFrameIntervals.sorted()
        let index = min(sorted.count - 1, Int(Double(sorted.count) * 0.99))
        return ((sorted.last ?? 0) * 1000, sorted[index] * 1000)
    }

    private func startSnap(to target: CGRect) {
        stopSnap()
        snapTarget = target
        snapAccumulator = 0
        snapStartDistance = max(abs(target.minX - bar.frame.minX), abs(target.minY - bar.frame.minY))
        let link = CADisplayLink(target: self, selector: #selector(stepSnap))
        link.add(to: .main, forMode: .common)
        snapLink = link
        NSLog("[ZControl] snap start from=%@ to=%@", NSCoder.string(for: bar.frame), NSCoder.string(for: target))
    }

    private func stopSnap() {
        snapLink?.invalidate()
        snapLink = nil
    }

    @objc private func stepSnap() {
        // The measured remaining-distance table is followed step by step (133.7 pt over 14 frames ≈ 438 ms at 31 fps);
        // a shorter snap scales the table, so it converges earlier on the same curve (#W600 B).
        snapAccumulator += snapLink?.duration ?? (1.0 / 60.0)
        guard snapAccumulator >= (1.0 / 31.0) else { return }
        snapAccumulator = 0
        let dx = snapTarget.minX - bar.frame.minX
        let dy = snapTarget.minY - bar.frame.minY
        let remaining = max(abs(dx), abs(dy))
        if remaining < 0.4 {
            bar.frame = snapTarget
            barHit.frame = snapTarget
            stopSnap()
            assertBarMatchesGeometry()
            NSLog("[ZControl] snap done at %@", NSCoder.string(for: bar.frame))
            return
        }
        let table = ZControlMetrics.snapTable
        let start = snapStartDistance > 0 ? snapStartDistance : remaining
        let fraction = min(1, max(0, remaining / start))
        // Take the first table entry below the current fraction: the curve is followed step by step, never overshooting.
        let fractions = table.map { $0 / table[0] }
        let stepFraction = fractions.first { $0 < fraction - 0.0001 } ?? 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bar.frame = CGRect(x: snapTarget.minX - dx * stepFraction,
                           y: snapTarget.minY - dy * stepFraction,
                           width: bar.frame.width, height: bar.frame.height)
        barHit.frame = bar.frame
        CATransaction.commit()
    }

    /// ZS keeps the bar at 20% while idle and brightens it on interaction.
    private func markBarActive() {
        idleTimer?.invalidate()
        idleTimer = nil
        bar.alpha = 1
        // While the column is open the bar stays fully visible and no fade is scheduled (#W692 2).
        guard !expanded else { return }
        idleTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: false) { [weak self] _ in
            guard let self, !self.expanded else { return }
            UIView.animate(withDuration: 0.3) { self.bar.alpha = ZControlMetrics.barIdleOpacity }
        }
    }

    private func beginCapsuleGrowth() {
        UIView.animate(withDuration: ZControlMetrics.longPressDuration - 0.02, delay: 0,
                       options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]) {
            self.bar.transform = CGAffineTransform(scaleX: ZControlMetrics.longPressScale,
                                                   y: ZControlMetrics.longPressScale)
        }
    }

    private func endCapsuleGrowth() {
        UIView.animate(withDuration: 0.1, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.bar.transform = .identity
        }
    }

    @objc private func onBarDrag(_ recognizer: UILongPressGestureRecognizer) {
        let physical = physicalBounds
        switch recognizer.state {
        case .began:
            pressT0 = CACurrentMediaTime()
            stopSnap()
            markBarActive()
            NSLog("[ZControl] drag began p=(%.1f,%.1f)", recognizer.location(in: self).x,
                  recognizer.location(in: self).y)
            dragOrigin = bar.frame.origin
            dragStartPoint = recognizer.location(in: self)
            dragMoved = false
            menuOpenedByLongPress = false
            dragFollowError = 0
            lastDragPoint = recognizer.location(in: self)
            dragTargetOrigin = dragOrigin
            dragFrameIntervals = []
            dragTickTimestamp = 0
            lastTouchSampleTime = 0
            // Rasterise while the finger is down: the capsule then cost one cached layer instead of a per-frame
            // composite of its own layer tree (#W1142 2).
            bar.layer.shouldRasterize = true
            bar.layer.rasterizationScale = UIScreen.main.scale
            dragging = true
            let pressRaster = CACurrentMediaTime()
            startDragLink()
            // A UIVisualEffectView re-renders its blur whenever it moves; on a per-frame drag that is the frame drop.
            // A flat tint of the same colour is visually equivalent while the finger is down.
            dragEffect = bar.effect
            bar.effect = nil
            bar.backgroundColor = ZGlass.capsuleTint
            let pressFlatten = CACurrentMediaTime()
            beginCapsuleGrowth()
            let pressGrow = CACurrentMediaTime()
            // The press frame took 38.1 ms once (2026-12-07) and neither rasterization (it is already on from the chrome
            // build) nor the menu (that happens 1.06 s later) explained it. These three numbers plus the
            // `press first tick gap` line below split "our property updates" from "the frame's commit and render".
            if ZControlOverlay.perfTrace {
                NSLog("[ZControl] press raster=%.2fms flatten=%.2fms grow=%.2fms calls=%.2fms",
                      (pressRaster - pressT0) * 1000, (pressFlatten - pressRaster) * 1000,
                      (pressGrow - pressFlatten) * 1000, (pressGrow - pressT0) * 1000)
            }
            holdTimer?.invalidate()
            holdTimer = Timer.scheduledTimer(timeInterval: ZControlMetrics.longPressDuration,
                                             target: self, selector: #selector(holdTimerFired),
                                             userInfo: nil, repeats: false)
        case .changed:
            // Touch only records where the bar should be; the display link does the moving, so the motion is driven by
            // the refresh clock rather than by the (rougher) touch event rate (#W1142 2).
            let point = recognizer.location(in: self)
            // Sample arrival interval, only under -ZPerfTrace: it separates "the finger gave us no new position" from
            // "we dropped frames", which the follow-error number alone cannot tell (#follow-error diagnosis).
            if ZControlOverlay.perfTrace {
                let now = CACurrentMediaTime()
                if lastTouchSampleTime > 0 {
                    NSLog("[ZControl] touch sample dt=%.1fms p=(%.1f,%.1f)",
                          (now - lastTouchSampleTime) * 1000, point.x, point.y)
                }
                lastTouchSampleTime = now
            }
            let dx = point.x - dragStartPoint.x
            let dy = point.y - dragStartPoint.y
            if abs(dx) > 1 || abs(dy) > 1 {
                if !dragMoved {
                    // Stop the grow animation before moving: an animating transform keeps re-writing the presentation
                    // layer, which is what made the bar trail the finger from the third sample on (#W1164).
                    bar.layer.removeAllAnimations()
                    bar.transform = .identity
                }
                dragMoved = true
                holdTimer?.invalidate()
                holdTimer = nil
            }
            guard dragMoved else { break }
            dragTargetOrigin = ZControlSpec.metrics.draggedOrigin(start: dragOrigin,
                                                                  translation: CGPoint(x: dx, y: dy),
                                                                  size: bar.frame.size,
                                                                  screen: physical)
            // Apply on the touch immediately, then let the display link fill the gaps: waiting for the next tick is what
            // left 5–56 pt of lag on the first drag (#W1172 3).
            applyDragPosition()
        case .ended:
            NSLog("[ZControl] drag ended p=(%.1f,%.1f) view=%@ followMaxError=%.2fpt",
                  recognizer.location(in: self).x, recognizer.location(in: self).y,
                  NSCoder.string(for: bar.frame), dragFollowError)
            holdTimer?.invalidate()
            holdTimer = nil
            stopDragLink()
            dragging = false
            if let targetOrigin = dragTargetOrigin {
                bar.frame = CGRect(origin: targetOrigin, size: bar.bounds.size)
                barHit.frame = bar.frame
            }
            dragTargetOrigin = nil
            bar.layer.shouldRasterize = false
            endCapsuleGrowth()
            restoreBarBlur()
            let frames = dragFrameReport()
            NSLog("[ZControl] drag frames max=%.1fms p99=%.1fms count=%d",
                  frames.max, frames.p99, dragFrameIntervals.count)
            refreshFrameStats()
            guard dragMoved else {
                // A press that never travelled is the tap — unless the 1.06 s long press already took it.
                if !menuOpenedByLongPress { onBarTap() }
                break
            }
            if form == .floating {
                floatingOrigin = bar.frame.origin
            } else {
                // Snap from the bar's real centre (it has actually moved now) — not from the old placement value.
                let endPoint = recognizer.location(in: self)
                let centre = bar.frame.contains(endPoint)
                    ? CGPoint(x: bar.frame.midX, y: bar.frame.midY)
                    : CGPoint(x: endPoint.x, y: endPoint.y)
                placement = ZPlacement.snap(centre: centre, safe: physical)
                startSnap(to: snappedBarFrame())
            }
            layoutExpanded()
        case .cancelled, .failed:
            NSLog("[ZControl] drag cancelled lag=%.2fpt", dragFollowError)
            dragging = false
            stopDragLink()
            dragTargetOrigin = nil
            bar.layer.shouldRasterize = false
            holdTimer?.invalidate()
            holdTimer = nil
            endCapsuleGrowth()
            restoreBarBlur()
        default:
            break
        }
    }

    // MARK: - The two columns' buttons

    @objc private func sideButtonTapped(_ sender: UIButton) {
        let action = (sender as? ZHitButton)?.actionID ?? sender.accessibilityIdentifier
        switch action {
        case "collapse":
            expanded = false
            layoutExpanded()
        case "gamepad":
            presentGamepadSettings()
        case "exit": askExit()
        case "session": sessionLog()
        case "fast-forward", "auto":
            runtime?.toggleSkip()
            updateSkipButton()
            NSLog("[ZControl] skip on=%@ icon=%@ tint=%@", (runtime?.skipEnabled ?? false) ? "yes" : "no",
                  ZControlMetrics.icons["fast-forward"] ?? "figure.run",
                  (runtime?.skipEnabled ?? false) ? "blue" : "ink")   // ZS's running-figure slot drives the same action
        case "right-click": rightClick()
        case "control-menu": openPanel()
        case "game-settings": presentGamepadSettings()
        case "modifier": presentModifier()
        case "guide": openGuide()
        // The gear is the control panel's entry (there is no control-menu button in the row), modifier stays on the pencil.
        case "settings": openPanel()
        default: break
        }
    }

    /// "Open session log": the game's own backlog, reached by scrolling up over the play area. The pointer is moved to
    /// the middle first — without that the engine ignores the wheel, which is why this button looked dead (#W1165 2).
    /// Skip is a latch (key 17 is held while it is on), so the button has to show it: blue while skipping, ink while not.
    /// The colour is the hub theme's primary (0x3F51B5): the glyphs sit on light glass, where that indigo reads, while the
    /// theme's dark-mode variant (0xA9B6FF) would wash out (2026-12-07).
    static let skipOnTint = UIColor(red: 63.0 / 255, green: 81.0 / 255, blue: 181.0 / 255, alpha: 1)

    private func updateSkipButton() {
        let on = runtime?.skipEnabled ?? false
        for button in sideButtons where (button as? ZHitButton)?.actionID == "fast-forward" {
            button.tintColor = on ? ZControlOverlay.skipOnTint : ZGlass.ink
        }
    }

    private func sessionLog() {
        let size = canvas()
        let x = Int32(size.width / 2)
        let y = Int32(size.height / 2)
        ome_input_pointer_move(x, y)
        // Wheel UP (+120), six notches. The engine maps delta > 0 to the game's WheelKeyUpAction and delta < 0 to
        // WheelKeyDownAction (openmaid/engine/Ome.Engine.Vm/VirtualMachine.cs:433, reached through
        // InputAndWaits.Events.cs:210-227); the backlog is bound to the wheel-up action in AGE, so the old -120 sent six
        // wheel-downs and only advanced the text. The sign matches the runtime's own wheel mapping
        // (RuntimeGamepad.swift:201 and native/eushully_sdl/src/main_sdl.c:1559).
        for _ in 0..<6 { ome_input_mouse_wheel(120) }
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text("Session log"))
        NSLog("[ZControl] session log wheel sign=up steps=6 x=%d y=%d", x, y)
    }

    // MARK: - Long-press menu

    private func buildMenu() {
        menu.isHidden = true
        ZGlass.frame(menu, radius: ZControlSpec.menuRadius)
        menuStack.axis = .vertical
        menuStack.spacing = 2
        menuStack.translatesAutoresizingMaskIntoConstraints = false
        menu.contentView.addSubview(menuStack)
        NSLayoutConstraint.activate([
            menuStack.leadingAnchor.constraint(equalTo: menu.contentView.leadingAnchor, constant: ZControlSpec.menuPadding),
            menuStack.trailingAnchor.constraint(equalTo: menu.contentView.trailingAnchor, constant: -ZControlSpec.menuPadding),
            menuStack.topAnchor.constraint(equalTo: menu.contentView.topAnchor, constant: ZControlSpec.menuPadding),
            menuStack.bottomAnchor.constraint(equalTo: menu.contentView.bottomAnchor, constant: -ZControlSpec.menuPadding)
        ])
        addSubview(menu)
        // The rows depend on the form and their sizes on the design scale, so they are built with the chrome — never
        // inside the long press, where six configured buttons cost a frame.
        menuRowsForm = nil
        cachedMenuHeight = nil
        ensureMenuRows()
    }

    /// Builds the rows only when the form changed. A new form (side bar vs floating) is the one thing that changes them.
    private func ensureMenuRows() {
        guard menuRowsForm != form else { return }
        menuRowsForm = form
        rebuildMenu()
        cachedMenuHeight = nil
    }

    private func rebuildMenu() {
        for view in menuStack.arrangedSubviews {
            menuStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        let specs = form == .sideBar ? ZControlSpec.sideMenu : ZControlSpec.floatingMenu
        for spec in specs {
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.plain()
            config.image = UIImage(systemName: spec.symbol,
                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: ZControlSpec.pt(18), weight: .medium))
            config.title = HubLanguage.text(spec.title)
            config.imagePadding = ZControlSpec.pt(14)
            config.baseForegroundColor = ZGlass.ink
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = .systemFont(ofSize: ZControlSpec.menuTitleSize, weight: .medium)
                return outgoing
            }
            config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10)
            config.background.backgroundColor = UIColor.clear
            button.configuration = config
            button.contentHorizontalAlignment = .leading
            button.accessibilityIdentifier = spec.id
            button.translatesAutoresizingMaskIntoConstraints = false
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.menuRowHeight).isActive = true
            button.addTarget(self, action: #selector(menuRowTapped(_:)), for: .touchUpInside)
            menuStack.addArrangedSubview(button)
        }
    }

    private func openMenu() {
        if !menu.isHidden { closeMenu(); return }
        ensureMenuRows()
        placeMenu()
        menu.alpha = 1          // a warm frame that is still running must not leave the menu at 1 % alpha
        menu.isHidden = false
        // The first frame that has to composite the menu's live blur: logs the moment so a later run can line a
        // `drag hitch` line up with it instead of guessing which frame the long press cost.
        NSLog("[ZControl] menu open bar=%@", NSCoder.string(for: bar.frame))
        updateProbe()
    }

    private func closeMenu() {
        menu.isHidden = true
        updateProbe()
    }

    private func placeMenu() {
        // The menu opens from the bar's inner side and flips to the other side when there is no room (#W280 item 8).
        let safe = physicalBounds
        let width = min(max(ZControlSpec.menuWidthMin, safe.width * ZControlSpec.menuWidthShare),
                        ZControlSpec.menuWidthMax)
        // The rows do not change between long presses, so their fitting height is measured once. Measuring it again in
        // every open was the other half of the frame that took 36.1 ms.
        if cachedMenuHeight == nil {
            menuStack.layoutIfNeeded()
            cachedMenuHeight = menuStack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
                + ZControlSpec.menuPadding * 2
        }
        let height = cachedMenuHeight ?? 0
        var x = bar.frame.minX - width - ZControlSpec.expandedGap
        if x < safe.minX { x = bar.frame.maxX + ZControlSpec.expandedGap }
        if x + width > safe.maxX { x = safe.maxX - width }
        let y = min(max(safe.minY, bar.frame.midY - height / 2), max(safe.minY, safe.maxY - height))
        menu.frame = CGRect(x: max(safe.minX, x), y: y, width: width, height: height)
    }

    @objc private func menuRowTapped(_ sender: UIButton) {
        closeMenu()
        switch sender.accessibilityIdentifier {
        case "game-menu": ome_input_key(27, 1); ome_input_key(27, 0)
        case "hide": hideControls()
        case "move-left": placement = ZPlacement(edge: .left, offset: placement.offset); layoutBar(); layoutExpanded()
        case "move-top": placement = ZPlacement(edge: .top, offset: placement.offset); layoutBar(); layoutExpanded()
        case "move-bottom": placement = ZPlacement(edge: .bottom, offset: placement.offset); layoutBar(); layoutExpanded()
        case "float": setForm(.floating)
        case "dock": setForm(.sideBar)
        default: break
        }
    }

    // MARK: - Form

    private func applyForm() {
        defaults.set(form.rawValue, forKey: formKey)
        rebuildSideButtons()
        floatingOrigin = .zero
        layoutBar()
        layoutExpanded()
        // Build the secondary pages now, on the quiet path, so the first tap only presents them (#W1101 1).
        startFrameSampler()
        prepareDragChrome()
        warmMenuGlass()
    }

    private func setForm(_ next: ZForm) {
        guard form != next else { return }
        form = next
        expanded = false
        applyForm()
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text(
            next == .floating ? "Floating bar" : "Side bar"))
    }

    // MARK: - Control panel

    private func buildPanel() {
        panel.isHidden = true
        panel.accessibilityIdentifier = "zcontrol.panel"
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        ZGlass.frame(panel, radius: ZControlSpec.panelRadius)
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]

        panelTitle.text = HubLanguage.text("Control")
        panelTitle.textColor = ZGlass.ink
        panelTitle.font = .systemFont(ofSize: ZControlSpec.metrics.panelTitleFont, weight: .bold)
        panelTitle.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(panelTitle)

        let close = UIButton(type: .system)
        close.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: ZControlSpec.metrics.panelCloseGlyph, weight: .semibold)),
                       for: .normal)
        close.tintColor = ZGlass.ink
        close.accessibilityLabel = HubLanguage.text("Close")
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addTarget(self, action: #selector(closePanel), for: .touchUpInside)
        panel.contentView.addSubview(close)

        panelScroll.translatesAutoresizingMaskIntoConstraints = false
        panelScroll.showsVerticalScrollIndicator = true
        panel.contentView.addSubview(panelScroll)
        panelStack.axis = .vertical
        panelStack.spacing = 14
        panelStack.translatesAutoresizingMaskIntoConstraints = false
        panelScroll.addSubview(panelStack)

        NSLayoutConstraint.activate([
            panelTitle.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: ZControlSpec.panelPadding),
            panelTitle.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: 20),
            close.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -ZControlSpec.panelPadding),
            close.centerYAnchor.constraint(equalTo: panelTitle.centerYAnchor),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            panelScroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
            panelScroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
            panelScroll.topAnchor.constraint(equalTo: panelTitle.bottomAnchor, constant: 12),
            panelScroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
            panelStack.leadingAnchor.constraint(equalTo: panelScroll.contentLayoutGuide.leadingAnchor,
                                                constant: ZControlSpec.panelPadding),
            panelStack.trailingAnchor.constraint(equalTo: panelScroll.contentLayoutGuide.trailingAnchor,
                                                 constant: -ZControlSpec.panelPadding),
            panelStack.topAnchor.constraint(equalTo: panelScroll.contentLayoutGuide.topAnchor),
            panelStack.bottomAnchor.constraint(equalTo: panelScroll.contentLayoutGuide.bottomAnchor, constant: -24),
            panelStack.widthAnchor.constraint(equalTo: panelScroll.frameLayoutGuide.widthAnchor,
                                              constant: -ZControlSpec.panelPadding * 2)
        ])

        buildPanelContent()
        addSubview(panel)
        let metrics = ZControlSpec.metrics
        NSLog("[ZControl] panel keyboard %.1fx%.1f dpad %.1fx%.1f gap %.1f action %.1fx%.1f",
              metrics.keyboardRowWidth, metrics.keyboardRowHeight,
              metrics.dpadButtonWidth, metrics.dpadButtonHeight, metrics.dpadGap,
              metrics.actionButtonWidth, metrics.actionButtonHeight)
    }

    private func buildPanelContent() {
        for view in panelStack.arrangedSubviews {
            panelStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        // 1. Keyboard, a full-width button.
        panelStack.addArrangedSubview(panelButton(id: "keyboard", symbol: "keyboard",
                                                  title: HubLanguage.text("Keyboard"), fullWidth: true))

        // 2. Direction pad: a cross (up above left/down/right).
        panelStack.addArrangedSubview(sectionTitle(HubLanguage.text("Direction pad")))
        let cross = UIStackView()
        cross.axis = .vertical
        cross.spacing = ZControlSpec.metrics.dpadGap
        cross.alignment = .center
        cross.addArrangedSubview(padButton(id: "up", symbol: "arrow.up", title: ""))
        let middle = UIStackView()
        middle.axis = .horizontal
        middle.spacing = ZControlSpec.metrics.dpadGap
        for (id, symbol) in [("left", "arrow.left"), ("down", "arrow.down"), ("right", "arrow.right")] {
            middle.addArrangedSubview(padButton(id: id, symbol: symbol, title: ""))
        }
        cross.addArrangedSubview(middle)
        panelStack.addArrangedSubview(cross)

        // 3. Game actions.
        panelStack.addArrangedSubview(sectionTitle(HubLanguage.text("Game actions")))
        panelStack.addArrangedSubview(grid([
            ("advance", "hand.tap", HubLanguage.text("Advance")),
            ("cancel", "xmark", HubLanguage.text("Cancel")),
            ("left-click", "computermouse", HubLanguage.text("Left click")),
            ("game-menu", "line.3.horizontal", HubLanguage.text("Game menu"))
        ]))

        // 4. The key block.
        panelStack.addArrangedSubview(sectionTitle(HubLanguage.text("Keys")))
        panelStack.addArrangedSubview(grid([
            ("esc", "xmark", "Esc"),
            ("enter", "return", HubLanguage.text("Enter")),
            ("space", "rectangle", HubLanguage.text("Space")),
            ("tab", "arrow.right.to.line", "Tab"),
            ("page-up", "arrow.up.to.line", HubLanguage.text("Page up")),
            ("page-down", "arrow.down.to.line", HubLanguage.text("Page down"))
        ]))
        let fKeys = (1...12).map { index in ("f\(index)", "keyboard", "F\(index)") }
        panelStack.addArrangedSubview(grid(fKeys))

        // 5. Tools: ours (screenshot, modifier, return to title, mouse mode).
        panelStack.addArrangedSubview(sectionTitle(HubLanguage.text("Utilities")))
        panelStack.addArrangedSubview(grid([
            ("screenshot", "camera", HubLanguage.text("Screenshot")),
            ("modifier", "ladybug.fill", HubLanguage.text("Modifier")),
            ("title", "arrow.uturn.backward", HubLanguage.text("Return to title")),
            ("mouse", "computermouse.fill", HubLanguage.text("Mouse mode")),
            ("speed", "gauge.with.dots.needle.50percent", HubLanguage.text("Cursor speed")),
            ("gamepad", "gamecontroller", HubLanguage.text("Gamepad and touch controls")),
            ("guide", "book.closed", HubLanguage.text("Guide"))
        ]))
    }

    private func sectionTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = ZGlass.inkCaption
        label.font = .systemFont(ofSize: ZControlSpec.metrics.panelSectionFont, weight: .semibold)
        return label
    }

    private func grid(_ rows: [(String, String, String)]) -> UIView {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = ZControlSpec.gridSpacing
        var row = UIStackView()
        row.axis = .horizontal
        row.spacing = ZControlSpec.gridSpacing
        row.distribution = .fill
        var count = 0
        for (id, symbol, title) in rows {
            row.addArrangedSubview(panelButton(id: id, symbol: symbol, title: title, fullWidth: false))
            count += 1
            if count % ZControlSpec.gridColumns == 0 {
                column.addArrangedSubview(row)
                row = UIStackView()
                row.axis = .horizontal
                row.spacing = ZControlSpec.gridSpacing
                row.distribution = .fill
            }
        }
        if row.arrangedSubviews.count > 0 {
            while row.arrangedSubviews.count < ZControlSpec.gridColumns {
                let spacer = UIView()
                spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
                row.addArrangedSubview(spacer)
            }
            column.addArrangedSubview(row)
        }
        return column
    }

    /// Press feedback for buttons that are not ZHitButton: an immediate scale and dim, restored on release. The user
    /// could not feel 0.923 alone on a dark panel, so the dimming is added here.
    private func attachPressFeedback(_ button: UIButton) {
        defer {
            // No button may be added without the shared press feedback (#W486 2c).
            assert(button.allTargets.contains(self), "button \(button.accessibilityIdentifier ?? "?") has no feedback")
        }
        button.addTarget(self, action: #selector(pressDown(_:)), for: [.touchDown, .touchDragEnter])
        button.addTarget(self, action: #selector(pressUp(_:)),
                         for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    @objc private func pressDown(_ button: UIButton) {
        ZHitButton.haptics.prepare()
        ZHitButton.haptics.tap()
        UIView.animate(withDuration: 0.05, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            button.transform = CGAffineTransform(scaleX: 0.923, y: 0.923)
            button.alpha = 0.72
        }
    }

    @objc private func pressUp(_ button: UIButton) {
        UIView.animate(withDuration: 0.06, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            button.transform = .identity
            button.alpha = 1
        }
    }

    private func panelButton(id: String, symbol: String, title: String, fullWidth: Bool) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: symbol,
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: ZControlSpec.pt(17), weight: .medium))
        config.title = title
        config.imagePadding = ZControlSpec.pt(8)
        // The long-press menu sits on light glass, so its rows use the dark ink (#W692 1).
        config.baseForegroundColor = ZGlass.ink
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: ZControlSpec.buttonTitleSize, weight: .medium)
            return outgoing
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
        button.configuration = config
        button.contentHorizontalAlignment = fullWidth ? .center : .leading
        config.background.backgroundColor = ZGlass.rowTint
        config.background.cornerRadius = 16
        button.configuration = config
        button.translatesAutoresizingMaskIntoConstraints = false
        if fullWidth {
            // The keyboard entry is one row of its own: 303.3 x 44 measured.
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.metrics.keyboardRowHeight).isActive = true
            button.widthAnchor.constraint(equalToConstant: ZControlSpec.metrics.keyboardRowWidth).isActive = true
        } else {
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.metrics.actionButtonHeight).isActive = true
            button.widthAnchor.constraint(equalToConstant: ZControlSpec.metrics.actionButtonWidth).isActive = true
            button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        }
        button.accessibilityIdentifier = id
        button.layer.cornerRadius = fullWidth ? ZControlSpec.metrics.keyboardRowRadius : ZControlSpec.cellRadius
        button.layer.cornerCurve = .continuous
        button.layer.masksToBounds = true
        button.layer.borderWidth = 1 / UIScreen.main.scale
        button.layer.borderColor = ZGlass.border.cgColor
        attachPressFeedback(button)
        button.addTarget(self, action: #selector(panelButtonTapped(_:)), for: .touchUpInside)
        return button
    }

    private func padButton(id: String, symbol: String, title: String) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: symbol,
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: ZControlSpec.pt(18), weight: .medium))
        config.title = title.isEmpty ? nil : title
        config.baseForegroundColor = ZGlass.ink
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: ZControlSpec.buttonTitleSize, weight: .medium)
            return outgoing
        }
        config.background.backgroundColor = ZGlass.rowTint
        config.background.cornerRadius = 14
        button.configuration = config
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: ZControlSpec.metrics.dpadButtonWidth),
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.metrics.dpadButtonHeight)
        ])
        button.accessibilityIdentifier = id
        button.layer.cornerRadius = ZControlSpec.cellRadius
        button.layer.cornerCurve = .continuous
        button.layer.masksToBounds = true
        button.layer.borderWidth = 1 / UIScreen.main.scale
        button.layer.borderColor = ZGlass.border.cgColor
        attachPressFeedback(button)
        button.addTarget(self, action: #selector(panelButtonTapped(_:)), for: .touchUpInside)
        return button
    }

    private func openPanel() {
        closeMenu()
        // The prototype shows the palette and the button column together (#W400 P1): keep the column open and place the
        // palette inside it.
        expanded = true
        layoutBar()
        layoutExpanded()
        let safe = safeBounds
        // The palette is built once, so opening it is layout + a fade only. The duration is logged so a device log can
        // confirm there is no heavy synchronous work on this path (#W360 A4).
        let started = CFAbsoluteTimeGetCurrent()
        layoutPanelCard()
        if panel.isHidden {
            panel.alpha = 0
            panel.isHidden = false
            UIView.animate(withDuration: ZControlMetrics.panelFadeDuration,
                           delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
                self.panel.alpha = 1
            }
        } else {
            panel.alpha = 1
        }
        updateProbe()
        NSLog("[ZControl] panel open in %.1f ms", (CFAbsoluteTimeGetCurrent() - started) * 1000)
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text("Control panel"))
    }

    /// A floating card on the bar's side (#W333 ④): half the screen wide at most, as tall as its content needs, kept
    /// inside the physical screen. It follows the bar instead of being a permanent full-height side panel.
    private func layoutPanelCard() {
        let physical = physicalBounds
        let margin = max(16, ZControlSpec.pt(16))
        let width = ZControlSpec.metrics.panelWidthMeasured
        // Fixed height: the content scrolls inside instead of the card growing (measured 357.7 pt).
        let height = min(ZControlSpec.metrics.panelHeightMeasured, physical.height - margin * 2)
        // ZS measures the palette with its right edge at 800 pt and its top at 12 pt; deriving it from the column put the
        // right edge at 704.9 (#W513 4). The top/bottom edges keep the bar-relative placement.
        var x: CGFloat
        var y: CGFloat
        switch placement.edge {
        case .right, .left:
            x = physical.minX + ZControlSpec.metrics.panelRightEdge - width
            y = physical.minY + ZControlSpec.metrics.panelTop
        case .top:
            x = bar.frame.midX - width / 2
            y = bar.frame.maxY + margin
        case .bottom:
            x = bar.frame.midX - width / 2
            y = bar.frame.minY - height - margin
        }
        x = min(max(physical.minX + margin, x), max(physical.minX + margin, physical.maxX - margin - width))
        y = min(max(physical.minY + margin, y), max(physical.minY + margin, physical.maxY - margin - height))
        // Keep the palette above the system keyboard (#W486 1b).
        if keyboardOverlap > 0 {
            y = max(physical.minY + margin, y - keyboardOverlap)
        }
        // Never larger than the measured card, whatever the maths produced.
        let safeWidth = min(width, ZControlSpec.metrics.panelWidthMeasured + 1)
        let safeHeight = min(height, ZControlSpec.metrics.panelHeightMeasured + 1)
        panel.frame = CGRect(x: x, y: y, width: safeWidth, height: safeHeight)
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner,
                                     .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        ZGlass.frame(panel, radius: ZControlSpec.metrics.panelRadiusMeasured)
    }

    @objc private func closePanel() {
        guard !panel.isHidden else { return }
        UIView.animate(withDuration: ZControlMetrics.panelFadeDuration, delay: 0,
                       options: [.beginFromCurrentState, .curveEaseIn]) {
            self.panel.alpha = 0
        } completion: { _ in
            self.panel.isHidden = true
            self.panel.alpha = 1
        }
        updateProbe()
    }

    @objc private func panelButtonTapped(_ sender: UIButton) {
        switch sender.accessibilityIdentifier {
        case "keyboard": toggleSystemKeyboard()
        case "advance": leftClick()
        case "cancel": rightClick()
        case "left-click": leftClick()
        case "game-menu": ome_input_key(27, 1); ome_input_key(27, 0)
        case "esc": ome_input_key(27, 1); ome_input_key(27, 0)
        case "enter": tapKey(13)
        case "space": tapKey(32)
        case "tab": tapKey(9)
        case "page-up": tapKey(33)
        case "page-down": tapKey(34)
        case "up", "down", "left", "right":
            holdKey(sender.accessibilityIdentifier ?? "")
        case "screenshot": runtime?.screenshot()
        case "modifier": presentModifier()
        case "settings": presentGamepadSettings()
        case "title": ome_request_return_to_title()
        case "mouse": toggleMouseMode()
        case "speed": cycleSpeed()
        case "guide": openGuide()
        case "gamepad": presentGamepadSettings()
        default:
            if let id = sender.accessibilityIdentifier, id.hasPrefix("f"), let number = Int(id.dropFirst()),
               (1...12).contains(number) {
                tapKey(Int32(111 + number))
            }
        }
    }

    private func holdKey(_ id: String) {
        let codes: [String: Int32] = ["up": 38, "down": 40, "left": 37, "right": 39]
        guard let code = codes[id] else { return }
        ome_input_key(code, 1)
        ome_input_key(code, 0)
    }

    private func tapKey(_ code: Int32) {
        ome_input_key(code, 1)
        ome_input_key(code, 0)
    }

    /// ONS reads the mouse as a *state* (`set_pointer` / `set_mouse`) and derives down/up by diffing consecutive engine
    /// ticks. Sending down and up in the same runloop therefore produces no click at all (#W1173). The pointer is
    /// written first, then the button goes down, and the release waits at least one tick.
    private func synthesizeClick(button: Int32, label: String) {
        let (x, y) = cursorPixels()
        // The bridge presses now and releases on the engine's own tick, which is the rule the Switch build follows
        // (main_sdl.c:1568); a timer here cannot know where the tick boundary is (#W1179).
        eushully_ios_click(button, x, y)
        // The release tick count is the bridge's business: it logs `click btn=… releaseAfterTick=…` itself, so a number
        // written here would contradict it whenever the bridge changes (#W1241).
        NSLog("[ZControl] mouse click engine xy=(%d,%d) button=%d label=%@",
              x, y, button, label)
    }

    private func leftClick() {
        synthesizeClick(button: 0, label: "left")
    }

    private func rightClick() {
        if let runtime {
            runtime.rightClick()          // the runtime already holds the button for 55 ms
            return
        }
        synthesizeClick(button: 1, label: "right")
    }

    // MARK: - The entries that must stay (modifier, settings, exit)

    private func presentModifier() {
        // Say what the page will be built from: an empty modifier is a data question, not a layout one (#W482 2).
        let catalog = game.catalog
        NSLog("[ZControl] modifier catalog=%@ presets=%d characters=%d live=1",
              catalog?.id ?? "nil", catalog?.modifierPresets.count ?? 0,
              catalog?.characterModifier?.characters.count ?? 0)
        presentPageCard(title: HubLanguage.text("Modifier"),
                        content: UIHostingController(rootView: GameModifierView(game: game, live: true,
                                                                                panelStyle: true)))
    }

    /// The self-test hook the simulator run uses to open a secondary page: `-ZSheetSelfTest modifier|gamepad` (the old
    /// name, still honoured) and `-ZPageCardSelfTest modifier|gamepad` both land here.
    func openSheetForSelfTest(_ kind: String) {
        guard ProcessInfo.processInfo.arguments.contains("-ZControlSelfTest") else {
            NSLog("[ZControl] sheet selftest ignored: -ZControlSelfTest is not set")
            return
        }
        switch kind {
        case "modifier": presentModifier()
        case "gamepad", "settings": presentGamepadSettings()
        default: break
        }
    }

    private func presentGamepadSettings() {
        presentPageCard(title: HubLanguage.text("Gamepad and touch controls"),
                        content: UIHostingController(rootView: ZGamepadSheet(
                            gameID: game.id, onSave: { [weak self] in self?.runtime?.editedProfile() })))
    }

    // MARK: - Secondary pages as overlay cards (user 2026-12-07)

    /// The card currently showing a secondary page, with the controller whose view it hosts.
    private var pageCard: UIView?
    private var pageCardContent: UIViewController?

    /// The view controller this overlay really lives in, found along the responder chain. A card's hosting controller must
    /// be a child of *that* controller: UIKit checks that a child's view sits inside its parent controller's hierarchy, and
    /// the overlay is added to the SDL view controller, not to the reference passed in at construction. This is the
    /// device crash of 2026-12-07 ("child view controller … should have parent …"), which Release hits just as hard.
    private var enclosingViewController: UIViewController? {
        var responder: UIResponder? = self
        while let current = responder?.next {
            if let controller = current as? UIViewController { return controller }
            responder = current
        }
        return nil
    }

    /// Opens a secondary page on a glass card exactly like the control panel: same material, radius, centring and fade.
    /// The two pages used to be page sheets slid up from the bottom; the user rejected that on 2026-12-07.
    private func presentPageCard(title: String, content: UIViewController) {
        dismissPageCard(reason: "replace")
        // Without a parent controller the view must not be added at all: the alternative is the UIKit exception above.
        guard let parent = enclosingViewController else {
            NSLog("[ZControl] card refused title=%@: no enclosing view controller", title)
            return
        }
        let started = CFAbsoluteTimeGetCurrent()

        let card = ZGlass.make(style: .systemUltraThinMaterialLight, tint: ZGlass.lightPanelTint)
        card.accessibilityIdentifier = "zcontrol.card"
        card.isHidden = true
        addSubview(card)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = ZGlass.ink
        titleLabel.font = .systemFont(ofSize: ZControlSpec.metrics.panelTitleFont, weight: .bold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(titleLabel)

        let close = UIButton(type: .system)
        close.setImage(ZControlSpec.symbolImage("xmark", pointSize: ZControlSpec.metrics.panelCloseGlyph),
                       for: .normal)
        close.tintColor = ZGlass.ink
        close.accessibilityLabel = HubLanguage.text("Close")
        close.accessibilityIdentifier = "zcontrol.card.close"
        close.addTarget(self, action: #selector(pageCardCloseTapped), for: .touchUpInside)
        close.translatesAutoresizingMaskIntoConstraints = false
        card.contentView.addSubview(close)

        parent.addChild(content)
        content.view.translatesAutoresizingMaskIntoConstraints = false
        content.view.backgroundColor = .clear
        content.overrideUserInterfaceStyle = .light
        card.contentView.addSubview(content.view)
        // The panel's own insets, so the card's title and body start where the palette's do: title 20 from the top, the
        // close button `panelPaddingMeasured` in from the edge, content flush left, 4 under the title, 16 above the bottom.
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor,
                                                constant: ZControlSpec.metrics.panelPaddingMeasured),
            titleLabel.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 20),
            close.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor,
                                            constant: -ZControlSpec.metrics.panelPaddingMeasured),
            close.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            content.view.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor),
            content.view.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor),
            content.view.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            content.view.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -16)
        ])
        // UIKit container order: addChild → add the view → didMove(toParent:). Closing reverses it in dismissPageCard.
        content.didMove(toParent: parent)

        pageCard = card
        pageCardContent = content
        layoutPageCard()
        layoutIfNeeded()

        card.alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        card.isHidden = false
        UIView.animate(withDuration: ZControlMetrics.panelFadeDuration, delay: 0,
                       options: [.beginFromCurrentState, .curveEaseOut]) {
            card.alpha = 1
            card.transform = .identity
        }
        updateProbe()
        // App-side open time: the tap that called this → the card laid out and shown. The acceptance reads ≤120 ms.
        NSLog("[ZControl] card open title=%@ frame=%@ content=%@ first=%.1fms cards=%d",
              title, NSCoder.string(for: card.frame), NSCoder.string(for: content.view.bounds),
              (CFAbsoluteTimeGetCurrent() - started) * 1000, pageCardCount())
    }

    private func pageCardCount() -> Int {
        subviews.filter { $0.accessibilityIdentifier == "zcontrol.card" }.count
    }

    /// Two panels wide and a little taller than one: the settings pages are longer than the palette, so the card scrolls
    /// inside instead of shrinking its controls. Centred on the screen, never docked to the bottom.
    private func layoutPageCard() {
        guard let card = pageCard else { return }
        let physical = physicalBounds
        let margin = max(24, ZControlSpec.pt(24))
        let width = min(physical.width - margin * 2, ZControlSpec.metrics.panelWidthMeasured * 2)
        let height = min(physical.height - margin * 2, ZControlSpec.metrics.panelHeightMeasured + 60)
        card.frame = CGRect(x: physical.midX - width / 2, y: physical.midY - height / 2,
                            width: width, height: height)
        ZGlass.frame(card, radius: ZControlSpec.metrics.panelRadiusMeasured)
        card.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner,
                                    .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
    }

    @objc private func pageCardCloseTapped() { dismissPageCard(reason: "button") }

    /// Fades the card out and takes it out of the hierarchy: no transparent layer stays behind to eat touches.
    /// `consumed` says whether the dismissing tap was swallowed (it is for an outside tap on a settings card).
    private func dismissPageCard(reason: String, consumed: Bool = false) {
        guard let card = pageCard else { return }
        let content = pageCardContent
        pageCard = nil
        pageCardContent = nil
        UIView.animate(withDuration: ZControlMetrics.panelFadeDuration, delay: 0,
                       options: [.beginFromCurrentState, .curveEaseIn]) {
            card.alpha = 0
            card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        } completion: { [weak self] _ in
            content?.willMove(toParent: nil)
            content?.view.removeFromSuperview()
            content?.removeFromParent()
            card.removeFromSuperview()
            self?.updateProbe()
            NSLog("[ZControl] card closed reason=%@ consumed=%d cards=%d",
                  reason, consumed ? 1 : 0, self?.pageCardCount() ?? 0)
        }
    }

    private func askExit() {
        guard let host else { return }
        let alert = UIAlertController(title: HubLanguage.text("Exit game"),
                                      message: HubLanguage.text("Quit the game? Saves are not touched."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: HubLanguage.text("Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: HubLanguage.text("Exit game"), style: .destructive) { [weak self] _ in
            self?.releaseAllInputs()
            eushully_ios_exit_game()
        })
        host.present(alert, animated: true)
    }


    // MARK: - The guide (#W270)

    /// Opens the guide's source chooser; the window, its capsule and the reading positions are `ZGuideView`'s.
    private func openGuide() {
        NSLog("[ZControl] guide entry tapped")
        closeMenu()
        guard let host else { return }
        ZControlSpec.scale = designScale
        if guide == nil { guide = ZGuideView(host: host, gameID: game.id, barEdge: placement.edge) }
        guard let guide else { return }
        guide.setBarEdge(placement.edge)
        if guide.superview == nil { addSubview(guide) }
        guide.frame = bounds
        // A guide that already has a document reopens on it; only an empty one asks for a source (2026-12-07).
        if !guide.reopenLastDocument() {
            guide.presentSourcePicker()
        }
    }

    // MARK: - Hiding

    private func hideControls() {
        closeMenu()
        closePanel()
        releaseAllInputs()
        // Only the gamepad/keyboard surface goes away: the bar (or the floating icon) stays on screen, and tapping it
        // brings the pad back, which is the rule the product owner set (#W1180).
        controlsHidden = true
        expanded = false
        sideRow.isHidden = true
        leftColumn.isHidden = true
        rightColumn.isHidden = true
        panel.isHidden = true
        menu.isHidden = true
        mouseLayer.isHidden = true
        cursor.isHidden = true
        // A full screen swipe on the host view, installed only while hidden: the overlay passes touches through in that
        // state, so a recogniser on the overlay itself would never fire.
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(onRestoreSwipe))
        swipe.direction = .down
        host?.view.addGestureRecognizer(swipe)
        restoreSwipe = swipe
        NSLog("[ZControl] hide controls barVisible=%@ barHitVisible=%@ padHidden=%@ cursorHidden=%@",
              bar.isHidden ? "no" : "yes", barHit.isHidden ? "no" : "yes",
              sideRow.isHidden ? "yes" : "no", cursor.isHidden ? "yes" : "no")
        UIAccessibility.post(notification: .announcement,
                             argument: HubLanguage.text("Controls hidden. Tap the bar to restore."))
    }

    private func restoreControls(openColumn: Bool) {
        guard controlsHidden else { return }
        controlsHidden = false
        if let swipe = restoreSwipe {
            host?.view.removeGestureRecognizer(swipe)
            restoreSwipe = nil
        }
        bar.isHidden = false
        barHit.isHidden = false
        bar.alpha = 1
        if openColumn { expanded = true }
        layoutBar()
        layoutExpanded()
        applyMouseMode(mouseMode)
        updateProbe()
        NSLog("[ZControl] controls restored barHidden=%@ padHidden=%@",
              bar.isHidden ? "yes" : "no", mouseLayer.isHidden ? "yes" : "no")
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text("Controls restored"))
    }

    @objc private func onRestoreSwipe(_ recognizer: UISwipeGestureRecognizer) {
        restoreControls(openColumn: false)
    }

    // MARK: - Mouse mode (kept from the previous round)

    private func buildMouseLayer() {
        mouseLayer.backgroundColor = .clear
        mouseLayer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        mouseLayer.isMultipleTouchEnabled = true
        mouseLayer.isHidden = true
        // Touches are handled by the surface itself: no recogniser can cancel the click (#W1161 1).
        mouseLayer.onTouchDown = { [weak self] point in
            guard let self, self.mouseMode, !self.controlsHidden else { return }
            // No move here: this is only where the deltas of this press start, so the pointer stays where it is.
            self.lastMousePoint = point
            NSLog("[ZControl] mouse down at=(%.1f,%.1f) cursor=(%.4f,%.4f)",
                  point.x, point.y, self.cursorPoint.x, self.cursorPoint.y)
        }
        mouseLayer.onClick = { [weak self] point, duration, travel, taps in
            guard let self else { return }
            guard self.mouseMode, !self.controlsHidden else {
                NSLog("[ZControl] mouse click skipped mouseMode=%@ hidden=%@",
                      self.mouseMode ? "yes" : "no", self.controlsHidden ? "yes" : "no")
                return
            }
            // Tap = click where the pointer already is; the finger's absolute position is not a cursor position
            // (2026-12-07: the old moveCursor here made a tap also move the pointer).
            let before = self.cursorPoint
            let (x, y) = self.cursorPixels()
            // One line for the tap path: the engine coordinates, the pointer it used, and before/after so "a tap did not
            // move the pointer" is visible in the same line (2026-12-07).
            NSLog("[ZControl] mouse tap -> click engine=(%d,%d) cursor=(%.4f,%.4f) cursorBefore=(%.4f,%.4f) "
                  + "cursorAfter=(%.4f,%.4f) at=(%.1f,%.1f) dt=%.0fms travel=%.1f tap=%d",
                  x, y, self.cursorPoint.x, self.cursorPoint.y, before.x, before.y,
                  self.cursorPoint.x, self.cursorPoint.y, point.x, point.y,
                  duration * 1000, travel, taps)
            self.leftClick()
        }
        mouseLayer.onRightClick = { [weak self] point in
            guard let self, self.mouseMode, !self.controlsHidden else { return }
            // Two-finger tap = right click at the pointer, with the pointer left alone.
            let (x, y) = self.cursorPixels()
            NSLog("[ZControl] mouse right click engine=(%d,%d) cursor=(%.4f,%.4f) at=(%.1f,%.1f)",
                  x, y, self.cursorPoint.x, self.cursorPoint.y, point.x, point.y)
            self.rightClick()
        }
        mouseLayer.onScroll = { [weak self] steps in
            guard let self, self.mouseMode, !self.controlsHidden else { return }
            ome_input_mouse_wheel(Int32(120 * steps))
            NSLog("[ZControl] mouse scroll steps=%d", steps)
        }
        mouseLayer.onMove = { [weak self] point in
            guard let self, self.mouseMode, !self.controlsHidden else { return }
            self.moveCursor(to: point)
        }
        insertSubview(mouseLayer, at: 0)
    }

    /// Moves the virtual cursor by the finger's delta, scaled by the mouse speed: ZS is a trackpad, so only the movement
    /// maps to the screen, not the absolute touch position (#W1173 4).
    private func moveCursor(to point: CGPoint) {
        let size = canvas()
        let fit = min(bounds.width / size.width, bounds.height / size.height)
        guard fit > 0 else { return }
        let delta = CGPoint(x: point.x - lastMousePoint.x, y: point.y - lastMousePoint.y)
        lastMousePoint = point
        cursorPoint.x = min(1, max(0, cursorPoint.x + delta.x * speed.scale / (size.width * fit)))
        cursorPoint.y = min(1, max(0, cursorPoint.y + delta.y * speed.scale / (size.height * fit)))
        layoutCursor()
        let (x, y) = cursorPixels()
        ome_input_pointer_move(x, y)
        // The slide evidence: the finger delta and the cursor delta it produced, in the same units (normalised cursor
        // space), so "cursor moved ≈ finger moved × speed" can be checked without guessing.
        if ZControlOverlay.perfTrace {
            NSLog("[ZControl] mouse move fingerDelta=(%.1f,%.1f)pt cursor=(%.4f,%.4f) engine=(%d,%d)",
                  delta.x, delta.y, cursorPoint.x, cursorPoint.y, x, y)
        }
    }

    private func buildCursor() {
        cursor.bounds = CGRect(x: 0, y: 0, width: 14, height: 14)
        cursor.layer.cornerRadius = 7
        cursor.layer.borderWidth = 2
        cursor.layer.borderColor = UIColor.white.withAlphaComponent(0.95).cgColor
        cursor.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        cursor.isUserInteractionEnabled = false
        cursor.isHidden = true
        addSubview(cursor)
    }

    /// The pointer's speed step, saved; the button in the tools group walks the three steps.
    private func cycleSpeed() {
        speed = speed.next
        defaults.set(speed.rawValue, forKey: "zcontrol.speed")
        UIAccessibility.post(notification: .announcement, argument: speed.title)
    }

    private func toggleMouseMode() {
        applyMouseMode(!mouseMode)
        UIAccessibility.post(notification: .announcement,
                             argument: HubLanguage.text(mouseMode ? "Mouse mode on" : "Mouse mode off"))
    }

    private func applyMouseMode(_ on: Bool) {
        mouseMode = on
        defaults.set(on, forKey: mouseKey)
        mouseLayer.isHidden = !on || controlsHidden
        cursor.isHidden = !on || controlsHidden
        layoutCursor()
    }

    private func canvas() -> CGSize {
        var width: Int32 = 0
        var height: Int32 = 0
        eushully_ios_canvas_size(&width, &height)
        return CGSize(width: max(1, CGFloat(width)), height: max(1, CGFloat(height)))
    }

    private func cursorPixels() -> (Int32, Int32) {
        let size = canvas()
        return (Int32((cursorPoint.x * (size.width - 1)).rounded()),
                Int32((cursorPoint.y * (size.height - 1)).rounded()))
    }

    private func layoutCursor() {
        let size = canvas()
        let fit = min(bounds.width / size.width, bounds.height / size.height)
        cursor.center = CGPoint(x: bounds.midX + (cursorPoint.x - 0.5) * size.width * fit,
                                y: bounds.midY + (cursorPoint.y - 0.5) * size.height * fit)
        cursor.isHidden = !mouseMode || controlsHidden
        if !cursor.isHidden { bringSubviewToFront(cursor) }
    }

    func movePointer(x: Int32, y: Int32) {
        let size = canvas()
        cursorPoint = CGPoint(x: CGFloat(x) / max(1, size.width - 1),
                              y: CGFloat(y) / max(1, size.height - 1))
        layoutCursor()
    }






    @objc private func releaseAllInputs() {
        // The mouse surface synthesises its own down/up, so there is no armed button to release here; the engine still
        // gets a cancel so nothing stays held (#W1161 1).
        ome_input_cancel_touch()
    }

    // MARK: - Character keyboard (kept; opened from the panel's Keyboard button)

    /// ZS's toolbar above the system keyboard: Esc / Ctrl / Alt / Shift / Tab / four arrows / Delete / Return / Fn, and Fn
    /// swaps the row for F1–F12. Twelve items in the first page (#W503 2).
    private func buildKeyboardToolbar() {
        let toolbar = UIInputView(frame: CGRect(x: 0, y: 0, width: 0, height: 44),
                                  inputViewStyle: .keyboard)
        toolbar.allowsSelfSizing = true
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 6
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        toolbar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: toolbar.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: toolbar.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: toolbar.bottomAnchor, constant: -6)
        ])
        let items: [(String, Int32?, Selector?)] = [
            ("Esc", 27, nil), ("Ctrl", 17, nil), ("Alt", 18, nil), ("Shift", 16, nil), ("Tab", 9, nil),
            ("←", 37, nil), ("↑", 38, nil), ("↓", 40, nil), ("→", 39, nil),
            ("⌫", 8, nil), (HubLanguage.text("Done"), 13, nil), ("Fn", nil, #selector(toggleFunctionRow))
        ]
        for (title, code, action) in items {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            button.tintColor = .white   // the accessory toolbar sits on the system keyboard, not on our glass
            if let code {
                button.tag = Int(code)
                button.addTarget(self, action: #selector(toolbarKey(_:)), for: .touchUpInside)
            } else if let action {
                button.addTarget(self, action: action, for: .touchUpInside)
            }
            attachPressFeedback(button)
            stack.addArrangedSubview(button)
        }
        keyboardToolbar = toolbar
        keyboardToolbarStack = stack
        keyboardField.inputAccessoryView = toolbar
        NSLog("[ZControl] keyboard toolbar items=%d", items.count)
    }

    @objc private func toolbarKey(_ sender: UIButton) {
        let code = Int32(sender.tag)
        ome_input_key(code, 1)
        ome_input_key(code, 0)
    }

    /// Fn swaps the toolbar row for F1–F12 and back.
    @objc private func toggleFunctionRow() {
        guard let stack = keyboardToolbarStack else { return }
        functionRow.toggle()
        for view in stack.arrangedSubviews { view.removeFromSuperview() }
        let titles: [(String, Int32)] = functionRow
            ? (1...12).map { ("F\($0)", Int32(111 + $0)) }
            : [("Esc", Int32(27)), ("Ctrl", Int32(17)), ("Alt", Int32(18)), ("Shift", Int32(16)),
               ("Tab", Int32(9)), ("←", Int32(37)), ("↑", Int32(38)), ("↓", Int32(40)), ("→", Int32(39)),
               ("⌫", Int32(8)), (HubLanguage.text("Done"), Int32(13))]
        for (title, code) in titles {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            button.tintColor = .white
            button.tag = Int(code)
            button.addTarget(self, action: #selector(toolbarKey(_:)), for: .touchUpInside)
            attachPressFeedback(button)
            stack.addArrangedSubview(button)
        }
        if !functionRow {
            let fn = UIButton(type: .system)
            fn.setTitle("Fn", for: .normal)
            fn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            fn.tintColor = .white
            fn.addTarget(self, action: #selector(toggleFunctionRow), for: .touchUpInside)
            attachPressFeedback(fn)
            stack.addArrangedSubview(fn)
        }
        NSLog("[ZControl] keyboard toolbar page=%@", functionRow ? "F1-F12" : "keys")
    }

    private func buildSystemKeyboardField() {
        keyboardField.frame = CGRect(x: 0, y: bounds.height - 1, width: 1, height: 1)
        keyboardField.alpha = 0.01
        keyboardField.autocorrectionType = .no
        keyboardField.autocapitalizationType = .none
        keyboardField.spellCheckingType = .no
        keyboardField.smartQuotesType = .no
        keyboardField.smartDashesType = .no
        keyboardField.keyboardType = .asciiCapable
        keyboardField.returnKeyType = .done
        keyboardField.delegate = self
        keyboardField.accessibilityIdentifier = "zcontrol.keyboard.field"
        addSubview(keyboardField)

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChange(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    /// Shows the system keyboard (the panel's Keyboard button) or dismisses it.
    @objc private func toggleSystemKeyboard() {
        if keyboardField.isFirstResponder {
            keyboardField.resignFirstResponder()
        } else {
            keyboardField.becomeFirstResponder()
        }
    }

    @objc private func keyboardWillChange(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let overlap = max(0, bounds.maxY - frame.minY)
        applyKeyboardOverlap(overlap, notification: notification)
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        applyKeyboardOverlap(0, notification: notification)
    }

    /// Lifts the palette and the bar above the keyboard, and says where they were and where they went (#W486 1b).
    private func applyKeyboardOverlap(_ overlap: CGFloat, notification: Notification) {
        guard abs(overlap - keyboardOverlap) > 0.5 else { return }
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let before = "panel=%@ bar=%@"
        keyboardOverlap = overlap
        NSLog("[ZControl] keyboard overlap=%.1f before " + before,
              overlap, NSCoder.string(for: panel.frame), NSCoder.string(for: bar.frame))
        UIView.animate(withDuration: duration, delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
            if !self.panel.isHidden { self.layoutPanelCard() }
            self.layoutBar()
            self.layoutExpanded()
        } completion: { _ in
            NSLog("[ZControl] keyboard overlap=%.1f after panel=%@ bar=%@", overlap,
                  NSCoder.string(for: self.panel.frame), NSCoder.string(for: self.bar.frame))
        }
    }






    // MARK: - Lifecycle


    /// Only the chrome takes touches: outside the bar, the columns, the menu, the panel, the keyboard, the guide and (in
    /// mouse mode) the mouse layer, the touch goes to the game, exactly like the guide window's own rect rule.
    /// Whether a point falls on any overlay that is currently visible. Used by hitTest to decide what "outside" means.
    private func isVisibleChrome(_ point: CGPoint) -> Bool {
        if barBand().contains(point) { return true }
        let overlays: [UIView] = [panel, menu, sideRow, leftColumn, rightColumn]
        for view in overlays where !view.isHidden && view.frame.contains(point) { return true }
        // A secondary page lives on its own glass card; inside it is chrome, outside it closes like the panel does.
        if let pageCard, !pageCard.isHidden, pageCard.frame.contains(point) { return true }
        // The system keyboard is chrome too: it lives in another window, so a tap on it used to look "outside" and
        // closed the palette while swallowing the character (#W635 P0).
        if keyboardOverlap > 0 && point.y > bounds.maxY - keyboardOverlap { return true }
        if let guide, guide.hitTest(point, with: nil) != nil { return true }
        return false
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // A page card owns the whole screen while it is open: any point outside it dismisses the card and the tap is
        // swallowed. This comes before the bar, the columns, the panel and the menu, so those cannot act behind the card
        // (the panel can still be open underneath, and its exposed strip must not take the tap) — review, 2026-12-07.
        if let card = pageCard, !card.isHidden, !card.frame.contains(point) {
            DispatchQueue.main.async { [weak self] in
                self?.dismissPageCard(reason: "outside", consumed: true)
            }
            return self
        }
        // Hidden means "gamepad UI off", not "bar off": the bar (or the floating icon) must stay tappable so the player
        // can always bring the controls back (#W1180).
        if controlsHidden {
            return barBand().contains(point) ? self : nil
        }
        // "Outside" must mean outside every visible overlay: the palette, the menu, the button column and the bar band.
        // Both the palette and the long-press menu close on an outside tap and let the tap through to the game, which is
        // the rule the palette already used (#W367 P0, #W515 3).
        if !isVisibleChrome(point) {
            if !panel.isHidden {
                DispatchQueue.main.async { [weak self] in self?.closePanel() }
                return nil
            }
            if !menu.isHidden {
                DispatchQueue.main.async { [weak self] in self?.closeMenu() }
                return nil
            }
        }
        if ZControlOverlay.touchTrace {
            NSLog("[ZControl] hitTest point=(%.0f,%.0f) frame=%@ bar=%@ band=%@",
                  point.x, point.y, NSCoder.string(for: frame),
                  NSCoder.string(for: bar.frame), NSCoder.string(for: barBand()))
        }
        if barBand().contains(point) { return self }
        let chrome: [UIView] = [panel, menu, barHit, bar, sideRow, leftColumn, rightColumn]
        if mouseMode, mouseLayer.frame.contains(point) { return super.hitTest(point, with: event) }
        for view in chrome where !view.isHidden && view.frame.contains(point) {
            return super.hitTest(point, with: event)
        }
        if let pageCard, !pageCard.isHidden, pageCard.frame.contains(point) {
            return super.hitTest(point, with: event)
        }
        // The guide answers for itself: it returns nil outside its own window (or capsule), and that is what lets the
        // touch fall through to the game instead of stopping on this transparent layer.
        if let guide, let hit = guide.hitTest(point, with: event) { return hit }
        return nil
    }

    /// Tears the sized chrome down and builds it again with the current scale: a constraint can be created only once,
    /// so the only correct response to a scale change is a rebuild.
    private func rebuildChrome() {
        // A portrait first frame must not freeze the layout: the game enters landscape and comes back through here.
        guard bounds.width > bounds.height else { return }
        if chromeBuilt {
            for view in [bar, barHit, menu, panel, sideRow, leftColumn, rightColumn, mouseLayer, cursor] as [UIView] {
                view.gestureRecognizers?.forEach(view.removeGestureRecognizer)
                view.removeFromSuperview()
            }
            sideButtons = []
            NSLog("[ZControl] rebuild chrome scaleBefore=%.4f scaleAfter=%.4f", chromeScale, ZControlSpec.scale)
        } else {
            NSLog("[ZControl] build chrome scale=%.4f width=%.1f", ZControlSpec.scale, bounds.width)
        }
        buildCursor()
        buildBar()
        buildSideRow()
        buildMenu()
        buildPanel()
        buildMouseLayer()
        buildSystemKeyboardField()
        buildKeyboardToolbar()
        applyForm()
        applyMouseMode(mouseMode)
        chromeBuilt = true
        // The bar carries tap + hold + drag, the mouse layer carries five: a duplicate build would double the effects.
        // The bar's gestures live on the overlay itself now, so the band has none.
        assert(gestureRecognizers?.count == 1, "the bar's single gesture must be installed once")
        NSLog("[ZControl] chrome built gesturesBar=%d gesturesMouse=%d",
              barHit.gestureRecognizers?.count ?? 0, mouseLayer.gestureRecognizers?.count ?? 0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = designScale
        ZControlSpec.scale = scale
        if !chromeBuilt || abs(scale - chromeScale) > 0.001 {
            chromeScale = scale
            rebuildChrome()
        }
        if let window, superview === window, window.subviews.last !== self {
            window.bringSubviewToFront(self)
        }
        // A view only receives touches inside its own bounds. When this overlay was added to the window while sized to the
        // (letterboxed) game view, the bar sat outside its own frame: visible, but untouchable. Fill the container.
        if let superview, frame != superview.bounds {
            frame = superview.bounds
        }
        applyProbeIdentifiers()
        mouseLayer.frame = bounds
        layoutBar()
        layoutExpanded()
        layoutCursor()
        if !panel.isHidden { layoutPanelCard() }
        layoutPageCard()
    }

    func finish() {
        releaseAllInputs()
        if let swipe = restoreSwipe { host?.view.removeGestureRecognizer(swipe) }
        NotificationCenter.default.removeObserver(self)
        removeFromSuperview()
    }

    /// Called from the host's frame callback: a playing movie hides the controls.
    func tick() {
        let movie = ome_is_modal_movie_playing() != 0
        guard movie != movieVisible else { return }
        movieVisible = movie
        guard !controlsHidden else { return }
        bar.isHidden = movie
        sideRow.isHidden = movie || !expanded
        leftColumn.isHidden = movie || !expanded
        rightColumn.isHidden = movie || !expanded
        panel.isHidden = true
        menu.isHidden = true
        mouseLayer.isHidden = movie || !mouseMode
        cursor.isHidden = movie || !mouseMode
        if movie { releaseAllInputs() }
    }

    private var movieVisible = false
}

extension ZControlOverlay {
    /// The system keyboard commits text here. Composing text (a Chinese IME's marked range) never reaches the game: only
    /// a committed character is forwarded, as its virtual key code (#W486 1c).
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange,
                   replacementString string: String) -> Bool {
        if textField.markedTextRange != nil { return false }
        if string.isEmpty {
            sendKeyCode(8)                       // backspace
            return false
        }
        if string == "\n" {
            sendKeyCode(13)
            return false
        }
        for scalar in string.unicodeScalars {
            if let code = ZKeyMap.virtualKey(for: scalar) {
                sendKeyCode(code)
            }
        }
        return false
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendKeyCode(13)
        return false
    }

    /// One press-and-release of a virtual key.
    fileprivate func sendKeyCode(_ code: Int32) {
        ome_input_key(code, 1)
        ome_input_key(code, 0)
    }
}
