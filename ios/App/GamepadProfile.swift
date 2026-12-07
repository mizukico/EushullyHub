import Foundation
// Unconditional: a type in this file conforms to `View`, so the import must not sit behind a platform check (#W1073).
import SwiftUI

struct PadAction: Codable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        case none, key, combination, mouse, wheel, joyButton, skip, menu, toggleTouch, toggleCursor, screenshot
    }
    var kind: Kind = .none
    var code: Int32 = 0
    var modifier: Int32 = 17
    var toggle = false

    static func key(_ code: Int32) -> Self { Self(kind: .key, code: code) }
    static func click(_ code: Int32) -> Self { Self(kind: .mouse, code: code) }
    static let skip = Self(kind: .skip)

    private var hasInvalidJoystickCode: Bool { kind == .joyButton && !(0...31).contains(code) }
    var restored: Self { hasInvalidJoystickCode ? Self() : self }

    func selecting(_ kind: Kind) -> Self {
        var action = self
        action.kind = kind
        if action.hasInvalidJoystickCode { action.code = 0 }
        return action
    }
}

enum PadAxisMode: String, Codable, CaseIterable {
    case none, cursor, arrows, wasd, wheel, joystick
}

struct PadControl: Codable, Identifiable {
    enum Shape: String, Codable, CaseIterable { case round, square, pill }
    var id = UUID()
    var title: String
    var x: Double
    var y: Double
    var scale = 1.0
    var opacity = 0.72
    var visible = true
    var shape = Shape.round
    var action = PadAction()
    var axis: PadAxisMode?
}

struct GamepadProfile: Codable {
    var touchEnabled = true
    var controllerEnabled = true
    var opacity = 0.85
    var scale = 1.0
    var cursorSpeed = 1.0
    var deadZone = 0.18
    var stick = PadAxisMode.cursor
    var rightStick = PadAxisMode.wheel
    var dpad = PadAxisMode.arrows
    var swapFaceButtons = false
    var rumbleEnabled: Bool?
    var controls = GamepadProfile.visualNovel
    var bindings = GamepadProfile.defaultBindings

    static let slots = ["A", "B", "X", "Y", "L1", "R1", "L2", "R2", "L3", "R3", "Menu", "Options", "↑", "↓", "←", "→"]
    private static let arrowKeys: [String: Int32] = ["↑": 38, "↓": 40, "←": 37, "→": 39]
    static let defaultBindings: [String: PadAction] = [
        "A": .click(1), "B": .click(2), "X": .key(32), "Y": .key(13),
        "L1": PadAction(kind: .wheel, code: 1), "R1": PadAction(kind: .wheel, code: -1),
        "L2": .key(27), "R2": PadAction(kind: .skip, toggle: true),
        "L3": .key(16), "R3": PadAction(kind: .screenshot),
        "Menu": PadAction(kind: .menu), "Options": PadAction(kind: .toggleCursor)
    ]

    func binding(for slot: String) -> PadAction {
        if let action = bindings[slot] { return action }
        if dpad == .arrows, let key = Self.arrowKeys[slot] { return .key(key) }
        return PadAction()
    }

    static var visualNovel: [PadControl] {
        [
            PadControl(title: "Esc", x: 0.92, y: 0.22, action: .key(27)),
            PadControl(title: "Ctrl", x: 0.84, y: 0.22, action: .skip),
            PadControl(title: "L", x: 0.87, y: 0.78, action: .click(1)),
            PadControl(title: "R", x: 0.94, y: 0.67, action: .click(2)),
            PadControl(title: "＋", x: 0.13, y: 0.78, scale: 1.5, axis: .cursor)
        ]
    }

