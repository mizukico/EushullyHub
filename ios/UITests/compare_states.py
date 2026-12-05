#!/usr/bin/env python3
"""Three-way comparison: 原型图 / ZS 参考帧 / 我们模拟器截图。

本地工具（原型图与 ZS 帧不入仓库）：

    python ios/UITests/compare_states.py \
        --ours D:/Open-work/bots/simverify/runs/<run>/<artifact>/ours \
        --prototypes D:/Open-work/artifacts/zcontrol-mock \
        --frames D:/Open-work/bots/zs-reverse/frames \
        --out D:/Open-work/bots/simverify/compare/<run>

每个状态出一张 `compare-<state>.png`（左=原型，中=ZS 参考，右=我们），并打印 / 写出几何差值表。
设计空间 1565×720，换算系数 874/1565 = 0.5585；我们的截图是 874×402 pt 的 3x 像素。
"""
import argparse
import json
import os

from PIL import Image, ImageDraw, ImageFont, ImageOps

DESIGN = (1565, 720)
SCALE = 874.0 / 1565.0
CANVAS = (874, 402)

PROTOTYPES = {
    "collapsed": "默认侧边栏.png",
    "expanded": "两列按钮.png",
    "panel": "控制面板-1-键盘方向游戏操作.png",
}
FRAMES = {
    "collapsed": "bar_closed_full.png",
    "expanded": "btnarea.png",
    "panel": "panel_full.png",
}
# 期望值（pt），每条都写清来源；原型上量得出来的会在运行时覆盖掉。
EXPECTED = {
    "collapsed": [
        ("bar.width", 9 * SCALE, "设计 9 × 0.5585（视觉条）"),
        ("bar.height", 113 * SCALE, "设计 113 × 0.5585（视觉条）"),
        ("bar.rightMargin", 2.0, "ZS 实测：白条距右边缘 2pt"),
    ],
    "expanded": [
        ("button.width", 52.0, "用户定稿 52×52（取 7 个里的最小值）"),
        ("button.height", 52.0, "用户定稿 52×52（取 7 个里的最小值）"),
        ("button.sizeSpread", 0.5, "7 个按钮必须一样大（最大-最小 ≤0.5）"),
        ("button.pitch", 55.67, "aa340ed effectivePitch(874×402)：gap 3.67 / pitch 55.67"),
        ("column.rightMargin", 78.0, "用户：整簇距屏幕右边约 78pt"),
        ("handle.width", 22.0, "用户定稿手柄 22.0"),
        ("handle.height", 111.3, "用户定稿手柄 111.3"),
    ],
    "panel": [
        ("panel.width", 330.3, "IOS移植给定 330.3"),
        ("panel.height", 357.7, "IOS移植给定 357.7"),
        ("panel.coexist", 1.0, "面板打开时钮列仍在场（expanded=true 且 panel!=null）"),
    ],
}


def load_ours(path):
    with open(path, "r", encoding="utf-8") as handle:
        return json.load(handle)


def frame_of(element):
    if not element or element is None:
        return None
    if isinstance(element, dict):
        return [element["x"], element["y"], element["w"], element["h"]]
    if isinstance(element, list) and len(element) == 4:
        return element
    return None


def measure_prototype_bar(path):
    """在原型图右半边找最亮的竖直细条，返回 pt 的 [x,y,w,h]；量不到就 None。"""
    image = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    width, height = image.size
    pixels = image.load()
    columns = {}
    for x in range(int(width * 0.55), width):
        count = 0
        top = bottom = None
        for y in range(height):
            r, g, b = pixels[x, y]
            if r > 150 and g > 150 and b > 150:
                count += 1
                top = y if top is None else top
                bottom = y
        if count > height * 0.05:
            columns[x] = (count, top, bottom)
    if not columns:
        return None
    xs = sorted(columns)
    # 取最右的一段连续列
    group = [xs[-1]]
    for x in reversed(xs[:-1]):
        if group[0] - x <= 3:
            group.insert(0, x)
        else:
            break
    top = min(columns[x][1] for x in group)
    bottom = max(columns[x][2] for x in group)
    return [group[0] * SCALE, top * SCALE, (group[-1] - group[0] + 1) * SCALE,
            (bottom - top + 1) * SCALE]


