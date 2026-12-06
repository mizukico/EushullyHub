# 模拟器验收判据表（口径 · 目标 · 实测）

更新：2026-12-07。产品冻结点 `8b7f3fd`；判据口径按 OME总管 2026-12-07 拍板：
**拖动体感只看「拖动专用时钟」**，**跟手直接看 `followMaxError`（≤1pt）**，撞边单列不计。
Debug 那几轮的数只作对照，不作结论。

| # | 项 | 口径（唯一来源） | 目标 | Debug `47664024995`（对照） | Release `47676566460` | 判定 |
|---|---|---|---|---|---|---|
| 1 | 拖动流畅度（3s 连续拖动） | `[ZControl] drag frames max=… p99=…`（每次拖拽自己的 CADisplayLink 采样） | max ≤33ms、p99 ≤17ms | 16.7 / 16.7 | **16.7 / 16.7**（每次 15–17 帧） | ✅ 通过 |
| 1b | 参考：整窗口 probe 帧统计 | `probe.frameMaxMs/frameP1LowMs`（240 帧窗口，含 XCUITest 读 probe/AX 快照等测试自身开销） | —— | 69.60 / 36.00 | 58.17 / 46.18 | ⚠️ 不作拖动判据，仅并排参考 |
| 2 | 跟手（瞬时） | app.log `[ZControl] drag ended … followMaxError=Npt`；`check_follow_error.py` 判 | ≤1pt；撞边（悬浮图标被 2pt 钉在物理边）单列不计 | free p50 0.00 / p95 18.67 / max 28.67（n=56） | **free p50 9.33 / p95 28.33 / max 28.33**（n=18，撞边 1 步单列） | ❌ 未达标 |
| 2b | 净位移（仅 sanity） | 测试自己量 45pt/段 | 不作判据（旧「≤12pt」条 2026-12-07 已删） | 45/45/45/29→钳 | 45/45/45/29→钳 | —— |
| 3 | 修改器首帧 | `probe.sheetFirstFrameMs`（每次打开重置）+ `[ZControl] sheet first frame ms=` | ≤120ms | 229.3（三次同值＝陈旧读数） | **204.5**（唯一真实样本；后两次因关不掉没取到） | ❌ 未达标 |
| 4 | 展开首帧 | tap → `probe.expanded==true`（10ms 轮询） | ≤250ms | 593 / 558 / 453（worst 593） | **417 / 381 / 671（worst 671）** | ❌ 未达标 |
| 5 | 攻略胶囊几何 | `zguide.capsule` 的 AX frame（收起后）+ 拖动后距物理边 | 52×52；左右各 2pt（与悬浮图标同一 `clampedFloatingOrigin`） | NODATA | **NODATA**（用例在帧断言处先红；`c34d73a` 已把胶囊挪到帧断言之前） | ⏳ 待下一批 |
| 5b | 悬浮图标几何/钳制 | `zcontrol.bar` 的 AX frame + 拖到边后的 `minX` | 52×52；2pt | 52×52；x=2.00 | **52×52；x=2.00** | ✅ 通过 |
| 6 | PDF 打开/渲染/横向 | `[ZGuide] open kind=pdf … pageCount=`、`pdf renderer=ZPDFScrollView pages=`、`pdfScroll … zoom/hScroll=` | kind=pdf、pageCount≥1、pages≥1、zoom=1.00 时 hScroll=no | kind=pdf pageCount=2、pages=2、hScroll=no | **kind=pdf pageCount=2、pages=2、zoom=1.00 hScroll=no** | ✅ 通过 |
| 7 | PDF 滚动帧间隔 | 需 `refreshFrameStats()` 在滚动期间也发布（现在只在白条拖动结束发布，ZControl.swift:1776） | max ≤33ms、p99 ≤17ms | NODATA | **缺钩子，NODATA** | 🕳 缺钩子，不判产品掉帧 |
| 8 | PDF 收起→胶囊→回同页 | 胶囊 frame 可量；回同页需 `probe.guide` 的 frame/ratio（自检态恒 null） | 回同一页 | NODATA | 胶囊/回页 **NODATA**（用例提前红 + 无钩子） | 🕳 缺钩子 |
| 9 | 点空白透传 | `probe.passthrough` / `[ZControl] selftest mock tapped` | 点击 +1 | 0→1（菜单外点击） | 本轮未跑该用例 | ⏳ 下一批全量补 |
| 10 | 面板 330.3×357.7、按钮 52×52 | AX frame | 见值 | `d75dfb3` 那轮已验 ✅（本批未重测） | —— | ✅ 历史通过 |

## 测试侧判据修正（`c34d73a`，2026-12-07）

1 关闭按钮按真实 label 找：`ZControl.swift:327` 的 `accessibilityLabel` 是 `Close`（图标才是 xmark），旧用例找 `"×"` → 找不到就 swipeDown → 面板没关，三次读到同一残留值。现在找不到就直接红。
2 胶囊 52×52 与左右钳制挪到 PDF 帧断言之前：帧断言的钩子缺失（第 7 项）会让用例提前停，胶囊就永远量不到。
3 PDF 帧断言的红改成明示「本环境缺钩子」，不再写「是否带了 -ZPerfTrace 1」误导。
4 跟手判据从「净位移 ≤12pt」改为日志侧 `followMaxError ≤1pt`（`check_follow_error.py` + workflow 步骤）。

## 待产品补的钩子（不影响本轮判定，但下一批要验）

1 **PDF 滚动帧统计**：`refreshFrameStats()` 只在白条拖动结束调用（`ZControl.swift:1776`），PDF 滚动期间 `probe.frameMaxMs/frameP1LowMs` 恒 0 → 第 7 项永远 NODATA。
2 **攻略浮窗 frame / 阅读位置**：自检态 `probe.guide` 为 null（probe 的 guide 是 overlay 的，`-ZGuideSelfTest` 的攻略在 `ZSelfTestViewController`），拿不到浮窗 frame、页内 ratio、页码 → 第 8 项无法验「回同一页」。建议把 `ZGuideView.frame / position.ratio / pageIndex` 也塞进 probe。
