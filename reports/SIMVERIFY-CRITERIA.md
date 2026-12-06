# 模拟器验收判据表（口径 · 目标 · 实测）

更新：2026-12-07（第二次修订）。产品冻结点 `8b7f3fd`。口径按 OME总管 2026-12-07 拍板：
1 **拖动流畅度看「拖动专用时钟」**（`drag frames max/p99`），probe 的整窗口帧统计只作参考；
2 **跟手不再用单条 `followMaxError ≤1pt`**，改为「落位精度 ≤0.5pt」+「lag ≤1.5×(速度×16.7ms)」两条；
3 **首拖与后续拖分开列**，首拖单独成一条判据（目标同 ≤33ms）；
4 撞边（悬浮图标被 2pt 钉在物理边）与松手吸附单列，不计入误差。

Debug 那几轮的数只作对照，不作结论。

## 一、判据与实测

| # | 项 | 口径（唯一来源） | 目标 | Debug `47664024995`（对照） | Release `47676566460` | 判定 |
|---|---|---|---|---|---|---|
| 1a | **首拖**帧间隔（一次会话/形态切换后的第一次拖动） | `[ZControl] drag frames max=… p99=…`（拖动期间自己的 CADisplayLink） | max ≤33ms | 88.0 / 88.0ms（count=88） | **99.3 / 99.3ms**（count=87） | ❌ 未达标（已派前端查根因） |
| 1b | **后续拖**帧间隔 | 同上 | max ≤33ms、p99 ≤17ms | 16.7 / 16.7ms | **16.7 / 16.7ms**（每次 15–17 帧） | ✅ 通过 |
| 1c | 参考：`PERF-DRAG-FIRST`（probe 整窗口） | `probe.frameMaxMs` 首次拖动读数 | —— | 62.46ms | 58.17ms | ⚠️ 仅参考，不判红 |
| 2a | **落位精度**（每次 `.changed` 后白条中心 vs 最新样本） | 需要逐帧 `drag tick … lag=` 日志（0f80e96 有，现并入峰值） | ≤0.5pt | NODATA（现日志只有峰值） | **NODATA** | ⏳ 待钩子 |
| 2b | **样本间隔折算**：lag ≤1.5×(速度×16.7ms) | 需要 `.changed` 样本到达间隔日志（前端待加，`-ZPerfTrace` 下） | 不超 1.5 帧位移 | NODATA | **NODATA**（不得拿 lag 反推） | ⏳ 待钩子 |
| 2c | 参考：每次拖拽峰值 `followMaxError` | app.log `drag ended … followMaxError=`；`check_follow_error.py` | 不作判据 | free p50 0.00 / p95 18.67 / max 28.67（n=56） | free p50 9.33 / p95 28.33 / max 28.33（n=18，撞边 1 步单列） | 🔎 仅记录 |
| 2d | 净位移（仅 sanity） | 测试自己量 45pt/段 | 不作判据 | 45/45/45/29→钳 | 45/45/45/29→钳 | —— |
| 3 | 修改器首帧 | `probe.sheetFirstFrameMs`（每次打开重置）+ `[ZControl] sheet first frame ms=` | ≤120ms | 229.3（三次同值＝陈旧读数） | **204.5**（唯一真实样本） | ❌ 未达标 |
| 4 | 展开首帧 | tap → `probe.expanded==true`（10ms 轮询） | ≤250ms | 593 / 558 / 453 | **417 / 381 / 671（worst 671）** | ❌ 未达标 |
| 5 | 攻略胶囊几何 | `zguide.capsule` 的 AX frame + 拖动后距物理边 | 52×52；左右 2pt | NODATA | **NODATA**（用例在帧断言处先红；`c34d73a` 已把胶囊挪前） | ⏳ 待下一批 |
| 5b | 悬浮图标几何/钳制 | `zcontrol.bar` 的 AX frame + 拖到边后的 `minX` | 52×52；2pt | 52×52；x=2.00 | **52×52；x=2.00** | ✅ 通过 |
| 6 | PDF 打开/渲染/横向 | `[ZGuide] open kind=pdf … pageCount=`、`pdf renderer=ZPDFScrollView pages=`、`pdfScroll … zoom/hScroll=` | kind=pdf、pageCount≥1、pages≥1、zoom=1.00 时 hScroll=no | 通过 | **通过**（pageCount=2、pages=2、hScroll=no） | ✅ 通过 |
| 7 | PDF 滚动帧间隔 | 需 `refreshFrameStats()` 滚动期间也发布（现只在白条拖动结束，ZControl.swift:1776） | max ≤33ms、p99 ≤17ms | NODATA | **缺钩子，NODATA** | 🕳 缺钩子，不判产品掉帧 |
| 8 | PDF 收起→胶囊→回同页 | 胶囊 frame 可量；回同页需 `probe.guide` 的 frame/ratio/pageIndex（自检态恒 null） | 回同一页 | NODATA | **NODATA**（用例提前红 + 无钩子） | 🕳 缺钩子 |
| 9 | 点空白透传 | `probe.passthrough` / `[ZControl] selftest mock tapped` | 点击 +1 | 0→1 | 本轮未跑 | ⏳ 下一批全量补 |
| 10 | 面板 330.3×357.7、按钮 52×52 | AX frame | 见值 | `d75dfb3` 已验 ✅（本批未重测） | —— | ✅ 历史通过 |

## 二、样本间隔分布（每个 run 都要报）

`lag` 不得反推样本间隔。等前端把 `.changed` 的到达间隔打进日志（`-ZPerfTrace` 下）后，每个 run 在报告里单列：
样本间隔 p50/p95/max（ms）、对应帧数、以及「lag ÷ (速度×16.7ms)」的分布。**现在没有这个日志 → NODATA，写 NODATA，不推算。**

## 三、测试侧判据修正（`c34d73a` + `b289dbf`）

1 关闭按钮按真实 label 找：`ZControl.swift:327` 的 `accessibilityLabel` 是 `Close`（图标才是 xmark），旧用例找 `"×"` → 面板没关，三次读到同一残留值。
2 胶囊 52×52 与左右钳制挪到 PDF 帧断言之前（帧断言缺钩子会让用例提前停）。
3 PDF 帧断言的红改成明示「本环境缺钩子」。
4 跟手判据改日志侧：`check_follow_error.py` 输出 free/clamped 分布；按 A 口径后它只作**参考记录**（2c），a/b 两条待钩子补齐后再判。

## 四、待产品补的钩子

1 **PDF 滚动帧统计**：`refreshFrameStats()` 只在白条拖动结束调用（`ZControl.swift:1776`）→ PDF 滚动期间 probe 恒 0（第 7 项）。
2 **攻略浮窗 frame / 阅读位置**：`probe.guide` 自检态为 null → 第 8 项无法验。
3 **逐帧 `drag tick` lag 与 `.changed` 样本间隔**：用于第 2a/2b 两条判据（现在的日志只有每次拖拽峰值）。
