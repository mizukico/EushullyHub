import XCTest

/// 模拟器验收：控制层的基础交互。
///
/// 约定（App 侧钩子，见 reports/SIMVERIFY-HOOKS.md）：
/// 启动参数 `-ZControlSelfTest 1` 直接显示 mock 游戏画面 + 控制层；
/// 控制层里有一个无障碍探针 `zcontrol.probe`，它的 accessibilityValue 是一段 JSON，
/// 报告 screen / expanded / bar / panel / menu / buttons / taps 的当前几何与计数（单位 pt，屏幕坐标）。
///
/// 控制层只在横屏构建（ZControlOverlay.rebuildChrome 要求 bounds.width > bounds.height），
/// 所以测试先把模拟器转成横屏，再等白条几何变成非零。
///
/// 所有断言都用相对量（位移点数、尺寸上限、元素个数），不写死模拟器像素。
final class ZControlUITests: XCTestCase {

    private var app: XCUIApplication!
    private let probeID = "zcontrol.probe"

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ZControlSelfTest", "1"]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        app = nil
    }

    // MARK: - probe helpers

    private var probe: XCUIElement {
        app.descendants(matching: .any).matching(identifier: probeID).firstMatch
    }

    private func save(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func saveHierarchy(_ name: String) {
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "hierarchy-\(name)"
        tree.lifetime = .keepAlways
        add(tree)
    }

    /// 探针本身（等它出现；等不到就把无障碍树存下来再失败）。
    private func requireProbe() -> XCUIElement {
        if probe.waitForExistence(timeout: 60) {
            return probe
        }
        saveHierarchy("probe-missing")
        XCTFail("找不到 \(probeID)：`-ZControlSelfTest 1` 自检模式或无障碍探针没有生效")
        return probe
    }

    private func json(_ element: XCUIElement) -> [String: Any] {
        guard let raw = element.value as? String, let data = raw.data(using: .utf8),
              let parsed = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            saveHierarchy("probe-unreadable")
            XCTFail("\(probeID) 的 accessibilityValue 不是 JSON：\(element.value as? String ?? "<nil>")")
            return [:]
        }
        return parsed
    }

    private func vector(_ values: Any?) -> [CGFloat]? {
        guard let list = values as? [Any] else { return nil }
        let converted = list.compactMap { ($0 as? NSNumber).map { CGFloat(truncating: $0) } }
        return converted.count == list.count ? converted : nil
    }

    private func rect(_ json: [String: Any], _ key: String) -> [CGFloat]? {
        guard let values = vector(json[key]), values.count == 4 else { return nil }
        return values
    }

    private func number(_ json: [String: Any], _ key: String) -> Int {
        (json[key] as? NSNumber)?.intValue ?? -1
    }

    private func screenSize(_ json: [String: Any]) -> CGSize {
        guard let values = vector(json["screen"]), values.count == 2 else { return CGSize(width: 0, height: 0) }
        return CGSize(width: values[0], height: values[1])
    }

    private func centre(_ frame: [CGFloat]) -> CGPoint {
        CGPoint(x: frame[0] + frame[2] / 2, y: frame[1] + frame[3] / 2)
    }

    private func centre(_ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    /// 屏幕坐标（pt）→ 可操作的坐标。
    private func point(_ p: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: p.x, dy: p.y))
    }

    private struct ButtonInfo {
        let id: String
        let frame: [CGFloat]
    }

    private func buttons(_ json: [String: Any]) -> [ButtonInfo] {
        guard let list = json["buttons"] as? [[String: Any]] else { return [] }
        var out: [ButtonInfo] = []
        for entry in list {
            guard let id = entry["id"] as? String, let frame = vector(entry["frame"]), frame.count == 4 else { continue }
            out.append(ButtonInfo(id: id, frame: frame))
        }
        return out
    }

    /// 转横屏后控制层才建：等到白条有非零宽高，最多 30 s。
    private func requireBar(_ element: XCUIElement) -> [CGFloat] {
        for _ in 0..<60 {
            if let bar = rect(json(element), "bar"), bar[2] > 1, bar[3] > 1 {
                return bar
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        saveHierarchy("bar-never-laid-out")
        XCTFail("白条几何一直是 0（控制层没构建）：\(element.value as? String ?? "<nil>")")
        return [0, 0, 0, 0]
    }

    /// 点白条展开按钮列，并等它长出来。
    private func expand(_ element: XCUIElement) -> [CGFloat] {
        let bar = requireBar(element)
        point(centre(bar)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        return bar
    }

    /// 面板只能从「控制菜单」进入（用户规格 §3/§4）。入口不在就直说是缺入口，而不是笼统地报面板没开。
    private func openPanel(_ element: XCUIElement) -> [CGFloat] {
        _ = expand(element)
        let opener = app.buttons["control-menu"]
        if !opener.waitForExistence(timeout: 5) {
            let ids = buttons(json(element)).map { $0.id }
            saveHierarchy("no-panel-entry")
            XCTFail("控制面板没有入口：展开的 7 个按钮里没有 control-menu（当前是 \(ids)）")
            return [0, 0, 0, 0]
        }
        opener.tap()
        Thread.sleep(forTimeInterval: 0.8)
        guard let panel = rect(json(element), "panel") else {
            saveHierarchy("panel-not-shown")
            XCTFail("点了 control-menu，面板没打开（probe.panel = null）")
            return [0, 0, 0, 0]
        }
        return panel
    }

    // MARK: - tests

    /// 用户反复踩的坑：按着白条拖，白条必须跟着手指走。
    /// 判据：拖 200 pt，白条中心位移 ≥150 pt（相对量，不是绝对像素）。
    func test_bar_drag_follows_finger() {
        let element = requireProbe()
        let bar = requireBar(element)
        save("bar-before-drag")

        let start = centre(bar)
        let travel: CGFloat = 200
        let toward: CGFloat = start.x > app.frame.midX ? -travel : travel
        point(start).press(forDuration: 0.25,
                           thenDragTo: point(CGPoint(x: start.x + toward, y: start.y)))
        // 松手后是 0.28 s 的吸附动画，等它停下再量。
        Thread.sleep(forTimeInterval: 1.0)
        save("bar-after-drag")

        let moved = rect(json(element), "bar") ?? bar
        let distance = abs(centre(moved).x - centre(bar).x) + abs(centre(moved).y - centre(bar).y)
        XCTAssertGreaterThanOrEqual(
            distance, 150,
            "拖了 \(Int(travel))pt，白条只移动了 \(Int(distance))pt（要求 ≥150pt）：before=\(bar) after=\(moved)")
    }

    /// 点白条一下，必须展开成 7 个按钮。
    func test_bar_tap_expands_buttons() {
        let element = requireProbe()
        _ = expand(element)
        let state = json(element)
        save("expanded-column")
        XCTAssertEqual(state["expanded"] as? Bool, true, "点白条之后 probe.expanded 还是 false")
        let list = buttons(state)
        XCTAssertEqual(list.count, 7, "展开后应有 7 个按钮，实际 \(list.count)：\(list.map { $0.id })")
        let missing = list.filter { !app.buttons[$0.id].exists }.map { $0.id }
        XCTAssertTrue(missing.isEmpty, "这些按钮不在无障碍树里：\(missing)")
    }

    /// 每个按钮都要有图标与可点状态：label 非空、enabled、且在无障碍树上；逐个存图供人看。
    func test_buttons_have_icons() {
        let element = requireProbe()
        _ = expand(element)
        let list = buttons(json(element))
        XCTAssertEqual(list.count, 7, "展开后应有 7 个按钮，实际 \(list.count)")
        for entry in list {
            let button = app.buttons[entry.id]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "按钮 \(entry.id) 不在无障碍树里")
            XCTAssertFalse(button.label.isEmpty, "按钮 \(entry.id) 没有 accessibilityLabel（等于没有图标可读名）")
            XCTAssertTrue(button.isEnabled, "按钮 \(entry.id) 不可点")
            let shot = XCTAttachment(screenshot: button.screenshot())
            shot.name = "button-\(entry.id)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// 按住按钮时必须有可见反馈：按住期间的截图和常态截图要有像素差异。
    func test_press_feedback_changes() {
        let element = requireProbe()
        _ = expand(element)
        let button = app.buttons["right-click"]
        guard button.waitForExistence(timeout: 5) else {
            saveHierarchy("no-right-click")
            XCTFail("展开后找不到 right-click 按钮")
            return
        }
        let resting = XCUIScreen.main.screenshot()
        var pressed: XCUIScreenshot?
        let grabbed = XCTestExpectation(description: "按住期间的截图")
        // 按住是阻塞调用，只能在另一条线程上抓：0.5 s 落在按住的时间窗里面。
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.5) {
            pressed = XCUIScreen.main.screenshot()
            grabbed.fulfill()
        }
        point(centre(button.frame)).press(forDuration: 1.2)
        wait(for: [grabbed], timeout: 5)

        guard let during = pressed else {
            XCTFail("按住的时候没抓到截图")
            return
        }
        for (name, shot) in [("press-resting", resting), ("press-held", during)] {
            let attachment = XCTAttachment(screenshot: shot)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertNotEqual(resting.pngRepresentation, during.pngRepresentation,
                          "按住 right-click 1.2s，画面完全没有变化（没有按下反馈）")
    }

    /// 面板必须小、且不能盖满屏。用户口径：宽 ≤340 pt、高 ≤370 pt。
    func test_panel_size_and_no_fullscreen() {
        let element = requireProbe()
        _ = openPanel(element)
        let state = json(element)
        let screen = screenSize(state)
        guard let panel = rect(state, "panel") else { return }
        save("panel-open")
        XCTAssertLessThanOrEqual(panel[2], 340,
                                 "面板宽 \(Int(panel[2]))pt，超过用户上限 340pt（屏幕 \(Int(screen.width))×\(Int(screen.height))pt）")
        XCTAssertLessThanOrEqual(panel[3], 370,
                                 "面板高 \(Int(panel[3]))pt，超过用户上限 370pt（屏幕 \(Int(screen.width))×\(Int(screen.height))pt）")
        XCTAssertLessThan(panel[2], screen.width * 0.9, "面板宽 \(Int(panel[2]))pt 已经接近全屏宽 \(Int(screen.width))pt")
        XCTAssertLessThan(panel[3], screen.height * 0.95, "面板高 \(Int(panel[3]))pt 已经接近全屏高 \(Int(screen.height))pt")
    }

    /// 面板开 → 点面板外 → 面板消失，而且这一下要落到游戏上（taps 加一）。
    func test_tap_outside_closes_panel_and_passes_through() {
        let element = requireProbe()
        _ = openPanel(element)
        let before = json(element)
        let screen = screenSize(before)
        let tapsBefore = number(before, "taps")
        // 面板靠边，另一侧的空白处一定是「外面」。
        guard let panel = rect(before, "panel") else { return }
        let outsideX = panel[0] > screen.width / 2 ? screen.width * 0.15 : screen.width * 0.85
        point(CGPoint(x: outsideX, y: screen.height * 0.5)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("after-outside-tap")
        let after = json(element)
        XCTAssertNil(rect(after, "panel"), "点了面板外，面板还开着")
        XCTAssertEqual(number(after, "taps"), tapsBefore + 1,
                       "点面板外没有透传到游戏：taps \(tapsBefore) → \(number(after, "taps"))")
    }

    /// 面板之外，任何时候点空白处都要透传给游戏。
    func test_tap_outside_passes_through_game() {
        let element = requireProbe()
        let bar = requireBar(element)
        let before = json(element)
        let screen = screenSize(before)
        let tapsBefore = number(before, "taps")
        // 白条在右边缘，屏幕左侧中部一定是空白。
        let taps = CGPoint(x: bar[0] < screen.width / 2 ? screen.width * 0.85 : screen.width * 0.15,
                           y: screen.height * 0.5)
        point(taps).tap()
        Thread.sleep(forTimeInterval: 0.5)
        let after = json(element)
        XCTAssertEqual(number(after, "taps"), tapsBefore + 1,
                       "点空白处没有透传到游戏：taps \(tapsBefore) → \(number(after, "taps"))")
    }

    /// 按住白条 1.2 s（长按阈值 1.06 s）→ 长按菜单出现。
    func test_long_press_opens_menu() {
        let element = requireProbe()
        let bar = requireBar(element)
        save("before-long-press")
        point(centre(bar)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        save("long-press-menu")
        let state = json(element)
        XCTAssertNotNil(rect(state, "menu"), "按住白条 1.6s 之后长按菜单没出现（probe.menu = null）")
    }

    /// 把白条移到顶部再展开：按钮必须横向排成一排（midY 一致、midX 递增）。
    func test_top_edge_horizontal_row() {
        let element = requireProbe()
        let bar = requireBar(element)
        point(centre(bar)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        let moveTop = app.buttons["move-top"]
        guard moveTop.waitForExistence(timeout: 5) else {
            saveHierarchy("no-move-top")
            XCTFail("长按菜单里没有 move-top 按钮")
            return
        }
        moveTop.tap()
        Thread.sleep(forTimeInterval: 0.6)
        _ = expand(element)
        save("top-edge-row")
        let list = buttons(json(element))
        XCTAssertEqual(list.count, 7, "顶部展开后应有 7 个按钮，实际 \(list.count)")
        let midY = list.map { $0.frame[1] + $0.frame[3] / 2 }
        let midX = list.map { $0.frame[0] + $0.frame[2] / 2 }
        guard let low = midY.min(), let high = midY.max() else { return }
        XCTAssertLessThanOrEqual(high - low, 2, "顶部横排：各钮 midY 应该一样，实际 \(midY)")
        for index in 1..<midX.count where midX[index] <= midX[index - 1] {
            XCTFail("顶部横排：midX 应该递增，实际 \(midX)")
            return
        }
    }
}
