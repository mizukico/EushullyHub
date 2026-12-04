import SwiftUI
import UIKit

// MARK: - The key table (one file: a new key is one line)

enum ZPadPage {
    case keys, text
}

enum ZInput {
    /// A Win32 virtual key, pressed and released as the button is.
    case key(Int32)
    /// A virtual key that needs Shift held (underscore, at sign).
    case shifted(Int32)
    /// A mouse button: 0 = left, 1 = right.
    case mouse(Int32)
    /// A wheel notch: -120 up, +120 down.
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
    /// The whole table. Adding F11 or F12 is one more line here and nothing else.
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
        ZKeySpec(id: "mouse-left", title: "L", input: .mouse(0), hold: false, page: .keys),
        ZKeySpec(id: "mouse-right", title: "R", input: .mouse(1), hold: false, page: .keys),
        ZKeySpec(id: "wheel-up", title: "Wheel ↑", input: .wheel(-120), hold: false, page: .keys),
        ZKeySpec(id: "wheel-down", title: "Wheel ↓", input: .wheel(120), hold: false, page: .keys),
        ZKeySpec(id: "f5", title: "F5", input: .key(116), hold: false, page: .keys),
        ZKeySpec(id: "f9", title: "F9", input: .key(120), hold: false, page: .keys),
        ZKeySpec(id: "page-up", title: "PgUp", input: .key(33), hold: false, page: .keys),
        ZKeySpec(id: "page-down", title: "PgDn", input: .key(34), hold: false, page: .keys),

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

// MARK: - Placement (pure rules: what a drag snaps to, and how it reads back)

enum ZEdge: String {
    case left, right, top, bottom
}

struct ZPlacement: Equatable {
    var edge: ZEdge
    var offset: CGFloat

    static let initial = ZPlacement(edge: .right, offset: 0.33)

    var text: String { "edge=\(edge.rawValue);offset=\(String(format: "%.3f", offset))" }

    static func parse(_ text: String?) -> ZPlacement {
        guard let text else { return .initial }
        var edge = ZEdge.right
        var offset = CGFloat(0.33)
        for part in text.split(separator: ";") {
            let halves = part.split(separator: "=", maxSplits: 1)
            guard halves.count == 2 else { continue }
            let name = String(halves[0]).trimmingCharacters(in: .whitespaces)
            let value = String(halves[1]).trimmingCharacters(in: .whitespaces)
            if name == "edge", let parsed = ZEdge(rawValue: value) { edge = parsed }
            if name == "offset", let number = Double(value) { offset = CGFloat(min(1, max(0, number))) }
        }
        return ZPlacement(edge: edge, offset: offset)
    }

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

// MARK: - Glass (values from docs/CONTROL-PAD-STYLE.md)

enum ZGlass {
    static let fill = UIColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 0.72)
    static let border = UIColor(white: 0.88, alpha: 0.35)
    static let radiusPanel: CGFloat = 14
    static let radiusButton: CGFloat = 10

    /// Blur + fill + border: one glass panel. The blur is a real `UIBlurEffect`; nothing depends on it to be legible.
    static func makePanel(radius: CGFloat = radiusPanel) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
        view.translatesAutoresizingMaskIntoConstraints = true
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        view.layer.masksToBounds = true
        view.layer.borderWidth = 1 / UIScreen.main.scale
        view.layer.borderColor = border.cgColor
        let fillView = UIView()
        fillView.backgroundColor = fill
        fillView.isUserInteractionEnabled = false
        fillView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.contentView.addSubview(fillView)
        return view
    }

    static func styleButton(_ view: UIView, radius: CGFloat = radiusButton) {
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        view.layer.borderWidth = 1 / UIScreen.main.scale
        view.layer.borderColor = border.cgColor
        view.backgroundColor = fill
    }
}


// MARK: - The spec (one place for the numbers and the menu: the GDScript port mirrors this file)

