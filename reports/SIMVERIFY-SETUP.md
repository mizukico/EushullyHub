# 模拟器验收（SIMVERIFY）搭建说明

在 GitHub Actions 的 macOS runner 上启动 iOS 模拟器，用 XCUITest 真跑 EushullyHub 的控制层，
产出 `ui-verify-report.json` + 截图 + 汇总 markdown，坏掉的基础交互在 CI 就红，不再等用户真机发现。

## 仓库与分支

- 仓库（fork）：`mizukico/EushullyHub`
- 被验收分支：`feature/zcontrol`（前端出包分支）
- 本机克隆：`D:\Open-work\bots\simverify\repo`（所有 GitHub 操作走代理 `http://127.0.0.1:7890`）
- 验收改动所在分支：`simverify/ui-verify`（相对 `feature/zcontrol` 只加测试与 CI，不改产品行为）

## 构建命令（已在本机与 CI 核实）

```bash
bash ios/build-app.sh sim      # .NET 引擎 → CMake 依赖(ffmpeg) → 字体/目录 → xcodegen → xcodebuild
xcodebuild test -project ios/EushullyHub.xcodeproj -scheme EushullyHub \
  -destination "platform=iOS Simulator,id=<UDID>" \
  -derivedDataPath ios/build/uitest \
  -resultBundlePath artifacts/ui-verify.xcresult \
  -only-testing:EushullyHubUITests -parallel-testing-enabled NO
```

- 模拟器机型：workflow 先 `xcrun simctl list devices available` 打印全部机型（存进 artifact `simulators.txt`），
  再由 `ios/UITests/pick_simulator.py` 取最新 iOS runtime 的 iPhone（优先 `iPhone 17`）。
- 控制层只在横屏构建（`ZControlOverlay.rebuildChrome` 要求 `bounds.width > bounds.height`），
  测试启动后把 `XCUIDevice.shared.orientation` 转成 `landscapeLeft`，再等白条几何非零。
- 时间：模拟器构建约 11–13 分钟，测试本身 1–3 分钟，一次 job 约 20 分钟。

## 文件

| 路径 | 作用 |
| --- | --- |
| `.github/workflows/ui-verify.yml` | CI：构建 → 选模拟器 → `xcodebuild test` → 截图/报告 → artifact `ui-verify-<短SHA>` |
| `ios/UITests/ZControlUITests.swift` | XCUITest 用例（断言全部用相对量） |
| `ios/UITests/pick_simulator.py` | 选一个真实可用的 iPhone 模拟器 |
| `ios/UITests/make_report.py` | xcresult → `ui-verify-report.json` + `ui-verify-summary.md`，并作为 job 的闸门 |
| `ios/project.yml` | 新增 `EushullyHubUITests` target，并把测试挂进 `EushullyHub` scheme |
| `reports/SIMVERIFY-HOOKS.md` | 需要前端实现的 App 侧测试钩子（最小集） |

## 触发与重试

```powershell
pwsh -File D:\Open-work\bots\simverify\run-verify.ps1 -Ref simverify/ui-verify
```

脚本内置：托管 runner 抢不到（`The job was not acquired by Runner of type hosted`，表现为秒失败、零 step）
时退避重试，最多 3 次、间隔 10 分钟，仍失败就报「挂起」。

## 第一次跑通（链路）的记录

| run | 提交 | 结果 | 说明 |
| --- | --- | --- | --- |
| [47458613932](https://github.com/mizukico/EushullyHub/actions/runs/47458613932) | f196766 | 红 | `Ld` 阶段 `_HVF_*` undefined symbol：`xcodebuild test` 少了 `build-app.sh` 里的 `-weak-lhvf`（已修，判断与 build-app.sh 保持一致） |
| [47459649438](https://github.com/mizukico/EushullyHub/actions/runs/47459649438) | 445076b | 红（用例） | **链路全通**：构建 OK → iPhone 17 模拟器 → XCUITest 真的跑起来 → 报告与 artifact 都在；用例红的原因就是 App 侧钩子还没实现（`zcontrol.probe` 不存在，探针缺失） |

- 机型：`iPhone 17`，iOS 26.2，UDID `AF1084DD-B9A3-4B27-9DA0-D24495E71629`（runner 上 iPhone 17 是有的）
- 报告：`ui-verify-report.json`（用例名 / 期望 / 实际 / PASS|FAIL）、`ui-verify-summary.md`
- artifact：`ui-verify-<短SHA>`，内含 `ui-verify.xcresult`、`screenshots/`、`xcodebuild-test.log`、`simulators.txt`
- 已知开销：`Wait for io.github.eushullyhub to idle` 单次 **87 s**（启动页有持续的动画），8 条用例会因此很慢；
  自检模式跳过启动页后应该会好，若仍慢就让 App 在自检模式里 `UIView.setAnimationsEnabled(false)`。

下一步：等 `reports/SIMVERIFY-HOOKS.md` 里的钩子落地，再跑一次拿第一条绿色记录。
