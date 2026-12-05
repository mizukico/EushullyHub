# `zcontrol.probe` 运行时核查（c1f998d）

只跑了一条最小用例（`test_probe_presence`），不跑整套。

- 被验源码：`c1f998d`（前端包 `c1f998d`；我的验收分支在其上只加 `ios/UITests/*` 与 workflow）
- run：[47473734480](https://github.com/mizukico/EushullyHub/actions/runs/47473734480)，commit `29857ea`（= c1f998d + 测试）
- 机型：`iPhone 17`，iOS 26.2，`AF1084DD-B9A3-4B27-9DA0-D24495E71629`（横屏 874×402 pt）
- 配置：Release（Debug 在这版仍会撞 `assert(barHit.gestureRecognizers?.count == 3)`，见文末）
- 结果：**1 通过 / 0 失败**
- artifact：`ui-verify-29857ea`（含 `xcodebuild-test.log`、`app.log`、`screenshots/`、`ui-verify.xcresult`）

## 三条结论

### 1. 日志里有 `[ZControl] selftest ready` —— 有

```
2026-12-05 03:41:47.651 Df EushullyHub[36661:12739] (Foundation) [ZControl] selftest ready bounds={{0, 0}, {874, 402}}
2026-12-05 03:41:48.367 Df EushullyHub[36661:12739] (Foundation) [ZControl] chrome built gesturesBar=0 gesturesMouse=5
```

### 2. `zcontrol.probe` 在运行时的无障碍树里 —— 在

- `ZC-PROBE-FOUND: true`
- 它的 `accessibilityValue` 是那段 JSON，原样：

```json
{"buttons":[],"panel":null,"bar":{"x":866,"w":6,"y":169.44664536741215,"h":64},"screen":{"w":874,"h":402},"menu":false,"passthrough":0,"guide":null,"expanded":false,"taps":0}
```

（字段与约定略有出入但可用：`panel` / `guide` 用 `null` 表示隐藏，`menu` 用 `false`。）

### 3. 层级里的 `zcontrol.*` id —— `mockgame / overlay / probe / bar / bar.visual`

```
ZC-IDS: ["zcontrol.mockgame", "zcontrol.overlay", "zcontrol.probe", "zcontrol.bar", "zcontrol.bar.visual"]
```

`zcontrol.panel` **不在这份清单里，是因为启动时面板是 `isHidden = true`，隐藏视图不进无障碍树**——
不等于它的标识符不存在（`buildPanel()` 里 `panel.accessibilityIdentifier = "zcontrol.panel"`，
而 `chrome built` 日志说明 `buildPanel()` 已经跑过）。要看到它得先把面板打开。

## 关于「二进制里搜不到这两个字符串」

运行时在、`accessibilityValue` 也对，说明**这一版源码编出来的 App 里确实有探针**。所以问题在「搜的那份东西」，
不在代码。可行的怀疑方向（按可能性排序）：

1. 搜的是旧 IPA（`c1f998d` 之前没有探针：`cd9faa0` 才加 `zcontrol.probe` 状态元素，`c1f998d` 补齐声明）；
2. 搜的是 IPA（zip 压缩体）而不是解开后的 `Payload/EushullyHub.app/EushullyHub`，压缩体里当然搜不到；
3. Swift 字符串在 `__cstring` 里，用只扫可打印 ASCII 的工具 + 非 UTF-8 locale 时偶发漏查。

下次直接对着解开的 Mach-O 跑 `strings -a Payload/EushullyHub.app/EushullyHub | grep zcontrol`，
或者干脆用这次的运行时结论，不用再搜。

## 顺带：Debug 仍然会被断言打断

`c1f998d` 里 `ZControlOverlay.rebuildChrome()` 末尾还是

```swift
assert(barHit.gestureRecognizers?.count == 3, "bar gestures must be built once")
```

而日志是 `gesturesBar=0`。所以这版只能跑 Release；Debug 一进横屏就 SIGABRT。
（`9b6dcba` 的提交信息说「the bar has one gesture that also times the hold」，可能在改这块，
等那版出包我再用 Debug 复验。）
