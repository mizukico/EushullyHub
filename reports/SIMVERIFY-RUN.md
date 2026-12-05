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

## run 47464867611 · 2026-12-05 · Release（绕过 Debug assert 拿真结果）

- 目的：Debug 被断言崩掉期间，用 Release 配置跑同一批用例，先拿到控制层的真实行为
- 命令：`gh workflow run ui-verify.yml --ref simverify/ui-verify -f configuration=Release`

> 结果待填。