    static var rpg: [PadControl] {
        [
            PadControl(title: "Esc", x: 0.92, y: 0.22, action: .key(27)),
            PadControl(title: "Ctrl", x: 0.84, y: 0.22, action: .skip),
            PadControl(title: "A", x: 0.89, y: 0.82, action: .key(13)),
            PadControl(title: "B", x: 0.94, y: 0.65, action: .key(27)),
            PadControl(title: "＋", x: 0.13, y: 0.78, scale: 1.6, shape: .square, axis: .arrows)
        ]
    }
}

enum GamepadProfiles {
    private static func key(_ game: String?) -> String {
        "hub.gamepad." + (game.map { Data($0.utf8).base64EncodedString() } ?? "global")
    }

    static func hasOverride(_ game: String) -> Bool { UserDefaults.standard.data(forKey: key(game)) != nil }

    static func load(_ game: String?) -> GamepadProfile {
        if let data = UserDefaults.standard.data(forKey: key(game)),
           var profile = try? JSONDecoder().decode(GamepadProfile.self, from: data) {
            profile.bindings = profile.bindings.mapValues(\.restored)
            for index in profile.controls.indices {
                profile.controls[index].action = profile.controls[index].action.restored
            }
            return profile
        }
        return game == nil ? GamepadProfile() : load(nil)
    }

    static func save(_ profile: GamepadProfile, for game: String?) {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: key(game))
        }
    }

    static func reset(_ game: String?) { UserDefaults.standard.removeObject(forKey: key(game)) }
}

/// Identifies the slot being edited.
struct SlotEdit: Identifiable {
    let id: String
}

#if os(iOS)
/// One slot's editor, as a page of its own: a distinct type forces SwiftUI to build a new view when the page switches
/// (#W1051 2).
struct SlotEditorPage: View {
    let slot: String
    @Binding var action: PadAction
    let onBack: () -> Void

    var body: some View {
        ZPanelPage {
            ZPanelSection(title: nil) {
                ZPanelButtonRow(title: "Back", identifier: "action-editor-back") { onBack() }
            }
            ZPanelSection(title: LocalizedStringKey(slot)) {
                ActionEditor(action: $action)
            }
        }
        .accessibilityIdentifier("action-editor")
        .onAppear {
            // The log line settles "did the branch really switch?" without reading pixels (#W1051 3).
            NSLog("[ZControl] slot editor open id=%@ kind=%@", slot, action.kind.rawValue)
        }
    }
}

struct GamepadSettingsView: View {
    let gameID: String?
    var onSave: (() -> Void)? = nil
    @State private var profile = GamepadProfile()
    @State private var usesOverride = false
    @State private var loaded = false
    @State private var selected: UUID?
    @State private var editingSlot: SlotEdit?

    var body: some View {
        // Two different page types plus an explicit identity: the branches must not be treated as one view. With a bare
        // `if` the state changed but the Form was never rebuilt (the acceptance's screenshot after tapping A was
        // byte-identical to the list) (#W1051).
        Group {
            if let editing = editingSlot {
                SlotEditorPage(slot: editing.id,
                               action: Binding(
                                   get: { profile.binding(for: editing.id) },
                                   set: { profile.bindings[editing.id] = $0 }
                               ),
                               onBack: { editingSlot = nil })
            } else {
                list
            }
        }
        .id(editingSlot?.id ?? "slot-list")
    }

    private var list: some View {
        ZPanelPage {
            if let gameID {
                ZPanelSection(title: nil) {
                    ZPanelToggleRow(label: "Use per-game profile", isOn: $usesOverride)
                        .onChange(of: usesOverride) { enabled in
                            if enabled {
                                GamepadProfiles.save(profile, for: gameID)
                            } else {
                                GamepadProfiles.reset(gameID)
                                profile = GamepadProfiles.load(nil)
                            }
                            onSave?()
                        }
                }
            }
            configuration.disabled(gameID != nil && !usesOverride)
            // Bindings stay editable even when the per-game override is off (they then edit the shared profile):
            // a disabled row is indistinguishable from a broken tap (#W1062).
            ZPanelSection(title: "Bindings") { slotRows }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            profile = GamepadProfiles.load(gameID)
            usesOverride = gameID.map(GamepadProfiles.hasOverride) ?? false
        }
    }

