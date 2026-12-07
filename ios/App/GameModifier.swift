import SwiftUI

struct ModifierPreset: Decodable, Identifiable {
    let labelZh: String
    let labelJa: String
    let labelEn: String
    let address: Int32
    let scale: Int
    let quickValues: [Int64]

    var id: Int32 { address }
    var displayAddress: String { "0x" + String(address, radix: 16, uppercase: true) }

    func label(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return labelZh
        case "ja": return labelJa
        default: return labelEn
        }
    }
}

enum GameOptions {
    static func speedKey(_ game: String) -> String { "hub.game.speed." + game }
    static func encodingKey(_ game: String) -> String { "hub.game.encoding." + game }

    static func speed(_ game: String) -> Double {
        let stored = UserDefaults.standard.object(forKey: speedKey(game)) as? Double
        let global = UserDefaults.standard.object(forKey: "speed") as? Double
        return max(0.5, min(8, stored ?? global ?? 1))
    }

    static func encoding(_ game: String) -> Int {
        let stored = UserDefaults.standard.object(forKey: encodingKey(game)) as? Int
        return stored ?? UserDefaults.standard.integer(forKey: "codepage")
    }
}

struct CharacterEntry: Decodable, Identifiable {
    let id: Int
    let nameZh: String
    let nameJa: String
    let nameEn: String

    func name(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return nameZh
        case "ja": return nameJa
        default: return nameEn
        }
    }
}

struct CharacterStatTemplate: Decodable, Identifiable {
    let labelZh: String
    let labelJa: String
    let labelEn: String
    let baseAddress: Int32
    let stride: Int32
    let scale: Int
    let quickValues: [Int64]

    var id: Int32 { baseAddress }

    func address(for charId: Int) -> Int32 {
        baseAddress + Int32(charId) * stride
    }

    func displayAddress(for charId: Int) -> String {
        "0x" + String(address(for: charId), radix: 16, uppercase: true)
    }

    func label(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return labelZh
        case "ja": return labelJa
        default: return labelEn
        }
    }
}

struct CharacterModifierSpec: Decodable {
    let minCharId: Int
    let maxCharId: Int
    let levelBase: Int32
    let flagBase: Int32
    let activeMask: Int64
    let activeValue: Int64
    let recruitedMask: Int64
    let characters: [CharacterEntry]
    let stats: [CharacterStatTemplate]

    func coversAddress(_ address: Int32) -> Bool {
        for stat in stats where stat.stride > 0 {
            let delta = address - stat.baseAddress
            if delta % stat.stride == 0 {
                let cid = Int(delta / stat.stride)
                if cid >= minCharId && cid <= maxCharId { return true }
            }
        }
        return false
    }
}

struct GameModifierView: View {
    @Environment(\.locale) private var locale
    let game: InstalledGame
    var live = false
    /// The control layer's page card draws its own glass and rows, so this page renders with the panel's row style there
    /// instead of a system Form (user 2026-12-07). The library page keeps the Form.
    var panelStyle = false
    @State private var speed = 1.0
    @State private var encoding = 0
    @State private var address = ""
    @State private var input = ""
    @State private var values: [Int32: Int64] = [:]
    @State private var selectedCharId: Int = 1
    @State private var charLevels: [Int: Int64] = [:]
    @State private var activeCharIds: Set<Int> = []
    @State private var recruitedCharIds: Set<Int> = []
    @State private var busy = false
    @State private var failed = false

    private var charSpec: CharacterModifierSpec? { game.catalog?.characterModifier }
    private var presets: [ModifierPreset] {
        let all = game.catalog?.modifierPresets ?? []
        guard let charSpec else { return all }
        return all.filter { !charSpec.coversAddress($0.address) }
    }

    private func sortedCharacters(_ spec: CharacterModifierSpec) -> [CharacterEntry] {
        spec.characters.enumerated().sorted { lhs, rhs in
            let lRank = activeCharIds.contains(lhs.element.id) ? 0
                : recruitedCharIds.contains(lhs.element.id) ? 1
                : (charLevels[lhs.element.id] ?? 0) > 0 ? 2 : 3
            let rRank = activeCharIds.contains(rhs.element.id) ? 0
                : recruitedCharIds.contains(rhs.element.id) ? 1
                : (charLevels[rhs.element.id] ?? 0) > 0 ? 2 : 3
            return lRank != rRank ? lRank < rRank : lhs.offset < rhs.offset
        }.map(\.element)
    }