/// What the panel looks like and what its menu offers. Everything here is data: the layout, the gesture speeds and the
/// menu rows come from it, so porting the layer to a Godot project means translating this one table.
enum ZControlSpec {
    static let barThickness: CGFloat = 46
    static let barLengthShare: CGFloat = 0.42
    static let barLengthMax: CGFloat = 210
    static let barMenuWidth: CGFloat = 190
    static let menuRowHeight: CGFloat = 40
    static let menuPadding: CGFloat = 8
    static let dialogueBandShare: CGFloat = 0.22
    static let dialogueBandMax: CGFloat = 140
    static let holdDragDelay: TimeInterval = 0.35
    static let scrollNotchPixels: CGFloat = 26
    static let keyRepeatNotchPixels: CGFloat = 2

    /// The menu, in order. `id` is what `ZControlOverlay.choose(_:)` switches on.
    static let menu: [(id: String, title: String)] = [
        ("modifier", "Modifier"),
        ("gamepad", "Gamepad and touch controls"),
        ("right-click", "Right click"),
        ("screenshot", "Screenshot"),
        ("title", "Return to title"),
        ("skip", "Ctrl skip"),
        ("hide", "Hide controls"),
        ("mouse", "Mouse mode"),
        ("keyboard", "Keyboard"),
        ("speed", "Cursor speed"),
        ("quit", "Exit game")
    ]
}

// MARK: - The overlay

/// The ZScripter-style control layer (#W264): a thin draggable bar, a long-press menu, a touch-to-mouse layer and a
/// character keyboard. It sends exactly the events the old on-screen pad sent (`ome_input_key`,
/// `ome_input_mouse_button`, `ome_input_mouse_wheel`, `ome_input_pointer_move`), so the engine sees no difference.
final class ZControlOverlay: UIView {
    private weak var host: UIViewController?
    private weak var runtime: RuntimeGamepad?
    private let game: InstalledGame
    private let defaults = UserDefaults.standard

    private let bar = ZGlass.makePanel()
    private let barStack = UIStackView()
    private var placement: ZPlacement
    private var dragOrigin: CGPoint = .zero

    private let menu = ZGlass.makePanel()
    private let menuStack = UIStackView()

    private let keyboard = ZGlass.makePanel()
    private let keyboardStack = UIStackView()

    private let mouseLayer = UIView()
    private let cursor = UIView()
    private var cursorPoint = CGPoint(x: 0.5, y: 0.5)
    private var speed: ZCursorSpeed

    private var dragArmed = false
    private var twoFingerMoved = false
    private var twoFingerAnchor: CGPoint = .zero
    private var wheelAccumulator: CGFloat = 0

    private var controlsHidden = false
    private var mouseMode = false
    private var restoreSwipe: UISwipeGestureRecognizer?

    private var barKey: String { "zcontrol.bar.\(game.id)" }
    private var speedKey: String { "zcontrol.speed" }
    private var mouseKey: String { "zcontrol.mouse.\(game.id)" }

