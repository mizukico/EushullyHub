# 模拟器验收 · 运行记录

在 GHA 的 iPhone 17 模拟器上跑 XCUITest，逐条断言控制层基础交互。
workflow：`.github/workflows/ui-verify.yml`；用例：`ios/UITests/ZControlUITests.swift`；
报告：`ui-verify-report.json` / `ui-verify-summary.md`；截图、App 日志、崩溃报告在同一个 artifact 里。

机型统一：`iPhone 17`，iOS 26.2，`AF1084DD-B9A3-4B27-9DA0-D24495E71629`（横屏 874×402 pt）。

---

## run 47462050218 · commit `d5e3678` · **Debug** · 0 通过 / 12 失败

每条用例开始时 App 都被系统杀掉（`Checking for crash reports corresponding to unexpected termination of
io.github.eushullyhub`，失败截图是 iOS 首页），所以 `zcontrol.*` 全都找不到。

**根因：Debug assert。** `ZControlOverlay.rebuildChrome()` 末尾

```swift
assert(barHit.gestureRecognizers?.count == 3, "bar gestures must be built once")
```

而 `buildBar()` 早就把 drag / hold 挂在 **overlay 自己** 身上了（注释也写着「gestures live on the overlay
itself」），`barHit` 上是 0 个。控制层第一次横屏构建（`bounds.width > bounds.height`）就断言失败 → SIGABRT。

- Release 的 App 日志把数值也打出来了：`[ZControl] chrome built gesturesBar=0 gesturesMouse=5`。
- 用户手上的 IPA 是 Release，assert 被编掉，所以对用户不可见；但**任何 Debug 跑控制层都会崩**，
  包括调试和自动化。
- 修法：断言改成对 `self.gestureRecognizers` 计数，或直接删掉这条陈旧断言。

**顺带确认的产品 bug**（等 App 能跑起来被用例抓到）：`zcontrol.button.N` 覆盖了 `spec.id`，而
`sideButtonTapped` 仍 `switch` `spec.id` → 全部落到 `default: break`，**7 个按钮全都不响应**。

## run 47464867611 · commit `3bcfd01` · Release · 8 通过 / 4 失败

| 用例 | 期望 | 实际 | 判定 |
| --- | --- | --- | --- |
| `test_collapse_button_closes_column` | 点 `zcontrol.button.0` 收起 | 点完仍有 7 个按钮可点 | **产品 bug**（id 覆盖导致回调失效） |
| `test_panel_size_and_no_fullscreen` | 面板能打开、≤340×370 | 面板打不开 | **产品 bug**：7 钮里没有 `control-menu`，面板没有入口 |
| `test_tap_outside_closes_panel_and_passes_through` | 面板外点击关闭并透传 | 同上 | 同上 |
| `test_bar_drag_follows_finger` | 跨屏拖动位移 ≥150pt | 0.36pt | 判据问题 + 拖动待定位 |

PASS：自检入口与控制层挂载、点白条展开 7 钮、7 钮都有 label 且可点、按住有像素反馈、长按 1.6s 出菜单、
点空白透传游戏、点按钮不漏给游戏、白条在顶部时按钮横排。

## run 47467264040 · commit `aabc0e5` · Release · 8 通过 / 4 失败

把拖动判据改成「跨中线拖到屏幕另一侧」（松手会吸附最近的边，拖 200pt 但还在右半边会吸回右边缘，
这是设计），并在拖动途中抓 `bar-mid-drag`。结果白条**一像素没动**：

- 元素 frame：`(847, 169.4, 44, 64)` → `(847, 169.8, 44, 64)`
- before / mid-drag / after 三张截图里白条像素都在 `x=866.0…871.7`
- 松手后没有被当成点击（0 个按钮可点）
- App 日志只有按下那一刻的 hitTest，之后没有 `expand` / `passthrough` / `bar drifted`

## run 47469711176 · commit `9993648` · Release · 8 通过 / 5 失败

加了一条「从触摸带内侧 x=855（离屏幕边缘 19pt）起拖」的诊断：**同样一像素没动**。
所以不是「贴边被系统手势吃掉」。

### 已从 App 日志确认的三件事（不用猜）

1. 触点确实命中白条触摸带：
   `[ZControl] hitTest point=(869,201) frame={{0,0},{874,402}} bar={{866,169.4},{6,64}} band={{847,169.4},{44,64}}`
2. 贴右展开是**竖排一列**（用户报的「按钮变并排」这一版没有复发）：
   `[ZControl] expand form=sidebar edge=right horizontal=no first={{0,0},{52,52}} second={{0,55.67},{52,52}}`
   （同 x、y 递增；顶部则是 `horizontal=yes`、second `{{55.67,0},{52,52}}`）
3. `passthrough` 一次点击 **+2**（`[ZControl] selftest mock tapped passthrough=2`）：
   `passthroughTaps += 1` 写在 `hitTest` 里，而 UIKit 一次触摸会 hitTest 两次。断言只能用「增加」；
   要精确 +1，前端应把计数挪到真正的触摸回调。

### 拖动的现状（一句话）

触点到了、轻点好使、按住 1.6s 也好使，唯独「按住 + 移动」时控制层毫无反应（连"松手当点击"都没有）。
要注意：同一条触摸换成 XCUITest 的合成拖动才出现，下一步用 `XCUIElement.press(forDuration:thenDragTo:)`
这种驱动方式再验一次，把「产品 bug」和「驱动方式的问题」分开。

## run 47471859482 · commit `df930be` · Release · 9 通过 / 6 失败（15 条）

加了「贴右竖排」的形式断言和第三种拖动驱动（`XCUIElement.press(forDuration:thenDragTo:)`）：

- `test_docked_right_column_is_vertical` **PASS**：7 个按钮 midX 相同、midY 递增 —— 用户报的「按钮变并排」这一版没有复发。
- `test_bar_drag_element_api` **FAIL**：先把白条挪到左边缘（band `x=-17`），再用 XCUIElement 的拖动把它拖到画面中央，
  位移 **0pt**，一条像素都没动。
- 至此三种驱动（`XCUICoordinate.press(0.25,thenDragTo:)`、`...withVelocity:.slow, thenHoldForDuration:`、
  `XCUIElement.press(forDuration:thenDragTo:)`）+ 三个起点（贴边 869 / 离边 19pt 的 855 / 左边缘 -17）全部 0 位移，
  且松手后都没有被当成点击。
- 剩下的失败与上一轮相同：`test_collapse_button_closes_column`（按钮回调失效）、两条面板用例（面板没有入口）。

### 拖动这一条我的判定：**模拟器上判不出来，不当作产品结论**

依据：触点确实命中触摸带（hitTest 日志），同一个点的**轻点**能展开 7 钮、**按住 1.6 s** 能出菜单，
只有「按住 + 移动」这条路径上控制层没有任何反应 —— 而这条路径在 XCUITest 里是靠合成拖动产生的。
最可能的解释有两种，现有证据分不开：

1. 产品 bug：`onBarDrag` 的 `.changed` 根本不触发（用户真机上「拖不动」的同一个问题）；
2. 驱动问题：XCUITest 的拖动把 move/up 派发到了另一条触点，UIKit 的手势停在 `.began`，既不 `.changed` 也不 `.ended`
   （这也能解释「连松手当点击都没有」）。

**一次就能定案的两件事**（下次包一起做）：
- 前端在 `onBarDrag` 的 `.began/.changed/.ended/.cancelled` 各加一行 `NSLog`（一行调试，不是产品改动）；
- 我加一条诊断用例：拖完立刻轻点白条，看还能不能展开（能展开 = 手势状态没坏 = 更像驱动问题）。


## run 47476780654 · commit `81fc0af`（基线 56b2c48）· **Debug** · 14 通过 / 4 失败（18 条）

基线说明：前端最新是 `56b2c48`，比 IOS移植 给的 `9b6dcba` 多两个提交（`drag` 四行状态日志、`passthrough` 改用
触摸回调计数、标识符收进一张静态表）。这轮跑的是 `56b2c48`。

**上一轮的 P0 全部转绿**：按钮响应（collapse 收起、齿轮开面板）、面板入口与尺寸（330.3×357.7 精确）、
展开 7 钮 / 竖排 / 顶部横排 / 长按菜单 / 透传 / 按下反馈全 PASS，**Debug 构建整套跑完没有崩**。

**唯一剩下的失败是拖动（3 条用例同一个根因）**，这次定位到根因了。

### 拖动：手势是对的，白条被自己的 layout 拽回去了

前端这一版加的日志把整条链打出来了（`artifacts/app.log`）：

```
[ZControl] drag began p=(869.0,201.3)
[ZControl] drag changed p=(866.0,201.3) d=(-3.0,0.0)
… 一路到 …
[ZControl] drag changed p=(724.3,201.3) d=(-144.7,0.0)
[ZControl] drag ended p=(105.0,201.3)
```

手势完整跟到了 x=105 并松手 —— 不是 XCUITest 的问题，也不是命中问题。白条不动的真正原因在代码里：

```swift
case .changed:
    bar.frame = target          // 先设到手指位置
    barHit.frame = target
    layoutExpanded()            // 紧接着这一句
```

而 `layoutExpanded()` 在**收起态**分支第一件事就是 `layoutBar()`：

```swift
guard expanded else {
    for stack in [sideRow, leftColumn, rightColumn] { stack.isHidden = true }
    layoutBar()                 // ← 用 placement 重新算回贴边位置，覆盖掉刚才的 frame
    return
}
```

