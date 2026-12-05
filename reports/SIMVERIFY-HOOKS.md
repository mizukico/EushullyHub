# 模拟器验收需要的 App 侧测试钩子（最小集）

> 给前端（IOS移植 转）。只有两处改动 + 一条"别改名"的约定，全部只在 `-ZControlSelfTest 1` 下生效，
> 默认启动路径与控制层行为一行都不改。模拟器验收 Bot 用 XCUITest 驱动这些东西。

## 1. 启动参数 `-ZControlSelfTest 1`

- 没有游戏、不启动引擎也能进：直接显示一个 mock「游戏画面」（整屏纯色视图 + 居中 `MOCK GAME` 文案），
  并把 `ZControlOverlay` 像 `runGame()` 里那样挂到 `window` 上（`RuntimeGamepad` 传 `nil` 即可，容错一下）。
- 竖屏启动即可；控制层只在横屏构建（`rebuildChrome` 里的 `bounds.width > bounds.height`），
  测试会把模拟器转成横屏。
- 只在参数存在时生效。判据：`ProcessInfo.processInfo.arguments.contains("-ZControlSelfTest")`。

## 2. 无障碍探针 `zcontrol.probe`

在 `ZControlOverlay` 里放一个 1×1 的透明视图当探针（**不能 hidden、alpha 不能为 0**，否则无障碍读不到）：

```swift
private let probe = UIView()

// init / buildBar 里：
probe.isAccessibilityElement = true
probe.accessibilityIdentifier = "zcontrol.probe"
probe.accessibilityLabel = "zcontrol probe"
probe.accessibilityValue = "{}"
probe.isUserInteractionEnabled = false
probe.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
addSubview(probe)
```

在这些时机刷新 `probe.accessibilityValue`（写一个 `updateProbe()`，末尾调一次即可）：
`layoutBar()`、`layoutExpanded()`、`openMenu()` / `closeMenu()`、`openPanel()` / `closePanel()`、
`onBarTap()`、mock 画面收到点击时；保险起见在 `layoutSubviews()` 末尾也调一次。

值是一段 JSON，单位 pt，坐标用控制层自己的坐标系（它挂在 window 上，等于屏幕坐标），保留 1 位小数：

```json
{
  "screen": [874.0, 402.0],
  "expanded": false,
  "bar": [868.0, 169.5, 6.0, 63.0],
  "panel": null,
  "menu": null,
  "guide": null,
  "buttons": [],
  "taps": 0
}
```

- `bar`：白条 frame；`panel` / `menu` / `guide`：隐藏时 `null`，显示时 frame（`[x, y, w, h]`）。
- `buttons`：展开时 7 个按钮，每项 `{"id": "collapse", "frame": [x, y, w, h]}`；收起时 `[]`。
- `taps`：mock 游戏画面收到的点击次数。

## 3. 现有按钮 id 不要改

`collapse / exit / fast-forward / right-click / session / settings / modifier`（`ZControlSpec.floatingRow`）
已经是有 label 的 `UIButton`，无障碍树上直接可点；测试按这些 id 点，不再需要 `zcontrol.button.N` 这类新 id。

## 4. mock 画面要数点击

mock 视图上挂一个 `UITapGestureRecognizer`：每收到一次点击 `taps += 1` 并刷新探针。
用途：断言「点面板外 → 面板消失，且这次点击落到游戏上」。控制层 `hitTest` 已经把 outside 处理好了，
这里只要统计真正落到 mock 视图上的点击。

## 我这边已经能断言的东西

- 白条拖动：拖 200 pt，白条中心位移 ≥150 pt。
- 后续用例（面板尺寸、7 个按钮、按下反馈、点外关闭 + 透传、长按菜单、顶部横排）都只依赖上面这个探针，不需要再加钩子。
