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
func axisText(_ mode: PadAxisMode) -> String {
    switch mode {
    case .none: return HubLanguage.text("None")
    case .cursor: return HubLanguage.text("Mouse cursor")
    case .arrows: return HubLanguage.text("Arrow keys")
    case .wasd: return "WASD"
    case .wheel: return HubLanguage.text("Scroll")
    case .joystick: return "Joystick"
    }
}

func shapeText(_ shape: PadControl.Shape) -> String {
    switch shape {
    case .round: return HubLanguage.text("Round")
    case .square: return HubLanguage.text("Square")
    case .pill: return HubLanguage.text("Pill")
    }
}

func kindText(_ kind: PadAction.Kind) -> String {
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


/// One slot's editor, as a page of its own: a distinct type forces SwiftUI to build a new view when the page switches
/// (#W1051 2).
struct SlotEditorPage: View {
    let slot: String
    @Binding var action: PadAction
    let onBack: () -> Void

    var body: some View {
        Form {
            Section {
                Button(action: onBack) {
                    Label(HubLanguage.text("Back"), systemImage: "chevron.left")
                }
                .accessibilityIdentifier("action-editor-back")
            }
            Section(slot) {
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
        Form {
            if let gameID {
                Toggle("Use per-game profile", isOn: $usesOverride)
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
            configuration.disabled(gameID != nil && !usesOverride)
            // Bindings stay editable even when the per-game override is off (they then edit the shared profile):
            // a disabled row is indistinguishable from a broken tap (#W1062).
            Section("Bindings") { slotRows }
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
                HStack {
                    Text(slot)
                    Spacer()
                    Text(slotSummary(slot)).foregroundColor(.secondary)
                    Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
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
            Section("Touch layout") {
                Toggle("Show virtual controls", isOn: $profile.touchEnabled)
                Slider(value: $profile.opacity, in: 0.15...1) { Text("Opacity") }
                Slider(value: $profile.scale, in: 0.5...1.5) { Text("Size") }
                Menu("Layout presets") {
                    Button("Visual novel") { profile.controls = GamepadProfile.visualNovel }
                    Button("RPG") { profile.controls = GamepadProfile.rpg }
                    Button("Empty layout") { profile.controls = [] }
                }
                preview
                Button("Add button") {
                    let button = PadControl(title: "A", x: 0.5, y: 0.5, action: .key(13))
                    profile.controls.append(button)
                    selected = button.id
                }
                Button("Add directional control") {
                    let button = PadControl(title: "＋", x: 0.5, y: 0.65, axis: .arrows)
                    profile.controls.append(button)
                    selected = button.id
                }
                if let id = selected, let index = profile.controls.firstIndex(where: { $0.id == id }) {
                    controlEditor($profile.controls[index])
                    Button("Remove control", role: .destructive) {
                        profile.controls.removeAll { $0.id == id }
                        selected = nil
                    }
                }
            }
            Section("Physical controller") {
                Toggle("Enable controller", isOn: $profile.controllerEnabled)
                Toggle("Swap A/B and X/Y", isOn: $profile.swapFaceButtons)
                Toggle("Controller rumble", isOn: Binding(
                    get: { profile.rumbleEnabled ?? false },
                    set: { profile.rumbleEnabled = $0 }
                ))
                Picker("Left stick", selection: $profile.stick) {
                    ForEach(PadAxisMode.allCases, id: \.self) { Text(axisTitle($0)).tag($0) }
                }
                Picker("Right stick", selection: $profile.rightStick) {
                    ForEach(PadAxisMode.allCases, id: \.self) { Text(axisTitle($0)).tag($0) }
                }
                Picker("D-pad", selection: $profile.dpad) {
                    ForEach(PadAxisMode.allCases, id: \.self) { Text(axisTitle($0)).tag($0) }
                }
                Slider(value: $profile.deadZone, in: 0...0.85) { Text("Dead zone") }
                Slider(value: $profile.cursorSpeed, in: 0.2...3) { Text("Cursor speed") }
            }
            Section {
                Button("Save profile") {
                    GamepadProfiles.save(profile, for: gameID)
                    onSave?()
                }
                Button("Reset profile", role: .destructive) {
                    GamepadProfiles.reset(gameID)
                    profile = GamepadProfiles.load(gameID)
                    if gameID != nil { usesOverride = false }
                    onSave?()
                }
            }
        }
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
        TextField("Button label", text: control.title)
        Toggle("Visible", isOn: control.visible)
        Slider(value: control.scale, in: 0.5...2.0) { Text("Size") }
        Slider(value: control.opacity, in: 0.15...1) { Text("Opacity") }
        Picker("Shape", selection: control.shape) {
            Text("Round").tag(PadControl.Shape.round)
            Text("Square").tag(PadControl.Shape.square)
            Text("Pill").tag(PadControl.Shape.pill)
        }
        if control.wrappedValue.axis != nil {
            Picker("Movement", selection: control.axis) {
                ForEach(PadAxisMode.allCases, id: \.self) { Text(axisTitle($0)).tag(Optional($0)) }
            }
        } else {
            ActionEditor(action: control.action)
        }
    }
}

private func axisTitle(_ mode: PadAxisMode) -> LocalizedStringKey {
    switch mode {
    case .none: return "None"
    case .cursor: return "Mouse cursor"
    case .arrows: return "Arrow keys"
    case .wasd: return "WASD"
    case .wheel: return "Scroll"
    case .joystick: return "Joystick"
    }
}

private struct ActionEditor: View {
    @Binding var action: PadAction

    private var actionKind: Binding<PadAction.Kind> {
        Binding(get: { action.kind }, set: { action = action.selecting($0) })
    }

    var body: some View {
        Picker("Action", selection: actionKind) {
            Text("None").tag(PadAction.Kind.none)
            Text("Key").tag(PadAction.Kind.key)
            Text("Key combination").tag(PadAction.Kind.combination)
            Text("Mouse button").tag(PadAction.Kind.mouse)
            Text("Scroll").tag(PadAction.Kind.wheel)
            Text("Gamepad button").tag(PadAction.Kind.joyButton)
            Text("Ctrl skip").tag(PadAction.Kind.skip)
            Text("Game menu").tag(PadAction.Kind.menu)
            Text("Toggle touch controls").tag(PadAction.Kind.toggleTouch)
            Text("Toggle cursor").tag(PadAction.Kind.toggleCursor)
            Text("Screenshot").tag(PadAction.Kind.screenshot)
        }
        switch action.kind {
        case .key, .combination:
            Stepper(value: $action.code, in: 0...255) { Text("Code") + Text(" \(action.code)") }
            if action.kind == .combination {
                Stepper(value: $action.modifier, in: 0...255) { Text("Modifier key code") + Text(" \(action.modifier)") }
            }
        case .joyButton:
            Stepper(value: $action.code, in: 0...31) { Text("Code") + Text(" \(action.code)") }
        case .mouse:
            Picker("Mouse button", selection: $action.code) {
                Text("Left").tag(Int32(1))
                Text("Right").tag(Int32(2))
            }
        case .wheel:
            Picker("Scroll", selection: $action.code) {
                Text("Up").tag(Int32(1))
                Text("Down").tag(Int32(-1))
            }
        case .none, .skip, .menu, .toggleTouch, .toggleCursor, .screenshot: EmptyView()
        }
        if [.key, .combination, .mouse, .joyButton, .skip].contains(action.kind) {
            Toggle("Latch on press", isOn: $action.toggle)
        }
    }
}
#endif