每个 `.changed` 都是「设到手指位置 → 立刻被 layoutBar() 拉回右边缘」，松手时再按被拽回的
`bar.frame.midX`（866）算吸附边，当然还是右边。这就是「拖不动」，也解释了为什么拖到 105 松手后白条仍在 866。

**修法（一行级）**：拖动过程中不要调 `layoutExpanded()`（或让它跳过 `layoutBar()`），松手后再按实际 frame 吸附。

### 一处测试自身的抖动

`test_each_button_changes_state` 第一次点击落在控制层还没就绪的那一帧上，没展开就断言了。
已给 `expand()` 加三次重试，下轮验证。

## run 47478673825 · commit `3bed1b6`（基线 56b2c48）· **Debug** · 15 通过 / 3 失败（18 条）

干净版：`expand()` 加了重试后，`test_each_button_changes_state` 转绿。**只剩 3 条拖动失败，同一根因**
（`.changed` 里 `layoutExpanded()` → 收起态分支 → `layoutBar()` 把 frame 拉回贴边），详见上一节。
其余全 PASS：按钮响应、面板入口与 330.3×357.7、竖排、顶部横排、长按菜单、按下反馈、透传、三态抓图、probe。

## run 47482802979 · commit `e8cf74d`（基线 d75dfb3）· **Debug** · **18 通过 / 0 失败**

**全绿。** 基线 `d75dfb3` = `aa340ed`（按钮间距按屏高反推、面板与钮列并存）+ 拖动修复
（`layoutExpanded()` 换成 `layoutClusterOnly()`，吸附用白条真实位置）。

- 拖动三条全绿：跨屏拖、离边缘 19pt 起拖、左边缘拖回中央；日志里 `drag began/changed/ended` 一路到 105 并吸附。
- 上一轮红的全部转绿；`test_bar_drag_element_api` 改名为 `test_bar_drag_from_left_edge`（原写法的起点在屏幕外，
  `XCUIElement.press` 事件进不了 App，是测试写法问题，不是产品问题）。
- 三方对比同步复测：7 个按钮 52×52 且大小差 0、pitch 55.67、面板 330.3×357.7 且与钮列并存，
  详见 reports/SIMVERIFY-COMPARE.md。

### 拖动证据（run 47482802979，d75dfb3）

三次拖动的开始/结束（`app.log`）：

```
05:23:28.458 drag began  p=(869.0,201.3) → 05:23:32.630 drag ended p=(105.0,201.3)   # 跨屏拖
05:23:46.938 drag began  p=(855.0,201.3) → 05:23:50.464 drag ended p=(105.0,201.3)   # 离边 19pt 起拖
05:24:04.085 drag began  p=(  6.0,201.3) → 05:24:06.430 drag ended p=(437.0,201.3)   # 左边缘拖回中央
```

第一组共 178 条 `drag changed`，抽样：

```
866.0 → 733.0 → 572.3 → 405.7 → 248.0 → 122.0 → 105.0   (d 累积 −3.0 … −764.0)
```

松手后白条吸附到**左边缘**：截图里白条的亮色像素 `x=2.0…7.7`（拖动前是 `866.0…871.7`），
元素 frame 位移 ≥150pt 断言通过。`[ZControl] expanded ready buttons=7` 日志也确认有了。
（拖动途中的那张 `bar-mid-drag` 截图抓到的是拖动前的帧，时间点不准，别拿它当证据；以松手后的状态 + 元素 frame 为准。）

## run 47491879018 · commit `412071a`（基线 81b2a92）· **Debug** · 17 通过 / 4 失败（21 条）

双列版首跑。**通过的**：双列（左 3 右 4、两簇中心距 **99.7**、右列更贴边）、拖动三条、面板 330.3×357.7、
按下反馈（52.0 → 47.7，0.92×）、点按钮不漏、点空白透传、长按菜单出现、7 钮都有 label、probe、自检入口。

**失败的 4 条（3 个产品问题 + 1 个我的序号 bug）**：

1. **贴上/下展开是两行（3+4），不是单行横排**：`test_docked_edges_layout` 与 `test_top_edge_horizontal_row`
   实测 midY `[203.7×3, 104×4]`（差 99.7）——`twoColumnFrames` 对四条边都用了双列，上下边没有改成一行七钮。
2. **修改器打开是空白页**：截图里只有标题「Modifier」和关闭按钮 ×，卡片正文全空，也没有空态文案
   （`GameModifier.swift` 里那句 "Open the game menu while playing…" 没显示出来）。
3. **长按菜单点外面不关**：`test_menu_tap_outside_closes` 实测点菜单外之后 `probe.menu` 仍是 true
   （`hitTest` 只处理了面板的 outside，没有处理菜单）。
4. `test_capture_states` 红是我自己的 bug：双列后 `zcontrol.button.5` 已经不是齿轮（是 fast-forward），
   已改成按 label「Control menu」找。

**两项没法验（缺钩子，不算通过）**：
- **攻略浮窗持续性**：自检模式里没有攻略文档，`zguide.capsule` 不会出现，开不了「打开 → 收起 → 再展开」；
  需要 `-ZGuideSelfTest <图片>` 之类的钩子 + probe 里给 `guide` 的内容状态（图片对象非空 / 尺寸 / 是否白屏）。
- **触感「点一次调一次」**：没有可注入的 haptic mock，探针里也没有计数；需要 probe 加 `haptics` 计数。

## 已定决议（IOS移植 2026-12-05 确认）

1. **blur 14 = 规格描述值，P3 接受**：UIKit 的 `UIBlurEffect` 没有半径 API，实现用 `.systemUltraThinMaterialLight`
   近似即可。报告里按这句写，不再追问 14 这个数。
2. **材质 B 拆成两个对象断言，互不冲突**：
   - 面板/菜单卡片 = `lightPanelTint` white **α0.30**（材质 B 的「白 30%」指这里）；
   - 白条 = `barTint` white **0.38 / α0.55**，闲置 `barIdleOpacity` **0.20**（ZS 取样，另一套参数）。
3. **逐帧吸附**：等前端在 `stepSnap()` 加一行位置日志后，改为逐帧断言 14 步（当前只能核表 + 端点）。

## 下一轮要做

前端两处改完出新 commit 后，跑同一套（当前 27 条）+ 逐帧吸附断言：长按菜单字色回 ink、白条闲置触发点（启动即淡出）。

## 冻结前最后一跑：run 47616361480 · baseline `45c3227` · 34 条 32 通过 / 2 失败

这两条是用户投诉后新加的判据，**第一次跑就抓到了问题**：

1. **`test_bar_drag_follow_error_stepwise` ❌ 跟手误差最大 41pt**
   悬浮形态逐段拖 45pt，六段的白条位移误差：`[0, 10, 41, 41, 41, 41]`。
   读法：前两段白条基本跟上了（误差 0 / 10pt），**从第三段起白条不再跟随手指**（手指继续走 45pt，白条几乎不动），
   这正是用户说的"拖动不跟手、一卡一卡"。判定阈值是每段 ≤12pt。
2. **`test_bar_expand_first_frame_latency` ❌ 点击后 1.5s 内 `expanded` 没变 true**
   需要排查是"点击没生效"还是"probe 没更新"（下一步：点击后先等按钮列出现再读 probe，或直接量按钮列首帧像素）。

注：OME 线已按用户要求冻结在 `45c3227`（包已出、已核、已进同步盘），本周不再跑模拟器验收；
下周恢复后先用这两条判据复验。

## 体感判据的首轮基线：run 47635134263 · baseline `45c3227` · 37 条 32 通过 / 5 失败

三条新判据已写进套件（`test_perf_drag_frame_intervals` / `test_perf_sheet_first_frame` / `test_perf_pdf_scroll`），
但 `45c3227` 上**拿不到帧间隔数字**，原因都是缺 App 侧钩子（不是测试写不出来）：

| 判据 | 结果 | 缺什么 |
| --- | --- | --- |
| 拖动 3 秒帧间隔 max ≤33ms / 1% low ≤20ms | ❌ 无数据 | `-ZPerfTrace 1`：CADisplayLink 统计窗口内的 max / 1% low，写进 probe 的 `frameMaxMs` / `frameP1LowMs` |
| 修改器首帧 ≤120ms | ❌ 无精确值（XCUI 粗测 **1704ms**，含查询与动画噪声，不可用） | 卡片首次 layout 时把「tap→首帧」ms 写进 probe 的 `sheetFirstFrameMs` |
| PDF 滚动 3 秒帧间隔 + 缩放/阅读位置记忆 | ❌ 打不开文档 | `-ZGuideSelfTest` 支持**内置样例**（如 `-ZGuideSelfTest sample.pdf` 读 bundle 资源）；simulator 的 Documents 我写不进去 |

另外两条**已有**的体感判据在 `45c3227` 上是红的，也一并记下：
- `test_bar_drag_follow_error_stepwise`：误差 `[0, 10, 41, 41, 41, 41]` —— 前两段跟手，第三段起白条不再跟手指（判据 ≤12pt/段）。
- `test_bar_expand_first_frame_latency`：点击后 1.5s 内 `expanded` 没变 true，需要先确认是"点击没生效"还是"probe 没更新"。

## 体感判据首轮真数：run 47637574814 · baseline `7a03aa4` · 37 条 33 通过 / 4 失败

