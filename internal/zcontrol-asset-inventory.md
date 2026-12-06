# 控制层「实时渲染 → 预生成素材」清单（#W1161 ②）

判据：能在启动时一次生成、运行时只贴图的，就不在每帧/每次弹出时合成。

| 控件 | 现在的做法 | 能换成的素材 | 换完省什么 | 本轮状态 |
|---|---|---|---|---|
| 二级页玻璃卡（修改器/手柄设置） | `UIVisualEffectView(.systemChromeMaterialDark)` + 72% 染色 + 描边，每次弹出实时合成 | 预渲染九宫格 PNG（角 18pt，边可拉伸），磁盘缓存 `Caches/ZControlGlass/*.png` | 首帧不再等模糊合成；每张卡一次贴图 | **已改**：`ZGlassAssets.darkCard` + `ZGlassCardView` |
| 长按菜单卡片 | 同上实时玻璃 | 同一张预渲染卡（半径 16pt） | 同上 | 待换（结构相同，一处替换） |
| 控制面板 | 同上实时玻璃（330.3×357.7） | 同一张预渲染卡（半径 17.3pt） | 同上 | 待换 |
| 圆钮（52×52 squircle） | `backgroundColor` + `layer.cornerRadius` + 图标 tint | 52×52@3x PNG（浅玻璃 + 圆角 + 冷白描边）一张，按下态再出一张 | 去掉实时圆角/描边合成 | 待换 |
| 白条 / 把手 | 玻璃实时 + 每帧移动 | 6×64@3x / 22×111@3x 预渲染条，拖动时只有一整张图在动 | 拖动期零合成（本轮已 `shouldRasterize`） | 部分（光栅化已做） |
| 图标（SF Symbols） | 每次 `UIImage(systemName:)` 现取 | 启动时把用到的十来个符号渲成 `UIImage` 缓存 | 省符号解析 | 待换 |
| 光标 | `UIView` + 圆角 + 边框 | 14×14@3x PNG | 省一次合成 | 待换 |
| PDF 页 | 按需 `UIGraphicsImageRenderer` 渲染可见 ±1 屏 | 加一层磁盘缩略图缓存（每页 key = 文档 hash + 页号 + 宽度） | 重开同一 PDF 不再重渲 | 待换（渲染策略已按需） |
| 技能/长条图 | 按需解码 + 降采样 | 首次解码后写磁盘 WebP/PNG 缓存 | 重开不重解码 | 待换 |

## 已落地的两处
1. `ios/App/ZGlassAssets.swift`：`darkCard(tint:radius:)` 用 `UIGraphicsImageRenderer` 把「模糊 + 染色 + 冷白描边」渲成一张 9 宫格图，内存 + 磁盘双缓存（`Caches/ZControlGlass/`），换尺寸不用重渲。
2. `ios/App/ZGlassCardView`：卡片的 `contentView` 语义不变，宿主代码零改动；日志 `[ZControl] glass asset rendered key=…` 只在首次生成时出现。

## 为什么不一上来全换
按钮/图标/白条都是**小面积且会被系统缓存**的绘制，收益远小于玻璃卡；而白条在拖动时必须跟着手指走，贴图与否不影响移动成本（本轮已用 `shouldRasterize` + `CADisplayLink` 处理）。按上表逐项替换、每项都能量化验证，比一次性重写安全。
