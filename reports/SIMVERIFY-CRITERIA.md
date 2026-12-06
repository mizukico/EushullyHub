# 模拟器验收判据表（口径 · 目标 · 实测）

更新：2026-12-07（第四次修订）。产品冻结点 `8b7f3fd`；下一批冻结点将包含 `1f6df84`（probe `expandMs/expandAnimMs`）与 sheet detent 修复。
口径按 OME总管 2026-12-07 拍板：
1 **拖动流畅度看「拖动专用时钟」**（`drag frames max/p99`），probe 整窗口帧统计只作参考；
2 **跟手**＝「落位精度 ≤0.5pt」+「lag ≤1.5×(速度×16.7ms)」，撞边与吸附单列；
3 **首拖与后续拖分开列**，首拖单独成判据（≤33ms）；
4 **展开首帧只看产品侧 probe 字段**：`expandMs ≤50ms`、`expandAnimMs ≤250ms`；
5 **sheet 的时间必须三分**：`present`（构造/缓存）/ 首次 `sheet host layout`（卡片首帧）/ `sheet first frame`（内容稳定）；首帧判据用「首次 layout 距 present ≤120ms」，`sheetFirstFrameMs` 只作内容稳定参考；
6 **sheet 不得跳变**：同一次 present 内布局记录数必须 = 1；
7 **凡是时间数，报告必须写清来源**：App 自己写进 probe/日志的（可信）还是 XCUITest 从外部量的（含定位/打断检查/合成/idle 等待，不可信）。

Debug 那几轮的数只作对照，不作结论。

## 一、判据与实测