App 这版把日志补齐了（`sheet first frame ms=` / `sheet present ms=… cached=` / `drag frames max=… p99=…` /
`followMaxError=`），三项终于有数字。**`45c3227` 那版没有这些日志，所以基线只能是"无数据"。**

| 判据 | 阈值 | `7a03aa4` 实测 | 判定 |
| --- | --- | --- | --- |
| 卡片首帧（点修改器） | ≤120ms | 采样 **487.8 / 382.7 / 318.9 / 231.7 / 230.4 / 70.5** ms（`cached=yes` 全部）；手柄卡 229.4 / 52.3 ms | ❌ 最差 487.8ms |
| 拖动帧间隔（连续 3s） | max ≤33ms、p99 ≤17ms | **max 16.7ms / p99 16.7ms**（count 249、209 两次） | ✅ |
| 会话内**第一次**拖动 | 同上 | max **36.9 / 56.2 / 64.3 / 64.8 / 69.1 / 77.6 / 77.9** ms | ❌ 首拖掉帧（疑似预热） |
| `followMaxError` | ≤1pt | **5.07 / 9.33 / 9.67 / 56.00** pt | ❌ 最好也只到 5.07pt |
| PDF 滚动 | max ≤33ms、p99 ≤17ms | **无数据**：`-ZGuideSelfTest` 只收文件路径，simulator 容器我写不进去 | ❌ 缺内置样例 |

另外两条：
- `test_bar_expand_first_frame_latency`：点白条到 `probe.expanded=true` 用了 **988ms**（>250ms）。可能是 probe 更新滞后，也可能是展开真的慢，待查。
- `test_bar_drag_follow_error_stepwise`：逐段误差 `[0, 10, 41, 41, 41, 41]`（沿用上一轮）。

## run 47640671385 · baseline `0f80e96` · 38 条 32 通过 / 6 失败

**鼠标单击（本轮主项）✅**
```
11:19:40.059 [ZControl] mouse click -> engine xy=(799,300) dt=67ms travel=0.0 tap=1
11:19:40.060 [ZControl] mouse up dt=67ms travel=0.0pt tap=1
```
轻点 travel = **0.0pt < 2pt**、tap=1、引擎收到坐标 → 识别器竞争那套问题在本版不复现。

**玻璃卡缓存 ✅**：整份 app.log 里 `glass asset rendered` 只出现 **1 次**（`key=dark-10-3.0`），之后全部走缓存。

**顺带量到的三项（都还没达标，供前端参考）**
- `sheet first frame ms` = **311.4 / 311.4 / 311.4**（三次相同，可能没按次重置）——比 `7a03aa4` 的 488ms 有改善，但离 120ms 还远。
- 帧间隔：`frameMaxMs/frameP1LowMs` 只在带 **`-ZPerfTrace 1`** 时才统计，我的用例没带 → NODATA；下轮补上。
- **`frameP1LowMs` 取错了分位**：代码是 `index = Int(count * 0.01)` 取升序第 1% —— 那是**最快**的帧；"1% low" 要取 **99% 分位**（`Int(count * 0.99)`），否则永远偏乐观。
- PDF：`[ZGuide] selftest open …/EushullyHub.app/sample.pdf` 说明**文件找到了也开了**，但 `zguide.capsule` 始终不在 AX 里 → 攻略窗口没进无障碍树/没显示，需要前端看。
- **新回归**：`test_tap_outside_passes_through_game` 点击空白 `passthrough 0 → 0`（之前是 +1），鼠标面/遮罩可能吃掉了外部点击，要查。

## 三个钩子的首轮真数：run 47643868106 · baseline `0f80e96` · 38 条 32 通过 / 6 失败

带 `-ZPerfTrace 1` 跑，probe 的 `frameMaxMs/frameP1LowMs/sheetFirstFrameMs` 有值了。

| 项 | 目标 | `0f80e96` 实测 | `7a03aa4` 对比 | 判定 |
| --- | --- | --- | --- | --- |
| 拖动帧间隔 · 首次 | max ≤33ms | **max 85.8ms**，p1low 15.6ms | 首拖 37–78ms（无 probe 数） | ❌ max 超 |
| 拖动帧间隔 · 连续 3s | max ≤33ms | **max 99.1ms**，p1low 16.7ms | 无数据 | ❌ max 超（p1low 达标） |
| 单次拖动（App 自身 `drag frames`） | ≤33ms | 75.7 / 44.1 / 33.3 / **16.7** ms | — | 混合：多数 16.7，偶发 44–76 |
| `followMaxError` | ≤1pt | **最差 28.67pt**（另有 26 / 22.67 / 14.33 / 9.33 / 0.00） | 5.07–56pt | ❌ 有改善到 0，但仍有 28.67 |
| `drag tick` target vs view | 完全同步 | 1766 条 tick，多数 **lag=0.00**，最差 **28.67pt** | 第三段起完全不跟（45pt） | ⚠️ 大幅改善，未完全消除 |
| `sheetFirstFrameMs` | ≤120ms | **383.1ms**（三次采样完全相同 → 疑似未按次重置） | 231–488ms | ❌ |
| PDF 滚动 max/p1low | ≤33/≤17ms | **NODATA**：`[ZGuide] selftest open …/sample.pdf` 有，但 `zguide.capsule` 始终不在 AX | 无数据 | ❌ 打不开/不可见 |

另：`test_tap_outside_passes_through_game` 仍是 `passthrough 0 → 0`（点空白没透传），这是新回归，需要前端查遮罩/鼠标面。

## 流程更正（2026-12-06，IOS移植 定）

**没有人指定「冻结点 commit」之前，不启动任何模拟器 run。**
- 主 Bot 跟前端确认「本轮全部改完」后会给一个 commit + 一句「这是冻结点」，只有那时才跑；
- 一次跑全量（三组判据一起），不为单项单独起 run；
- 跑之前先核对 `headSha` == 冻结点，不一致就不跑；
- 中间 commit 上的数字一律作废（`0f80e96`、`45c3227`、`2864cbe` 等几轮都属于中间态）。

已按此取消/冻结在跑的 run：本轮无在跑任务，未提交任何中间结果。
`frameP1LowMs` 的分位错误（取成升序 1% = 最快帧，应为 99% 分位）已转前端，下次用新版按 99% 分位核对。

## run 47664024995 · baseline `8b7f3fd`（测试分支 `1974156`）· **Debug** · 38 条 32 通过 / 6 失败

- 机型 iPhone 17 / iOS 26.2 模拟器（`AF1084DD-B9A3-4B27-9DA0-D24495E71629`，横屏 874×402 pt）；14:58:33→15:24:27 UTC，**25m54s**；无崩溃（app.log 无 `unexpected termination` / crash 行）；App 是 **Debug**（断言生效）。
- artifact：`ui-verify-1974156`（本机 `D:\Open-work\bots\simverify\runs\47664024995`）。

**体感三项**
- 连续拖动 3s：`frameMaxMs` **69.60ms**、`frameP1LowMs` **36.00ms**（99% 分位，n=240）→ 超 33/17。**这是本项第一次有真实 99% 分位**（旧表的 p1low 是升序 1%，作废）。同一窗口的拖动专用时钟：6 次拖拽 `drag frames max=16.7ms p99=16.7ms`（60fps 满帧），说明大值来自非拖动帧（含 XCUITest 反复读 probe/AX 快照）。
- 跟手：首拖（120pt）`followMaxError=14.33pt`；逐段 [0,16,45,45,45,45] 的 45pt 是**撞左钳制**（白条停在 x=2.00，874−52−2=820 同一条规则），自由段 0.00pt、撞边那步 18.67pt。
- 修改器首帧：真实一次 **229.3ms**（Debug）；后两次读数与第一次逐个数字相同（同一启动只有 1 条 `sheet present ms=`）→ 陈旧读数，测试已改为「关闭未生效/未刷新就红」。

**攻略 PDF**
- `[ZGuide] open kind=pdf … pageCount=2`、`pdf renderer=ZPDFScrollView pages=2`、`pdfScroll … zoom=1.00 hScroll=no`。
- `capsule exists=no … step=window` 有；`exists=yes step=collapse` **无数据**：测试新增的 `probe guide.kind == "pdf"` 断言在收起前就红了（自检态 probe.guide 恒为 null，见下），没走到点 `guide-collapse`。已删该断言并补胶囊 52×52 断言。

**鼠标与透传**
- `click btn=1 xy=(400,300) releaseAfterTick=4` ×2（右键按钮），`release at tick` **0 条**：自检态没有引擎 tick，`eushully_ios_tick` 不被调用，pending up 永远挂着 → 成对判据在本环境无法观测（真实游戏有 tick）。
- `mouse hold cancel pending up=` 0 条：现有用例没有「先轻点再按住」的驱动。
- `[input] route … pressed=` 0 条：本仓库 C 源里没有这条日志（grep 0），它在引擎库侧，simverify 里没有。
- `passthrough`：菜单外点击 0 → 1；`test_tap_outside_passes_through_game` PASS，上一轮 0→0 的污染消失（setUp 清 `zcontrol.mouse.zcontrol-selftest` 生效，41 次启动全部 `restore=off selftest=yes stored=off`）。

