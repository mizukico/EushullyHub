#!/usr/bin/env python3
"""Turn one xcresult bundle into ui-verify-report.json + ui-verify-summary.md.

Expectations live here, next to the tests they describe, so the report says what a green run actually
promised. The `--gate` flag makes the step fail when any case failed or the bundle could not be read.
"""
import argparse
import datetime
import json
import os
import subprocess
import sys

EXPECTATIONS = {
    "test_self_test_mode_exposes_control_layer": "`-ZControlSelfTest 1` 进 mock 画面，控制层挂上来（zcontrol.mockgame / zcontrol.bar 都在，白条几何非零）",
    "test_bar_drag_follows_finger": "按住白条拖到屏幕另一侧，白条中心位移 ≥150pt（松手会吸附最近的边）",
    "test_mouse_click_synthesised": "鼠标模式轻点：日志出现 mouse up tap=1（travel<2pt）与 mouse click -> engine xy=",
    "test_perf_drag_frame_intervals": "连续拖 3 秒：帧间隔 max ≤33ms、1% low ≤20ms（需 -ZPerfTrace）",
    "test_perf_sheet_first_frame": "点修改器 → 卡片正文首帧 ≤120ms（需 probe.sheetFirstFrameMs）",
    "test_perf_pdf_scroll": "PDF 攻略连续滚动 3 秒：帧间隔 max ≤33ms、1% low ≤20ms（需 -ZGuideSelfTest + -ZPerfTrace）",
    "test_bar_drag_follow_error_stepwise": "悬浮形态逐段拖 45pt：每段 |手指位移−白条位移| ≤12pt，不允许连续两段不动",
    "test_bar_expand_first_frame_latency": "点白条 → expanded=true 的耗时，连测 3 次取最差 ≤250ms",
    "test_bar_drag_from_inner_point": "从触摸带内侧（离屏幕边缘约 20pt）拖到另一侧 → 白条位移 ≥150pt",
    "test_bar_drag_from_left_edge": "移到左边缘后从屏幕内起拖回中央 → 白条吸附到右边，位移 ≥150pt",
    "test_right_edge_two_columns": "贴右：竖排两列 4+3、x 两值（中心距 60±1.5）、第二列 y 偏 30±1",
    "test_left_edge_mirror": "贴左：与贴右镜像，把手在左",
    "test_keyboard_keeps_panel_open_and_types": "面板开着点 Keyboard：面板不关，输入框存在并能收到 ab",
    "test_floating_row_has_eight_cells": "悬浮行 8 格（把手+7 钮）、7 个 label 不重复、间距 56.5±1.5、排成一行",
    "test_bar_idle_fade": "静止 3.2s 白条淡出（画面变化）；展开态 3.2s 不淡（画面不变）",
    "test_collapsed_bar_geometry": "收起态白条 6×64.3、距右 2、顶 90.3",
    "test_top_edge_two_rows": "贴顶：两行 4+3（y=75/133.2）、第二行 x 偏 30、pitch 60.3、把手 112×22.3 居中上距 15.3",
    "test_bottom_edge_two_rows": "贴底：贴顶的镜像，4 个贴近底边、把手下距 15.3",
    "test_expanded_buttons_full_size": "展开后 7 个按钮都是 52×52 且可点（动画终点回到 1.0）",
    "test_gamepad_slot_opens_action_editor": "手柄设置点槽位 A → ActionEditor 弹出（有 Action/None），无系统导航栏、标题只一行",
    "test_modifier_links_or_empty_state": "修改器：无系统导航栏；有空态文案，有导航行则点进去不空白",
    "test_sheet_selftest_pixels_and_action_editor": "-ZSheetSelfTest 打开修改器/手柄卡片：空态文案在、槽位 A 点开 ActionEditor（Action/None/Done）、Done 回列表",
    "test_sheet_hook_needs_the_control_self_test_flag": "只带 -ZSheetSelfTest 不弹卡片（钩子要在 -ZControlSelfTest 下才挂载）",
    "test_sheet_hook_is_inert_without_the_flag": "不带 -ZSheetSelfTest 时正常启动不弹任何卡片",
    "test_sheets_have_no_navbar": "修改器/手柄设置：无原生导航栏、无 Done，只有标题+✕，卡片内容可见",
    "test_modifier_sheet_has_content": "点铅笔打开修改器：至少一行非空文本；无修改项时有空态文案",
    "test_menu_tap_outside_closes": "长按菜单开着时点外面 → 菜单关闭；passthrough 不倒退",

    "test_bar_tap_expands_buttons": "点白条 → 展开出现 7 个 zcontrol.button.N",
    "test_buttons_have_icons": "7 个按钮都有 label、都可点；逐个存图",
    "test_bar_tap_toggles_expanded": "再点一次白条 → expanded=false 且没有按钮可点",
    "test_press_feedback_changes": "按住 zcontrol.button.3 1.2s 的截图与常态截图有像素差异",
    "test_panel_size_and_no_fullscreen": "面板能打开，宽 ≤340pt、高 ≤370pt，且不接近全屏（宽 <90%、高 <95%）",
    "test_tap_outside_closes_panel_and_passes_through": "面板开 → 点面板外 → 面板消失，且游戏收到这次点击（passthrough +1）",
    "test_tap_outside_passes_through_game": "面板关时点空白处 → 游戏收到点击（passthrough +1）",
    "test_button_tap_does_not_pass_through": "点 zcontrol.button.3 → passthrough 不变（按钮上的点击不漏给游戏）",
    "test_long_press_opens_menu": "按住白条 1.6s（阈值 1.06s）→ 长按菜单出现（菜单行按钮可点）",
    "test_each_button_changes_state": "点 ⚙ → panel 出现；点 ✏ → 修改器页面出现",
    "test_capture_states": "抓 3 个状态（收起/展开/面板）的截图与坐标，且每个状态都用 probe 确认到位",
    "test_probe_presence": "`zcontrol.probe` 在无障碍树里，且 accessibilityValue 是 JSON",
}