    init(host: UIViewController, game: InstalledGame, runtime: RuntimeGamepad?) {
        self.host = host
        self.game = game
        self.runtime = runtime
        placement = ZPlacement.parse(UserDefaults.standard.string(forKey: "zcontrol.bar.\(game.id)"))
        speed = ZCursorSpeed(rawValue: UserDefaults.standard.string(forKey: "zcontrol.speed") ?? "") ?? .normal
        super.init(frame: host.view.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        mouseMode = UserDefaults.standard.bool(forKey: "zcontrol.mouse.\(game.id)")
        buildCursor()
        buildBar()
        buildMenu()
        buildKeyboard()
        buildMouseLayer()
        applyPlacement()
        applyMouseMode(mouseMode)
        NotificationCenter.default.addObserver(self, selector: #selector(releaseAllInputs),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private var safeBounds: CGRect { bounds.inset(by: safeAreaInsets) }

    // MARK: - Bar

    private func buildBar() {
        barStack.axis = .vertical
        barStack.alignment = .fill
        barStack.distribution = .fillEqually
        barStack.spacing = 4
        barStack.translatesAutoresizingMaskIntoConstraints = false
        bar.contentView.addSubview(barStack)
        NSLayoutConstraint.activate([
            barStack.leadingAnchor.constraint(equalTo: bar.contentView.leadingAnchor, constant: 4),
            barStack.trailingAnchor.constraint(equalTo: bar.contentView.trailingAnchor, constant: -4),
            barStack.topAnchor.constraint(equalTo: bar.contentView.topAnchor, constant: 4),
            barStack.bottomAnchor.constraint(equalTo: bar.contentView.bottomAnchor, constant: -4)
        ])

        let handle = makeBarButton("⠿", action: nil)
        handle.accessibilityLabel = HubLanguage.text("Drag controls")
        barStack.addArrangedSubview(handle)

        let keys = makeBarButton("⌨", action: #selector(toggleKeyboard))
        keys.accessibilityLabel = HubLanguage.text("Keyboard")
        barStack.addArrangedSubview(keys)

        let mouse = makeBarButton("🖱", action: #selector(toggleMouseModeAction))
        mouse.accessibilityLabel = HubLanguage.text("Mouse mode")
        barStack.addArrangedSubview(mouse)

        let more = makeBarButton("⋯", action: #selector(openMenu))
        more.accessibilityLabel = HubLanguage.text("Game menu")
        barStack.addArrangedSubview(more)

        bar.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(onLongPress)))
        let drag = UIPanGestureRecognizer(target: self, action: #selector(onBarDrag))
        drag.maximumNumberOfTouches = 1
        bar.addGestureRecognizer(drag)
        addSubview(bar)
    }

    private func makeBarButton(_ title: String, action: Selector?) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(.white.withAlphaComponent(0.45), for: .disabled)
        button.translatesAutoresizingMaskIntoConstraints = true
        ZGlass.styleButton(button)
        if let action {
            button.addTarget(self, action: action, for: .touchUpInside)
        }
        return button
    }

    private func applyPlacement() {
        let safe = safeBounds
        let thickness = ZControlSpec.barThickness
        let length = min(safe.height * ZControlSpec.barLengthShare, ZControlSpec.barLengthMax)
        let horizontal = placement.edge == .top || placement.edge == .bottom
        let width = horizontal ? min(safe.width, ZControlSpec.barLengthMax) : thickness
        let height = horizontal ? thickness : length
        let along = horizontal ? max(0, safe.width - width) : max(0, safe.height - height)
        var origin: CGPoint
        switch placement.edge {
        case .left: origin = CGPoint(x: safe.minX, y: safe.minY + along * placement.offset)
        case .right: origin = CGPoint(x: safe.maxX - width, y: safe.minY + along * placement.offset)
        case .top: origin = CGPoint(x: safe.minX + along * placement.offset, y: safe.minY)
        case .bottom: origin = CGPoint(x: safe.minX + along * placement.offset, y: safe.maxY - height)
        }
        // The dialogue box sits along the bottom; the bar never covers the last fifth of the screen.
        let band = safe.maxY - min(ZControlSpec.dialogueBandMax, safe.height * ZControlSpec.dialogueBandShare)
        if origin.y + height > band { origin.y = band - height }
        bar.frame = CGRect(x: origin.x, y: origin.y, width: width, height: height)
        barStack.axis = horizontal ? .horizontal : .vertical
        placeMenu()
    }

    // MARK: - Dragging the bar

    @objc private func onBarDrag(_ recognizer: UIPanGestureRecognizer) {
        guard !controlsHidden else { return }
        let safe = safeBounds
        switch recognizer.state {
        case .began:
            dragOrigin = bar.frame.origin
        case .changed:
            let translation = recognizer.translation(in: self)
            let moved = CGPoint(x: dragOrigin.x + translation.x, y: dragOrigin.y + translation.y)
            bar.frame.origin = CGPoint(x: min(max(safe.minX, moved.x), max(safe.minX, safe.maxX - bar.frame.width)),
                                       y: min(max(safe.minY, moved.y), max(safe.minY, safe.maxY - bar.frame.height)))
        case .ended, .cancelled, .failed:
            placement = ZPlacement.snap(centre: CGPoint(x: bar.frame.midX, y: bar.frame.midY), safe: safe)
            defaults.set(placement.text, forKey: barKey)
            applyPlacement()
            UIAccessibility.post(notification: .announcement, argument: HubLanguage.text("Controls docked"))
        default:
            break
        }
    }

    @objc private func onLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        openMenu()
    }

    // MARK: - Menu

    private func buildMenu() {
        menuStack.axis = .vertical
        menuStack.spacing = 6
        menuStack.translatesAutoresizingMaskIntoConstraints = false
        menu.contentView.addSubview(menuStack)
        NSLayoutConstraint.activate([
            menuStack.leadingAnchor.constraint(equalTo: menu.contentView.leadingAnchor, constant: 8),
            menuStack.trailingAnchor.constraint(equalTo: menu.contentView.trailingAnchor, constant: -8),
            menuStack.topAnchor.constraint(equalTo: menu.contentView.topAnchor, constant: 8),
            menuStack.bottomAnchor.constraint(equalTo: menu.contentView.bottomAnchor, constant: -8)
        ])

        // Built from ZControlSpec.menu: the old in-game menu's entries are all here, in the same order as the spec.
        for row in ZControlSpec.menu {
            addMenuRow(HubLanguage.text(row.title), #selector(menuRowTapped(_:)), id: row.id)
        }

        menu.isHidden = true
        addSubview(menu)
    }

    private func addMenuRow(_ title: String, _ action: Selector, id: String) {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.accessibilityIdentifier = id
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: ZControlSpec.menuRowHeight - 4).isActive = true
        ZGlass.styleButton(button)
        button.addTarget(self, action: action, for: .touchUpInside)
        menuStack.addArrangedSubview(button)
    }

    /// One row of the spec's menu: the id decides what happens, so the order can change without touching behaviour.
    @objc private func menuRowTapped(_ sender: UIButton) {
        closeMenu()
        switch sender.accessibilityIdentifier {
        case "modifier": presentModifier()
        case "gamepad": presentGamepadSettings()
        case "right-click": rightClick()
        case "screenshot": runtime?.screenshot()
        case "title": ome_request_return_to_title()
        case "skip": runtime?.toggleSkip()
        case "hide": hideControls()
        case "mouse": toggleMouseModeAction()
        case "keyboard": toggleKeyboard()
        case "speed": cycleSpeed()
        case "quit": askQuit()
        default: break
        }
    }

    // MARK: - The entries the old in-game menu had (they must not disappear)

    /// The in-game modifier, presented live exactly as `RuntimeGameMenu` did: it writes to the running game.
    private func presentModifier() {
        guard let host else { return }
        let view = NavigationView {
            GameModifierView(game: game, live: true)
                .navigationTitle(HubLanguage.text("Modifier"))
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(HubLanguage.text("Done")) { [weak self] in self?.host?.dismiss(animated: true) }
                    }
                }
        }
        .navigationViewStyle(.stack)
        .tint(HubTheme.primary)
        let sheet = UIHostingController(rootView: view)
        host.present(sheet, animated: true)
    }

    /// Controller and touch-control settings, the old menu's second entry.
    private func presentGamepadSettings() {
        guard let host else { return }
        let view = NavigationView {
            GamepadSettingsView(gameID: game.id) { [weak self] in self?.runtime?.editedProfile() }
                .navigationTitle(HubLanguage.text("Gamepad and touch controls"))
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(HubLanguage.text("Done")) { [weak self] in self?.host?.dismiss(animated: true) }
                    }
                }
        }
        .navigationViewStyle(.stack)
        .tint(HubTheme.primary)
        let sheet = UIHostingController(rootView: view)
        host.present(sheet, animated: true)
    }

    /// The old menu's right click, through the pad's own path (pointer move, press, short release).
    private func rightClick() {
        if let runtime {
            runtime.rightClick()
            return
        }
        let (x, y) = cursorPixels()
        ome_input_pointer_move(x, y)
        ome_input_mouse_button(1, 1, x, y)
        ome_input_mouse_button(1, 0, x, y)
    }

    private func placeMenu() {
        let rows = CGFloat(ZControlSpec.menu.count)
        let size = CGSize(width: ZControlSpec.barMenuWidth,
                          height: rows * ZControlSpec.menuRowHeight + ZControlSpec.menuPadding * 2)
        let safe = safeBounds
        var x = bar.frame.minX - size.width - 8
        if x < safe.minX { x = bar.frame.maxX + 8 }
        if x + size.width > safe.maxX { x = safe.maxX - size.width }
        let y = min(max(safe.minY, bar.frame.minY), max(safe.minY, safe.maxY - size.height))
        menu.frame = CGRect(x: max(safe.minX, x), y: y, width: size.width, height: size.height)
    }

    @objc private func openMenu() {
        guard !controlsHidden else { return }
        // The same button closes it: the old menu had a Done button, and a menu you cannot dismiss is worse.
        if !menu.isHidden {
            closeMenu()
            return
        }
        releaseAllInputs()
        placeMenu()
        menu.isHidden = false
    }

    private func closeMenu() { menu.isHidden = true }

    // MARK: - Menu actions

    @objc private func hideControls() {
        closeMenu()
        keyboard.isHidden = true
        releaseAllInputs()
        controlsHidden = true
        bar.isHidden = true
        mouseLayer.isHidden = true
        cursor.isHidden = true
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(onRestoreSwipe))
        swipe.direction = .down
        host?.view.addGestureRecognizer(swipe)
        restoreSwipe = swipe
        UIAccessibility.post(notification: .announcement,
                             argument: HubLanguage.text("Controls hidden. Swipe down to restore."))
    }

    @objc private func onRestoreSwipe(_ recognizer: UISwipeGestureRecognizer) {
        guard controlsHidden else { return }
        controlsHidden = false
        if let swipe = restoreSwipe {
            host?.view.removeGestureRecognizer(swipe)
            restoreSwipe = nil
        }
        bar.isHidden = false
        applyPlacement()
        applyMouseMode(mouseMode)
        UIAccessibility.post(notification: .announcement, argument: HubLanguage.text("Controls restored"))
    }

    @objc private func askQuit() {
        closeMenu()
        guard let host else { return }
        let alert = UIAlertController(title: HubLanguage.text("Quit game"),
                                      message: HubLanguage.text("Quit the game? Saves are not touched."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: HubLanguage.text("Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: HubLanguage.text("Quit"), style: .destructive) { [weak self] _ in
            self?.releaseAllInputs()
            eushully_ios_exit_game()
        })
        host.present(alert, animated: true)
    }

    @objc private func toggleMouseModeAction() {
        closeMenu()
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

    @objc private func cycleSpeed() {
        closeMenu()
        speed = speed.next
        defaults.set(speed.rawValue, forKey: speedKey)
        UIAccessibility.post(notification: .announcement, argument: speed.title)
    }

    // MARK: - Keyboard

    private func buildKeyboard() {
        keyboardStack.axis = .vertical
        keyboardStack.spacing = 6
        keyboardStack.translatesAutoresizingMaskIntoConstraints = false
        keyboard.contentView.addSubview(keyboardStack)
        NSLayoutConstraint.activate([
            keyboardStack.leadingAnchor.constraint(equalTo: keyboard.contentView.leadingAnchor, constant: 8),
            keyboardStack.trailingAnchor.constraint(equalTo: keyboard.contentView.trailingAnchor, constant: -8),
            keyboardStack.topAnchor.constraint(equalTo: keyboard.contentView.topAnchor, constant: 8),
            keyboardStack.bottomAnchor.constraint(equalTo: keyboard.contentView.bottomAnchor, constant: -8)
        ])

        let header = UIStackView()
        header.axis = .horizontal
        header.spacing = 8
        let title = UILabel()
        title.text = HubLanguage.text("Keyboard")
        title.textColor = .white
        title.font = .systemFont(ofSize: 14, weight: .semibold)
        header.addArrangedSubview(title)
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.setTitleColor(.white, for: .normal)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.widthAnchor.constraint(equalToConstant: 34).isActive = true
        ZGlass.styleButton(close)
        close.addTarget(self, action: #selector(toggleKeyboard), for: .touchUpInside)
        header.addArrangedSubview(close)
        keyboardStack.addArrangedSubview(header)

        let characters = ZKeys.page(.text).filter { $0.id != "backspace" && $0.id != "text-enter" && $0.id != "text-space" }
        var index = 0
        while index < characters.count {
            let end = min(index + 10, characters.count)
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 4
            row.distribution = .fillEqually
            for spec in characters[index..<end] {
                row.addArrangedSubview(makeKeyButton(spec))
            }
            keyboardStack.addArrangedSubview(row)
            index = end
        }

        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 4
        bottom.distribution = .fillEqually
        for id in ["backspace", "text-space", "text-enter"] {
            if let spec = ZKeys.find(id) { bottom.addArrangedSubview(makeKeyButton(spec)) }
        }
        keyboardStack.addArrangedSubview(bottom)

        keyboard.isHidden = true
        addSubview(keyboard)
    }

    private func makeKeyButton(_ spec: ZKeySpec) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(spec.title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        button.setTitleColor(.white, for: .normal)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 34).isActive = true
        ZGlass.styleButton(button)
        button.addAction(UIAction { [weak self] _ in self?.fire(spec) }, for: .touchUpInside)
        return button
    }

    @objc private func toggleKeyboard() {
        closeMenu()
        keyboard.isHidden.toggle()
        if !keyboard.isHidden {
            let safe = safeBounds
            let height = min(safe.height * 0.52, 320)
            keyboard.frame = CGRect(x: safe.minX + 8, y: safe.maxY - height - 8,
                                    width: safe.width - 16, height: height)
        }
    }

    private func fire(_ spec: ZKeySpec) {
        switch spec.input {
        case .wheel(let delta):
            ome_input_mouse_wheel(delta)
        case .mouse(let button):
            let (x, y) = cursorPixels()
            ome_input_pointer_move(x, y)
            ome_input_mouse_button(button, 1, x, y)
            ome_input_mouse_button(button, 0, x, y)
        case .key(let code), .shifted(let code):
            let shift = isShifted(spec.input)
            if shift { ome_input_key(16, 1) }
            ome_input_key(code, 1)
            ome_input_key(code, 0)
            if shift { ome_input_key(16, 0) }
        }
    }

    private func isShifted(_ input: ZInput) -> Bool {
        if case .shifted = input { return true }
        return false
    }

    // MARK: - Events to the engine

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

    /// The host's pointer callback: the engine moved the cursor (a script's mouse move), so the drawn one follows.
    func movePointer(x: Int32, y: Int32) {
        let size = canvas()
        cursorPoint = CGPoint(x: CGFloat(x) / max(1, size.width - 1),
                              y: CGFloat(y) / max(1, size.height - 1))
        layoutCursor()
    }

    private func layoutCursor() {
        let size = canvas()
        let fit = min(bounds.width / size.width, bounds.height / size.height)
        cursor.center = CGPoint(x: bounds.midX + (cursorPoint.x - 0.5) * size.width * fit,
                                y: bounds.midY + (cursorPoint.y - 0.5) * size.height * fit)
        cursor.isHidden = !mouseMode || controlsHidden
        if !cursor.isHidden { bringSubviewToFront(cursor) }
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

    @objc private func releaseAllInputs() {
        if dragArmed {
            dragArmed = false
            let (x, y) = cursorPixels()
            ome_input_mouse_button(0, 0, x, y)
        }
        ome_input_cancel_touch()
    }

    // MARK: - Mouse layer

    private func buildMouseLayer() {
        mouseLayer.backgroundColor = .clear
        mouseLayer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        mouseLayer.isMultipleTouchEnabled = true
        mouseLayer.isHidden = true
        mouseLayer.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(onOneFingerPan)))
        mouseLayer.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(onOneFingerTap)))
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(onHoldDrag))
        hold.minimumPressDuration = ZControlSpec.holdDragDelay
        hold.allowableMovement = 10
        mouseLayer.addGestureRecognizer(hold)
        let twoTap = UITapGestureRecognizer(target: self, action: #selector(onTwoFingerTap))
        twoTap.numberOfTouchesRequired = 2
        mouseLayer.addGestureRecognizer(twoTap)
        let twoPan = UIPanGestureRecognizer(target: self, action: #selector(onTwoFingerPan))
        twoPan.minimumNumberOfTouches = 2
        twoPan.maximumNumberOfTouches = 2
        mouseLayer.addGestureRecognizer(twoPan)
        insertSubview(mouseLayer, at: 0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        mouseLayer.frame = bounds
        applyPlacement()
        layoutCursor()
    }

    @objc private func onOneFingerPan(_ recognizer: UIPanGestureRecognizer) {
        guard mouseMode, !controlsHidden else { return }
        let translation = recognizer.translation(in: self)
        recognizer.setTranslation(.zero, in: self)
        let size = canvas()
        let fit = min(bounds.width / size.width, bounds.height / size.height)
        guard fit > 0 else { return }
        // The finger moves the pointer at the cursor speed, in canvas pixels.
        cursorPoint.x = min(1, max(0, cursorPoint.x + translation.x * speed.scale / (size.width * fit)))
        cursorPoint.y = min(1, max(0, cursorPoint.y + translation.y * speed.scale / (size.height * fit)))
        layoutCursor()
        let (x, y) = cursorPixels()
        ome_input_pointer_move(x, y)
    }

    @objc private func onOneFingerTap(_ recognizer: UITapGestureRecognizer) {
        guard mouseMode, !controlsHidden, !dragArmed else { return }
        let (x, y) = cursorPixels()
        ome_input_pointer_move(x, y)
        ome_input_mouse_button(0, 1, x, y)
        ome_input_mouse_button(0, 0, x, y)
    }

    @objc private func onHoldDrag(_ recognizer: UILongPressGestureRecognizer) {
        guard mouseMode, !controlsHidden else { return }
        switch recognizer.state {
        case .began:
            dragArmed = true
            let (x, y) = cursorPixels()
            ome_input_pointer_move(x, y)
            ome_input_mouse_button(0, 1, x, y)
        case .changed:
            let point = recognizer.location(in: self)
            let size = canvas()
            let fit = min(bounds.width / size.width, bounds.height / size.height)
            guard fit > 0 else { return }
            cursorPoint.x = min(1, max(0, 0.5 + (point.x - bounds.midX) / (size.width * fit)))
            cursorPoint.y = min(1, max(0, 0.5 + (point.y - bounds.midY) / (size.height * fit)))
            layoutCursor()
            let (x, y) = cursorPixels()
            ome_input_pointer_move(x, y)
        case .ended, .cancelled, .failed:
            if dragArmed {
                dragArmed = false
                let (x, y) = cursorPixels()
                ome_input_mouse_button(0, 0, x, y)
            }
        default:
            break
        }
    }

    @objc private func onTwoFingerTap(_ recognizer: UITapGestureRecognizer) {
        guard mouseMode, !controlsHidden, !twoFingerMoved else { return }
        let (x, y) = cursorPixels()
        ome_input_pointer_move(x, y)
        ome_input_mouse_button(1, 1, x, y)
        ome_input_mouse_button(1, 0, x, y)
    }

    @objc private func onTwoFingerPan(_ recognizer: UIPanGestureRecognizer) {
        guard mouseMode, !controlsHidden else { return }
        switch recognizer.state {
        case .began:
            twoFingerMoved = false
            twoFingerAnchor = recognizer.location(in: self)
            wheelAccumulator = 0
        case .changed:
            let point = recognizer.location(in: self)
            let delta = point.y - twoFingerAnchor.y
            if abs(delta) >= ZControlSpec.keyRepeatNotchPixels { twoFingerMoved = true }
            wheelAccumulator += delta
            twoFingerAnchor = point
            while abs(wheelAccumulator) >= ZControlSpec.scrollNotchPixels {
                ome_input_mouse_wheel(wheelAccumulator > 0 ? 120 : -120)
                wheelAccumulator -= wheelAccumulator > 0 ? ZControlSpec.scrollNotchPixels : -ZControlSpec.scrollNotchPixels
            }
        default:
            break
        }
    }

    // MARK: - Lifecycle

    func finish() {
        releaseAllInputs()
        if let swipe = restoreSwipe { host?.view.removeGestureRecognizer(swipe) }
        NotificationCenter.default.removeObserver(self)
        removeFromSuperview()
    }

    /// Called from the host's frame callback, like the old pad's `tick()`: a playing movie hides the controls.
    func tick() {
        let movie = ome_is_modal_movie_playing() != 0
        guard movie != movieVisible else { return }
        movieVisible = movie
        guard !controlsHidden else { return }
        bar.isHidden = movie
        keyboard.isHidden = true
        menu.isHidden = true
        mouseLayer.isHidden = movie || !mouseMode
        cursor.isHidden = movie || !mouseMode
        if !movie { releaseAllInputs() }
    }

    private var movieVisible = false
}