**红项归属**
| 用例 | 归属 | 证据 |
| --- | --- | --- |
| `test_bar_drag_follow_error_stepwise` 45pt | **测试写法**（把撞边当误差） | app.log 白条 x=2.00 后不再跟手；已改成撞边即停、只量自由段 |
| `test_floating_row_has_eight_cells` | **测试判据过期** | 产品 `ZControlMetrics.swift:352-360` 顺序为 exit/session/fast-forward/right-click/settings/gamepad/modifier（8e7aaa5 起与双列同表），期望里还写着 aa38f41 的 “Running figure” |
| `test_perf_pdf_scroll` | **我的测试写法错** | 自检态攻略由 `ZSelfTestViewController` 持有（ZSelfTest.swift:56），probe 的 guide 是 overlay 的（ZControl.swift:1110）→ 恒 null；日志证明 PDF 已开 |
| `test_perf_sheet_first_frame` | **测试驱动**（关闭没生效→陈旧读数） | 同一 pid 只 1 条 `sheet present ms`；三次样本同值 |
| `test_perf_drag_frame_intervals` 69.6/36.0 | **产品体感（Debug），待裁决** | 全局帧采样超 33/17；拖动专用时钟 16.7ms |
| `test_bar_expand_first_frame_latency` 593ms | **产品体感（Debug），待裁决** | 三次 593/558/453ms，均 >250ms |

## run 47676566460 · baseline `8b7f3fd`（测试 `b39b148`）· **Release** · 5 条 1 通过 / 4 失败

P3 复跑：只跑 5 条体感/攻略用例，配置 **Release**（用户装的是 Release），带超时参数 120/180。
17:01:31→17:16:10 UTC，**14m39s**；没有 launch 超时（首个 launch 正常）；无崩溃、无 jetsam
（`launch-evidence.txt` 里 `no EushullyHub process` 是测试结束 App 被正常收掉的形态，不是被杀）。

**有效数（Release）**

| 项 | 数 | 原句 |
| --- | --- | --- |
| 拖动专用时钟 | max 16.7ms / p99 16.7ms（每次拖拽 15–17 帧） | `[ZControl] drag frames max=16.7ms p99=16.7ms count=16` |
| 参考：整窗口 probe | max 58.17ms / p1low 46.18ms（99% 分位，n=240） | `[ZControl] perf frames max=58.2ms p1low=46.2ms n=240` |
| 跟手（free 拖拽） | p50 9.33 / p95 28.33 / max 28.33pt（n=18） | `[ZControl] drag ended … followMaxError=9.33pt` 等 |
| 逐段净位移（sanity） | 45/45/45/29→钳 x=2.0，自由段误差 0 | `DRAG-FOLLOW worst=0pt errors=[0, 0, 0] clamped=Optional(2.0)` |
| 修改器首帧 | 204.5ms（唯一真实样本） | `[ZControl] sheet first frame ms=204.5 title=Modifier` |
| 展开首帧 | 417 / 381 / 671ms（worst 671） | `EXPAND-LATENCY attempt 0: 417ms` … |
| PDF 打开/渲染 | kind=pdf pageCount=2、renderer pages=2、zoom=1.00 hScroll=no | `[ZGuide] open kind=pdf … pageCount=2`、`[ZGuide] pdfScroll … hScroll=no` |
| 悬浮图标钳制 | 52×52、左钳 x=2.00 | `drag ended … view={{2, 314.7}, {52, 52}}` |

**缺钩子（NODATA，不判产品）**
- PDF 滚动帧统计：`refreshFrameStats()` 只在白条拖动结束发布（`ZControl.swift:1776`），PDF 滚动期间 probe 恒 0；
  证据：PDF 那个 pid（38272）整段没有 `[ZControl] perf frames`，测试因此在 `ZControlUITests.swift:1298` 红。
- PDF 回同页：`probe.guide` 自检态恒 null，拿不到浮窗 frame / ratio / 页码。

**NODATA（测试侧，已修）**
- 胶囊 52×52 与左右钳制：用例在帧断言处先红，没走到胶囊段（`c34d73a` 已把胶囊挪到帧断言之前）。
- 修改器第 2/3 次真实样本：关闭按钮 label 是 `Close`，旧用例按 `"×"` 找 → 面板没关，三次同值（`c34d73a` 已改）。

**红项归属**：展开首帧＝产品；修改器首帧 204.5ms＝产品（读数陈旧是测试写法，已修）；
PDF 帧＝缺钩子；拖动 probe 口径已改判（看拖动专用时钟，16.7/16.7 通过）。

## 口径修订 · 2026-12-07（跟手 A 方案 + 首拖单列）

依据：控制层前端用 `0f80e96` 同源逐帧日志证明 `lag ≡ 两次落位之间手指位移`（Pearson(lag, Δtarget)=**1.000**、lag≥2×Δtarget 的帧 **0.0%**、69% 帧 lag=0、松手 19 次里 17 次 |手指−白条中心| ≤0.18pt）。结论：`followMaxError` 是**输入采样间隔**的度量，不是渲染滞后。

1 **跟手判据改成两条**，替换原 `followMaxError ≤1pt`：
   a 落位精度：每次 `.changed` 后，白条中心与最新样本的距离 **≤0.5pt**（产品能负责的部分）；
   b 样本间隔折算：lag ≤ **1.5×(速度×16.7ms)**，超出才判红；
   撞边（悬浮图标被 2pt 钉在物理边）与松手吸附单列，不计入。
   两条都需要逐帧日志（`drag tick … lag=` 与 `.changed` 到达间隔），当前日志只有每次拖拽峰值 → **NODATA，不得拿 lag 反推样本间隔**。
2 `followMaxError` 峰值降为**参考记录**：`check_follow_error.py` 现输出 `VERDICT REFERENCE-ONLY`（free/clamped 分布照记）。
3 **拖动流畅度拆「首拖 / 后续拖」**（同一 run 内）：
   - 首拖：Release **99.3 / 99.3ms**（count=87，超 33ms，已派前端查根因）；Debug 88.0 / 88.0ms（count=88）。
   - 后续拖：Release 与 Debug 均 **16.7 / 16.7ms**（每次 15–17 帧）✅。
   - `PERF-DRAG-FIRST`（probe 整窗口）Release 58.17ms / Debug 62.46ms，只作参考。
4 每个 run 的报告必须单列**样本间隔分布**（p50/p95/max ms + 帧数 + lag÷(速度×16.7ms) 分布）；没日志写 NODATA。

## 口径修订 · 2026-12-07（展开首帧改读产品侧字段；时间来源规则）

依据：控制层前端 `1f6df84` 实测——`抬起 → expanded ready` 三次是 **3 / 2 / 3ms**；`按下 → ready` 的 60–71ms 里 **58–65ms 是 XCUITest 合成触摸自己的按压时长**；671ms 那次 **270ms 花在 `Check for interrupting elements`**，App 没参与；展开动画 166.6ms 非阻塞，probe 在动画开始前已写。

1 **展开首帧判据改类型**：读产品侧 probe 的
   `expandMs`（App 侧 tap → expanded 发布，目标 **≤50ms**）与
   `expandAnimMs`（展开动画时长，目标 **≤250ms**）。
   旧记录里的 417 / 381 / 671ms（Release）与 593 / 558 / 453ms（Debug）**作废**：那是 XCUITest 外层量法，含定位、打断检查、合成事件、idle 等待与每次 10ms 的 AX 快照，不能当产品红。
   用例 `test_bar_expand_first_frame_latency` 已改为读这两个字段；字段不存在时报「缺钩子（需 `1f6df84` 及之后的产品提交）」。
2 **时间数来源规则（强制）**：报告里每个时间数必须标
   - **App 侧**：产品写进 probe 的字段（`expandMs`、`expandAnimMs`、`sheetFirstFrameMs`）或 App 自己打的日志（`drag frames`、`sheet first frame ms`）→ 可作判据；
   - **XCUITest 外层**：「tap → 读到某状态」这类外部量法 → 含上述开销 → **不可作判据**，只当趋势。
3 `sheetFirstFrameMs` 属 App 侧，可信；Release 204.5ms 仍是**有效**的未达标数。
4 下一批冻结点（含 `1f6df84`）全量时，展开按新字段判；本节之前的旧展开数只留档，不作结论。

## 口径修订 · 2026-12-07（sheet 三分 + 布局次数判据）

依据：前端对 pid 39028 的分段，加上本轮对原始日志的复核。

1 **sheet 的时间三分**（报告必报，不许再混成一个「首帧」）：
   - `present`：`[ZControl] sheet present ms=0.1 cached=yes`（构造/缓存，0.1ms）
   - 首次 layout：第一条 `sheet host card=` 距 present = **31ms**（`17:12:57.589` → `.620`）
   - 内容稳定：`sheet first frame ms=**204.5**`
   首帧判据改为「首次 layout 距 present ≤120ms」→ 本轮**通过**；`sheetFirstFrameMs` 降为**内容稳定参考值**，204.5 不再当首帧红项。
2 **新增跳变判据（2026-12-07 二次修订）**：同一次 present 内**内容高序列必须只有一种值**。本轮 Release 的 `content-heights=347 / 347 / 327`（20pt 跳变），卡片尺寸始终 `856×364`；Debug 同样 347/347/327。**layout 条数只报不判**——同尺寸重复布局无害，拿条数判会把「同尺寸重排」误判成跳变。
3 **一处更正**：`384 → 364` 的卡片尺寸变化发生在**预热阶段**（`17:12:52.6`，`sheets prebuilt count=2` 前后），**不在 present 窗口内**；present 窗口里卡片一直是 364，真正跳的是内容高度。结论（卡片出现后跳一下 20pt）不变，但归因是「内容高 347→327」，不是「卡片高度二次协商」。
4 机器判据：`ios/UITests/check_sheet_layout.py`（已挂进 workflow → `sheet-layout-check.txt`），输出 present / 首次 layout / 内容稳定 / 内容高序列 / layout 条数；判据是「内容高只有一种值 且 首次 layout ≤120ms」，layout 条数只报。本轮 Release 与 Debug 均 **NO-GO**（内容高两种）。