def paste_contain(canvas, path, box, label, draw, font):
    x, y, w, h = box
    image = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    ratio = min(w / image.width, h / image.height)
    resized = image.resize((max(1, int(image.width * ratio)), max(1, int(image.height * ratio))))
    canvas.paste(resized, (x + (w - resized.width) // 2, y + (h - resized.height) // 2))
    draw.rectangle([x, y, x + w - 1, y + h - 1], outline=(90, 90, 90))
    draw.text((x + 6, y + 4), label, fill=(240, 240, 240), font=font)


def build_comparison(state, ours_png, prototype, frame, out_path):
    canvas = Image.new("RGB", (CANVAS[0] * 3, CANVAS[1]), (18, 18, 20))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.load_default(size=18)
    except TypeError:
        font = ImageFont.load_default()
    boxes = [(0, 0, CANVAS[0], CANVAS[1]),
             (CANVAS[0], 0, CANVAS[0], CANVAS[1]),
             (CANVAS[0] * 2, 0, CANVAS[0], CANVAS[1])]
    paste_contain(canvas, prototype, boxes[0], "prototype", draw, font)
    paste_contain(canvas, frame, boxes[1], "ZS reference", draw, font)
    paste_contain(canvas, ours_png, boxes[2], "ours (simulator)", draw, font)
    canvas = canvas.resize((canvas.width * 2 // 3, canvas.height * 2 // 3))
    canvas.save(out_path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ours", required=True)
    parser.add_argument("--prototypes", required=True)
    parser.add_argument("--frames", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    os.makedirs(args.out, exist_ok=True)

    rows = []
    for state in ("collapsed", "expanded", "panel"):
        data_path = os.path.join(args.ours, f"ours-{state}.json")
        png_path = os.path.join(args.ours, f"ours-{state}.png")
        if not (os.path.isfile(data_path) and os.path.isfile(png_path)):
            print(f"[{state}] missing capture, skipped")
            continue
        data = load_ours(data_path)
        elements = data.get("elements") or {}
        probe = data.get("probe") or {}

        prototype = os.path.join(args.prototypes, PROTOTYPES[state])
        frame = os.path.join(args.frames, FRAMES[state])
        build_comparison(state, png_path, prototype, frame,
                         os.path.join(args.out, f"compare-{state}.png"))

        measured = {}
        bar = frame_of(elements.get("bar"))
        visual = frame_of(elements.get("barVisual"))
        buttons = elements.get("buttons") or []
        buttonFrames = [f for f in (frame_of(entry.get("frame")) for entry in buttons) if f]
        if bar:
            measured["bar"] = bar
        if visual:
            measured["barVisual"] = visual
            measured["handle"] = visual
        if buttonFrames:
            first = buttonFrames[0]
            measured["button"] = first
            heights = sorted(f[3] for f in buttonFrames)
            widths = sorted(f[2] for f in buttonFrames)
            pitches = sorted(buttonFrames[index][1] - buttonFrames[index - 1][1]
                             for index in range(1, len(buttonFrames)))
            measured["buttonWidthMin"] = widths[0]
            measured["buttonWidthMax"] = widths[-1]
            measured["buttonHeightMin"] = heights[0]
            measured["buttonHeightMax"] = heights[-1]
            measured["buttonSizeSpread"] = max(widths[-1] - widths[0], heights[-1] - heights[0])
            measured["buttonPitchMedian"] = pitches[len(pitches) // 2] if pitches else None
        # 「整簇距屏幕右边」按簇的最右边缘算（钮列 + 手柄），不是按钮列自己的 x
        rights = [f[0] + f[2] for f in buttonFrames] + ([visual[0] + visual[2]] if visual else [])
        if rights:
            measured["columnRight"] = CANVAS[0] - max(rights)
        if state == "collapsed":
            prototype_bar = measure_prototype_bar(prototype)
            if prototype_bar:
                measured["prototypeBar"] = prototype_bar

        for item, expected, source in EXPECTED[state]:
            actual = None
            if item == "bar.width":
                actual = (visual or bar or [0, 0, None])[2]
            elif item == "bar.height":
                actual = (visual or bar or [0, 0, 0, None])[3]
            elif item == "button.width":
                actual = measured.get("buttonWidthMin")
            elif item == "button.height":
                actual = measured.get("buttonHeightMin")
            elif item == "button.sizeSpread":
                actual = measured.get("buttonSizeSpread")
            elif item == "button.pitch":
                actual = measured.get("buttonPitchMedian")
            elif item == "bar.rightMargin":
                actual = CANVAS[0] - (visual[0] + visual[2]) if visual else None
            elif item == "panel.coexist":
                panel_open = not isinstance(probe.get("panel"), type(None))
                actual = 1.0 if (panel_open and probe.get("expanded") is True) else 0.0
            elif item == "column.rightMargin":
                actual = measured.get("columnRight")
            elif item == "handle.width" and measured.get("handle"):
                actual = measured["handle"][2]
            elif item == "handle.height" and measured.get("handle"):
                actual = measured["handle"][3]
            elif item == "panel.width":
                panel = frame_of(elements.get("panel"))
                actual = panel[2] if panel else None
            elif item == "panel.height":
                panel = frame_of(elements.get("panel"))
                actual = panel[3] if panel else None
            rows.append({"state": state, "item": item, "expected": expected,
                         "actual": actual, "source": source,
                         "delta": None if actual is None else round(actual - expected, 1)})

        summary = {
            "state": state,
            "probe": probe,
            "measured": {key: [round(v, 1) for v in value] if isinstance(value, list) else value
                         for key, value in measured.items()},
            "compareImage": os.path.join(args.out, f"compare-{state}.png"),
        }
        with open(os.path.join(args.out, f"state-{state}.json"), "w", encoding="utf-8") as handle:
            json.dump(summary, handle, ensure_ascii=False, indent=2)

    with open(os.path.join(args.out, "deltas.json"), "w", encoding="utf-8") as handle:
        json.dump(rows, handle, ensure_ascii=False, indent=2)

    print("| 状态 | 项目 | 期望 pt | 实测 pt | 差值 | 期望来源 |")
    print("| --- | --- | --- | --- | --- | --- |")
    for row in rows:
        actual = "—" if row["actual"] is None else f"{row['actual']:.1f}"
        delta = "—" if row["delta"] is None else f"{row['delta']:+.1f}"
        print(f"| {row['state']} | {row['item']} | {row['expected']:.1f} | {actual} | {delta} | {row['source']} |")


if __name__ == "__main__":
    main()