    /// The slot rows. The whole row is the hit area and the tap logs before anything else happens, so a run can tell
    /// "the tap never arrived" from "the page never switched" (#W1062 1).
    private var slotRows: some View {
        ForEach(GamepadProfile.slots, id: \.self) { slot in
            Button {
                NSLog("[ZControl] slot tap id=%@", slot)
                editingSlot = SlotEdit(id: slot)
            } label: {
                HStack(spacing: 8) {
                    Text(slot)
                        .font(ZPanelKit.rowFont)
                        .foregroundColor(ZPanelKit.ink)
                    Spacer(minLength: 8)
                    Text(slotSummary(slot))
                        .font(ZPanelKit.valueFont)
                        .foregroundColor(ZPanelKit.inkSecondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ZPanelKit.inkSecondary)
                }
                .padding(.horizontal, ZPanelKit.padding)
                .frame(minHeight: ZPanelKit.rowMinHeight)
                .background(ZPanelKit.rowFill)
                .clipShape(RoundedRectangle(cornerRadius: ZPanelKit.corner, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .accessibilityIdentifier(slot)
            .accessibilityLabel(slot)
            .accessibilityAddTraits(.isButton)
        }
    }

    private var configuration: some View {
        Group {
            ZPanelSection(title: "Touch layout") {
                ZPanelToggleRow(label: "Show virtual controls", isOn: $profile.touchEnabled)
                ZPanelSliderRow(label: "Opacity", value: panelNumber(profile.opacity),
                                amount: $profile.opacity, range: 0.15...1)
                ZPanelSliderRow(label: "Size", value: panelNumber(profile.scale),
                                amount: $profile.scale, range: 0.5...1.5)
                ZPanelChipsRow(title: "Layout presets") {
                    HStack(spacing: 6) {
                        ZPanelChip(title: HubLanguage.text("Visual novel")) {
                            profile.controls = GamepadProfile.visualNovel
                        }
                        ZPanelChip(title: "RPG") { profile.controls = GamepadProfile.rpg }
                        ZPanelChip(title: HubLanguage.text("Empty layout")) { profile.controls = [] }
                    }
                }
                ZPanelCanvasRow(title: "Preview") { preview }
                ZPanelButtonRow(title: "Add button") {
                    let button = PadControl(title: "A", x: 0.5, y: 0.5, action: .key(13))
                    profile.controls.append(button)
                    selected = button.id
                }
                ZPanelButtonRow(title: "Add directional control") {
                    let button = PadControl(title: "＋", x: 0.5, y: 0.65, axis: .arrows)
                    profile.controls.append(button)
                    selected = button.id
                }
                if let id = selected, let index = profile.controls.firstIndex(where: { $0.id == id }) {
                    controlEditor($profile.controls[index])
                    // Destructive, in the panel's red ink so it cannot be hit by accident among the plain rows.
                    ZPanelButtonRow(title: "Remove control", destructive: true) {
                        profile.controls.removeAll { $0.id == id }
                        selected = nil
                    }
                }
            }
            ZPanelSection(title: "Physical controller") {
                ZPanelToggleRow(label: "Enable controller", isOn: $profile.controllerEnabled)
                ZPanelToggleRow(label: "Swap A/B and X/Y", isOn: $profile.swapFaceButtons)
                ZPanelToggleRow(label: "Controller rumble", isOn: Binding(
                    get: { profile.rumbleEnabled ?? false },
                    set: { profile.rumbleEnabled = $0 }
                ))
                ZPanelChoiceRow(label: "Left stick", selectionTitle: axisText(profile.stick),
                                options: PadAxisMode.allCases.map { (value: $0, title: axisText($0)) },
                                selection: $profile.stick)
                ZPanelChoiceRow(label: "Right stick", selectionTitle: axisText(profile.rightStick),
                                options: PadAxisMode.allCases.map { (value: $0, title: axisText($0)) },
                                selection: $profile.rightStick)
                ZPanelChoiceRow(label: "D-pad", selectionTitle: axisText(profile.dpad),
                                options: PadAxisMode.allCases.map { (value: $0, title: axisText($0)) },
                                selection: $profile.dpad)
                ZPanelSliderRow(label: "Dead zone", value: panelNumber(profile.deadZone),
                                amount: $profile.deadZone, range: 0...0.85)
                ZPanelSliderRow(label: "Cursor speed", value: panelNumber(profile.cursorSpeed),
                                amount: $profile.cursorSpeed, range: 0.2...3)
            }
            ZPanelSection(title: nil) {
                ZPanelButtonRow(title: "Save profile") {
                    GamepadProfiles.save(profile, for: gameID)
                    onSave?()
                }
                ZPanelButtonRow(title: "Reset profile", destructive: true) {
                    GamepadProfiles.reset(gameID)
                    profile = GamepadProfiles.load(gameID)
                    if gameID != nil { usesOverride = false }
                    onSave?()
                }
            }
        }
    }

    /// Two decimals, the way the palette prints its own values.
    private func panelNumber(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)))
    }