## 历史值标注 · 2026-12-07（拖动专用时钟的 108.2ms）

- 值：`[ZControl] drag frames max=108.2ms count=203`（约 11:37 的 run，commit **`0f80e96`**），出自 `test_perf_drag_frame_intervals` 的 3 秒连续拖拽段。它量的是**拖动专用时钟**（拖拽期间自己的 CADisplayLink），**不是** probe 的整窗口 `frameMaxMs/frameP1LowMs`，两者不是一回事。
- 现行版本复核（run `47676566460`，产品 `8b7f3fd`，Release）：同一条用例的 6 次拖拽 **全部 16.7 / 16.7ms**（count 15 / 15 / 15 / 17 / 16 / 16，整条用例逐次都在日志里）；整轮 19 条拖动时钟里，唯一 >33ms 的是 `test_bar_drag_follow_error_stepwise` 开头那次 **1.6s 长按**（99.3 / 99.3ms，count 87）——那是长按弹菜单的手势，不是拖拽，已由 `ef8378f` 修（预热菜单磨砂）。
- 驱动形态差异要写清：`count=203` 那次是**单次长拖**（约 3.4s），本轮用例是 6 次短拖（count 15–17）；但本轮**没有任何一次拖拽**（含 3 秒连续段的每一段）超过 **19.7ms**。
- 结论：**108.2ms 是历史值（commit `0f80e96`），现行版本不再复现**；不得当作现行缺陷引用。

## run 47682022439 · baseline `a96a48d`（测试 `cde4dc8`）· Release · 5 条 2 通过 / 3 失败

17:55:13→18:11:27 UTC，**16m14s**；无 launch 超时、无崩溃/jetsam。

**三个关键结论**
1 **3c sheet 跳变：NO-GO**。内容高 `347 / 347 / 327` 与 `8b7f3fd` 完全相同；present 时卡片仍是 `856×364`（预热 384），`.large()` **没有改变 present 几何**。按回滚条件，建议回滚 `a96a48d`。
2 **1a 首拖：16.7 / 16.7ms（count=95）**，`8b7f3fd` 是 99.3 → `ef8378f`（菜单磨砂预热）有效；整轮无 `drag hitch` >33ms；`menu glass warm frame` 每进程恰好 **1 条（6/6）**。
3 **胶囊运行时 frame：52.0 × 52.0**（`x=11.169, y=215.010`）→ 52×52 达标；左右 2pt **NODATA**：这次合成拖拽没让胶囊移动（x 一直 11.169），属**驱动问题**，下轮改驱动后再判。

**逐条**
| 用例 | 结果 | 数（来源） | 判定 |
| --- | --- | --- | --- |
| `test_bar_drag_follow_error_stepwise` | PASS | 净位移 [0,0,0] + 钳制 x=2.0；首拖时钟 16.7（App） | ✅ 1a 通过 |
| `test_bar_expand_first_frame_latency` | PASS | `expandMs` 1.36 / 0.52 / 2.05ms、`expandAnimMs` 166.6（App probe） | ✅ |
| `test_perf_drag_frame_intervals` | FAIL | drag 时钟 16.7/16.7（App）；probe 41.56/25.10（参考） | 判据看时钟 → 1b 通过；红了是测试还在断言 probe（已改） |
| `test_perf_pdf_scroll` | FAIL | 胶囊 52×52（App AX）；PDF `kind=pdf pageCount=2`、`pages=2`、`hScroll=no`（App 日志） | 尺寸通过；左右钳制与回同页 NODATA |
| `test_perf_sheet_first_frame` | FAIL | 首次 layout 37ms、内容稳定 239.1 / 42.1 / 78.2（App 日志） | 3a 通过；3c 红（内容高两种）；旧断言 239>120 已降为参考 |

**红项归属**
- `test_perf_drag_frame_intervals`：**测试写法**（仍用 probe 整窗口判拖动，已删断言，改由 `check_drag_frames.py` 判）。
- `test_perf_sheet_first_frame`：**测试写法**（仍拿内容稳定 ≤120 当首帧判据，已降为参考）；真正的 3c 红是**产品**（跳变仍在）。
- `test_perf_pdf_scroll`：**测试驱动**（胶囊拖不动）+ **缺钩子**（回同页需要 `probe.guide` frame/ratio）。

**钩子/驱动待办**：胶囊拖拽驱动（下轮加 `isHittable` 与「确实动了」断言，已写进用例）；PDF 滚动帧统计与回同页仍缺产品侧钩子。

## 裁决记录 · 2026-12-07（`a96a48d` 回滚；胶囊驱动口径）

1 **`a96a48d` 回滚**：本轮 Release（run `47682022439`）内容高仍 `347 / 347 / 327`，present 时卡片仍 `856×364`（预热 384），`.large()` 未改变 present 几何 → 按事先写死的条件回滚，**下一批不再验它**，新冻结点从回滚后的提交起。
2 **胶囊左右 2pt 的口径**：本轮合成拖拽没让胶囊动（x 一直 11.169），判「驱动不可达（测试侧）」，**不写 NODATA、不当钳制错误**。用例已加 `isHittable` 前置断言与「两次拖拽后位移必须≠0」断言；仍不动就按「驱动不可达」上报。
3 **回同页**：等 `probe.guide` 补 `frame / ratio / pageIndex`（前端新一批），补上之前这条一直标**缺钩子**。
4 有效结论保留：首拖 16.7ms（`ef8378f` 有效）、胶囊 52×52、`expandMs` 1.36/0.52/2.05ms + `animMs` 166.6。

## run 47684866911 · baseline `1cb7c81`（测试 `a7082cb`）· Release · 定向诊断 · 2 条 1 通过 / 1 失败

**报告头部**：本 run 环境异常（launch **36.55s**，正常 18–20s；首次 layout **74.5ms**，上轮 31–37ms；`expandMs` **74.98 / 360.54ms**，上轮 1.36/0.52/2.05ms），**交互耗时类判据只作趋势，不给产品红**；几何类照常判。

**A 方案（`1cb7c81` 清预热残留帧）：NO-GO**
- 内容高序列 `347 / 347 / 327`（首个 present 4 次布局：347/347/327/327），present 时卡片仍 `856×364`，与回滚前逐字相同 → A 未修掉跳变，转 B（要界面评审过门）。
- 同一进程的第 2、3 次 present 都是单次布局、内容高 `327` —— 跳变只发生在**每个进程的第一次 present**。

**两条新日志（转场 vs 内容首排）**
| present | `willAppear dt` | `firstLayout dt` | gap |
|---|---|---|---|
| #1 | 42.7ms | 74.5ms | 31.8ms |
| #2 | 10.8ms | 71.6ms | 60.8ms |
| #3 | 8.1ms | 73.2ms | 65.1ms |

`willAppear` 小（8–43ms）→ 旧那 ~100ms 不在 UIKit 转场；差值落在 firstLayout 与 settle 之间，指向内容首排/稳态。

**展开复查**：`expandMs` 74.98 / 360.54ms、`expandAnimMs` 166.6ms；用例撞 120s 单条上限（`Test exceeded execution time allowance`）。**按环境异常处理，不判产品回归**；下次全量取干净样本。

**已入库的判据变更**
- 每 run 必报 `willAppear dt` / `firstLayout dt` / 两者差；缺＝缺钩子（第 3d 条）。
- 首帧判据改用 App 侧 `[ZPerf] sheet firstLayout dt=`（≤120ms）。
- 新增「环境异常判读规则」：launch >30s 或上述比例抬高 → 报告头部标注、耗时类只作趋势（本 run 就是归档实例）。

## run 47687487395 · baseline `10453ae`（测试 `7eb9739`）· Release · 定向诊断 · 1 条 PASS

环境正常（launch **14.87s**；`[ZPerf] sheet firstLayout` 17.1 / 93.1 / 43.2ms），本轮数与上轮异常 run 不可比，按正常样本读。

**A 路线（`viewWillAppear` 里强制解算）：NO-GO**
- 首次 present 内容高 `347 / 347 / 347 / 327 / 327`（5 次布局），**未变成单值 327**；卡片尺寸 `384 / 364 / 364 / 364 / 364`——第一次布局就是预热尺寸 384，说明那次解算仍在 402 容器里。
- 关键死因：`[ZPerf] sheet willAppear … bounds={{0, 0}, {874, 402}} forced=yes` —— **`viewWillAppear` 时 sheet 的 bounds 还是全屏 402，不是 381.8**，此时强制解算只能按 402 解，这条路原理上不通（与前端预设判据一致）。
- `forced=yes` **只出现一次**（第一次 present）；第 2、3 次是 `forced=no` ✓。
- 第 2、3 次 present 仍是**单次布局、单值 327**（新版没有影响这条路径）✓。
- 首次 layout 17.1ms（≤120 ✓）。