| # | 项 | 口径（唯一来源） | 数来源 | 目标 | Debug `47664024995`（对照） | Release `47676566460` | 判定 |
|---|---|---|---|---|---|---|---|
| 1a | **首拖**帧间隔（会话/形态切换后的第一次拖动） | `[ZControl] drag frames max=… p99=…` | App（CADisplayLink） | max ≤33ms | 88.0 / 88.0ms（count=88） | **99.3 / 99.3ms**（count=87） | ❌ 待 `ef8378f` 修后复测 |
| 1b | **后续拖**帧间隔 | 同上 | App | max ≤33ms、p99 ≤17ms | 16.7 / 16.7ms | **16.7 / 16.7ms** | ✅ 通过 |
| 1c | 参考：`PERF-DRAG-FIRST`（probe 整窗口） | `probe.frameMaxMs` | App（含非拖动帧） | —— | 62.46ms | 58.17ms | ⚠️ 仅参考 |
| 2a | **落位精度**（每次 `.changed` 后白条中心 vs 最新样本） | 需逐帧 `drag tick … lag=` 日志 | App | ≤0.5pt | NODATA | **NODATA** | ⏳ 待钩子 |
| 2b | **样本间隔折算**：lag ≤1.5×(速度×16.7ms) | 需 `.changed` 样本到达间隔日志 | App | 不超 1.5 帧位移 | NODATA | **NODATA**（不得拿 lag 反推） | ⏳ 待钩子 |
| 2c | 参考：每次拖拽峰值 `followMaxError` | `drag ended … followMaxError=` | App | 不作判据 | free p50 0.00 / p95 18.67 / max 28.67 | free p50 9.33 / p95 28.33 / max 28.33 | 🔎 仅记录 |
| 2d | 净位移（sanity） | 测试自己量 | XCUITest | 不作判据 | 45/45/45/29→钳 | 45/45/45/29→钳 | —— |
| 3a | **卡片首帧** | App 侧 `[ZPerf] sheet firstLayout t=… dt=`（present → 首次 viewDidLayoutSubviews），`check_sheet_layout.py` 判 | **App 日志**（可信） | ≤120ms；**本批例外**：进程内第一次 present 的 ~195ms 是「零跳变」换来的**已知取舍**（产品裁决，见 RUN.md），不判红；第 2/3 次 present 应**无 layout** | 无该钩子 | 首次 195.6ms（已知取舍）、第 2/3 次无 layout（run `47689420101`） | ⚠️ 按已知取舍记，不判红 |
| 3d | **转场 vs 内容首排** | 每 run 必报 `[ZPerf] sheet willAppear dt=`、`[ZPerf] sheet firstLayout dt=` 及两者差（content-arrange-gap） | **App 日志** | gap 越小越好；缺日志＝缺钩子 | 无该钩子 | 42.7/74.5（gap 31.8）、10.8/71.6（60.8）、8.1/73.2（65.1） | 🔎 已入库，缺则报缺钩子 |
| 3b | 内容稳定（旧 `sheetFirstFrameMs`） | `probe.sheetFirstFrameMs` / `sheet first frame ms=` | **App**（可信） | 参考值，不判红 | 229.3（陈旧读数） | **204.5ms** | 🔎 仅参考 |
| 3c | **卡片不得跳变** | 同一次 present 内**内容高序列只有一种值**（`sheet host … content=` 的 h）；layout 条数只报不判（同尺寸重复布局无害） | **App 日志** | 内容高恒定（本批预热按 sheet 高度摆，恒为 **347**；判据是「单值」，不是 327） | 347/347/327（两种） | **326.667 单值**（`a2933e6`/`47689420101`，B 方案后） | ⏳ 待 `5df2273` 全量复核（预期单值 347） |
| 4 | **展开首帧** | `probe.expandMs`（App 侧 tap→expanded 发布）+ `probe.expandAnimMs`（动画时长） | **App**（可信） | **expandMs ≤50ms、expandAnimMs ≤250ms** | NODATA（旧字段不存在） | NODATA（`8b7f3fd` 无此字段） | ⏳ 待新冻结点（含 `1f6df84`） |
| 4b | ~~展开首帧（旧量法）~~ | 外部：tap → 读 probe 变 true | XCUITest（不可信） | —— | 593/558/453ms | 417/381/671ms | ⛔️ **作废**：含定位/打断检查/合成/idle；671ms 里 270ms 是 `Check for interrupting elements` |
| 5a | 攻略胶囊尺寸 | `zguide.capsule` 的 AX frame（收起后） | App（AX） | 52×52 | NODATA | **52.0 × 52.0**（x=11.169, y=215.010，run `47682022439`） | ✅ 通过 |
| 5b | 攻略胶囊左右钳制 | 拖到最左/最右松手后 `minX` / 右边距 | App（AX） | 2pt | NODATA | **驱动待复验（NODATA）**：已确认是坐标空间问题（请求 (37.17,241.01) → app 收到 (161,37) = `(H−y, x)`）；`559a803` 改用元素归一化坐标 + 逆变换，等下次全量 | ⏳ 驱动待复验 |
| 5b | 悬浮图标几何/钳制 | `zcontrol.bar` AX frame + 拖到边后 `minX` | App（AX） | 52×52；2pt | 52×52；x=2.00 | **52×52；x=2.00** | ✅ 通过 |
| 6 | PDF 打开/渲染/横向 | `[ZGuide] open kind=pdf … pageCount=`、`pdf renderer=…`、`pdfScroll … hScroll=` | App 日志 | kind=pdf、pageCount≥1、zoom=1.00 时 hScroll=no | 通过 | **通过** | ✅ 通过 |
| 7 | PDF 滚动帧间隔 | 需 `refreshFrameStats()` 滚动期间发布（现只在白条拖动结束，ZControl.swift:1776） | App | max ≤33ms、p99 ≤17ms | NODATA | **缺钩子，NODATA** | 🕳 缺钩子，不判产品掉帧 |
| 8 | PDF 收起→胶囊→回同页 | 需 `probe.guide` 的 `frame` / `ratio` / `pageIndex`（自检态恒 null） | App | 回同一页 | NODATA | **缺钩子** | 🕳 缺钩子（前端将在新一批补字段；补上之前一直标缺钩子，不判产品） |
| 9 | 点空白透传 | `probe.passthrough` / `selftest mock tapped` | App | 点击 +1 | 0→1 | 本轮未跑 | ⏳ 下一批全量补 |
| 10 | 面板 330.3×357.7、按钮 52×52 | AX frame | App（AX） | 见值 | `d75dfb3` 已验 ✅ | —— | ✅ 历史通过 |

## 二、时间数来源规则（2026-12-07 起强制）

报告里每个时间数必须标注来源，二选一：
- **App 侧**：产品自己写进 probe 的字段（`expandMs`、`expandAnimMs`、`sheetFirstFrameMs`）或 App 自己打的日志（`drag frames`、`sheet first frame ms`）→ 判据用它；
- **XCUITest 外层**：从测试侧量的「tap → 读到某状态」→ 含定位、`Check for interrupting elements`、合成事件、idle 等待、每次 10ms 的 AX 快照（`probeJSON()` 本身就是一次快照）→ **不可作判据**，只能当趋势。