    /// What a slot currently does, shown on its row.
    private func slotSummary(_ slot: String) -> String {
        let action = profile.binding(for: slot)
        switch action.kind {
        case .none: return HubLanguage.text("None")
        case .key, .combination: return "\(action.kind.rawValue) \(action.code)"
        case .mouse, .wheel, .joyButton: return "\(action.kind.rawValue) \(action.code)"
        default: return action.kind.rawValue
        }
    }

    private var preview: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16).fill(HubTheme.background)
                ForEach($profile.controls) { $control in
                    Text(control.title).font(.caption.bold())
                        .frame(width: 35 * control.scale, height: 35 * control.scale)
                        .background(HubTheme.primary.opacity(control.opacity), in: RoundedRectangle(
                            cornerRadius: control.shape == .square ? 5 : 18))
                        .foregroundColor(HubTheme.onPrimary)
                        .overlay {
                            if selected == control.id { RoundedRectangle(cornerRadius: 10).stroke(HubTheme.text, lineWidth: 2) }
                        }
                        .position(x: control.x * geometry.size.width, y: control.y * geometry.size.height)
                        .onTapGesture { selected = control.id }
                        .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("layout")).onChanged { event in
                            selected = control.id
                            control.x = max(0.05, min(0.95, event.location.x / max(1, geometry.size.width)))
                            control.y = max(0.08, min(0.92, event.location.y / max(1, geometry.size.height)))
                        })
                }
            }.coordinateSpace(name: "layout")
        }.frame(height: 180)
    }

    @ViewBuilder private func controlEditor(_ control: Binding<PadControl>) -> some View {
        ZPanelTextFieldRow(label: "Button label", placeholder: "Label", text: control.title)
        ZPanelToggleRow(label: "Visible", isOn: control.visible)
        ZPanelSliderRow(label: "Size", value: panelNumber(control.wrappedValue.scale),
                        amount: control.scale, range: 0.5...2.0)
        ZPanelSliderRow(label: "Opacity", value: panelNumber(control.wrappedValue.opacity),
                        amount: control.opacity, range: 0.15...1)
        ZPanelChoiceRow(label: "Shape", selectionTitle: shapeText(control.wrappedValue.shape),
                        options: PadControl.Shape.allCases.map { (value: $0, title: shapeText($0)) },
                        selection: control.shape)
        if control.wrappedValue.axis != nil {
            ZPanelChoiceRow(label: "Movement",
                            selectionTitle: axisText(control.wrappedValue.axis ?? .none),
                            options: PadAxisMode.allCases.map { (value: $0, title: axisText($0)) },
                            selection: Binding(get: { control.wrappedValue.axis ?? .none },
                                               set: { control.wrappedValue.axis = $0 }))
        } else {
            ActionEditor(action: control.action)
        }
    }
}