**结论**：A 的两个变体（warmUp 清帧、willAppear 强制解算）都不成立，**不再试 A**；按裁决转 **B**（`.custom` 常量高度，或预热按 present 高度做），动手前需界面评审过门。

## run 47689420101 · baseline `a2933e6`（测试 `0c7ad21`）· Release · 定向诊断 B · 1 条 PASS

环境正常（launch **19.57s**），数值可比。

**1 B 的几何目标达成：跳变修掉**
- 首次 present 的首条 `sheet host card` 就是 `{{9,9},{856,364}}`（**不再是 384**），内容高序列 `326.667 / 326.667` —— **单值、零台阶**。
- 第二次布局仍是 `364 / 326.667`，没有 347 出现。

**2 `want/got` 不一致，但根因是 `got` 的取法**
- `[ZPerf] sheet height want=381.8 got=402.0`（三次 present 都一样）。
- 但同一时刻卡片是 `364`、内容 `326.67`（正是 381.8 容器解出来的几何），而 `willAppear bounds={{0,0},{874,402}}`。也就是说 `got=402` 量的是**宿主/全屏容器**，不是「卡片可用高度」。**不能据此判常量漂移**；需要前端把 `got` 指到和 `want` 同一个矩形上，再判这一条。

**3 首次 layout 超目标：195.6ms > 120**
- `willAppear dt=56.6ms` → `firstLayout dt=195.6ms`（gap 139ms），`sheet first frame` 492.4ms。
- 对照：同一用例 `10453ae` 是 17.1ms、`a96a48d` 是 37ms、`8b7f3fd` 是 31ms。**B 把首帧成本抬上来了**（预热把解算搬到了可见路径），首帧判据未达标。

**4 第 2、3 次 present：NODATA（缺钩子）**
- 无 `sheet host` 日志（卡片没有重排，可视为无跳变但没有直接数）、无 `[ZPerf] firstLayout`（该钩子只打一次，未按次复位）→ 内容高与布局次数 NODATA；`settled` 89.5 / 106.7ms。

**结论**：B 用「预热容器按 sheet 高度摆」换掉了跳变（单值 326.67、首条 364），但**首帧从 17–37ms 抬到 195.6ms**，超过 120ms 判据；`want/got` 需重新定义后再判。是否接受「零跳变 + 首帧 195.6ms」由 OME总管 裁决（B 的 custom detent 路线仍需界面评审）。

## run 47692779115 · baseline `2ffd053`（测试 `aa5f126`）· Release · 全量 38 条 · **37 通过 / 1 失败**

19:39:27→20:07:51 UTC，**28m24s**；环境正常（launch 1.5–15.5s，首启 15.5s），无 launch 握手失败、无崩溃。

**修改器（本批重点）**
- **内容高单值 `326.667`**（每次 present 都是 2 次布局、同尺寸 `856×364`）→ **零跳变成立**。
  注意与「预期 347」不同：B 方案保留 381.8 容器，最终落在 327 这一档（预热与 present 几何一致），不是 347。
- 首次 present `firstLayout` **123.1ms**（在 195ms 已知取舍之内）；第 2、3 次 **107.9 / 46.6ms**；部分后续 present 无任何 layout（正面证据）。
- `willAppear / gap`：94.9/28.2、71.4/36.5、34.3/12.3。
- `want/got` 本版已改成 `sheet height want=… got=…`（本轮日志见 artifact）。

**拖动（有超时）**
- 3s 连续拖拽（`test_perf_drag_frame_intervals`）：拖动专用时钟 **23.3ms（首段）/ 16.7×4** → 达标；probe 365.72/152.03 仅参考。
- 但全量里另有 **>33ms** 的真实事件：
  - `test_bar_drag_follows_finger`：一次拖拽 **126.3ms 单帧**（count=238，p99 27.7）；
  - `test_bar_drag_from_left_edge`：长拖 **45.2ms**（count=135，p99 39.7）；
  - 长按弹菜单三次：**16.7 / 38.4 / 38.6ms**（两慢一快）。
  → **1a/1b 未全达标**；`ef8378f` 有效（多数降到 16.7）但仍有偶发。

**胶囊 5a/5b**
- 尺寸 **52.0 × 52.0**（x=11.169, y=215.010）✓。
- 拖动：`hittable=true`，但 app 坐标与元素坐标两次拖拽后位移都是 **0** → 报「驱动不可达」。`hittable=true` 让产品侧嫌疑上升，建议产品加一行 `capsuleDragged` 日志一次定死。

**PDF**
- `kind=pdf pageCount=2`、`renderer pages=2`、`zoom=1.00 hScroll=no`、`capsule exists=no→yes` → guide 检查 **GO**。
- 回同页仍**缺钩子**（`probe.guide` 自检态 null）。

**展开**：`expandMs` 1.81 / 2.85 / 0.81ms、`expandAnimMs` 166.6 → 通过。

**唯一红项**：`test_perf_pdf_scroll` 的 5b（驱动不可达），测试侧；其余 37 条全绿。

## run 47696317953 · baseline `742baa0`（测试 `114df7d`）· Release · 定向诊断 · 3 条 2 通过 / 1 失败

**1 胶囊：没有任何胶囊手势日志**
- 两次合成拖拽前后，`[ZGuide] capsule dragged / tapped / held` **一条都没有**（只有 `capsule exists=yes … step=collapse` 的创建行）。
- 这不是判读表里的「translation≈0」（那是「有 drag 行、位移 0」），也不是「hold 抢走」（那也是「先 hold state=5、无 drag」）——是**触摸根本没有到达胶囊**这一层。
- 说明：`isHittable=true` 只代表无障碍命中测试通过，不代表触摸被送到该按钮的手势识别器。下一步需要一层 hitTest 证据（在 `ZGuideView`/胶囊按钮的 `hitTest` 或 `touchesBegan` 打一行，或在测试里点击 `capsule.tap()` 看是否连 `tapped` 都不出现）。

**2 拖动：上轮的两个大值本轮没有复现**
- `test_bar_drag_follows_finger`：拖动时钟 **23.2 / 16.7ms（count=239）** —— 上轮 **126.3ms** 未复现，用例 PASS。
- `test_bar_drag_from_left_edge`：**36.1 / 36.1ms（count=95，即 1.6s 长按弹菜单那一下）** + **16.7 / 16.7ms（count=138，长拖）** —— 上轮 **45.2ms** 未复现，用例 PASS。
- `[ZControl] drag hitch dt=` **0 条**（该日志只打 >50ms，本轮没有）。
- `[ZControl] touch sample dt=`：275 个样本、14 个 >33ms；最大的 **308.1 / 161.6ms** 经核对是**手势边界**（`drag began 20:24:57.349` → 首个 `.changed` `20:24:57.661`），不是拖动中卡顿。

**结论**：胶囊卡在「触摸到不了按钮」，需要一层 hitTest 证据；拖动侧 126.3/45.2 本轮不可复现，长按弹菜单仍是 **36.1ms（>33）**，属已知偶发。

## 5b 胶囊左右钳制 · 定性更正（2026-12-07）

- 结论：**不是产品问题，是测试侧的坐标空间错误**。`test_perf_pdf_scroll` 内部 `app.launch()` 重启后没有重设方向，
  `app.frame` 回到竖屏空间（402×874），而界面是横屏 874×402，绝对坐标被整体转了 90°。
- 硬证据（run `47696317953`）：两次拖拽期间 app 只收到 4 个落点 `(12,348)`、`(161,37)`、`(5,341)`、`(182,16)`，
  胶囊占 `(11.17,215)–(63.17,267)`，没有一个落在里面；胶囊中心 `(37.17,241.01)` 按 `(402−y, x)` 旋转 =
  **`(161.0,37.2)`**，与日志 `(161,37)` 一字不差。
- 前端由此加的哨兵：`[ZGuide] capsule point inside=yes|no p=(x,y)`。下次 run 若出现 `inside=no p=(161.0,37.0)`，
  即说明驱动坐标又转回去了，判测试侧回归，不判产品。
- 测试侧已修：① 含 `app.launch()` 重启的用例（PDF、二级页 relaunch、钩子泄漏用例）launch 后重设 `landscapeLeft`；
  ② 新增 `appPoint(_:)`：`app.frame` 若是竖屏空间则按 `(W − y, x)` 旋转后再发触摸；③ 打印 `app.frame` 与 orientation。
- **5b 不记产品红**；下次全量重跑该项，期望 `capsuleDragged` 触发、胶囊真能移动到左右 2pt。

## run 47698788883 · baseline `078de4d`（测试 `16192e8`）· Release · 定向诊断 · 2 条 1 通过 / 1 失败

**1 长按弹菜单 36ms：不是菜单构建，是“按下那一刻”的两帧**
- 时间线（`test_bar_drag_from_left_edge`，pid 40025 的那次长按）：`drag began 20:47:08.985` → `drag hitch dt=38.1ms @20:47:08.989（+4ms）`、`dt=28.6ms @20:47:09.035（+50ms）` → `menu open 20:47:10.050（+1.065s）`，**menu open 前后没有任何 hitch**。
- 时钟：`drag frames max=38.1ms p99=38.1ms count=93`（长按段）与 `16.7/16.7 count=139`（长拖段）。
- 结论：`078de4d`（菜单行预建 + 高度缓存）没有压掉这 36–38ms，因为它不在菜单构建路径上；成本发生在**手指按下后的前两帧**（怀疑是白条栅格化/放大动画起手），`menu open` 那一刻是干净的。36ms 不是“菜单进场下限”，归因要改到 press-down 路径。

