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

    // MARK: - helpers

    private var probe: XCUIElement {
        app.descendants(matching: .any).matching(identifier: probeID).firstMatch
    }

    /// 等探针出现；没出现就把无障碍树存下来，红的时候能直接看出差在哪。
    private func ready() -> XCUIElement? {
        let element = probe
        if element.waitForExistence(timeout: 60) {
            return element
        }
        saveHierarchy("probe-missing")
        return nil
    }

    /// 读探针当前的 JSON。
    private func geometry(_ element: XCUIElement) -> [String: Any]? {
        guard let raw = element.value as? String, let data = raw.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    /// JSON 里的 [x, y, w, h] 转 CGFloat。
    private func numbers(_ geometry: [String: Any], _ key: String) -> [CGFloat]? {
        guard let values = geometry[key] as? [Any] else { return nil }
        let converted = values.compactMap { ($0 as? NSNumber).map { CGFloat(truncating: $0) } }
        return converted.count == values.count ? converted : nil
    }

    private func centre(_ frame: [CGFloat]) -> CGPoint {
        CGPoint(x: frame[0] + frame[2] / 2, y: frame[1] + frame[3] / 2)
    }

    /// 屏幕坐标（pt）→ 可操作的坐标。
    private func point(_ p: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: p.x, dy: p.y))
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

    /// 转横屏后控制层才建：等到白条有非零宽高，最多 30 s。
    private func waitForBar(_ element: XCUIElement) -> [CGFloat]? {
        for _ in 0..<60 {
            if let current = geometry(element), let bar = numbers(current, "bar"),
               bar.count == 4, bar[2] > 1, bar[3] > 1 {
                return bar
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return nil
    }

    // MARK: - tests

    /// 用户反复踩的坑：按着白条拖，白条必须跟着手指走。
    /// 判据：拖 200 pt，白条中心位移 ≥150 pt（相对量，不是绝对像素）。
    func test_bar_drag_follows_finger() throws {
        guard let element = ready() else {
            XCTFail("找不到 \(probeID)：`-ZControlSelfTest 1` 自检模式或无障碍探针没有生效")
            return
        }
        guard let bar = waitForBar(element) else {
            saveHierarchy("bar-never-laid-out")
            XCTFail("白条几何一直是 0（控制层没构建）：\(element.value as? String ?? "<nil>")")
            return
        }
        save("bar-before-drag")

        let start = centre(bar)
        let travel: CGFloat = 200
        let toward: CGFloat = start.x > app.frame.midX ? -travel : travel
        point(start).press(forDuration: 0.25,
                           thenDragTo: point(CGPoint(x: start.x + toward, y: start.y)))
        // 松手后是 0.28 s 的吸附动画，等它停下再量。
        Thread.sleep(forTimeInterval: 1.0)
        save("bar-after-drag")

        guard let after = geometry(element), let moved = numbers(after, "bar"), moved.count == 4 else {
            saveHierarchy("after-drag")
            XCTFail("拖动后读不到白条几何")
            return
        }
        let distance = abs(centre(moved).x - centre(bar).x) + abs(centre(moved).y - centre(bar).y)
        XCTAssertGreaterThanOrEqual(
            distance, 150,
            "拖了 \(Int(travel))pt，白条只移动了 \(Int(distance))pt（要求 ≥150pt）：before=\(bar) after=\(moved)")
    }
}
