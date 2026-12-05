# 模拟器验收 · 运行记录

在 GHA 的 iPhone 17 模拟器上跑 XCUITest，逐条断言控制层基础交互。
workflow：`.github/workflows/ui-verify.yml`；用例：`ios/UITests/ZControlUITests.swift`；
报告：`ui-verify-report.json` / `ui-verify-summary.md`；截图与 App 日志在同一个 artifact 里。

---

## run 47462050218 · 2026-12-05 · commit `d5e3678` · Debug

- 机型：`iPhone 17`（iOS 26.2，`AF1084DD-B9A3-4B27-9DA0-D24495E71629`）
- 结果：**0 通过 / 12 失败**；12 条全是同一个原因，不是 12 个 bug
- artifact：`ui-verify-d5e3678`

### 红在哪

每条用例开始时 App 都被系统杀掉（日志里反复出现
`Checking for crash reports corresponding to unexpected termination of io.github.eushullyhub`，
失败截图是 iOS 首页，App 不在前台）。所以所有 `zcontrol.*` 元素自然都找不到。

**根因（Debug assert）**：`ZControlOverlay.rebuildChrome()` 末尾

```swift
assert(barHit.gestureRecognizers?.count == 3, "bar gestures must be built once")
```

而 `buildBar()` 早就把 drag / hold 两个手势挂在 **overlay 自己** 身上了（`addGestureRecognizer(drag)`、
`addGestureRecognizer(hold)`，注释也写着「gestures live on the overlay itself」），`barHit` 上一个是 0 个。
于是控制层第一次横屏构建（`bounds.width > bounds.height`）就断言失败 → SIGABRT → 进程消失。

- 用户手上的 IPA 是 Release，`assert` 被编译掉，所以这行对用户不可见，只毒害 Debug/调试与自动化。
- 修法：断言改成对 `self.gestureRecognizers` 计数（或直接删掉这条陈旧断言）。

### 顺带发现（代码上已确定，等 App 能跑起来就能被用例抓到）

`zcontrol.button.N` 的赋值覆盖了原来的 `spec.id`：

```swift
button.accessibilityIdentifier = spec.id                      // "collapse" / "exit" / …
button.accessibilityIdentifier = "zcontrol.button.\(n)"       // 覆盖
```

而 `sideButtonTapped(_:)` 仍然 `switch sender.accessibilityIdentifier` 匹配 `"collapse"` / `"exit"` /
`"control-menu"` / `"settings"` / `"modifier"`… → 全部落到 `default: break`，**展开后 7 个按钮点了都没反应**。
`menuRowTapped` 用的菜单行 id 没被改，长按菜单的行不受影响。

---

## run 47464867611 · 2026-12-05 · commit `3bcfd01` · Release（绕过 Debug assert 拿真结果）

- 结果：**8 通过 / 4 失败**；artifact `ui-verify-3bcfd01`
- 通过的：自检入口 + 控制层挂载、点白条展开 7 个按钮、7 个按钮都有 label 且可点、按住有像素反馈、
  长按 1.6s 出菜单、点空白透传游戏、点按钮不漏给游戏、白条在顶部时按钮横排（midY 一致 / midX 递增）
- 失败的 3 类：

| 用例 | 期望 | 实际 | 判定 |
| --- | --- | --- | --- |
| `test_collapse_button_closes_column` | 点 `zcontrol.button.0` 收起 | 点完仍有 7 个按钮可点 | **产品 bug**：`zcontrol.button.N` 覆盖了 `spec.id`，`sideButtonTapped` 的 switch 全部落到 default，7 个按钮全都不响应 |
| `test_panel_size_and_no_fullscreen` | 面板能打开且 ≤340×370 | 面板打不开 | **产品 bug**：7 个按钮里没有 `control-menu`，面板没有入口 |
| `test_tap_outside_closes_panel_and_passes_through` | 点面板外关闭并透传 | 同上（面板没打开） | 同上 |
| `test_bar_drag_follows_finger` | 拖到屏幕另一侧，位移 ≥150pt | 位移 0.36pt，白条仍在右边缘 | **判据问题**（不是产品 bug）：见下 |

### 拖动这条为什么先说"没动"

我把合成出来的触摸事件解出来核对过（xcresult 里的 `Synthesized Event`）：确实是按住 0.25 s 后从
`x=869` 拖到 `x=669`，200 pt 一点没少。但产品设计是**松手吸附最近的边**
（`ZPlacement.snap` 比较四条边的间隙），而横屏的安全区左右各 62 pt，右边缘间隙
`812-669=143`，比上下的 201/180 都小 → 吸回右边缘。所以「拖 200 pt 看起来没动」是设计，不是 bug；
真正的判据要跨过中线拖到另一侧。已改成「拖到屏幕另一侧的 12%/88% 位置，断言位移 ≥150pt」，
并在拖动途中抓一张 `bar-mid-drag` 截图，留证据看它是否真的在跟手指。