def xcresult_tests(path):
    """Walk the modern `xcresulttool get test-results tests` tree; returns a flat list of cases."""
    process = subprocess.run(
        ["xcrun", "xcresulttool", "get", "test-results", "tests", "--path", path, "--format", "json"],
        capture_output=True, text=True)
    if process.returncode != 0 or not process.stdout.strip():
        return None, (process.stderr or process.stdout or "xcresulttool failed").strip()
    try:
        document = json.loads(process.stdout)
    except json.JSONDecodeError as error:
        return None, f"xcresulttool 输出不是 JSON：{error}"

    cases = []
    failures = []

    def visit(node):
        if not isinstance(node, dict):
            return
        kind = str(node.get("nodeType") or node.get("node_type") or "")
        if kind in ("Test Case", "TestCase"):
            messages = [str(child.get("name") or "")
                        for child in (node.get("children") or [])
                        if str(child.get("nodeType") or child.get("node_type") or "").startswith("Failure")]
            cases.append({
                "name": str(node.get("name") or ""),
                "result": str(node.get("result") or ""),
                "duration": str(node.get("duration") or ""),
                "failures": [message for message in messages if message],
            })
            return
        if kind.startswith("Failure"):
            failures.append(str(node.get("name") or ""))
            return
        for child in (node.get("children") or []):
            visit(child)

    for root in (document.get("testNodes") or document.get("test_nodes") or []):
        visit(root)
    return cases, None


def exported_attachments(directory):
    """manifest.json from `xcresulttool export attachments` -> {test name fragment: [file names]}."""
    manifest = os.path.join(directory, "manifest.json")
    if not os.path.isfile(manifest):
        return {}
    try:
        with open(manifest, "r", encoding="utf-8") as handle:
            entries = json.load(handle)
    except (OSError, json.JSONDecodeError):
        return {}
    by_test = {}
    for entry in entries if isinstance(entries, list) else []:
        identifier = str(entry.get("testIdentifier") or "")
        names = []
        for attachment in entry.get("attachments") or []:
            if str(attachment.get("exportedFileName") or "").lower().endswith(".png"):
                names.append(str(attachment.get("exportedFileName")))
        if names:
            by_test[identifier] = names
    return by_test


def attachments_for(by_test, test_name):
    key = test_name.split("(")[0]
    for identifier, files in by_test.items():
        if key and key in identifier:
            return files
    return []


