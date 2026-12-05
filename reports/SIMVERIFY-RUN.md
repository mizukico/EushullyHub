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
  Release 构建的 App 日志把这条断言的实际数值也打出来了：`[ZControl] chrome built gesturesBar=0 gesturesMouse=5`
  —— 白条触摸带上是 0 个手势，断言要 3 个。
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

## run 47467264040 · 2026-12-05 · commit `aabc0e5` · Release

- 结果：**8 通过 / 4 失败**；artifact `ui-verify-aabc0e5`
- 通过的：自检入口 + 控制层挂载、点白条展开 7 个按钮、7 个按钮都有 label 且可点、按住有像素反馈、
  长按 1.6s 出菜单、点空白透传游戏、点按钮不漏给游戏、白条在顶部时按钮横排（midY 一致 / midX 递增）
- 失败的：`test_collapse_button_closes_column`（按钮回调没生效）、`test_panel_size_and_no_fullscreen` 与
  `test_tap_outside_closes_panel_and_passes_through`（面板没有入口）、`test_bar_drag_follows_finger`

### 拖动：这是这一版最要紧的一条

改判据后再跑（跨中线拖到屏幕另一侧的 12% 位置，慢速拖动，途中抓图），结果仍然是白条**一像素没动**：

- 元素 frame：before `(847, 169.4, 44, 64)` → after `(847, 169.8, 44, 64)`，位移 0.36pt
- `bar-before-drag` / `bar-mid-drag` / `bar-after-drag` 三张截图里，白条的像素位置都是 `x=866.0…871.7`
  （EXIF 转正后按 3x 换算）
- 松手后**也没有**被当成点击（"拖完是展开状态吗：0 个按钮可点"）
- App 自己的日志（`artifacts/app.log`，带 `-ZControlTouchTrace 1`）在这一轮里只有按下那一刻的
  `hitTest point=(869,201) frame={{0,0},{874,402}} bar={{866,169.4},{6,64}} band={{847,169.4},{44,64}}`，
  之后既没有 `expand`、也没有 `passthrough`、也没有 `bar drifted`——即拖动过程中控制层没有任何反应

结论要分两句说：

1. **能确认的**：触点确实到了控制层（hitTest 记到了），并且同一点的「轻点」是好的（展开 7 个按钮那条 PASS）。
   一旦这个触摸变成「按住 + 移动」，控制层就彻底没反应，连"松手当点击"都没有。
2. **还不能确认的**：这是产品问题，还是 XCUITest 合成拖动和 `UILongPressGestureRecognizer(minimumPressDuration: 0)`
   的组合问题。要一次手工在模拟器里按住白条拖一下就能分开：手工能拖 → 是驱动方式的问题，我换 `XCUICoordinate`
   的另一种拖动/加逐点日志再验；手工也拖不动 → 就是用户在真机上遇到的那个 bug 还在。


