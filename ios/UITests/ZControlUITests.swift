import XCTest

/// 模拟器验收：控制层的基础交互。
///
/// 入口（App 侧已实现，见 feature/zcontrol 的 a34cd11）：
///   `-ZControlSelfTest 1` → 跳过游戏库，显示 mock 游戏（`zcontrol.mockgame`，accessibilityValue = `passthrough=N`）
///   并把真正的 `ZControlOverlay` 挂上去；无障碍 id：`zcontrol.bar`（44 pt 触摸带）、`zcontrol.bar.visual`、
///   `zcontrol.button.0…6`、`zcontrol.panel`、`zguide.capsule`。
///
/// 控制层只在横屏构建（`ZControlOverlay.rebuildChrome` 要求 bounds.width > bounds.height），
/// 所以先把模拟器转成横屏再断言。所有判据都用相对量，不写死模拟器像素。
final class ZControlUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ZControlSelfTest", "1", "-ZControlTouchTrace", "1", "-ZPerfTrace", "1"]
        // 形态会存进 UserDefaults（zcontrol.form），上一条用例切到悬浮会把后面全带偏；
        // 用 NSArgumentDomain 强制每条用例从贴边侧栏开始。
        app.launchArguments += ["-zcontrol.form", "sidebar"]
        // 鼠标模式也是 UserDefaults 状态，键是 `zcontrol.mouse.<game.id>`；自检 mock 游戏 id 是目录名
        // `zcontrol-selftest`。上一条用例开过鼠标模式，后面「点空白」就会被合成点击吃掉（passthrough 0→0）。
        app.launchArguments += ["-zcontrol.mouse.zcontrol-selftest", "NO"]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        app = nil
    }

    // MARK: - elements

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private var bar: XCUIElement { element("zcontrol.bar") }
    private var panel: XCUIElement { element("zcontrol.panel") }
    private var mockGame: XCUIElement { element("zcontrol.mockgame") }

    /// 展开后的 8 个按钮：7 个带数字后缀（0…6），第 8 个是攻略入口（id 固定为 zcontrol.button.guide）。
    private func buttons() -> [XCUIElement] {
        let query = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "zcontrol.button."))
        return query.allElementsBoundByIndex.sorted { first, second in
            (Int(first.identifier.dropFirst("zcontrol.button.".count)) ?? 99)
                < (Int(second.identifier.dropFirst("zcontrol.button.".count)) ?? 99)
        }
    }

    /// `passthrough` 计数：mock 游戏视图的 accessibilityValue / label 形如 `passthrough=3`。
    private func passthrough() -> Int? {
        let raw = (mockGame.value as? String) ?? ""
        let label = mockGame.label
        for text in [raw, label] where text.hasPrefix("passthrough=") {
            if let value = Int(text.dropFirst("passthrough=".count)) { return value }
        }
        return nil
    }

    // MARK: - screenshots and failure helpers

    private func save(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func saveHierarchy(_ name: String) {
        let tree = app.debugDescription
        print("=== accessibility hierarchy (\(name)) ===\n\(tree)\n=== end hierarchy ===")
        let attachment = XCTAttachment(string: tree)
        attachment.name = "hierarchy-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 白条出现（转横屏后控制层才建）。
    private func requireBar() -> CGRect {
        guard bar.waitForExistence(timeout: 30) else {
            saveHierarchy("bar-missing")
            XCTFail("找不到 zcontrol.bar：控制层没建起来（横屏？自检入口？）")
            return .zero
        }
        var frame = bar.frame
        var attempts = 0
        while (frame.width < 1 || frame.height < 1) && attempts < 20 {
            Thread.sleep(forTimeInterval: 0.5)
            frame = bar.frame
            attempts += 1
        }
        if frame.width < 1 || frame.height < 1 {
            saveHierarchy("bar-zero")
            XCTFail("zcontrol.bar 的几何是 \(frame)：控制层没在横屏下构建")
            return .zero
        }
        return frame
    }

    /// 表单内容在折叠线以下时，往下滚直到目标元素可点（事件驱动，最多 8 次）。
    /// 表单往下滚到目标按钮：**小步拖拽**（每步约 1/3 屏），每步都查一次，存在且可点即停。
    private func scrollToButton(_ name: String) -> XCUIElement? {
        let target = app.buttons[name]
        if target.exists && target.isHittable { return target }
        for _ in 0..<12 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                .press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            Thread.sleep(forTimeInterval: 0.25)
            if target.exists && target.isHittable { return target }
        }
        for _ in 0..<12 {                       // 滚过头就往回找
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
                .press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65)))
            Thread.sleep(forTimeInterval: 0.25)
            if target.exists && target.isHittable { return target }
        }
        return target.exists ? target : nil
    }
    /// 按 accessibilityLabel 找按钮（双列后序号会变，label 稳定）。
    private func button(named label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// 点白条展开，等按钮列长出来。第一次点击可能落在控制层还没就绪的那一帧上，最多重试三下。
    @discardableResult
    private func expand() -> [XCUIElement] {
        for _ in 0..<3 {
            let frame = requireBar()
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            for _ in 0..<12 {
                let list = buttons()
                if list.count >= 8 { return list }
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
        let list = buttons()
        saveHierarchy("expand")
        XCTFail("点了三次白条，只出现 \(list.count) 个按钮（期望 8 个）：\(list.map { $0.identifier })")
        return list
    }

    private func tap(_ point: CGPoint) {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }

    /// XCUITest 的 `withOffset` 与 app 自己的坐标空间在横屏下会差一次旋转：
    /// 实测请求 (37.17, 241.01)（胶囊中心，app 坐标）时，app 收到的是 (161, 37) ——
    /// 正好是 (H − y, x)（H=402）。要落在 app 坐标 (x,y)，就得请求它的逆 (y, H − x)。
    /// 竖屏时两者一致，不换算。
    private func appPoint(_ point: CGPoint) -> CGPoint {
        let frame = app.frame
        guard frame.width > frame.height else { return point }
        let converted = CGPoint(x: point.y, y: frame.height - point.x)
        print("ZCONTROL coordinate-space convert app.frame=\(frame.size) \(point) -> \(converted)")
        return converted
    }

    // MARK: - screenshot capture for the three-way comparison

    private func probeJSON() -> [String: Any]? {
        guard let raw = element("zcontrol.probe").value as? String,
              let data = raw.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private func frameArray(_ element: XCUIElement) -> [CGFloat] {
        let frame = element.frame
        return [frame.minX, frame.minY, frame.width, frame.height]
    }

    /// 存一份「像素 + 坐标」：`ours-<state>.png` 与 `ours-<state>.json`（元素 frame 用屏幕 pt）。
    /// 用来和原型图 / ZS 参考帧做三方对比，跑完由 `collect_states.py` 收集进 `artifacts/ours/`。
    private func captureState(_ name: String) {
        Thread.sleep(forTimeInterval: 0.3)
        var elements: [String: Any] = [:]
        for (key, identifier) in [("bar", "zcontrol.bar"), ("barVisual", "zcontrol.bar.visual"),
                                  ("overlay", "zcontrol.overlay"), ("mockGame", "zcontrol.mockgame")] {
            let target = element(identifier)
            if target.exists { elements[key] = frameArray(target) }
        }
        var buttonList: [[String: Any]] = []
        for button in buttons() where button.exists {
            buttonList.append(["id": button.identifier, "label": button.label, "frame": frameArray(button)])
        }
        elements["buttons"] = buttonList
        let panelElement = element("zcontrol.panel")
        elements["panel"] = (panelElement.exists && panelElement.isHittable) ? frameArray(panelElement) : NSNull()

        var payload: [String: Any] = [
            "state": name,
            "screen": [app.frame.width, app.frame.height],
            "elements": elements,
        ]
        if let probe = probeJSON() { payload["probe"] = probe }
        let options: JSONSerialization.WritingOptions = [.sortedKeys, .prettyPrinted]
        let text = (try? JSONSerialization.data(withJSONObject: payload, options: options))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        print("CAPTURE-\(name): \(text)")
        let json = XCTAttachment(string: text)
        json.name = "ours-\(name).json"
        json.lifetime = .keepAlways
        add(json)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "ours-\(name).png"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// 抓 6 个状态里的前 3 个：收起态 / 展开态 / 面板打开。每个状态都用 probe 的 JSON 确认真的到位。
    func test_capture_states() {
        _ = requireBar()
        guard let collapsed = probeJSON(), collapsed["expanded"] as? Bool == false else {
            XCTFail("收起态没确认：probe = \(probeJSON() ?? [:])")
            return
        }
        captureState("collapsed")

        let list = expand()
        XCTAssertEqual(list.count, 8, "展开应有 8 个按钮，实际 \(list.count)")
        guard let expanded = probeJSON(), expanded["expanded"] as? Bool == true else {
            XCTFail("展开态没确认：probe = \(probeJSON() ?? [:])")
            return
        }
        captureState("expanded")

        // 双列后序号会变（左列 0-2、右列 3-6），齿轮按 label 找，别按序号。
        let gear = button(named: "Control menu")
        guard gear.waitForExistence(timeout: 5) else {
            saveHierarchy("no-gear")
            XCTFail("找不到「Control menu」按钮（齿轮 = 面板入口）")
            return
        }
        gear.tap()
        var opened = false
        for _ in 0..<20 {
            if let probe = probeJSON(), !(probe["panel"] is NSNull) { opened = true; break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        if !opened { saveHierarchy("panel-not-opened") }
        XCTAssertTrue(opened, "点齿轮之后 probe.panel 还是 null：面板没打开")
        if let probe = probeJSON() {
            XCTAssertEqual(probe["expanded"] as? Bool, true,
                           "打开面板之后 expanded 变成了 false：面板把按钮列收起了（应该并存）")
        }
        captureState("panel")
    }

    /// P0-1：按钮要有反应。双列版的左列是 设置 / 手柄设置 / 修改器，右列是 退出 / 会话记录 / 快进 / 右键。
    /// 这里点 ⚙（Control menu）验证面板、点 ✏（Modifier）验证二级页出现，退出按钮会弹确认框所以不点。
    func test_each_button_changes_state() {
        _ = expand()
        XCTAssertEqual(probeJSON()?["expanded"] as? Bool, true, "展开后 probe.expanded 不是 true")

        let gear = button(named: "Control menu")
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "找不到 ⚙（Control menu）")
        gear.tap()
        var panelOpened = false
        for _ in 0..<20 {
            if let probe = probeJSON(), !(probe["panel"] is NSNull) { panelOpened = true; break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        save("after-gear-button")
        XCTAssertTrue(panelOpened, "点 ⚙ 之后 probe.panel 还是 null：面板入口没生效")

        // 关掉面板，再点修改器
        let screen = app.frame.size
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: screen.width * 0.15, dy: screen.height * 0.5)).tap()
        Thread.sleep(forTimeInterval: 0.6)
        _ = expand()
        let pencil = button(named: "Modifier")
        XCTAssertTrue(pencil.waitForExistence(timeout: 5), "找不到 ✏（Modifier）")
        pencil.tap()
        Thread.sleep(forTimeInterval: 1.2)
        save("after-modifier-button")
        XCTAssertTrue(app.staticTexts["Modifier"].waitForExistence(timeout: 5),
                      "点 ✏ 之后没有出现修改器页面")
    }
    // MARK: - tests

    /// 最小检查（run 指定的「只查探针」用）：`zcontrol.probe` 在不在运行时的无障碍树里，
    /// 以及在场的所有 `zcontrol.*` id 和探针的 JSON 值。不跑别的断言。
    func test_probe_presence() {
        let probeElement = element("zcontrol.probe")
        let found = probeElement.waitForExistence(timeout: 60)
        save("probe-check-screen")
        var ids: [String] = []
        for child in app.descendants(matching: .any).allElementsBoundByIndex {
            let identifier = child.identifier
            if identifier.hasPrefix("zcontrol.") || identifier.hasPrefix("zguide.") {
                ids.append(identifier)
            }
        }
        print("ZC-IDS: \(ids)")
        print("ZC-PROBE-FOUND: \(found)")
        saveHierarchy("probe-check")
        XCTAssertTrue(found, "找不到 zcontrol.probe；当前无障碍树里的 zcontrol.* id：\(ids)")
        var value = (probeElement.value as? String) ?? ""
        for _ in 0..<20 where value.isEmpty {
            Thread.sleep(forTimeInterval: 0.25)
            value = (probeElement.value as? String) ?? ""
        }
        print("ZC-PROBE-VALUE: \(value)")
        let data = value.data(using: .utf8) ?? Data()
        let parsed = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        XCTAssertNotNil(parsed, "找到了 zcontrol.probe，但它的 accessibilityValue 不是 JSON：\(value)")
    }

    /// 自检入口 + 控制层真的挂上来了；顺手把无障碍层级存进 artifact，红的时候直接看。
    func test_self_test_mode_exposes_control_layer() {
        let mock = mockGame.waitForExistence(timeout: 30)
        let barThere = bar.waitForExistence(timeout: 30)
        saveHierarchy("self-test")
        save("self-test-screen")
        XCTAssertTrue(mock, "找不到 zcontrol.mockgame：`-ZControlSelfTest 1` 自检入口没生效")
        XCTAssertTrue(barThere, "找不到 zcontrol.bar：控制层没挂上 mock 画面")
        if barThere {
            XCTAssertGreaterThan(bar.frame.width, 1, "白条宽度是 0：控制层没在横屏下构建")
            XCTAssertGreaterThan(bar.frame.height, 1, "白条高度是 0：控制层没在横屏下构建")
        }
        XCTAssertNotNil(passthrough(), "读不到 passthrough 计数（zcontrol.mockgame 的 value/label）")
    }

    /// 用户反复踩的坑：按着白条拖，白条必须跟着手指走。
    ///
    /// 判据要跟产品设计对齐：白条松手后会**吸附到最近的边**（`ZPlacement.snap`），所以「拖 200 pt 但松手点还在
    /// 右半边」会吸回右边缘、看起来像没动——这是设计，不是 bug。真正该断言的是：把白条拖到屏幕另一侧，它跟过去
    /// 并吸附在那一侧（位移 ≥150 pt）。拖动过程中再抓一张图，留证据看它是不是真的在跟手指。
    /// 跨屏拖动：拖动是阻塞调用，另一条线程**边拖边量**白条 frame，记录「按着手指的这段时间里白条动过的最大距离」。
    /// 事件驱动、零重试：丢了 changed/ended 就直接红，不再用 sleep + 重试遮。
    /// 跨屏拖动，**全程主线程、零后台线程、零重试**：拖一次，松手等吸附，再量最终位置。
    /// 判据用「是否落到屏幕另一侧」而不是过程帧——过程帧必须另起线程采样，那正是上一版
    /// `Activity cannot be used after its scope has completed` 的来源。
    func test_bar_drag_follows_finger() {
        let before = requireBar()
        let screen = app.frame.size
        save("bar-before-drag")
        let onRight = before.midX > screen.width / 2
        let targetX = screen.width * (onRight ? 0.12 : 0.88)
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: before.midX, dy: before.midY))
            .press(forDuration: 0.3,
                   thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                       .withOffset(CGVector(dx: targetX, dy: before.midY)),
                   withVelocity: .slow, thenHoldForDuration: 0.8)
        Thread.sleep(forTimeInterval: 1.2)              // 松手后的吸附
        save("bar-after-drag")
        let after = bar.frame
        let moved = abs(after.midX - before.midX) + abs(after.midY - before.midY)
        print("DRAG moved=\(Int(moved)) after=\(after)")
        XCTAssertGreaterThanOrEqual(moved, 150, "拖动后白条只移动了 \(Int(moved))pt（期望 ≥150pt）：before=\(before) after=\(after)")
        XCTAssertEqual(after.midX > screen.width / 2, !onRight,
                       "拖动后应吸附到屏幕另一侧，实际 midX=\(after.midX)（屏幕宽 \(screen.width)）")
    }
    /// 拖动跟手（逐段采样）：切到悬浮形态（松手不吸附），每段 45pt，段后读白条 frame，
    /// 要求每段 |手指位移 − 白条位移| ≤ 12pt。撞上贴边钳制（物理屏 + 2pt）后的「白条不动」是正确行为，
    /// 不计入误差；先在右侧量自由段，再往左走，撞边即停。
    func test_bar_drag_follow_error_stepwise() {
        // 1) 切悬浮：长按 → 菜单里点 float
        var frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        let float = app.buttons["float"]
        XCTAssertTrue(float.waitForExistence(timeout: 5), "长按菜单里没有 float，无法切到悬浮形态")
        float.tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("floating-before-steps")

        let stepSize: CGFloat = 45
        let leftClamp: CGFloat = 2          // f8b4dee：物理屏 + barEdgeInset 2pt，拖动中每帧钳制
        func drag(_ origin: CGRect, by dx: CGFloat) {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: origin.midX, dy: origin.midY))
                .press(forDuration: 0.1,
                       thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                           .withOffset(CGVector(dx: origin.midX + dx, dy: origin.midY)))
            Thread.sleep(forTimeInterval: 0.15)
        }
        // 先往右挪两段，保证左侧有足够自由行程（否则一上来就可能已经贴在左钳制上）。
        for _ in 0..<2 { drag(element("zcontrol.bar").frame, by: stepSize) }
        var errors: [CGFloat] = []
        var previous = element("zcontrol.bar").frame
        var clampedX: CGFloat?
        for step in 0..<8 {
            if previous.minX <= leftClamp + 0.5 { clampedX = previous.minX; break }
            drag(previous, by: -stepSize)
            let now = element("zcontrol.bar").frame
            let moved = abs(now.midX - previous.midX) + abs(now.midY - previous.midY)
            if now.minX <= leftClamp + 0.5 {
                clampedX = now.minX
                print("DRAG-STEP \(step) finger=\(Int(stepSize))pt bar=\(Int(moved))pt clamped at x=\(now.minX)（撞边不计误差）")
                previous = now
                break
            }
            errors.append(abs(moved - stepSize))
            print("DRAG-STEP \(step) finger=\(Int(stepSize))pt bar=\(Int(moved))pt error=\(Int(abs(moved - stepSize)))pt")
            previous = now
        }
        save("floating-after-steps")
        XCTAssertGreaterThanOrEqual(errors.count, 3, "自由段只有 \(errors.count) 段（起点 x=\(previous.minX)）：悬浮图标落点太靠边，测不到跟手")
        guard let worst = errors.max() else { return }
        // 判据（2026-12-07 拍板）：跟手看 app.log 的 `drag ended … followMaxError=` ≤ 1pt，
        // 由 check_follow_error.py 判；这里只打净位移做 sanity，旧的「净位移 ≤12pt」条已删
        //（净位移过松：Release 实测 followMaxError 19pt 时净位移仍是对的）。
        print("DRAG-FOLLOW net-worst=\(Int(worst))pt net=\(errors.map { Int($0) }) clamped=\(String(describing: clampedX))（判据看 follow-error-check.txt）")
    }

    /// 展开判据（2026-12-07 口径）：读**产品侧** probe 字段
    ///   `expandMs`（App 侧 tap → expanded 发布，目标 ≤50ms）、
    ///   `expandAnimMs`（展开动画时长，目标 ≤250ms）。
    /// 旧的「tap → 读 probe 变 true」是从外部量的，含 XCUITest 的定位/打断检查/合成/idle 等待，
    /// 417/381/671ms 里有 270ms 是 `Check for interrupting elements`，App 没参与，已作废。
    func test_bar_expand_first_frame_latency() {
        var worstApp: Double = 0
        var worstAnim: Double = 0
        for attempt in 0..<3 {
            // 第一次点击前必须等白条真的建好（之前直接读 element().frame，chrome 还没建时是 .zero，
            // 点击落在 (0,0) 上 → 「1s 内 expanded 没变 true」，上一版就是这么假红的）。
            var frame = requireBar()
            if probeJSON()?["expanded"] as? Bool == true {          // 先确保收起
                app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
                Thread.sleep(forTimeInterval: 0.8)
                frame = element("zcontrol.bar").frame
            }
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            // 只等状态真的变 true（动作是否生效），耗时不由这里量。
            var expandedNow = false
            for _ in 0..<100 {
                if probeJSON()?["expanded"] as? Bool == true { expandedNow = true; break }
                Thread.sleep(forTimeInterval: 0.01)
            }
            XCTAssertTrue(expandedNow, "第 \(attempt + 1) 次点击后 1s 内 expanded 没变 true")
            guard let probe = probeJSON(),
                  let appMs = (probe["expandMs"] as? NSNumber)?.doubleValue, appMs > 0,
                  let animMs = (probe["expandAnimMs"] as? NSNumber)?.doubleValue, animMs > 0 else {
                XCTFail("probe 里没有 expandMs/expandAnimMs（需要 1f6df84 及之后的产品提交；当前冻结点若早于它，这条是缺钩子）")
                return
            }
            print("EXPAND-APP attempt \(attempt): expandMs=\(appMs)ms animMs=\(animMs)ms")
            worstApp = max(worstApp, appMs)
            worstAnim = max(worstAnim, animMs)
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()   // 收起
            Thread.sleep(forTimeInterval: 0.6)
        }
        print("EXPAND-APP worst app=\(worstApp)ms anim=\(worstAnim)ms")
        XCTAssertLessThanOrEqual(worstApp, 50.0, "App 侧展开耗时 \(worstApp)ms > 50ms")
        XCTAssertLessThanOrEqual(worstAnim, 250.0, "展开动画 \(worstAnim)ms > 250ms")
    }
    /// 点白条一下，必须展开成 8 个按钮（第 8 个是攻略入口）。
    func test_bar_tap_expands_buttons() {
        _ = requireBar()
        let list = expand()
        save("expanded-column")
        XCTAssertEqual(list.count, 8, "展开后有 \(list.count) 个按钮（期望 8 个）：\(list.map { $0.identifier })")
    }

    /// 每个按钮都要有图标与可点状态：label 非空、enabled，并在无障碍树上；逐个存图供人看。
    func test_buttons_have_icons() {
        let list = expand()
        XCTAssertEqual(list.count, 8, "展开后有 \(list.count) 个按钮（期望 8 个）")
        for button in list {
            XCTAssertFalse(button.label.isEmpty, "\(button.identifier) 没有 accessibilityLabel（等于没有图标可读名）")
            XCTAssertTrue(button.isEnabled, "\(button.identifier) 不可点")
            XCTAssertTrue(button.isHittable, "\(button.identifier) 不在可点的位置（isHittable = false）")
            let shot = XCTAttachment(screenshot: button.screenshot())
            shot.name = "button-\(button.identifier)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// 再点一次白条必须收起（双列版没有 collapse 按钮了，收起靠白条本身）。
    func test_bar_tap_toggles_expanded() {
        let frame = requireBar()
        _ = expand()
        XCTAssertEqual(probeJSON()?["expanded"] as? Bool, true, "第一次点白条之后 expanded 不是 true")
        let current = element("zcontrol.bar").frame   // 展开后把手已经挪了位置，重新读
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: current.midX, dy: current.midY)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("after-second-tap")
        XCTAssertEqual(probeJSON()?["expanded"] as? Bool, false,
                       "第二次点白条之后 expanded 还是 true：收起没生效")
        XCTAssertEqual(buttons().filter { $0.isHittable }.count, 0, "收起后还有按钮可点")
    }
    /// 按住按钮时必须有可见反馈：按住期间的截图和常态截图要有像素差异。
    func test_press_feedback_changes() {
        let list = expand()
        guard list.count == 8 else { return }
        let button = button(named: "Right click")
        let resting = XCUIScreen.main.screenshot()
        // 事件驱动：按住期间在另一条线程连续抓图，抓到第一帧与常态不同的就停；没有就是没有反馈（零重试）。
        var pressed: XCUIScreenshot?
        let lock = NSLock()
        DispatchQueue.global(qos: .userInitiated).async {
            let deadline = Date().addingTimeInterval(2.5)
            while Date() < deadline {
                let shot = XCUIScreen.main.screenshot()
                if shot.pngRepresentation != resting.pngRepresentation {
                    lock.lock(); if pressed == nil { pressed = shot }; lock.unlock()
                    return
                }
                Thread.sleep(forTimeInterval: 0.05)
            }
        }
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: button.frame.midX, dy: button.frame.midY))
            .press(forDuration: 1.2)
        Thread.sleep(forTimeInterval: 0.3)
        lock.lock(); let during = pressed; lock.unlock()
        guard let during else {
            XCTFail("按住 \(button.identifier) 1.2s 期间没有任何一帧与常态不同：没有按下反馈")
            return
        }
        for (name, shot) in [("press-resting", resting), ("press-held", during)] {
            let attachment = XCTAttachment(screenshot: shot)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertNotEqual(resting.pngRepresentation, during.pngRepresentation,
                          "按住 \(button.identifier) 1.2s，画面完全没有变化（没有按下反馈）")
    }

    /// 面板必须小、且不能盖满屏。用户口径：宽 ≤340 pt、高 ≤370 pt。
    func test_panel_size_and_no_fullscreen() {
        _ = requireBar()
        _ = expand()
        let frame = openPanel()
        save("panel-open")
        let screen = app.frame.size
        XCTAssertLessThanOrEqual(frame.width, 340,
                                 "面板宽 \(Int(frame.width))pt，超过用户上限 340pt（屏幕 \(Int(screen.width))×\(Int(screen.height))pt）")
        XCTAssertLessThanOrEqual(frame.height, 370,
                                 "面板高 \(Int(frame.height))pt，超过用户上限 370pt（屏幕 \(Int(screen.width))×\(Int(screen.height))pt）")
        XCTAssertLessThan(frame.width, screen.width * 0.9, "面板宽 \(Int(frame.width))pt 已经接近全屏宽 \(Int(screen.width))pt")
        XCTAssertLessThan(frame.height, screen.height * 0.95, "面板高 \(Int(frame.height))pt 已经接近全屏高 \(Int(screen.height))pt")
    }

    /// 面板开 → 点面板外 → 面板消失，而且这一下要落到游戏上（passthrough +1）。
    func test_tap_outside_closes_panel_and_passes_through() {
        _ = requireBar()
        _ = expand()
        let frame = openPanel()
        guard let before = passthrough() else {
            XCTFail("读不到 passthrough 计数")
            return
        }
        let screen = app.frame.size
        tap(CGPoint(x: frame.midX > screen.width / 2 ? screen.width * 0.15 : screen.width * 0.85,
                    y: screen.height * 0.5))
        Thread.sleep(forTimeInterval: 0.8)
        save("after-outside-tap")
        XCTAssertFalse(panel.exists && panel.isHittable, "点了面板外，面板还开着")
        guard let after = passthrough() else { return }
        XCTAssertGreaterThan(after, before, "点面板外没有透传到游戏：passthrough \(before) → \(after)")
    }

    /// 面板关着时点空白处，必须透传给游戏。
    func test_tap_outside_passes_through_game() {
        let frame = requireBar()
        guard let before = passthrough() else {
            XCTFail("读不到 passthrough 计数（zcontrol.mockgame 的 value/label）")
            return
        }
        let screen = app.frame.size
        tap(CGPoint(x: frame.midX > screen.width / 2 ? screen.width * 0.85 : screen.width * 0.15,
                    y: screen.height * 0.5))
        Thread.sleep(forTimeInterval: 0.5)
        guard let after = passthrough() else { return }
        XCTAssertGreaterThan(after, before, "点空白处没有透传到游戏：passthrough \(before) → \(after)")
    }

    /// 点按钮不能漏到游戏上。
    func test_button_tap_does_not_pass_through() {
        let list = expand()
        guard list.count == 8, let before = passthrough() else { return }
        button(named: "Right click").tap()
        Thread.sleep(forTimeInterval: 0.5)
        guard let after = passthrough() else { return }
        XCTAssertEqual(after, before, "点 Right click 漏到了游戏上：passthrough \(before) → \(after)")
    }

    /// 按住白条 1.2 s（长按阈值 1.06 s）→ 长按菜单出现（菜单行本身是有 id 的按钮）。
    func test_long_press_opens_menu() {
        let frame = requireBar()
        save("before-long-press")
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
            .press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        save("long-press-menu")
        let rows = app.buttons.matching(NSPredicate(format: "identifier IN %@",
                                                    ["game-menu", "hide", "move-left", "move-right",
                                                     "move-top", "move-bottom", "float"])).allElementsBoundByIndex
        let visible = rows.filter { $0.exists && $0.isHittable }.map { $0.identifier }
        XCTAssertFalse(visible.isEmpty, "按住白条 1.6s 之后没有长按菜单（找到的菜单行：\(visible)）")
    }

    /// 诊断用：起点离屏幕边缘远一点（仍在 44 pt 触摸带里），看「贴边」是不是拖动没反应的原因。
    /// 白条本体贴在屏幕最右边缘（x≈866），触摸带 847…891，这里从带的左侧 1/4 处按下去。
    func test_bar_drag_from_inner_point() {
        let before = requireBar()
        let screen = app.frame.size
        save("inner-before-drag")
        let startPoint = CGPoint(x: before.minX + 8, y: before.midY)
        let onRight = startPoint.x > screen.width / 2
        let target = CGPoint(x: screen.width * (onRight ? 0.12 : 0.88), y: before.midY)
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: startPoint.x, dy: startPoint.y))
            .press(forDuration: 0.3,
                   thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                       .withOffset(CGVector(dx: target.x, dy: target.y)),
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        Thread.sleep(forTimeInterval: 1.0)
        save("inner-after-drag")
        let after = bar.frame
        let distance = abs(after.midX - before.midX) + abs(after.midY - before.midY)
        XCTAssertGreaterThanOrEqual(
            distance, 150,
            "从触摸带内侧 (x=\(Int(startPoint.x))，离屏幕边缘 \(Int(screen.width - startPoint.x))pt) 拖到另一侧，"
            + "白条只移动了 \(Int(distance))pt：before=\(before) after=\(after)")
    }

    /// 左边缘起拖：先把白条挪到左边缘，再从**屏幕内**的触摸带位置拖回屏幕中央，松手应该吸附到右边（位移大半屏）。
    /// 注意：贴左边缘时触摸带有一段在屏幕外（band x=-17），用 `XCUIElement.press` 会把触点算到屏幕外、事件直接丢，
    /// 所以这里从可见中心起手（这是测试写法问题，不是产品问题）。
    func test_bar_drag_from_left_edge() {
        let first = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: first.midX, dy: first.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        let moveLeft = app.buttons["move-left"]
        guard moveLeft.waitForExistence(timeout: 5) else {
            saveHierarchy("no-move-left")
            XCTFail("长按菜单里没有 move-left，没法把白条先挪到左边")
            return
        }
        moveLeft.tap()
        Thread.sleep(forTimeInterval: 0.8)
        let before = bar.frame
        XCTAssertLessThan(before.midX, app.frame.width / 2, "点了「移到左边缘」之后白条不在左边：\(before)")

        save("left-edge-before")
        let start = CGPoint(x: max(6, before.minX + before.width / 2), y: before.midY)
        let target = CGPoint(x: app.frame.width * 0.5, y: before.midY)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: start.x, dy: start.y))
            .press(forDuration: 0.3,
                   thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                       .withOffset(CGVector(dx: target.x, dy: target.y)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1.0)
        save("left-edge-after")
        let after = bar.frame
        let distance = abs(after.midX - before.midX) + abs(after.midY - before.midY)
        XCTAssertGreaterThanOrEqual(distance, 150,
                                    "从左边（x=\(Int(start.x))）拖到屏幕中央（x=\(Int(target.x))），白条只移动了 \(Int(distance))pt：before=\(before) after=\(after)")
    }

    /// 二级页（修改器 / 手柄设置）：只有标题 + ✕，没有原生导航栏、没有 Done；内容可见。
    func test_sheets_have_no_navbar() {
        for (label, shot) in [("Modifier", "modifier-sheet"), ("Game settings", "gamepad-sheet")] {
            _ = expand()
            let opener = button(named: label)
            guard opener.waitForExistence(timeout: 5) else {
                saveHierarchy("no-\(shot)")
                XCTFail("找不到「\(label)」按钮")
                return
            }
            opener.tap()
            Thread.sleep(forTimeInterval: 1.2)
            save(shot)
            XCTAssertEqual(app.navigationBars.count, 0, "「\(label)」出现了原生导航栏")
            // 只禁止"Done/完成/保存"这类原生完成按钮；✕/Close 就是我们自己的关闭按钮
            for title in ["Done", "完成", "Save", "保存", "Edit", "编辑"] {
                XCTAssertFalse(app.buttons[title].exists, "「\(label)」出现了不该有的按钮：\(title)")
            }
            XCTAssertTrue(app.buttons["×"].exists || app.buttons["xmark"].exists || app.buttons["Close"].exists,
                          "「\(label)」没有关闭按钮（✕）")
            let texts = app.staticTexts.allElementsBoundByIndex
                .map { $0.label.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && $0 != label && $0 != "×" }
            print("SHEET-TEXTS \(label): \(texts.prefix(8))")
            XCTAssertFalse(texts.isEmpty, "「\(label)」卡片里是空白")
            // 关掉这张卡
            if app.buttons["×"].exists { app.buttons["×"].tap() } else if app.buttons["Close"].exists { app.buttons["Close"].tap() } else { app.swipeDown() }
            Thread.sleep(forTimeInterval: 0.8)
        }
    }
    /// 修改器：自检没有目录数据时必须是可见空态；若有导航行就点进去确认能推。
    func test_modifier_links_or_empty_state() {
        _ = expand()
        let opener = button(named: "Modifier")
        guard opener.waitForExistence(timeout: 5) else {
            saveHierarchy("no-modifier")
            XCTFail("找不到「Modifier」按钮")
            return
        }
        opener.tap()
        Thread.sleep(forTimeInterval: 1.2)
        save("modifier-sheet")
        XCTAssertEqual(app.navigationBars.count, 0, "修改器出现了系统导航栏")
        let rows = app.staticTexts.allElementsBoundByIndex.map { $0.label }
        let hasEmptyState = rows.contains { $0.localizedCaseInsensitiveContains("No modifier entries") }
        let link = app.buttons["Gamepad and touch controls"]
        if link.exists {
            link.tap()
            Thread.sleep(forTimeInterval: 1.0)
            save("modifier-pushed")
            XCTAssertFalse(app.staticTexts.allElementsBoundByIndex.isEmpty, "从修改器点进二级页后是空白")
        } else {
            print("MODIFIER-ROWS: \(rows.prefix(10))")
            XCTAssertTrue(hasEmptyState, "修改器既没有空态文案也没有可点的导航行：\(rows.prefix(10))")
        }
    }
    /// `-ZSheetSelfTest` 直接打开二级页：正文像素、槽位 → 卡内编辑器（就地翻页）、Back 回列表。
    func test_sheet_selftest_pixels_and_action_editor() {
        func relaunch(sheet: String?) {
            app.terminate()
            var args = ["-ZControlSelfTest", "1", "-zcontrol.form", "sidebar"]
            if let sheet { args += ["-ZSheetSelfTest", sheet] }
            app.launchArguments = args
            app.launch()
            // 用例内部重启 App 后方向要重设：只在 setUp 设一次时，重启后 app.frame 可能退回竖屏空间。
            XCUIDevice.shared.orientation = .landscapeLeft
            Thread.sleep(forTimeInterval: 2.2)
        }

        // 1) 修改器：空态文案 + 有像素
        relaunch(sheet: "modifier")
        save("sheet-modifier")
        XCTAssertTrue(app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "No modifier entries")).firstMatch.waitForExistence(timeout: 5),
                      "修改器卡片里没有空态文案")

        // 2) 手柄设置：滚到槽位 → 点 A → 同一张卡里出现编辑器
        relaunch(sheet: "gamepad")
        save("sheet-gamepad")
        guard let slot = scrollToButton("A") else {
            saveHierarchy("no-slot-a")
            XCTFail("滚到底也找不到槽位 A")
            return
        }
        let listShot = XCUIScreen.main.screenshot()
        save("sheet-gamepad-slots")
        slot.tap()
        Thread.sleep(forTimeInterval: 1.0)
        save("action-editor")
        let editorShot = XCUIScreen.main.screenshot()
        XCTAssertNotEqual(listShot.pngRepresentation, editorShot.pngRepresentation,
                          "点 A 之后画面字节完全相同：状态变了但界面没重建")
        // 容器标识在不同 SwiftUI 版本里可能挂在 Other/Table 上，先宽松查一次，真正的判据是内容
        let container = app.descendants(matching: .any).matching(identifier: "action-editor").firstMatch
        XCTAssertTrue(container.exists || app.staticTexts["Action"].exists,
                      "点 A 之后既没有 action-editor 容器也没有 Action 行")
        XCTAssertTrue(app.staticTexts["Action"].exists || app.buttons["Action"].exists,
                      "编辑器里没有 Action 选项行")
        XCTAssertTrue(app.staticTexts["Mouse button"].exists || app.buttons["Mouse button"].exists
                      || app.staticTexts["None"].exists || app.buttons["None"].exists,
                      "编辑器里没有动作取值行（Mouse button / None）")

        // 3) 返回列表
        let back = app.buttons["action-editor-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "没有 action-editor-back")
        back.tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("back-to-list")
        XCTAssertNotNil(scrollToButton("A"), "Back 之后滚回列表也找不到槽位 A")
        XCTAssertFalse(app.buttons["action-editor-back"].exists, "Back 之后编辑器还在")
    }

    /// 只带 `-ZSheetSelfTest`、不带 `-ZControlSelfTest`：不许弹任何卡片。
    func test_sheet_hook_needs_the_control_self_test_flag() {
        app.terminate()
        app.launchArguments = ["-ZSheetSelfTest", "gamepad"]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 2.0)
        save("no-control-selftest")
        XCTAssertFalse(app.buttons["A"].exists, "只带 -ZSheetSelfTest 时槽位列表可见：钩子漏进了正常启动")
        XCTAssertFalse(app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "No modifier entries")).firstMatch.exists,
            "只带 -ZSheetSelfTest 时修改器空态可见：钩子漏进了正常启动")
        // 启动页本身有导航栏，这里只断言"没有卡片内容"
    }

    /// 没带 `-ZSheetSelfTest` 时不许自动弹任何卡片（调试入口不能漏进正常流程）。
    func test_sheet_hook_is_inert_without_the_flag() {
        _ = requireBar()
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertEqual(app.navigationBars.count, 0, "正常启动时出现了系统导航栏（说明弹了卡片）")
        XCTAssertFalse(app.buttons["A"].exists, "正常启动时槽位 A 可见：sheet 自检钩子漏进了正常流程")
        XCTAssertFalse(app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "No modifier entries")).firstMatch.exists,
            "正常启动时修改器空态可见：sheet 自检钩子漏进了正常流程")
    }
    /// P0 键盘：面板打开时点「Keyboard」，面板不能关，而且键盘要真收到输入。
    func test_keyboard_keeps_panel_open_and_types() {
        _ = expand()
        _ = openPanel()
        let keyboard = app.buttons["keyboard"]
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "面板里找不到 Keyboard 按钮")
        keyboard.tap()
        Thread.sleep(forTimeInterval: 1.2)
        save("keyboard-open")
        let field = app.descendants(matching: .any).matching(identifier: "zcontrol.keyboard.field").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "点 Keyboard 之后输入框 zcontrol.keyboard.field 不在")
        XCTAssertFalse(probeJSON()?["panel"] is NSNull, "点 Keyboard 之后面板被关掉了（probe.panel = null）")
        let keyboardShown = app.keyboards.element.waitForExistence(timeout: 6)
        save("keyboard-shown")
        XCTAssertTrue(keyboardShown, "点 Keyboard 之后系统键盘没有出现")
        let tapsBefore = (probeJSON()?["passthrough"] as? NSNumber)?.intValue ?? -1
        field.tap()
        Thread.sleep(forTimeInterval: 0.5)
        app.typeText("ab")
        Thread.sleep(forTimeInterval: 0.6)
        save("keyboard-typed")
        // 这个输入框是「隐形键盘」：字符不走 text，而是被 delegate 转成虚拟键码发给引擎
        // （textField(_:shouldChangeCharactersIn:replacementString:) → sendKeyCode → ome_input_key），
        // 所以 value 永远是空——能断言的是「键盘起来了、输入框拿到焦点、面板没被关」。
        let focused = field.debugDescription.contains("Keyboard Focused")
        XCTAssertTrue(focused, "输入框没有拿到键盘焦点：\(field.debugDescription)")

        // 工具栏上的 Esc / 方向键：点下去之后面板仍要开着、也不能把点击漏给游戏
        for title in ["Esc", "←"] {
            // 面板里也有同名按钮，工具栏那个不是唯一匹配，取第一个匹配的
            let key = app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
            if key.waitForExistence(timeout: 3) {
                key.tap()
                Thread.sleep(forTimeInterval: 0.3)
            }
        }
        save("keyboard-toolbar-keys")
        XCTAssertFalse(probeJSON()?["panel"] is NSNull, "按 Esc/方向键之后面板被关掉了")
        let tapsAfter = (probeJSON()?["passthrough"] as? NSNumber)?.intValue ?? -2
        XCTAssertEqual(tapsAfter, tapsBefore, "打字/按工具栏键的时候点击漏给了游戏：passthrough \(tapsBefore) → \(tapsAfter)")
    }

    /// 悬浮展开行：把手 + 8 钮 = 9 格，8 个钮的 label 不重复，排成一行、间距 56.5；攻略入口在最后。
    func test_floating_row_has_nine_cells() {
        let frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        let float = app.buttons["float"]
        guard float.waitForExistence(timeout: 5) else {
            saveHierarchy("no-float"); XCTFail("长按菜单里没有 float"); return
        }
        float.tap()
        Thread.sleep(forTimeInterval: 0.8)
        let list = expand()
        save("floating-row")
        guard list.count == 8 else { return }
        let labels = list.map { $0.label }
        XCTAssertEqual(Set(labels).count, 8, "悬浮行 8 个按钮有重复 label（比如重复的 ‹）：\(labels)")
        // aa38f41 的悬浮行顺序（ZControlMetrics.floatingRow）：⏻ ◀◀ 🏃 🖱 ▦ sliders 🐞，没有 🎮
        // 现行 ZControlMetrics.floatingRow（:352-360，8e7aaa5 起与贴边双列共用同一张图标表）：
        // exit / session / fast-forward / right-click / settings / gamepad / modifier。
        let expected = ["Exit game", "Open session log", "Keep fast-forward", "Right click",
                        "Game settings", "Gamepad and touch controls", "Modifier", "Guide"]
        let ordered = list.sorted { $0.frame.minX < $1.frame.minX }.map { $0.label }
        XCTAssertEqual(ordered, expected, "悬浮行 8 个按钮的顺序/文案不对，实际 \(ordered)")
        let handle = element("zcontrol.bar.visual").frame
        var cells = list.map { $0.frame.minX }
        cells.append(handle.minX)
        cells.sort()
        XCTAssertEqual(cells.count, 9, "悬浮行应有 9 格（把手 + 8 钮），实际 \(cells.count)")
        for index in 1..<cells.count {
            XCTAssertEqual(cells[index] - cells[index - 1], 56.5, accuracy: 1.5,
                           "第 \(index) 格间距应 56.5±1.5，实际 \(cells[index] - cells[index - 1])（cells=\(cells)）")
        }
        let ys = list.map { $0.frame.midY }
        if let low = ys.min(), let high = ys.max() {
            XCTAssertLessThanOrEqual(high - low, 2.0, "悬浮行应排成一行，实际 midY \(ys)")
        }
    }
    /// 白条闲置淡出五条路径：静止 2.5s→0.2；点击/长按/拖动都回 1.0；展开态恒 1.0。
    /// 亮度的具体数字由本地按截图量（每张都存在 artifact 里）。
    func test_bar_idle_fade() {
        func touch() {
            let frame = element("zcontrol.bar").frame
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
        }
        func collapseIfExpanded() {
            if probeJSON()?["expanded"] as? Bool == true { touch() }
            Thread.sleep(forTimeInterval: 0.6)
        }
        do {
            _ = requireBar()
            touch()                       // 展开
            Thread.sleep(forTimeInterval: 0.8)
            collapseIfExpanded()          // 收起，idle 计时器武装
            Thread.sleep(forTimeInterval: 0.4)
        }

        let active = XCUIScreen.main.screenshot()
        captureWithState("idle-active")
        Thread.sleep(forTimeInterval: 3.2)            // 2.5s + 0.3s 淡出 + 余量
        let faded = XCUIScreen.main.screenshot()
        captureWithState("idle-faded")
        XCTAssertNotEqual(active.pngRepresentation, faded.pngRepresentation,
                          "静止 3.2s 画面没变：没有淡出")

        // 路径 1：点击（会展开）→ 回 1.0
        touch()
        Thread.sleep(forTimeInterval: 0.8)
        let clicked = XCUIScreen.main.screenshot()
        captureWithState("after-click")
        XCTAssertNotEqual(faded.pngRepresentation, clicked.pngRepresentation, "点击之后画面没变")

        // 再等它淡回去，验证点击后仍在计时
        collapseIfExpanded()
        Thread.sleep(forTimeInterval: 3.4)
        let faded2 = XCUIScreen.main.screenshot()
        captureWithState("idle-faded-2")

        // 路径 2：长按 → 回 1.0
        let frame2 = element("zcontrol.bar").frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame2.midX, dy: frame2.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        let afterLongPress = XCUIScreen.main.screenshot()
        captureWithState("after-long-press")
        XCTAssertNotEqual(faded2.pngRepresentation, afterLongPress.pngRepresentation, "长按之后画面没变")

        // 关菜单，再等回淡，走路径 3：拖动
        let screen = app.frame.size
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: screen.width * 0.15, dy: screen.height * 0.75)).tap()
        Thread.sleep(forTimeInterval: 3.4)
        let faded3 = XCUIScreen.main.screenshot()
        captureWithState("idle-faded-3")

        let frame3 = element("zcontrol.bar").frame
        let start = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame3.midX, dy: frame3.midY))
        start.press(forDuration: 0.3,
                    thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                        .withOffset(CGVector(dx: frame3.midX - 120, dy: frame3.midY)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1.2)
        let afterDrag = XCUIScreen.main.screenshot()
        captureWithState("after-drag")
        XCTAssertNotEqual(faded3.pngRepresentation, afterDrag.pngRepresentation, "拖动之后画面没变")

        // 路径 4：展开态恒 1.0
        let frame4 = element("zcontrol.bar").frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame4.midX, dy: frame4.midY)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        let expanded = XCUIScreen.main.screenshot()
        captureWithState("expanded-bright")
        Thread.sleep(forTimeInterval: 3.2)
        let expandedLater = XCUIScreen.main.screenshot()
        captureWithState("expanded-after-3s")
        XCTAssertEqual(expanded.pngRepresentation, expandedLater.pngRepresentation,
                       "展开态静止 3.2s 后画面变了：展开时不该淡出")
    }
    /// 截图 + 同时把「此刻的白条 frame 和 probe」存成 json，后面按真实位置量亮度。
    private func captureWithState(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        attach(shot, name)
        var payload: [String: Any] = ["phase": name]
        let barElement = element("zcontrol.bar")
        if barElement.exists {
            let f = barElement.frame
            payload["barFrame"] = [f.minX, f.minY, f.width, f.height]
        }
        if let probe = probeJSON() { payload["probe"] = probe }
        let text = (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let json = XCTAttachment(string: text)
        json.name = "\(name).state.json"
        json.lifetime = .keepAlways
        add(json)
    }

    private func attach(_ shot: XCUIScreenshot, _ name: String) {
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    /// 收起态白条：6 × 64.3，距右 2，顶 90.3。
    func test_collapsed_bar_geometry() {
        _ = requireBar()
        let visual = element("zcontrol.bar.visual").frame
        save("collapsed-bar-geometry")
        XCTAssertEqual(visual.width, 6.0, accuracy: 0.5, "白条宽应 6，实际 \(visual.width)")
        XCTAssertEqual(visual.height, 64.3, accuracy: 0.5, "白条高应 64.3，实际 \(visual.height)")
        XCTAssertEqual(app.frame.width - visual.maxX, 2.0, accuracy: 0.5, "白条距右应 2，实际 \(app.frame.width - visual.maxX)")
        XCTAssertEqual(visual.minY, 90.3, accuracy: 1.0, "白条顶应 90.3，实际 \(visual.minY)")
    }
    /// 把一组坐标聚成「不同的值」：相差 ≤ tol 的算同一个。
    private func distinct(_ values: [CGFloat], tolerance: CGFloat = 1.0) -> [CGFloat] {
        var out: [CGFloat] = []
        for value in values.sorted() {
            if let last = out.last, abs(value - last) <= tolerance { continue }
            out.append(value)
        }
        return out
    }

    private func buttonFrames() -> [CGRect] {
        buttons().map { $0.frame }
    }

    /// 贴右：竖排两列 4+3，x 只有两个值（652 / 712 附近），第二列 y 偏 30。
    func test_right_edge_two_columns() {
        let barBefore = requireBar()
        XCTAssertGreaterThan(barBefore.midX, app.frame.width / 2, "白条默认在右半边，实际 \(barBefore)")
        let list = expand()
        save("right-edge-two-columns")
        guard list.count == 8 else { return }
        let frames = buttonFrames()
        // 规格里的 652/712 是按钮左边缘（minX），不是中心
        let xs = distinct(frames.map { $0.minX })
        XCTAssertEqual(xs.count, 2, "贴右展开 x 应该只有两个值（双列），实际 \(frames.map { $0.minX })")
        guard xs.count == 2 else { return }
        XCTAssertEqual(xs[1] - xs[0], 60.0, accuracy: 1.5, "两列间距应为 60±1.5，实际 \(xs[1] - xs[0])")
        XCTAssertEqual(xs[0], 652.0, accuracy: 1.5, "左列 x 应 652±1.5，实际 \(xs[0])")
        XCTAssertEqual(xs[1], 712.0, accuracy: 1.5, "右列 x 应 712±1.5，实际 \(xs[1])")
        let rightCount = frames.filter { abs($0.minX - xs[1]) <= 1 }.count
        let leftCount = frames.filter { abs($0.minX - xs[0]) <= 1 }.count
        XCTAssertEqual(rightCount, 4, "右列（贴边侧）应有 4 个按钮，实际 \(rightCount)")
        XCTAssertEqual(leftCount, 4, "左列应有 4 个按钮（2026-12-07 起 8 钮 4+4），实际 \(leftCount)")
        let rightTop = frames.filter { abs($0.minX - xs[1]) <= 1 }.map { $0.minY }.min() ?? 0
        let leftTop = frames.filter { abs($0.minX - xs[0]) <= 1 }.map { $0.minY }.min() ?? 0
        XCTAssertEqual(leftTop - rightTop, 30.0, accuracy: 1.0, "第二列 y 应偏 30±1，实际 \(leftTop - rightTop)")
    }

    /// 贴左：与贴右镜像（把手在左）。
    func test_left_edge_mirror() {
        let frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        guard app.buttons["move-left"].waitForExistence(timeout: 5) else {
            saveHierarchy("no-move-left"); XCTFail("长按菜单里没有 move-left"); return
        }
        app.buttons["move-left"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        let list = expand()
        save("left-edge-mirror")
        guard list.count == 8 else { return }
        let frames = buttonFrames()
        let xs = distinct(frames.map { $0.minX })
        XCTAssertEqual(xs.count, 2, "贴左展开 x 应该只有两个值，实际 \(frames.map { $0.minX })")
        guard xs.count == 2 else { return }
        let handle = element("zcontrol.bar.visual").frame
        XCTAssertLessThan(handle.midX, app.frame.width / 2, "贴左时把手应该在左半边，实际 \(handle)")
        // 贴右两列左边缘 652/712、钮宽 52 → 镜像左边缘应为 110/170
        XCTAssertEqual(xs[0], 110.0, accuracy: 2.0, "贴左镜像 x 应约 110，实际 \(xs)")
        XCTAssertEqual(xs[1], 170.0, accuracy: 2.0, "贴左镜像 x 应约 170，实际 \(xs)")
    }

    /// 贴顶：两行 4+3（y=75.0 / 133.2），第二行 x 偏 30，pitch 60.3，把手 112×22.3、居中、上距 15.3。
    /// 负向：8 个 midY 全相同（单行）即 FAIL。
    func test_top_edge_two_rows() {
        let frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        guard app.buttons["move-top"].waitForExistence(timeout: 5) else {
            saveHierarchy("no-move-top"); XCTFail("长按菜单里没有 move-top"); return
        }
        app.buttons["move-top"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        let list = expand()
        save("top-edge-two-rows")
        guard list.count == 8 else { return }
        let frames = buttonFrames()
        let ys = distinct(frames.map { $0.midY })
        XCTAssertEqual(ys.count, 2, "贴顶应该是两行（midY 只有两个值），实际 \(frames.map { $0.midY })")
        guard ys.count == 2 else { return }
        XCTAssertEqual(ys[0], 75.0 + 26, accuracy: 1.0, "第一行 midY 应约 101（y=75+26），实际 \(ys[0])")
        XCTAssertEqual(ys[1], 133.2 + 26, accuracy: 1.0, "第二行 midY 应约 159.2，实际 \(ys[1])")
        let rowOne = frames.filter { abs($0.midY - ys[0]) <= 1 }
        let rowTwo = frames.filter { abs($0.midY - ys[1]) <= 1 }
        XCTAssertEqual(rowOne.count, 4, "第一行应有 4 个，实际 \(rowOne.count)")
        XCTAssertEqual(rowTwo.count, 4, "第二行应有 4 个（8 钮 4+4），实际 \(rowTwo.count)")
        if let first = rowOne.map({ $0.minX }).min(), let second = rowTwo.map({ $0.minX }).min() {
            XCTAssertEqual(second - first, 30.0, accuracy: 1.0, "第二行 x 应整体偏 30±1，实际 \(second - first)")
        }
        let xs = rowOne.map { $0.minX }.sorted()
        if xs.count >= 2 {
            XCTAssertEqual(xs[1] - xs[0], 60.3, accuracy: 1.0, "行内 pitch 应 60.3±1，实际 \(xs[1] - xs[0])")
        }
        if let oneRight = rowOne.map({ $0.maxX }).max(), let twoRight = rowTwo.map({ $0.maxX }).max() {
            // 8 钮 4+4 后行宽变了，不再写死 646.8 这种绝对坐标；两行右缘差应与左缘差一致（30pt 交错）。
            XCTAssertEqual(twoRight - oneRight, 30.0, accuracy: 1.5,
                           "两行右缘差应 30±1.5（交错量），实际 \(twoRight - oneRight)")
        }
        let handle = element("zcontrol.bar.visual").frame
        XCTAssertEqual(handle.width, 112.0, accuracy: 1.0, "把手宽应 112，实际 \(handle.width)")
        XCTAssertEqual(handle.height, 22.3, accuracy: 1.0, "把手高应 22.3，实际 \(handle.height)")
        XCTAssertEqual(handle.midX, app.frame.width / 2, accuracy: 1.0, "把手应水平居中，实际 \(handle.midX)")
        XCTAssertEqual(handle.minY, 15.3, accuracy: 0.5, "把手上距应 15.3，实际 \(handle.minY)")
    }

    /// 贴底：贴顶的镜像（把手贴底、4 个在下、3 个在上）。
    func test_bottom_edge_two_rows() {
        let frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        guard app.buttons["move-bottom"].waitForExistence(timeout: 5) else {
            saveHierarchy("no-move-bottom"); XCTFail("长按菜单里没有 move-bottom"); return
        }
        app.buttons["move-bottom"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        let list = expand()
        save("bottom-edge-two-rows")
        guard list.count == 8 else { return }
        let frames = buttonFrames()
        let ys = distinct(frames.map { $0.midY })
        XCTAssertEqual(ys.count, 2, "贴底应该是两行，实际 \(frames.map { $0.midY })")
        guard ys.count == 2 else { return }
        let screen = app.frame.size
        let bottomRow = frames.filter { abs($0.midY - ys[1]) <= 1 }
        let topRow = frames.filter { abs($0.midY - ys[0]) <= 1 }
        XCTAssertEqual(bottomRow.count, 4, "贴底时 4 个按钮应贴近底边，实际 \(bottomRow.count)")
        XCTAssertEqual(topRow.count, 4, "另一行应有 4 个（8 钮 4+4），实际 \(topRow.count)")
        let handle = element("zcontrol.bar.visual").frame
        XCTAssertEqual(handle.width, 112.0, accuracy: 1.0, "把手宽应 112，实际 \(handle.width)")
        XCTAssertEqual(handle.height, 22.3, accuracy: 1.0, "把手高应 22.3，实际 \(handle.height)")
        XCTAssertEqual(screen.height - handle.maxY, 15.3, accuracy: 0.5, "把手下距应 15.3，实际 \(screen.height - handle.maxY)")
        if let first = bottomRow.map({ $0.minX }).min(), let second = topRow.map({ $0.minX }).min() {
            XCTAssertEqual(abs(second - first), 30.0, accuracy: 1.0, "第二行 x 应整体偏 30±1，实际 \(second - first)")
        }
    }

    /// 展开后所有按钮回到 1.0 比例、可点（动画终点），并且是 52×52。
    func test_expanded_buttons_full_size() {
        let list = expand()
        Thread.sleep(forTimeInterval: 0.4)   // 展开动画 166ms，等它落定再量
        save("expanded-full-size")
        guard list.count == 8 else { return }
        for button in list {
            XCTAssertEqual(button.frame.width, 52.0, accuracy: 0.5, "\(button.identifier) 宽度不是 52：\(button.frame)")
            XCTAssertEqual(button.frame.height, 52.0, accuracy: 0.5, "\(button.identifier) 高度不是 52：\(button.frame)")
            XCTAssertTrue(button.isHittable, "\(button.identifier) 展开后不可点（可能还停在 0.77 的缩放上）")
        }
    }
    /// 修改器：点铅笔后必须看到内容——至少一行可见且非空白；没有修改项时要有明确空态文案。
    func test_modifier_sheet_has_content() {
        _ = expand()
        let pencil = button(named: "Modifier")
        guard pencil.waitForExistence(timeout: 5) else {
            saveHierarchy("no-modifier-button")
            XCTFail("找不到 Modifier 按钮")
            return
        }
        pencil.tap()
        Thread.sleep(forTimeInterval: 1.2)
        save("modifier-sheet")
        // 标题「Modifier」和关闭按钮不算内容：要么有一行修改项，要么有明确的空态文案。
        let texts = app.staticTexts.allElementsBoundByIndex
            .filter { $0.exists }
            .map { $0.label.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0 != "Modifier" && $0 != "×" }
        let hasEmptyState = texts.contains { $0.localizedCaseInsensitiveContains("Open the game menu") }
        print("MODIFIER-TEXTS: \(texts)")
        XCTAssertFalse(texts.isEmpty, "修改器打开后卡片里是空白（只有标题和关闭按钮）：\(texts)")
        XCTAssertTrue(hasEmptyState || texts.count >= 2,
                      "修改器既没有修改项也没有空态文案，文本：\(texts.prefix(8))")
    }

    /// 长按菜单：点菜单外应该关闭菜单；顺便量这次点击有没有透传到游戏。
    func test_menu_tap_outside_closes() {
        let frame = requireBar()
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).press(forDuration: 1.6)
        Thread.sleep(forTimeInterval: 0.6)
        guard let opened = probeJSON(), opened["menu"] as? Bool == true else {
            saveHierarchy("menu-not-open")
            XCTFail("长按之后 probe.menu 不是 true：\(probeJSON() ?? [:])")
            return
        }
        let tapsBefore = (opened["passthrough"] as? NSNumber)?.intValue ?? -1
        save("menu-open")
        let screen = app.frame.size
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: screen.width * 0.15, dy: screen.height * 0.75)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("menu-after-outside-tap")
        let after = probeJSON() ?? [:]
        XCTAssertEqual(after["menu"] as? Bool, false, "点了菜单外，菜单还开着")
        let tapsAfter = (after["passthrough"] as? NSNumber)?.intValue ?? -1
        print("MENU-OUTSIDE passthrough \(tapsBefore) → \(tapsAfter)")
        XCTAssertGreaterThanOrEqual(tapsAfter, tapsBefore, "passthrough 计数倒退")
    }

    // MARK: - 体感判据（帧间隔 / 首帧 / PDF）与鼠标单击

    /// 拖动帧间隔：分「首次拖动」和「连续拖动」两组读 probe 的 frameMaxMs / frameP1LowMs。
    func test_perf_drag_frame_intervals() {
        var frame = requireBar()
        if probeJSON()?["expanded"] as? Bool == true {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
            Thread.sleep(forTimeInterval: 0.6)
            frame = requireBar()
        }
        func sample(_ label: String) -> (Double, Double)? {
            guard let probe = probeJSON(),
                  let maxMs = (probe["frameMaxMs"] as? NSNumber)?.doubleValue, maxMs > 0,
                  let p1 = (probe["frameP1LowMs"] as? NSNumber)?.doubleValue else { return nil }
            print("PERF-\(label) max=\(maxMs)ms p1low=\(p1)ms")
            return (maxMs, p1)
        }
        // 首次拖动：一次 120pt
        var current = element("zcontrol.bar").frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: current.midX, dy: current.midY))
            .press(forDuration: 0.05,
                   thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                       .withOffset(CGVector(dx: current.midX - 120, dy: current.midY)),
                   withVelocity: .fast, thenHoldForDuration: 0.05)
        Thread.sleep(forTimeInterval: 0.4)
        let first = sample("DRAG-FIRST")
        // 连续拖动 3 秒
        let deadline = Date().addingTimeInterval(3.0)
        var toggle = false
        while Date() < deadline {
            current = element("zcontrol.bar").frame
            let dx: CGFloat = toggle ? 120 : -120
            toggle.toggle()
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: current.midX, dy: current.midY))
                .press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                           .withOffset(CGVector(dx: current.midX + dx, dy: current.midY)),
                       withVelocity: .fast, thenHoldForDuration: 0.05)
        }
        Thread.sleep(forTimeInterval: 0.4)
        let continuous = sample("DRAG-CONTINUOUS")
        guard let first, let continuous else {
            XCTFail("probe 里没有 frameMaxMs / frameP1LowMs（是否带了 -ZPerfTrace 1？）")
            return
        }
        // 判据（2026-12-07）：拖动体感看**拖动专用时钟**（`drag frames max/p99`，App 侧），由
        // check_drag_frames.py 判 1a/1b；probe 的 frameMaxMs 是 240 帧整窗口、含 XCUITest 读 probe/AX
        // 快照等测试自身开销，不能当拖动卡顿证据（8b7f3fd 实测 58.17/41.56，而同期 drag frames 全 16.7）。
        print("PERF-DRAG probe-first=\(first.0)/\(first.1) probe-continuous=\(continuous.0)/\(continuous.1)（仅参考；判据看 drag-frames-check.txt）")
    }
    /// 点「修改器」三次，每次必须真的重新打开一遍，读 probe 的 sheetFirstFrameMs，取最差 ≤120ms。
    /// 上一版没校验「关闭成功 / 值已刷新」，第二次起读到的是上一次的残留值（三次同一个数）。
    func test_perf_sheet_first_frame() {
        var samples: [Double] = []
        let body = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "No modifier entries")).firstMatch
        for attempt in 0..<3 {
            _ = expand()
            let opener = button(named: "Modifier")
            XCTAssertTrue(opener.waitForExistence(timeout: 5), "找不到 Modifier 按钮")
            opener.tap()
            XCTAssertTrue(body.waitForExistence(timeout: 5), "第 \(attempt + 1) 次点修改器，正文没出现")
            save("sheet-first-frame-\(attempt)")
            let previous = samples.last
            var fresh: Double?
            for _ in 0..<20 {
                if let value = (probeJSON()?["sheetFirstFrameMs"] as? NSNumber)?.doubleValue,
                   value > 0, previous == nil || abs(value - previous!) > 0.001 {
                    fresh = value
                    break
                }
                Thread.sleep(forTimeInterval: 0.1)
            }
            guard let fresh else {
                saveHierarchy("sheet-first-frame-stale-\(attempt)")
                XCTFail("第 \(attempt + 1) 次打开后 sheetFirstFrameMs 没刷新（仍是 \(String(describing: previous))）：关闭/重开没生效，或探针没按次重置")
                return
            }
            samples.append(fresh)
            // 关闭按钮的 accessibilityLabel 是本地化的 "Close"（ZControl.swift:327），不是 "×"；
            // 上一版按 "×" 找不到就 swipeDown，面板没关掉，三次读到的都是第一次的残留值。
            let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "关闭"])).firstMatch
            if close.waitForExistence(timeout: 2) && close.isHittable {
                close.tap()
            } else {
                saveHierarchy("sheet-close-missing-\(attempt)")
                XCTFail("第 \(attempt + 1) 次找不到关闭按钮（label Close/关闭）：面板关不掉，读数不可信")
                return
            }
            let closed = Date().addingTimeInterval(3.0)
            while Date() < closed && body.exists { Thread.sleep(forTimeInterval: 0.1) }
            XCTAssertFalse(body.exists, "第 \(attempt + 1) 次关闭没生效：修改器正文仍在，下一次点击会落在旧面板上")
            Thread.sleep(forTimeInterval: 0.5)
        }
        print("PERF-SHEET samples=\(samples)")
        guard let worst = samples.max() else {
            XCTFail("probe 里没有 sheetFirstFrameMs")
            return
        }
        // 判据（2026-12-07）：卡片首帧 = 首次 `sheet host layout` 距 present（≤120ms），由
        // check_sheet_layout.py 判；`sheetFirstFrameMs` 只是内容稳定参考值，不再当首帧判红。
        print("PERF-SHEET content-settled-worst=\(worst)ms（参考；首帧与跳变看 sheet-layout-check.txt）")
    }

    /// PDF：内置 sample.pdf → 连续竖滑 3 秒读帧间隔；再收起成胶囊、点胶囊展开，位置与尺寸是否复原。
    func test_perf_pdf_scroll() {
        app.terminate()
        // 帧统计靠 `-ZPerfTrace 1` 打开；漏了它 probe 里就没有 frameMaxMs/frameP1LowMs。
        app.launchArguments = ["-ZControlSelfTest", "1", "-ZControlTouchTrace", "1", "-ZPerfTrace", "1",
                               "-zcontrol.form", "sidebar",
                               "-zcontrol.mouse.zcontrol-selftest", "NO",
                               "-ZGuideSelfTest", "sample.pdf"]
        app.launch()
        // 这条用例内部重启过 App：方向必须重设。Info.plist 同时声明竖屏+横屏，重启后 app.frame 可能
        // 退回竖屏 402×874，绝对坐标会被整体转 90°（胶囊触点落到 (161,37) 就是 (37.17,241.01) 旋转后的点）。
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.0)
        print("ZCONTROL pdf-launch app.frame=\(app.frame) orientation=\(XCUIDevice.shared.orientation.rawValue)")
        // 攻略打开时是浮窗，胶囊只在收起态才被创建（ZGuide.swift:383 collapseToCapsule）；
        // 所以先等头部的 guide-collapse，不能直接等 zguide.capsule。
        let collapse = app.buttons["guide-collapse"]
        XCTAssertTrue(collapse.waitForExistence(timeout: 20),
                      "sample.pdf 没打开（找不到 guide-collapse）：ZGuide 浮窗没建起来")
        Thread.sleep(forTimeInterval: 1.0)
        save("pdf-open")
        // 顺序说明：胶囊那段先做。帧统计在自检态只有在「白条拖动结束」时才发布（ZControl.refreshFrameStats），
        // PDF 滚动期间 probe 里是空的；若把帧断言放前面，它一红就会跳过后面的胶囊实测。
        let guideWindowSeen = (probeJSON()?["guide"] as? [String: Any]) == nil
        print("PERF-PDF probe-guide-nil=\(guideWindowSeen)（自检态恒为 null，判 kind 看 app.log）")
        // 收起 → 胶囊必须出现并是 52×52 → 拖到最左/最右 → 点胶囊，浮窗回来。
        collapse.tap()
        let capsule = element("zguide.capsule")
        XCTAssertTrue(capsule.waitForExistence(timeout: 8), "点了 guide-collapse 后找不到 zguide.capsule（胶囊没建出来）")
        Thread.sleep(forTimeInterval: 0.5)
        let capsuleFrame = capsule.frame
        print("PERF-PDF capsule=\(capsuleFrame)")
        XCTAssertEqual(capsuleFrame.width, 52.0, accuracy: 1.0, "攻略胶囊宽 \(capsuleFrame.width)pt ≠ 悬浮图标 52pt")
        XCTAssertEqual(capsuleFrame.height, 52.0, accuracy: 1.0, "攻略胶囊高 \(capsuleFrame.height)pt ≠ 悬浮图标 52pt")
        // 拖到最左/最右松手：胶囊与悬浮图标共用 clampedFloatingOrigin（物理屏 + 2pt 内边距），两边距应同为 2pt。
        // 口径（2026-12-07）：先断言胶囊可命中、再断言「确实动了」；两次拖拽都不动就判「驱动不可达」，
        // 这是测试侧问题，不许写成 NODATA，也不许当成钳制错误。
        let screenSize = app.frame.size
        XCTAssertTrue(capsule.isHittable, "胶囊不可命中（isHittable=false）：驱动不可达，先别判钳制")
        func dragCapsuleOnce(from start: CGPoint, toX x: CGFloat, dy: CGFloat) {
            // 用元素自己的归一化坐标（XCTest 按 AX frame 解析，天然与界面同向），不再经过 app 的
            // 绝对坐标空间——横屏下后者与 XCUITest 的 offset 空间差一次旋转（实测请求 (37,241) 落到 (161,37)）。
            let el = element("zguide.capsule")
            let from = el.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let to = el.coordinate(withNormalizedOffset:
                CGVector(dx: (x - el.frame.minX) / max(1, el.frame.width), dy: 0.5))
            from.press(forDuration: 0.3,
                       thenDragTo: to,
                       withVelocity: .slow, thenHoldForDuration: 0.15)
            Thread.sleep(forTimeInterval: 0.5)
        }
        func moveCapsule(toX x: CGFloat, tag: String) -> CGFloat {
            let before = element("zguide.capsule").frame
            dragCapsuleOnce(from: CGPoint(x: before.midX, y: before.midY), toX: x, dy: before.midY)
            var after = element("zguide.capsule").frame
            if abs(after.minX - before.minX) < 0.5 {
                // 第二次：从元素自己的坐标起手，排除坐标换算问题。
                dragCapsuleOnce(from: CGPoint(x: before.midX, y: before.midY), toX: x, dy: before.midY)
                after = element("zguide.capsule").frame
            }
            print("PERF-PDF capsule-\(tag) before=\(before.minX) after=\(after.minX) hittable=\(element("zguide.capsule").isHittable)")
            XCTAssertNotEqual(after.minX, before.minX,
                              "驱动不可达：两次拖拽后胶囊位移都是 0（x=\(after.minX)），不是钳制错误")
            return after.minX
        }
        let leftBefore = capsule.frame.minX
        let leftMinX = moveCapsule(toX: 5, tag: "left")
        XCTAssertEqual(leftMinX, 2.0, accuracy: 1.5, "胶囊拖到最左后距物理边 \(leftMinX)pt（起点 \(leftBefore)）≠ 悬浮图标的 2pt")
        let rightGapStart = screenSize.width - element("zguide.capsule").frame.maxX
        let rightMinX = moveCapsule(toX: screenSize.width - 5, tag: "right")
        let rightFrame = element("zguide.capsule").frame
        let rightGap = screenSize.width - rightFrame.maxX
        print("PERF-PDF capsule-right gap=\(rightGap) start-gap=\(rightGapStart) size=\(rightFrame.size) minX=\(rightMinX)")
        XCTAssertEqual(rightGap, 2.0, accuracy: 1.5, "胶囊拖到最右后距物理边 \(rightGap)pt ≠ 悬浮图标的 2pt")
        element("zguide.capsule").tap()
        XCTAssertTrue(collapse.waitForExistence(timeout: 8), "点胶囊后攻略浮窗没回来（找不到 guide-collapse）")
        Thread.sleep(forTimeInterval: 0.5)
        // 浮窗回来了再滚 PDF：帧统计仍只在白条拖动结束时发布，所以这里大概率还是 NODATA——
        // 那是 probe 缺钩子，不是 PDF 掉帧；要判 PDF 滚动必须让产品侧在滚动时也发布帧统计。
        let deadline = Date().addingTimeInterval(3.0)
        while Date() < deadline { app.swipeUp(velocity: .fast) }
        Thread.sleep(forTimeInterval: 0.4)
        if let probe = probeJSON(),
           let maxMs = (probe["frameMaxMs"] as? NSNumber)?.doubleValue, maxMs > 0,
           let p1 = (probe["frameP1LowMs"] as? NSNumber)?.doubleValue {
            print("PERF-PDF max=\(maxMs)ms p1low=\(p1)ms")
            XCTAssertLessThanOrEqual(maxMs, 33.0, "PDF 滚动帧间隔 max \(maxMs)ms > 33ms")
            XCTAssertLessThanOrEqual(p1, 17.0, "PDF 滚动 p1low \(p1)ms > 17ms")
        } else {
            XCTFail("PDF 滚动后 probe 里没有帧统计：本环境缺钩子（refreshFrameStats 只在白条拖动结束时发布），不是 PDF 掉帧")
        }
        // 阅读位置记忆本轮没有钩子：probe.guide 在自检态为 null，浮窗 frame/页内位置读不到；
        // 要么产品侧把 ZGuide 的 frame+ratio 也塞进 probe，要么改看截图字节，等裁定。
    }

    /// 第 2 个按钮（log / 履歴）与第 3 个按钮（skip）：必须真有作用。
    /// 判据在日志侧：`[ZControl] session log wheel sign=…` 与 `[ZControl] skip on=yes|no`
    /// （check_session_skip.py 判）；这里只负责点两下并把状态打出来。
    func test_log_and_skip_buttons() {
        _ = expand()
        // 数字 id 随列顺序变化（贴左/贴右会互换），按稳定的 label 找，id 只作兜底。
        var logButton = app.buttons["Open session log"]
        if !logButton.exists { logButton = app.buttons["zcontrol.button.1"] }
        XCTAssertTrue(logButton.waitForExistence(timeout: 5), "找不到会话记录按钮（label Open session log）")
        logButton.tap()
        Thread.sleep(forTimeInterval: 1.0)
        save("log-button")
        var skipButton = app.buttons["Keep fast-forward"]
        if !skipButton.exists { skipButton = app.buttons["zcontrol.button.2"] }
        XCTAssertTrue(skipButton.waitForExistence(timeout: 5), "找不到 skip 按钮（label Keep fast-forward）")
        skipButton.tap()
        Thread.sleep(forTimeInterval: 0.6)
        save("skip-on")
        skipButton.tap()
        Thread.sleep(forTimeInterval: 0.6)
        save("skip-off")
        print("LOG-SKIP tapped log once and skip twice（判据看 session-log-check.txt / skip-check.txt）")
    }

    /// 8 按钮的攻略入口（2026-12-07 定稿）：点它必须真的走攻略入口，不是占位。
    /// 入口的真实链路是 openGuide() → 选文件/最近打开的浮层（首次）或回到上次内容（已有），
    /// 所以判据是「出现攻略浮窗 guide-collapse」或「出现选文件的浮层（Cancel/Recent 一类）」。
    func test_guide_button_opens_guide() {
        _ = expand()
        var entry = app.buttons["Guide"]
        if !entry.exists { entry = app.buttons["zcontrol.button.guide"] }
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "找不到攻略入口（label Guide / id zcontrol.button.guide 都不在）")
        XCTAssertEqual(entry.label, "Guide", "攻略入口 label 应为 Guide，实际 \(entry.label)")
        save("guide-entry-before")
        entry.tap()
        let guideWindow = app.buttons["guide-collapse"]
        let cancel = app.buttons["Cancel"]
        let done = app.buttons["Done"]
        var appeared = false
        for _ in 0..<24 {
            if guideWindow.exists || cancel.exists || done.exists || app.buttons["Recent"].exists {
                appeared = true
                break
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        save("guide-entry-after")
        XCTAssertTrue(appeared, "点攻略入口后既没打开攻略浮窗，也没出现选文件浮层：入口是占位的")
        print("GUIDE-ENTRY window=\(guideWindow.exists) cancel=\(cancel.exists) done=\(done.exists)")
    }

    // MARK: - 二级页卡片（新增页面必须能打开 / 能滚到底 / 能关闭）

    /// 用 `-ZControlSelfTest -ZPageCardSelfTest <kind>` 启动：App 自己会打开那张卡片，
    /// 崩了就是产品红（整轮 `unexpected termination` 由 check_page_cards.py 判）。
    private func launchPageCard(_ kind: String) {
        app.terminate()
        app.launchArguments = ["-ZControlSelfTest", "1", "-ZControlTouchTrace", "1", "-ZPerfTrace", "1",
                               "-zcontrol.form", "sidebar",
                               "-zcontrol.mouse.zcontrol-selftest", "NO",
                               "-ZPageCardSelfTest", kind]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
    }

    private func closePageCardOutside(_ card: XCUIElement, name: String) {
        let frame = card.frame
        // 点卡片外（左上角，卡片矩形的上方区域），必须关闭卡片。
        let outside = CGPoint(x: max(4, frame.minX - 24), y: max(4, frame.minY - 12))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: outside.x, dy: outside.y)).tap()
        let closed = card.waitForNonExistence(timeout: 5)
        save("\(name)-closed")
        XCTAssertTrue(closed, "\(name)：点卡片外之后卡片没消失（card closed reason=outside 未生效）")
    }

    /// 修改器页（原生/容器都走同一张卡）：能打开、点外面能关。
    func test_page_card_modifier_opens() {
        launchPageCard("modifier")
        let card = element("zcontrol.card")
        XCTAssertTrue(card.waitForExistence(timeout: 20), "修改器页卡片没出现（zcontrol.card）：页面打开即崩或钩子没生效")
        Thread.sleep(forTimeInterval: 0.5)
        save("page-card-modifier")
        closePageCardOutside(card, name: "page-card-modifier")
    }

    /// 手柄与触控页：能打开、向下滚 3 次能滚到 Save profile / Reset profile、点外面能关。
    func test_page_card_gamepad_opens() {
        launchPageCard("gamepad")
        let card = element("zcontrol.card")
        XCTAssertTrue(card.waitForExistence(timeout: 20), "手柄设置卡片没出现（zcontrol.card）：页面打开即崩或钩子没生效")
        Thread.sleep(forTimeInterval: 0.5)
        save("page-card-gamepad-top")
        // 注意：局部变量不能叫 save —— 会遮住 XCTestCase 的 save(_:) 截图方法（编译错误）。
        var saveButton = app.buttons["Save profile"]
        var resetButton = app.buttons["Reset profile"]
        for attempt in 0..<3 where !(saveButton.exists && saveButton.isHittable) {
            // 每次滑之前重查一次，并打印卡片 frame 与起手坐标：起点若在卡片外，就是驱动把「点外面」送进去了。
            let fresh = element("zcontrol.card")
            guard fresh.exists else {
                saveHierarchy("page-card-gamepad-vanished-\(attempt)")
                XCTFail("第 \(attempt + 1) 次滚动前 zcontrol.card 已从无障碍树消失（页面重建或卡片被关掉）")
                return
            }
            let frame = fresh.frame
            let start = CGPoint(x: frame.midX, y: frame.maxY - 40)
            let end = CGPoint(x: frame.midX, y: frame.minY + 60)
            print("PAGE-CARD scroll#\(attempt) card=\(frame) start=\(start) inside=\(frame.contains(start)) end=\(end)")
            XCTAssertTrue(frame.contains(start), "驱动起点越界：start=\(start) 不在卡片 \(frame) 内")
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: start.x, dy: start.y))
                .press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                           .withOffset(CGVector(dx: end.x, dy: end.y)),
                       withVelocity: .fast, thenHoldForDuration: 0.05)
            Thread.sleep(forTimeInterval: 0.4)
            saveButton = app.buttons["Save profile"]
            resetButton = app.buttons["Reset profile"]
        }
        save("page-card-gamepad-bottom")
        XCTAssertTrue(saveButton.exists && saveButton.isHittable,
                      "滚 3 次仍找不到可点的 Save profile（手柄页约 4.6 屏，滚动可能没生效）")
        XCTAssertTrue(resetButton.exists, "滚到底仍找不到 Reset profile")
        closePageCardOutside(card, name: "page-card-gamepad")
    }

    // MARK: - 浅面板对比度（用户 2026-12-07 定稿：white α0.30 + 深字）

    /// 从真实截图像素算对比度（WCAG 相对亮度），不用 tint 合成估算。
    /// 跑两档场景：默认 mock（0.32，亮场近似）与 `-ZSelfTestMockBrightness 0.12`（暗场）。
    /// 每档取样三个像素：面板底（面板内空白）、行底（文字框内最亮）、文字（文字框内最暗）。
    /// 判据：暗场（场景亮度 ≤0.20）面板文字 ≥3:1；亮场只记录。
    func test_panel_contrast_samples() {
        func relaunch(brightness: String?) {
            app.terminate()
            var args = ["-ZControlSelfTest", "1", "-ZControlTouchTrace", "1", "-ZPerfTrace", "1",
                        "-zcontrol.form", "sidebar", "-zcontrol.mouse.zcontrol-selftest", "NO"]
            if let brightness { args += ["-ZSelfTestMockBrightness", brightness] }
            app.launchArguments = args
            app.launch()
            XCUIDevice.shared.orientation = .landscapeLeft
            Thread.sleep(forTimeInterval: 1.5)
        }

        func sampleScene(_ name: String) -> (scene: CGFloat, panelContrast: CGFloat, rowContrast: CGFloat)? {
            _ = expand()
            let panelFrame = openPanel()
            XCTAssertGreaterThan(panelFrame.width, 1, "\(name)：面板没打开，取不到对比度样本")
            Thread.sleep(forTimeInterval: 0.5)

            let shot = XCUIScreen.main.screenshot()
            // 截图可能是「竖屏像素 + 方向标记」，直接读 cgImage 会拿到转过的坐标系；
            // 先按 app.frame 的尺寸重绘一次，把方向规整过来，点坐标才对得上。
            let flat = UIGraphicsImageRenderer(size: app.frame.size).image { _ in
                shot.image.draw(in: CGRect(origin: .zero, size: app.frame.size))
            }
            guard let cg = flat.cgImage else {
                XCTFail("\(name)：截图像素读不出来（cgImage 为 nil）")
                return nil
            }
            let scale = CGFloat(cg.width) / max(1, app.frame.width)
            func pixel(_ point: CGPoint) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
                let x = Int((point.x * scale).rounded())
                let y = Int((point.y * scale).rounded())
                guard x >= 0, y >= 0, x + 1 <= cg.width, y + 1 <= cg.height else { return nil }
                // 先裁成 1×1 再画进 1×1 的 context。上一版把整张图画进 1×1，等于取全身平均色，
                // 于是三点全同、对比度恒 1.00（这是测量 bug，不是产品）。
                guard let crop = cg.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return nil }
                var data = [UInt8](repeating: 0, count: 4)
                let colorSpace = CGColorSpaceCreateDeviceRGB()
                guard let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8,
                                              bytesPerRow: 4, space: colorSpace,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
                context.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return (CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
            }
            func luminance(_ c: (r: CGFloat, g: CGFloat, b: CGFloat)) -> CGFloat {
                func channel(_ v: CGFloat) -> CGFloat { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
                return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
            }
            func contrast(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
                (max(a, b) + 0.05) / (min(a, b) + 0.05)
            }
            func darkestLightest(in rect: CGRect) -> (dark: CGFloat, light: CGFloat)? {
                var dark: CGFloat = 1, light: CGFloat = 0, found = false
                var y = rect.minY
                while y < rect.maxY {
                    var x = rect.minX
                    while x < rect.maxX {
                        if let c = pixel(CGPoint(x: x, y: y)) {
                            let l = luminance(c)
                            dark = min(dark, l)
                            light = max(light, l)
                            found = true
                        }
                        x += max(1, 1 / scale)
                    }
                    y += max(1, 1 / scale)
                }
                return found ? (dark, light) : nil
            }

            // 场景亮度：面板左侧一条（面板外、mock 游戏画面）。
            var sceneSum: CGFloat = 0, sceneCount = 0
            var sx = max(2, panelFrame.minX - 40)
            while sx < max(4, panelFrame.minX - 8) {
                var sy = panelFrame.midY - 20
                while sy < panelFrame.midY + 20 {
                    if let c = pixel(CGPoint(x: sx, y: sy)) { sceneSum += luminance(c); sceneCount += 1 }
                    sy += 2
                }
                sx += 2
            }
            let sceneLum = sceneCount > 0 ? sceneSum / CGFloat(sceneCount) : -1

            let panelPoint = CGPoint(x: panelFrame.minX + 14, y: panelFrame.minY + 38)
            guard let panelColor = pixel(panelPoint) else {
                XCTFail("\(name)：面板底像素取不到 \(panelPoint)")
                return nil
            }
            let panelLum = luminance(panelColor)
            print(String(format: "CONTRAST[%@] scene=%.3f panel-bg=(%.3f,%.3f,%.3f) lum=%.3f at (%.1f,%.1f)",
                         name, sceneLum, panelColor.r, panelColor.g, panelColor.b, panelLum, panelPoint.x, panelPoint.y))

            var textElement: XCUIElement?
            for element in app.staticTexts.allElementsBoundByIndex {
                if element.exists && panelFrame.contains(element.frame)
                    && element.frame.width > 8 && element.frame.height > 6 {
                    textElement = element
                    break
                }
            }
            guard let text = textElement, let pair = darkestLightest(in: text.frame) else {
                XCTFail("\(name)：面板里找不到可取样文字")
                return nil
            }
            let panelContrast = contrast(pair.dark, panelLum)
            let rowContrast = contrast(pair.dark, pair.light)
            print(String(format: "CONTRAST[%@] text=%@ text-lum=%.3f row-bg-lum=%.3f panel-contrast=%.2f row-contrast=%.2f",
                         name, text.label, pair.dark, pair.light, panelContrast, rowContrast))
            return (sceneLum, panelContrast, rowContrast)
        }

        relaunch(brightness: nil)
        _ = sampleScene("default-0.32")
        relaunch(brightness: "0.12")
        guard let dark = sampleScene("dark-0.12") else {
            XCTFail("暗场取样失败")
            return
        }
        print(String(format: "CONTRAST dark-scene=%.3f panel-contrast=%.2f row-contrast=%.2f（判据：≤0.20 时面板文字 ≥3:1）",
                     dark.scene, dark.panelContrast, dark.rowContrast))
        if dark.scene >= 0 && dark.scene <= 0.20 {
            XCTAssertGreaterThanOrEqual(dark.panelContrast, 3.0,
                                        "暗场面板文字对比度 \(String(format: "%.2f", dark.panelContrast)):1 < 3:1")
        } else {
            print("CONTRAST NODATA dark-scene: 场景亮度 \(String(format: "%.3f", dark.scene)) 不在 ≤0.20 档，暗场判据不判")
        }
    }

    /// 鼠标模式轻点：日志应出现 `mouse up … tap=1` 与 `mouse click -> engine xy=`。
    func test_mouse_click_synthesised() {
        _ = expand()
        _ = openPanel()
        // 面板是滚动视图，"Mouse mode" 可能在折叠线以下：先滚到它（按 label），可点才点；
        // 点不到就直接红，不让它变成静默 NODATA（上一轮整轮 0 条 mouse 日志就是这么来的）。
        var mouseTool = scrollToButton("Mouse mode")
        if mouseTool == nil || !(mouseTool?.exists ?? false) { mouseTool = scrollToButton("mouse") }
        guard let mouseTool else {
            saveHierarchy("no-mouse-tool"); XCTFail("面板里找不到鼠标模式按钮（label Mouse mode / id mouse）"); return
        }
        XCTAssertTrue(mouseTool.isHittable, "鼠标模式按钮存在但不可点（驱动未命中）")
        mouseTool.tap()
        Thread.sleep(forTimeInterval: 0.8)
        save("mouse-mode-on")
        XCTAssertFalse(probeJSON()?["panel"] is NSNull, "点鼠标模式之后面板被关掉了（先确认面板状态）")
        let screen = app.frame.size
        // 轻点：判据 cursorBefore==cursorAfter、engine≈cursor×canvas
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: screen.width * 0.45, dy: screen.height * 0.55)).tap()
        Thread.sleep(forTimeInterval: 0.6)
        // 滑动：判据「按下瞬间不跳、位移≈手指位移×speed」
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: screen.width * 0.40, dy: screen.height * 0.50))
            .press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                       .withOffset(CGVector(dx: screen.width * 0.55, dy: screen.height * 0.50)))
        Thread.sleep(forTimeInterval: 0.6)
        // 双指轻点：判据「光标不动、发右键」
        app.twoFingerTap()
        Thread.sleep(forTimeInterval: 0.8)
        save("mouse-click")
        print("MOUSE-DRIVER mouse mode on, tapped + dragged + two-finger tapped")
    }
    // MARK: - panel entry

    /// 面板的入口：优先 `control-menu`（用户规格里的「控制菜单」），否则试第 6 个按钮。
    private func openPanel() -> CGRect {
        let named = app.buttons["control-menu"]
        if named.exists && named.isHittable {
            named.tap()
        } else {
            let list = buttons()
            if list.count >= 2 { button(named: "Control menu").tap() }
        }
        for _ in 0..<20 {
            if panel.exists && panel.isHittable { return panel.frame }
            Thread.sleep(forTimeInterval: 0.25)
        }
        saveHierarchy("panel-missing")
        XCTAssertTrue(panel.exists && panel.isHittable,
                      "面板没打开：展开的 8 个按钮里没有 control-menu，点 zcontrol.button.5 也没有面板出现（面板没有入口）")
        return .zero
    }
}
