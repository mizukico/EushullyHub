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

## 5. 顺手请确认：自检模式里别留无限动画

XCUITest 每个动作前都要等 App idle，实测启动页那一次的 `Wait for ... to idle` 用了 **87 s**。
自检模式跳过启动页、mock 画面是静态的，应该就没这个问题；保险起见自检模式里加一句
`UIView.setAnimationsEnabled(false)`（按钮按下的高亮不是动画，`test_press_feedback_changes` 仍然有像素差）。

## 我这边已经能断言的东西

- 白条拖动：拖 200 pt，白条中心位移 ≥150 pt。
- 后续用例（面板尺寸、7 个按钮、按下反馈、点外关闭 + 透传、长按菜单、顶部横排）都只依赖上面这个探针，不需要再加钩子。

## 另外发现的问题（不是钩子，是产品）

1. **控制面板现在没有任何入口**：`openPanel()` 只由 `sideButtonTapped` 里 `id == "control-menu"` 的分支触发，
   而展开的 7 个按钮（`ZControlSpec.floatingRow`）里没有这个 id（是 collapse/exit/fast-forward/right-click/
   session/settings/modifier）。规格 §3/§4 里「控制菜单」这一项没有对应按钮，所以面板打不开。
   要不要把它加回 7 个按钮里（替换哪一个），由你定；`test_panel_size_and_no_fullscreen` 和
   `test_tap_outside_closes_panel_and_passes_through` 会一直红在「没有 control-menu」这条上。
2. **面板宽度的口径要确认**：`ZControlMetrics.panelWidth` 在 874×402 横屏上是 **393.2 pt**（设计 704 × 0.5585），
   而用户给的上限是 **≤340 pt**。如果 340 是按 402 pt 那一维（屏幕短边）算的，那现在的面板是超的；
   如果用户是想要「不超过屏宽 45%」，那现在正好。等真机/用户口径确认，我再把阈值定死。


## 8b7f3fd 攻略日志判据（本轮 PDF 定性）

python3 ios/UITests/check_guide_logs.py --log artifacts/app.log --out artifacts/guide-log-check.txt 把下面几条判成 PASS/FAIL，缺行一律报 NODATA（不当通过）。只分析**最后一次 open kind=pdf 的那次启动**，分段标记是 [ZControl] mouse mode restore=。

| 判据 | 原句 | 通过条件 |
|---|---|---|
| 打开的是 PDF | [ZGuide] open kind=pdf url=<path> pageCount=<n> | kind=pdf，pageCount ≥1，该次启动内没有 kind=images |
| 渲染器 | [ZGuide] pdf renderer=ZPDFScrollView pages=<n> | 每次 open 至少一条 |
| 横向可滚 | [ZGuide] pdfScroll content=… bounds=… zoom=<z> hScroll=<yes/no> | zoom=1.00 的样本全为 hScroll=no |
| 胶囊 | [ZGuide] capsule exists=<yes/no> frame=… ax=<id/none> [hidden=<yes/no>] step=<window/show-again/collapse/close> | 打开后第一条是 exists=no step=window；点 guide-collapse 后 exists=yes ax=zguide.capsule step=collapse |
| 鼠标状态 | [ZControl] mouse mode restore=<on/off> selftest=<yes/no> stored=<on/off> | restore=off selftest=yes（stored=on 说明前面的用例污染过，setUp 已用 -zcontrol.mouse.zcontrol-selftest NO 清） |

## 待产品补的钩子（2026-12-07，Release 复核后）

1 **PDF 滚动帧统计**：
efreshFrameStats() 目前只在白条拖动结束调用（ZControl.swift:1776），PDF 滚动期间 probe.frameMaxMs/frameP1LowMs 恒 0。需要在 ZPDFScrollView 滚动中或滚动结束时也折叠并发布一次；否则「PDF 滚动帧间隔」永远只能 NODATA。验收侧已用 check_guide_logs.py 证明 PDF 的 open / renderer / hScroll 都正常，只缺这一个数。
2 **攻略浮窗 frame / 阅读位置**：自检态 probe.guide 为 null（probe 里的 guide 是 ZControlOverlay 的，-ZGuideSelfTest 打开的攻略由 ZSelfTestViewController 持有）。建议把 ZGuideView 的 rame、position.ratio、pageIndex 也塞进 probe，否则「收起→点胶囊→回到同一页」无法验。