    private func characterBadge(_ entry: CharacterEntry) -> String {
        var parts = [entry.name(locale)]
        if activeCharIds.contains(entry.id) {
            parts.append("★")
        }
        if let lv = charLevels[entry.id], lv > 0 {
            parts.append("Lv.\(lv)")
        }
        parts.append("(#\(entry.id))")
        return parts.joined(separator: " ")
    }

    /// The menu row's title for the selected character: its badge when the catalogue knows it, the raw id otherwise.
    private func characterTitle(_ id: Int, _ spec: CharacterModifierSpec) -> String {
        if let entry = spec.characters.first(where: { $0.id == id }) { return characterBadge(entry) }
        return "#\(id)"
    }

    /// The menu's entries, with the selected id appended when the catalogue does not list it: the old Picker had the same
    /// fallback row, so a saved id outside the catalogue stays visible and selectable (review, 2026-12-07).
    private func characterMenuItems(_ spec: CharacterModifierSpec) -> [(id: Int, title: String)] {
        var items = sortedCharacters(spec).map { (id: $0.id, title: characterBadge($0)) }
        if !items.contains(where: { $0.id == selectedCharId }) {
            items.append((id: selectedCharId, title: "#\(selectedCharId)"))
        }
        return items
    }

    var body: some View {
        if panelStyle { panelBody } else { formBody }
    }

