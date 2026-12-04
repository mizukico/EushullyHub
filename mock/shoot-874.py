"""Renders the implementation's device-size preview (874 x 402 pt) from the approved prototype.

The prototype is drawn in a 1565 x 720 design space; the implementation multiplies every value by
`screen width / 1565` (an iPhone gives 0.5585). Scaling the whole prototype canvas by that factor shows exactly what the
implementation's numbers produce, which is what the interface review compares against the device.

Usage: py -3 shoot-874.py
"""

import math
import subprocess
from pathlib import Path

CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
MOCK = Path(r"D:\Open-work\artifacts\zcontrol-mock\mock.html")
SCALED = Path(r"D:\Open-work\artifacts\zcontrol-mock\mock-874.html")
OUT = Path(r"D:\Open-work\artifacts\zcontrol-mock\实现预览-874")

DESIGN_W, DESIGN_H = 1565, 720
DEVICE_W = 874
SCALE = DEVICE_W / DESIGN_W
DEVICE_H = round(DESIGN_H * SCALE)

STATES = [
    ("874-01-默认侧边栏", "default"),
    ("874-02-两列按钮", "columns"),
    ("874-03-长按菜单", "menu"),
    ("874-04-控制面板-实用工具", "panel3"),
    ("874-05-攻略浮窗-长条图", "guideImage"),
    ("874-06-攻略胶囊菜单", "guideMenu"),
]


def build_scaled_page() -> None:
    text = MOCK.read_text(encoding="utf-8")
    # Four edge moves now: the implementation gained "移至右边缘".
    if "移至右边缘" not in text:
        text = text.replace(
            '<div class="item"><span class="icon">←</span>移至左边缘</div>',
            '<div class="item"><span class="icon">←</span>移至左边缘</div>\n'
            '    <div class="item"><span class="icon">→</span>移至右边缘</div>',
            1,
        )
    override = f"""
  <style>
    /* The device-size preview: the whole design canvas scaled by the same factor the Swift implementation uses. */
    html, body {{ width: {DEVICE_W}px; height: {DEVICE_H}px; overflow: hidden; background: #05070b; }}
    body {{ display: block; }}
    .stage {{ transform: scale({SCALE:.6f}); transform-origin: top left; }}
  </style>
"""
    text = text.replace("</head>", override + "</head>", 1)
    SCALED.write_text(text, encoding="utf-8")


def main() -> int:
    build_scaled_page()
    OUT.mkdir(parents=True, exist_ok=True)
    failures = 0
    for name, state in STATES:
        target = OUT / f"{name}.png"
        url = SCALED.as_uri() + f"?shot=1&hint=0#{state}"
        completed = subprocess.run([
            str(CHROME), "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--force-device-scale-factor=1", "--default-background-color=00000000",
            "--virtual-time-budget=4200",
            f"--window-size={DEVICE_W},{DEVICE_H}",
            f"--screenshot={target}", url,
        ], capture_output=True, text=True, timeout=120)
        if not target.is_file():
            print("FAIL", name, completed.stderr[-200:])
            failures += 1
            continue
        print(f"{target.name} {target.stat().st_size} bytes")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