**2 胶囊 5b：仍未触发任何胶囊手势，但这次拿到了坐标空间的硬证据**
- `app.frame=(0,0,874,402)`、`orientation=3`（横屏）；`capsule=(11.169,215.010,52,52)`。
- 请求点 (37.17,241.01)（胶囊中心，app 坐标）时，app 收到的是 **(161,37)** —— 正好 `(H − y, x)`，H=402。也就是说 **XCUITest 的 `withOffset` 空间与 app 的坐标空间相差一次 90° 旋转**。
- `[ZGuide] capsule point inside=no` 为主（`p=(149.8,-177.8)` 等），偶有 `inside=yes p=(5.2,46.8)`（那是 hittability 探测）；`capsule dragged/tapped/held` 仍 **0 条**。
- 测试侧已改两处：① 胶囊拖拽改用**元素自身的归一化坐标**（不经 app 绝对坐标空间）；② `appPoint()` 换成逆变换 `(y, H − x)` 备用，并打印换算。等下一次跑验。

**结论**：菜单那条归因改为「按下瞬间两帧，不在菜单构建」，`078de4d` 对这 36ms 无效；胶囊仍缺一次带新驱动的复跑。

## 裁决记录 · 2026-12-07（5b 记为驱动待复验；菜单 36ms 归因更正）

1 **胶囊 5b**：不为它单开 run，记「**驱动待复验（NODATA）**」，随下次全量一起跑新驱动（`559a803`：元素归一化坐标 + 逆变换 `(y, H−x)` + 打印换算）。
   下次全量的判读条件（写死）：
   - `[ZGuide] capsule dragged` **必须出现**；
   - `[ZGuide] capsule point inside=**yes**`；
   - 拖拽后位移**非零**，拖到左右后距物理边各 **2pt**；
   - 若仍 `inside=no` 且落点仍是 `(161,37)` 这种形态 → 判「**驱动坐标空间仍未修正**」，**不判产品**。
2 **菜单 36–38ms 归因更正**：`38.1ms @按下+4ms`、`28.6ms @+50ms`，`menu open`（+1.065s）前后无 hitch → 成本在**按下后前两帧**，不是菜单构建。`078de4d`（行预建 + 高度缓存）记为「**未命中目标**」，改动留档无害；press-down 路径（`.began` 才开 `shouldRasterize`，与 `:1562` 注释自相矛盾）另派。

## run 47700707347 · baseline `6454099`（测试 `4e04300`）· Release · 定向诊断（按下那一帧）· 1 条 PASS

**1 分步计时**（两次按下各一行）
- 第 1 次（1.6s 长按）：`raster=0.23ms flatten=0.78ms grow=0.05ms **calls=1.05ms**`，`first tick gap=**3.9ms**`
- 第 2 次（长拖）：`raster=0.32ms flatten=0.91ms grow=0.09ms **calls=1.32ms**`，`first tick gap=**14.6ms**`

**2 卡在哪**
- 长按段 `drag frames max=33.9ms p99=33.9ms count=94`；`drag hitch dt=33.9ms @21:06:47.881（按下 +5ms）`；`menu open 21:06:48.941（+1.065s）`，menu open 前后没有 hitch。
- 长拖段 `16.7/16.7 count=138`。

**判读**（按前端的表）
- `calls ≈ 1ms` → **不在我们那三行赋值**（raster/flatten/grow 合计 1–1.3ms）；
- `first tick gap = 3.9ms`（健康） → 也**不是「tick 之前被阻塞」**；
- 33.9ms 落在按下 +5ms 的那一帧 → **成本在帧提交/合成**：`bar.effect = nil` 换平色后，effect 树变化的第一帧提交（含光栅化）要 34ms。
- 三条判据里 `flatten` 只有 0.78ms（<10ms 阈值），所以**不是「卸磨砂那一步本身」慢**，是它触发的**首次合成**慢。

**结论**：`6454099` 证明与代码行无关，属**提交/合成侧**。可以试「构建期预热一次卸磨砂+平色」（把首次合成挪到安静路径），预期首按 33.9 → 16.7；若预热后仍 33–34ms，按前端说的记「模拟器 blur 拆除固有成本」为已知下限，不再追。

## run 47702364783 · baseline `7d9e232`（测试 `235294c`）· Release · 定向诊断（press-path 预热）· 1 条 PASS

**1 预热帧**：`[ZControl] press path warm frame` **恰好 1 条**，21:24:06.711；顺序正确 —— `build chrome` 21:24:04.944 → `menu glass warm frame` 21:24:06.535 → **press path warm 21:24:06.711** → 第一次 `drag began` 21:24:08.534。

**2 长按段（判据 ≤33）**：`drag frames max=**35.7ms** p99=35.7 count=95` —— **未达标**（上一版 33.9，这一版 35.7，没有改善）；`drag hitch 35.7ms @21:24:08.537（按下 +3ms）`。

**3 hitch 明细**：`35.7ms @+3ms`（长按起手）、`53.5ms @21:24:15.422（长拖中途 +1.17s）`。

**4 长拖段**：`drag frames max=**53.5ms** p99=16.7 count=136` —— p99 仍是 16.7，但有一次 53.5ms 的单帧卡顿（上一版是 16.7/16.7 全绿）。

**5 按下分步（无新增成本）**：第 1 次 `raster=0.23 flatten=0.41 grow=0.05 calls=0.69ms`、`first tick gap=1.4ms`；第 2 次 `0.15/0.35/0.06 calls=0.56ms`、gap=16.0ms。

**结论**：预热帧按设计只出现一次且位置正确，但**长按起手仍是 35.7ms（>33）**，`calls` 仍 <1ms → 与代码行无关，属提交/合成侧。按裁决记「**模拟器上 blur 拆除的固有成本（真机远低）**」为已知下限，不再追。附带新发现：长拖中途出现一次 **53.5ms** 单帧（p99 未变），下一次全量留意是否复现。

## run 47704181171 · baseline `07d58f4`（测试 `f7a26c9`，最终冻结点 0.5.9）· Release · 全量 38 条 · **36 通过 / 2 失败**

**报告头部**：本 run **环境异常**（42 次 launch 最长 **33.8s** > 30s 阈值）→ 交互耗时类判据只作趋势；几何类（尺寸、内容高、frame）照常判。21:29:12→21:53:27 UTC，**24m15s**；无 launch 握手失败、无崩溃。

**长按菜单（本批唯一行为变化：菜单行预建 + 高度缓存）**
- 6 项齐全、点各项仍生效：`test_long_press_opens_menu` PASS。
- `drag hitch`（门槛 20ms）本 run 共 **11 条**：28.9 / 46.3 / 20.4 / 38.3 / 40.6 / 26.0 / 49.8 / 35.5 / 44.5 / 40.5 / 26.2 ms。
- 长按段（count≥90）时钟：**28.9 / 49.8 / 16.7 / 16.7 / 16.7 ms** —— 其中 **49.8ms > 40ms，按约定单独标出**；其余两档属已记的 34–36ms 档或以下。
- `openMenu` 不再重建行（代码侧 `menuRowsForm` 只随 form 变化重建）。

**长拖 53.5ms 单帧：复现**
- 上一版 53.5ms，本 run **46.3ms**（`drag frames max=46.3 p99=20.4 count=136`，21:38:40.725），同段其余拖拽 16.7。**独立于预热**，建议另派。

**胶囊 5b：驱动坐标空间仍未修正（不判产品）**
- `capsule dragged` **0 条**、`tapped` 0、`hold` 0；`point inside=no` **32 次** / `inside=yes` 2 次（后者是 hittability 探测）；两次拖拽后 x 仍 11.169。
- 按写死的判据：仍 `inside=no`、落点仍 `(149.8,-177.8)` 这类形态 → **判「驱动坐标空间仍未修正」**，不判产品。

**修改器**
- 内容高**单值**：每次 present 都是 `326.667`（个别 327.0，1pt 内量化噪声）→ 3c 通过。
- 首次 present `firstLayout` **88.9ms**（已知取舍 ≤200 内）；第 2 次 81.4ms；**第 3 次 245.2ms（>120）** —— 环境异常下的一次，待干净复跑确认。

**其他**
- 首拖：worst 49.8ms（长按段，环境异常）；连续拖 16.7 × 多段。
- 展开：**`test_bar_expand_first_frame_latency` 红** —— 「第 1 次点击后 1s 内 expanded 没变 true」，未到读 `expandMs` 的点；需干净复跑判是驱动落点还是产品。
- PDF：`kind=pdf pageCount=2`、`pages=2`、`hScroll=no`、胶囊 `exists=no→yes` → guide 检查 **GO**；回同页仍缺钩子。

## run 47716215285 · baseline `a0ef669`（0.5.10）· Release · 39 条 **38 通过 / 1 失败**

**环境**：首启 launch **61.9s**（>30s → 按规则标环境异常），其余正常；无崩溃、无编译失败。
23:26:23→23:53:37 UTC，**27m14s**。

**8 按钮（用户 2026-12-07 定稿）**
- `[ZControl] sideButtons count=8`，sidebar 与 floating 两种形态的**末位都是 `zcontrol.button.guide`**；
- 四种形态（贴左/贴右/贴上下/悬浮）的用例全 PASS；悬浮行 9 格（把手 + 8 钮）、label 唯一、顺序以 `Guide` 结尾（`test_floating_row_has_nine_cells` PASS）。