旧的「展开首帧 417/381/671ms」属第二种，已作废；同理「tap → probe 变 true」这类量法以后不再用于任何判据。

**sheet 的四项（每个 run 必报）**：`present`（`sheet present ms=`）、首次 `sheet host layout`（距 present 的毫秒数）、`sheet first frame`（内容稳定）、**内容高序列**；layout 条数顺带列出但只作信息。四项不许混成一个「首帧」；跳变只看内容高序列是否只有一种值（同尺寸重复布局无害）。

## 三、样本间隔分布（每个 run 都要报）

`lag` 不得反推样本间隔。等 `.changed` 的到达间隔日志（`touch sample dt=`，`-ZPerfTrace` 下）进入轮次后，每个 run 单列：样本间隔 p50/p95/max（ms）、对应帧数、`lag ÷ (速度×16.7ms)` 分布。**现在没有 → NODATA，不推算。**

## 四、测试侧判据修正

- `c34d73a`：关闭按钮按 `Close/关闭`；胶囊挪到帧断言之前；PDF 帧断言改「缺钩子」。
- `b289dbf`：新增 `check_follow_error.py`（现为 REFERENCE-ONLY）。
- 本轮：`test_bar_expand_first_frame_latency` 改读 `expandMs/expandAnimMs`；没有这两个字段就报「缺钩子」（需要 `1f6df84` 及之后的产品提交）。

## 五、待产品补的钩子

1 **PDF 滚动帧统计**：`refreshFrameStats()` 只在白条拖动结束调用（`ZControl.swift:1776`）→ PDF 滚动期间 probe 恒 0。
2 **攻略浮窗 frame / 阅读位置**：`probe.guide` 自检态为 null。
3 **逐帧 `drag tick` lag 与 `.changed` 样本间隔**：用于第 2a/2b 条判据。

## 六、环境异常判读规则（2026-12-07 起）

同一个 run 里如果出现下列形态，**报告头部必须写「本 run 环境异常，交互耗时类判据仅作趋势」**，并把该 run 的耗时类数（`expandMs`、首次 layout、launch 时长）标为不可比：

- `launch` 异常长（>30s，正常 18–20s）；
- sheet 首次 layout 从 31–37ms 抬到 70ms+；
- `expandMs` 从 1–2ms 抬到几十/几百 ms；
- 用例撞到单条执行上限（如 `Test exceeded execution time allowance`）。

判定原则：**几何类结论（尺寸、内容高序列、frame）不受负载影响，照常判**；耗时类只作趋势，不给产品红。已归档实例：run `47684866911`（launch **36.55s**、首次 layout **74.5ms**、`expandMs` **74.98 / 360.54ms**、撞 120s 上限）——同比例抬高，形态与 run `47682022439` 对比即可看出。

## 七、2026-12-07 新增判据（鼠标模式 / log / skip）

**鼠标模式**（`check_mouse_semantics.py`，只读日志，不反推）：
- `mouse click -> engine xy=(x,y) cursorBefore=(…) cursorAfter=(…)`：**before 与 after 差 ≤0.01** = 轻点不移动光标；`engine` 必须 ≈ `cursorAfter × canvas(1280×720)`（≤2px）= 点的是光标位置，不是手指点；
- `mouse down at=… cursor=…`：按下不改光标（与上一次 cursor 同值）；
- `mouse right click -> engine xy=(…) cursor=(…)`：双指轻点必须在光标处右键；
- 缺行一律 NODATA。

**log 按钮（第 2 个）**：`[ZControl] session log wheel sign=up steps=6 x=… y=…`。
判据分两级：**发出「向上滚」= 产品侧达标**；**引擎有响应/真的打开履歴 = 作品配置层**（`VirtualMachine.cs:433-435`，SYS4INI 未绑 `WheelKeyUpAction` 时返回 `Dropped`）——没打开写成「调用正确、作品未绑定」，不算产品红。

**skip 按钮（第 3 个）**：`[ZControl] skip on=yes icon=figure.run tint=blue` → `on=no … tint=ink`，两次点击必须翻转；图标 `figure.run`、开启色 #3F51B5。视觉项在 probe 里读不到就标「视觉项待真机」。