def verdict(result):
    lowered = result.lower()
    if lowered.startswith("pass"):
        return "PASS"
    if lowered.startswith("skip"):
        return "SKIP"
    if not lowered:
        return "FAIL"
    return "FAIL"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--xcresult", required=True)
    parser.add_argument("--attachments", default="")
    parser.add_argument("--out", required=True)
    parser.add_argument("--baseline", default="")
    parser.add_argument("--device", default="")
    parser.add_argument("--commit", default="")
    parser.add_argument("--ref", default="")
    parser.add_argument("--run", default="")
    parser.add_argument("--log", default="")
    parser.add_argument("--gate", action="store_true")
    args = parser.parse_args()

    os.makedirs(args.out, exist_ok=True)
    error = None
    cases = []
    if not os.path.exists(args.xcresult):
        error = "没有生成 xcresult：构建或测试在开始之前就失败了（看 xcodebuild-test.log）"
    else:
        cases, error = xcresult_tests(args.xcresult)
        if not error and not cases:
            error = "xcresult 里没有任何用例：构建失败，或 -only-testing 选的测试没有跑起来"

    attachments = exported_attachments(args.attachments) if args.attachments else {}
    tests = []
    for case in cases or []:
        name = case["name"]
        key = name.split("(")[0]
        tests.append({
            "id": key,
            "name": name,
            "expectation": EXPECTATIONS.get(key, "（未登记期望）"),
            "result": verdict(case["result"]),
            "rawResult": case["result"],
            "actual": "断言全部通过" if verdict(case["result"]) == "PASS"
                      else ("；".join(case["failures"]) or "失败，但没有输出失败信息"),
            "duration": case["duration"],
            "screenshots": attachments_for(attachments, name),
        })
    tests.sort(key=lambda item: item["id"])

    passed = sum(1 for test in tests if test["result"] == "PASS")
    failed = sum(1 for test in tests if test["result"] == "FAIL")
    skipped = sum(1 for test in tests if test["result"] == "SKIP")

    report = {
        "generatedAt": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
        "run": {
            "githubRunId": args.run,
            "baseline": args.baseline,
            "commit": args.commit,
            "ref": args.ref,
            "simulator": args.device,
            "xcresult": os.path.basename(args.xcresult),
        },
        "summary": {"total": len(tests), "passed": passed, "failed": failed, "skipped": skipped},
        "error": error,
        "tests": tests,
    }
    if args.log and os.path.isfile(args.log):
        with open(args.log, "r", encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
        report["log"] = {"file": os.path.basename(args.log), "tail": lines[-40:]}

    with open(os.path.join(args.out, "ui-verify-report.json"), "w", encoding="utf-8") as handle:
        json.dump(report, handle, ensure_ascii=False, indent=2)

    def cell(text):
        return str(text).replace("|", "\\|").replace("\n", " ")

    lines = [
        "# UI 验收报告（iOS 模拟器 / XCUITest）",
        "",
        f"- 运行：GitHub Actions run `{args.run}`，提交 `{args.commit}`，分支 `{args.ref}`",
        f"- 产品基线（最后改动 ios/App 的提交）：`{args.baseline}`",
        f"- 模拟器：`{args.device}`",
        f"- 结果：**{passed} 通过 / {failed} 失败 / {skipped} 跳过**（共 {len(tests)} 条）",
    ]
    if error:
        lines.append(f"- 错误：{error}")
    lines += ["", "| 用例 | 期望 | 结果 | 实际 | 截图 |", "| --- | --- | --- | --- | --- |"]
    for test in tests:
        shots = " ".join(f"`{name}`" for name in test["screenshots"]) or "—"
        lines.append(f"| `{test['id']}` | {cell(test['expectation'])} | **{test['result']}** | "
                     f"{cell(test['actual'])} | {shots} |")
    if not tests and not error:
        lines.append("| — | — | — | 没有跑到任何用例 | — |")
    if report.get("log"):
        lines += ["", "## xcodebuild 日志尾部", "", "```", *report["log"]["tail"], "```"]
    with open(os.path.join(args.out, "ui-verify-summary.md"), "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")

    print(f"{passed} passed, {failed} failed, {skipped} skipped"
          + (f" ({error})" if error else ""))
    if args.gate and (failed or error or not tests):
        sys.exit(1)


if __name__ == "__main__":
    main()