    /// The in-game page in the panel's own row language (user, 2026-12-07): every control and binding of the Form below
    /// is kept, only the container and the row shapes changed. The library page keeps the Form.
    @ViewBuilder private var panelBody: some View {
        ZPanelPage {
            ZPanelSection(title: "Game speed") {
                ZPanelSliderRow(label: "Speed",
                                value: speed.formatted(.number.precision(.fractionLength(0...2))) + "×",
                                amount: Binding(get: { speed }, set: { value in
                                    guard value != speed else { return }
                                    speed = value
                                    UserDefaults.standard.set(value, forKey: GameOptions.speedKey(game.id))
                                    if live { ome_set_speed(Float(value)) }
                                }),
                                range: 0.5...8,
                                step: 0.05)
            }
            if !presets.isEmpty {
                ZPanelSection(title: "Modifier presets") {
                    ForEach(presets) { preset in
                        ZPanelValueRow(title: preset.label(locale),
                                       detail: preset.displayAddress
                                           + (values[preset.address].map { " = \($0)" } ?? "")) {
                            HStack(spacing: 6) {
                                ZPanelChip(title: HubLanguage.text("Read")) {
                                    access(preset.address) { values[preset.address] = $0 }
                                }
                                ForEach(preset.quickValues, id: \.self) { value in
                                    ZPanelChip(title: value.formatted()) {
                                        access(preset.address, write: value) { values[preset.address] = $0 }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            if let charSpec {
                ZPanelSection(title: "Party & characters") {
                    ZPanelMenuRow(label: "Character",
                                  selectionTitle: characterTitle(selectedCharId, charSpec),
                                  items: characterMenuItems(charSpec),
                                  selection: $selectedCharId)
                    ZPanelStepperRow(label: "Character ID: #\(selectedCharId)",
                                     value: $selectedCharId,
                                     range: charSpec.minCharId...charSpec.maxCharId)
                    ForEach(charSpec.stats) { stat in
                        let targetAddr = stat.address(for: selectedCharId)
                        ZPanelValueRow(title: stat.label(locale),
                                       detail: stat.displayAddress(for: selectedCharId)
                                           + (values[targetAddr].map { " = \($0)" } ?? "")) {
                            HStack(spacing: 6) {
                                ZPanelChip(title: HubLanguage.text("Read")) {
                                    access(targetAddr) { values[targetAddr] = $0 }
                                }
                                ForEach(stat.quickValues, id: \.self) { value in
                                    ZPanelChip(title: value.formatted()) {
                                        access(targetAddr, write: value) { values[targetAddr] = $0 }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            if presets.isEmpty && charSpec == nil {
                ZPanelSection(title: nil) {
                    ZPanelRow(label: "No modifier entries are defined for this game yet.") { EmptyView() }
                    ZPanelRow(label: "Game speed above is always available.") { EmptyView() }
                }
            }
            ZPanelSection(title: "Custom global variable") {
                ZPanelTextFieldRow(label: "Address", placeholder: "Address (hex or decimal)", text: $address)
                ZPanelTextFieldRow(label: "Value", placeholder: "Value (integer)", text: $input,
                                   keyboard: .numbersAndPunctuation)
                HStack(spacing: 6) {
                    ZPanelChip(title: HubLanguage.text("Read")) {
                        guard let parsed = parsedAddress else { failed = true; return }
                        access(parsed) { input = String($0); values[parsed] = $0 }
                    }
                    ZPanelChip(title: HubLanguage.text("Write")) {
                        guard let parsed = parsedAddress,
                              let value = Int64(input.trimmingCharacters(in: .whitespacesAndNewlines))
                        else { failed = true; return }
                        access(parsed, write: value) { values[parsed] = $0 }
                    }
                }
            }
        }
        .disabled(busy)
        .alert("Operation failed", isPresented: $failed) { Button("OK", role: .cancel) {} }
        .onAppear {
            speed = GameOptions.speed(game.id)
            encoding = GameOptions.encoding(game.id)
            if let charSpec {
                selectedCharId = charSpec.characters.first?.id ?? charSpec.minCharId
                if live { refreshPartyState(charSpec) }
            }
        }
        .onChange(of: selectedCharId) { newId in
            if live, let charSpec { refreshCharacterStats(charSpec, charId: newId) }
        }
    }

    /// The library page keeps the system Form it has always had.
    @ViewBuilder private var formBody: some View {
        Form {
            Section("Game speed") {
                Text(speed.formatted(.number.precision(.fractionLength(0...2))) + "×")
                Slider(value: Binding(get: { speed }, set: { value in
                    guard value != speed else { return }
                    speed = value
                    UserDefaults.standard.set(value, forKey: GameOptions.speedKey(game.id))
                    if live { ome_set_speed(Float(value)) }
                }), in: 0.5...8, step: 0.05)
            }
            if !live {
                Picker("Text encoding", selection: Binding(get: { encoding }, set: { value in
                    guard value != encoding else { return }
                    encoding = value
                    UserDefaults.standard.set(value, forKey: GameOptions.encodingKey(game.id))
                })) {
                    Text("Automatic").tag(0)
                    Text("Japanese (CP932)").tag(932)
                    Text("Simplified Chinese (CP936)").tag(936)
                    Text("UTF-8").tag(65001)
                }
                Text("Open the game menu while playing to read or change values.")
                    .foregroundColor(.secondary)
            }
            if !presets.isEmpty {
                Section("Modifier presets") {
                    ForEach(presets) { preset in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(preset.label(locale))
                            Text(preset.displayAddress + (values[preset.address].map { " = \($0)" } ?? ""))
                                .font(.caption.monospaced()).foregroundColor(.secondary)
                            if live {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack {
                                        Button("Read") { access(preset.address) { values[preset.address] = $0 } }
                                        ForEach(preset.quickValues, id: \.self) { value in
                                            Button(value.formatted()) {
                                                access(preset.address, write: value) { values[preset.address] = $0 }
                                            }
                                        }
                                    }.buttonStyle(.bordered)
                                }
                            } else {
                                Text(preset.quickValues.map { $0.formatted() }.joined(separator: " · "))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            if let charSpec {
                Section("Party & characters") {
                    Picker("Character", selection: $selectedCharId) {
                        ForEach(sortedCharacters(charSpec)) { entry in
                            Text(characterBadge(entry)).tag(entry.id)
                        }
                        if !charSpec.characters.contains(where: { $0.id == selectedCharId }) {
                            Text("#\(selectedCharId)").tag(selectedCharId)
                        }
                    }
                    Stepper("Character ID: #\(selectedCharId)", value: $selectedCharId, in: charSpec.minCharId...charSpec.maxCharId)
                        .font(.caption)
                    ForEach(charSpec.stats) { stat in
                        let targetAddr = stat.address(for: selectedCharId)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(stat.label(locale))
                            Text(stat.displayAddress(for: selectedCharId) + (values[targetAddr].map { " = \($0)" } ?? ""))
                                .font(.caption.monospaced()).foregroundColor(.secondary)
                            if live {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack {
                                        Button("Read") { access(targetAddr) { values[targetAddr] = $0 } }
                                        ForEach(stat.quickValues, id: \.self) { value in
                                            Button(value.formatted()) {
                                                access(targetAddr, write: value) { values[targetAddr] = $0 }
                                            }
                                        }
                                    }.buttonStyle(.bordered)
                                }
                            } else {
                                Text(stat.quickValues.map { $0.formatted() }.joined(separator: " · "))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            if live {
                if presets.isEmpty && charSpec == nil {
                // An empty page is a bug report waiting to happen: say so instead of rendering nothing (#W482 2).
                Section {
                    Text("No modifier entries are defined for this game yet.")
                        .foregroundColor(.secondary)
                    Text("Game speed above is always available.")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Section("Custom global variable") {
                    TextField("Address (hex or decimal)", text: $address).autocapitalization(.none)
                    TextField("Value (integer)", text: $input).keyboardType(.numbersAndPunctuation)
                    HStack {
                        Button("Read") {
                            guard let parsed = parsedAddress else { failed = true; return }
                            access(parsed) { input = String($0); values[parsed] = $0 }
                        }
                        Button("Write") {
                            guard let parsed = parsedAddress,
                                  let value = Int64(input.trimmingCharacters(in: .whitespacesAndNewlines))
                            else { failed = true; return }
                            access(parsed, write: value) { values[parsed] = $0 }
                        }
                    }.buttonStyle(.bordered)
                }
            }
        }
        .disabled(busy)
        .navigationTitle("Modifier")
        .onAppear {
            speed = GameOptions.speed(game.id)
            encoding = GameOptions.encoding(game.id)
            if let charSpec {
                selectedCharId = charSpec.characters.first?.id ?? charSpec.minCharId
                if live { refreshPartyState(charSpec) }
            }
        }
        .onChange(of: selectedCharId) { newId in
            if live, let charSpec { refreshCharacterStats(charSpec, charId: newId) }
        }
        .alert("Operation failed", isPresented: $failed) { Button("OK", role: .cancel) {} }
    }

    private var parsedAddress: Int32? {
        let clean = address.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.lowercased().hasPrefix("0x") ? Int32(clean.dropFirst(2), radix: 16) : Int32(clean)
    }

    private func refreshPartyState(_ spec: CharacterModifierSpec) {
        let charIds = spec.characters.map(\.id)
        let statBases = spec.stats.map { ($0.baseAddress, $0.stride) }
        let globalAddrs = presets.map(\.address)
        Task { @MainActor in
            let scanned = await Task.detached(priority: .userInitiated) { () -> ([Int: Int64], Set<Int>, Set<Int>, [Int32: Int64]) in
                var levels: [Int: Int64] = [:]
                var active: Set<Int> = []
                var recruited: Set<Int> = []
                var refreshed: [Int32: Int64] = [:]
                for cid in charIds {
                    if spec.flagBase != 0 {
                        var flags: Int64 = 0
                        if ome_read_global_int(spec.flagBase + Int32(cid), &flags) == 0 {
                            if spec.activeMask != 0 && (flags & spec.activeMask) == spec.activeValue {
                                active.insert(cid)
                            }
                            if spec.recruitedMask != 0 && (flags & spec.recruitedMask) != 0 {
                                recruited.insert(cid)
                            }
                        }
                    }
                    if spec.levelBase != 0 {
                        var lv: Int64 = 0
                        if ome_read_global_int(spec.levelBase + Int32(cid), &lv) == 0, lv > 0 {
                            levels[cid] = lv
                        }
                    }
                }
                for addr in globalAddrs {
                    var current: Int64 = 0
                    if ome_read_global_int(addr, &current) == 0 {
                        refreshed[addr] = current
                    }
                }
                let firstChar = charIds.first(where: { active.contains($0) })
                    ?? charIds.first(where: { recruited.contains($0) })
                    ?? charIds.first ?? spec.minCharId
                for (base, stride) in statBases {
                    let addr = base + Int32(firstChar) * stride
                    var current: Int64 = 0
                    if ome_read_global_int(addr, &current) == 0 {
                        refreshed[addr] = current
                    }
                }
                return (levels, active, recruited, refreshed)
            }.value
            charLevels = scanned.0
            activeCharIds = scanned.1
            recruitedCharIds = scanned.2
            for (addr, current) in scanned.3 { values[addr] = current }
            if let first = sortedCharacters(spec).first {
                selectedCharId = first.id
            }
        }
    }

    private func refreshCharacterStats(_ spec: CharacterModifierSpec, charId: Int) {
        let statAddrs = spec.stats.map { $0.address(for: charId) }
        Task { @MainActor in
            let refreshed = await Task.detached(priority: .userInitiated) { () -> [Int32: Int64] in
                var out: [Int32: Int64] = [:]
                for addr in statAddrs {
                    var current: Int64 = 0
                    if ome_read_global_int(addr, &current) == 0 {
                        out[addr] = current
                    }
                }
                return out
            }.value
            for (addr, current) in refreshed { values[addr] = current }
        }
    }

    private func access(_ address: Int32, write: Int64? = nil, result: @escaping (Int64) -> Void) {
        guard !busy else { return }
        busy = true
        var refreshAddresses = write != nil ? presets.map(\.address) : []
        if write != nil, let charSpec {
            refreshAddresses.append(contentsOf: charSpec.stats.map { $0.address(for: selectedCharId) })
        }
        let cid = selectedCharId
        let lvAddr = charSpec.map { $0.levelBase != 0 ? $0.levelBase + Int32(cid) : 0 } ?? 0
        Task { @MainActor in
            let outcome = await Task.detached(priority: .userInitiated) { () -> (Int64, [Int32: Int64], Int64?)? in
                if let write {
                    guard ome_write_global_int(address, write) == 0 else { return nil }
                    var refreshed: [Int32: Int64] = [:]
                    for presetAddress in refreshAddresses {
                        var current: Int64 = 0
                        if ome_read_global_int(presetAddress, &current) == 0 {
                            refreshed[presetAddress] = current
                        }
                    }
                    var readBack: Int64 = write
                    if let cached = refreshed[address] {
                        readBack = cached
                    } else if ome_read_global_int(address, &readBack) != 0 {
                        readBack = write
                    }
                    var updatedLv: Int64? = nil
                    if lvAddr != 0 {
                        if let cachedLv = refreshed[lvAddr], cachedLv > 0 {
                            updatedLv = cachedLv
                        } else {
                            var lvVal: Int64 = 0
                            if ome_read_global_int(lvAddr, &lvVal) == 0, lvVal > 0 {
                                updatedLv = lvVal
                            }
                        }
                    }
                    return (readBack, refreshed, updatedLv)
                }
                var value: Int64 = 0
                return ome_read_global_int(address, &value) == 0 ? (value, [:], nil) : nil
            }.value
            busy = false
            if let (value, refreshed, updatedLv) = outcome {
                for (presetAddress, current) in refreshed {
                    values[presetAddress] = current
                }
                if let updatedLv {
                    charLevels[cid] = updatedLv
                }
                result(value)
            } else {
                failed = true
            }
        }
    }
}

struct RuntimeGameMenu: View {
    let game: InstalledGame
    let runtime: RuntimeGamepad
    let skipEnabled: Bool
    let touchEnabled: Bool

    var body: some View {
        NavigationView {
            Form {
                Section {
                    NavigationLink {
                        GameModifierView(game: game, live: true)
                    } label: { Label("Modifier", systemImage: "slider.horizontal.3") }
                    NavigationLink {
                        GamepadSettingsView(gameID: game.id) { runtime.editedProfile() }
                    } label: { Label("Gamepad and touch controls", systemImage: "gamecontroller") }
                }
                Section {
                    Button {
                        runtime.dismissMenu { runtime.toggleSkip() }
                    } label: {
                        Label("Ctrl skip", systemImage: skipEnabled ? "checkmark.circle.fill" : "circle")
                    }
                    Button(touchEnabled ? LocalizedStringKey("Hide touch controls") : "Show touch controls") {
                        runtime.dismissMenu { runtime.toggleTouchControls() }
                    }
                    Button("Right click") { runtime.dismissMenu { runtime.rightClick() } }
                    Button("Screenshot") { runtime.dismissMenu { runtime.screenshot() } }
                    Button("Return to title") { runtime.dismissMenu { ome_request_return_to_title() } }
                    Button("Exit game", role: .destructive) { runtime.dismissMenu { eushully_ios_exit_game() } }
                }
            }
            .navigationTitle("Game menu")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { runtime.dismissMenu() } } }
        }
        .navigationViewStyle(.stack)
        .tint(HubTheme.primary)
    }
}