private func axisText(_ mode: PadAxisMode) -> String {
    switch mode {
    case .none: return HubLanguage.text("None")
    case .cursor: return HubLanguage.text("Mouse cursor")
    case .arrows: return HubLanguage.text("Arrow keys")
    case .wasd: return "WASD"
    case .wheel: return HubLanguage.text("Scroll")
    case .joystick: return "Joystick"
    }
}

private func shapeText(_ shape: PadControl.Shape) -> String {
    switch shape {
    case .round: return HubLanguage.text("Round")
    case .square: return HubLanguage.text("Square")
    case .pill: return HubLanguage.text("Pill")
    }
}

private func kindText(_ kind: PadAction.Kind) -> String {
    switch kind {
    case .none: return HubLanguage.text("None")
    case .key: return HubLanguage.text("Key")
    case .combination: return HubLanguage.text("Key combination")
    case .mouse: return HubLanguage.text("Mouse button")
    case .wheel: return HubLanguage.text("Scroll")
    case .joyButton: return HubLanguage.text("Gamepad button")
    case .skip: return HubLanguage.text("Ctrl skip")
    case .menu: return HubLanguage.text("Game menu")
    case .toggleTouch: return HubLanguage.text("Toggle touch controls")
    case .toggleCursor: return HubLanguage.text("Toggle cursor")
    case .screenshot: return HubLanguage.text("Screenshot")
    }
}

private struct ActionEditor: View {
    @Binding var action: PadAction

    private var actionKind: Binding<PadAction.Kind> {
        Binding(get: { action.kind }, set: { action = action.selecting($0) })
    }

    var body: some View {
        ZPanelSection(title: nil) {
            ZPanelChoiceRow(label: "Action", selectionTitle: kindText(action.kind),
                            options: PadAction.Kind.allCases.map { (value: $0, title: kindText($0)) },
                            selection: actionKind)
            switch action.kind {
            case .key, .combination:
                ZPanelStepperRow(label: "Code", value: Int32Stepper($action.code), range: 0...255)
                if action.kind == .combination {
                    ZPanelStepperRow(label: "Modifier key code", value: Int32Stepper($action.modifier), range: 0...255)
                }
            case .joyButton:
                ZPanelStepperRow(label: "Code", value: Int32Stepper($action.code), range: 0...31)
            case .mouse:
                ZPanelChoiceRow(label: "Mouse button",
                                selectionTitle: action.code == 2 ? HubLanguage.text("Right") : HubLanguage.text("Left"),
                                options: [(value: Int32(1), title: HubLanguage.text("Left")),
                                          (value: Int32(2), title: HubLanguage.text("Right"))],
                                selection: $action.code)
            case .wheel:
                ZPanelChoiceRow(label: "Scroll",
                                selectionTitle: action.code < 0 ? HubLanguage.text("Down") : HubLanguage.text("Up"),
                                options: [(value: Int32(1), title: HubLanguage.text("Up")),
                                          (value: Int32(-1), title: HubLanguage.text("Down"))],
                                selection: $action.code)
            case .none, .skip, .menu, .toggleTouch, .toggleCursor, .screenshot:
                EmptyView()
            }
            if [.key, .combination, .mouse, .joyButton, .skip].contains(action.kind) {
                ZPanelToggleRow(label: "Latch on press", isOn: $action.toggle)
            }
        }
    }

    /// The steppers work in `Int`; the model keeps `Int32`, so the two sides are bridged here.
    private func Int32Stepper(_ source: Binding<Int32>) -> Binding<Int> {
        Binding(get: { Int(source.wrappedValue) },
                set: { source.wrappedValue = Int32(min(255, max(0, $0))) })
    }
}
#endif