**攻略入口**：本轮**没有被点击**（`[ZControl] guide entry tapped` 0 条）→ 这条判据缺驱动，不能判过。
已补 `test_guide_button_opens_guide`（`f9c10d7`）：点 `zcontrol.button.guide`，要求出现攻略浮窗（`guide-collapse`）或选文件浮层（Cancel/Done/Recent），占位即红。

**浅面板对比度（真截图像素，1×1 裁剪采样；不是 tint 估算）**
| 场景 | 场景亮度 | 面板底 | 文字亮度 | 行底亮度 | 面板文字对比 | 行内对比 |
|---|---|---|---|---|---|---|
| 默认 mock 0.32 | 0.084 | (0.686) lum 0.429 | 0.010 | 0.434 | **8.02:1** | 8.10:1 |
| 暗场 0.12 | 0.014 | (0.600) lum 0.319 | 0.010 | 0.323 | **6.17:1** | 6.24:1 |
- 暗场 6.17:1 ≥ 3:1 → **通过**；`lightPanelTint` 保持 α0.30 不需要调。

**回归**
- 修改器：内容高单值（checker 只因 `[ZPerf] firstLayout` 钩子频率报 NODATA，不计红）。
- 攻略 PDF：`hScroll=no`、guide 检查 **GO**。
- 展开：用例 PASS（`expandMs` 日志 640 条在位）。
- 拖动：worst 首拖 45.6ms / 后续 33.3ms（长按与长拖段，环境异常下只作趋势）。
- 胶囊 5b：仍驱动不可达（两次拖拽位移 0、无 capsule 手势日志）→ 唯一红，测试侧。

**结论**：0.5.10 的功能面（8 按钮 / 浅面板 / 暗场对比度）全部达标；差一条「攻略入口被点击并打开浮窗」的驱动，已在 `f9c10d7` 补上，需要下一次 run 补这条证据。

## run 47719466107 · baseline `532579d`（0.5.11）· Release · 41 条 **39 通过 / 2 失败**

**环境**：47 次 launch 最长 **31.2s**（略超 30s，标环境略异常）；23:59→00:26 UTC，**26m58s**；无崩溃、无编译失败。

**四块新判据：三条没验到、一条红，全部是驱动侧（不是产品）**
1 **鼠标语义：NODATA**。整轮日志 `mouse down at=` / `mouse click -> engine` / `mouse right click` 全 **0 条**——`test_mouse_click_synthesised` 没真的进入鼠标模式（面板里的 mouse 开关没点中或没生效），所以 before/after、engine≈cursor 这些判据没有样本。
2 **log 按钮：NODATA（我的驱动点错）**。`session log wheel` 0 条：我按数字 id 点 `zcontrol.button.1`，但列顺序在贴左/贴右形态下会变（贴左时 `.1` 是 gamepad），点开的是二级页。已改成按稳定 label `Open session log` 找。
3 **skip：NODATA（同一原因）**。`skip on=` 0 条；已改成 label `Keep fast-forward`。
4 **攻略入口：红（驱动查找）**。`找不到 zcontrol.button.guide`；已改成 label `Guide` 优先、id 兜底。
5 **胶囊 5b：红（驱动坐标空间）**，与上轮同因。

**已确认的回归（都过）**
- 8 按钮：`sideButtons count=8`，sidebar / floating 两种形态末位 `zcontrol.button.guide`（日志原文在 artifact）；四形态用例全过。
- 浅面板对比度：默认 `8.02:1`、暗场 `6.17:1`（面板文字），与 0.5.10 一致。
- 修改器：内容高单值 `326.667`，首次 layout 75.7ms（取舍内）。
- PDF：`hScroll=no`、`kind=pdf pageCount=2`，guide 检查 **GO**。

**结论**：0.5.11 产品侧无新增红；四条新判据里 3 条是我驱动没点中（已修 `03aa491`），1 条胶囊坐标空间未修。要拿到鼠标/log/skip/攻略入口的真实证据，需要再跑一次全量。

## run 47770302718 · baseline `dcb602a`（原生两页）· Release · **编译失败，用例未执行**

**编译**：`Build the app for the simulator` 步骤红，原文——
```
ios/App/ZPanelPages.swift:1072:9: error: expected ')' in expression list
ios/App/ZPanelPages.swift:1082:9: error: Expected ')' in expression list
```
（各出现两次，Swift 与 Swift 编译器前端各报一遍）

**根因**（我方读源码定位，非猜）：两处 trailing-closure 的 `rows.append(menuRow(…))` 少了 append 的右括号——
- `ZPanelPages.swift:1071`：`.mouse` 分支的闭包收尾写成 `}`，应为 `})`；
- `ZPanelPages.swift:1081`：`.wheel` 分支同样应为 `})`。
括号缺失使编译器在下一个 `case`（1072 / 1082）报 "expected ')'"。

**修改器页 / 手柄页 / 关闭路径**：**一条都没跑到**（构建在 `Build the app` 就停，`Choose an iPhone simulator`、`Run XCUITest` 全 skipped）；`ui-verify.xcresult` 未生成，因此 `Write the report` 步骤也失败。

**测试侧**：`Parse-check the UI tests` 通过；pin 自检为空（`git diff dcb602a HEAD -- ios/App ios/Tests ios/build-app.sh` 空）；两条 page-card 用例本身未被执行。

**结论**：这是**产品编译红**（0.5.13 教训同类：静态过 ≠ 能编译），不是驱动问题。修完那两处括号后重跑同一冻结点即可。

## run 47775661664 · baseline `95ea461` · Release · 定点：手柄页滚动 · 1 条 PASS

**编译**：Build the app 通过（静态四检查也全 PASS）。

**手柄页能打开**
```
[ZControl] page card selftest gamepad
[ZControl] card open title=Gamepad and touch controls frame={{106.7, 24}, {660.6, 354}} cards=1
```

**手柄页能滚到底（本轮定死这条）**
```
PAGE-CARD scroll#0 card=(106.7, 24.0, 660.6, 354.0) start=(437.0, 338.0) inside=true end=(437.0, 84.0)
PAGE-CARD scroll#1 card=(106.7, 24.0, 660.6, 354.0) start=(437.0, 338.0) inside=true end=(437.0, 84.0)
```
- 两次滚动的**起手点都在卡片内**（`inside=true`），卡片 frame 全程 `(106.7, 24, 660.6, 354)` 未变；
- 两次之后 `Save profile` 变成可点（`isHittable`）、`Reset profile` 存在 → 滚动生效、能滚到底。

**关闭**
```
[ZControl] card closed reason=outside consumed=1 cards=0
```
`check_page_cards.py` → **VERDICT GO**（selftest=1 / open cards=1 / closed outside consumed=1 cards=0 / **crash=0**）。

**归因更正**：上一轮的 `Failed to swipe up "zcontrol.card" … No matches found` 是我的驱动问题（对元素直接 `swipeUp()`），不是产品把卡片关掉了；改成「帧内坐标拖拽」后一次通过，卡片也没有重建。

## run 47782693115 · baseline `e7baa58` · **被取消，零步骤执行**

定点两页检查（modifier + gamepad）在**排队 15 分钟后被取消**（08:41:27 创建 → 08:56:31 cancelled，job 状态 cancelled，步骤列表为空），**没有任何 artifact、没跑过一行代码**。

- 不是我停的；该分支当时只有这一条 run（没有并发 dispatch 抢占 concurrency 组）。
- 可能原因：人为取消 / runner 被构建侧 0.5.16 抢占 / 队列超时。需要重发才能拿数据。
- 重发建议：冻结点可以直接用**远端 tip `a2947cd`**（`e7baa58` + 0.5.16 版本注入 4 行，`ios/App/**` 与 `e7baa58` 相同），这样验的就是要出包的那一版。
- 本轮新加：`check_page_cards.py` 已把 `[ZControl] card failed` 判为**产品红**（卡片没进 window = 真机 0.5.15 的症状），下次跑会自动覆盖。

## run 47785317422 · baseline `a2947cd`（0.5.16）· **编译失败，用例未执行**

**编译**：`Build the app for the simulator` 红，两条 `error`（其余是 Swift 6 并发警告，非阻断）：
```
ios/App/ZPanelPages.swift:299:44: error: property 'self.game' not initialized at super.init call
ios/App/ZPanelPages.swift:744:44: error: property 'self.gameID' not initialized at super.init call
```
- `:299` `required init?(coder: NSCoder) { super.init(coder: coder) }`（`ZModifierPageView`）
- `:744` 同一写法的 `ZGamepadPageView`
两个类都有非可选存储属性 `game` / `gameID`，而 coder 初始化器没有给它们赋值 → 报错。

**修法（二选一，产品侧一行）**
1 Swift 标准做法：把 coder 初始化器改成 `required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }`（这两个视图只由代码创建；注意团队那条「新文件 fatalError = 0」的检查会因此报 1）。
2 不想引入 `fatalError`：把 `game`/`gameID` 改成可选或有初值（如 `private var game: InstalledGame?`），coder 路径自然合法；改动面稍大。

**两条定点用例**：一条都没跑到（`Choose an iPhone simulator` / `Run XCUITest` skipped），`ui-verify.xcresult` 未生成。
**并发**：本轮没有其它 run 抢配额（同时只有本条 UI verify 在跑；构建侧两条 run 在 08:41 已结束）。
