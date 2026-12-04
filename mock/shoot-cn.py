"""Renders every prototype state to D:\\Open-work\\artifacts\\zcontrol-mock\\<状态名>.png.

`hint` decides the guide window's hint line: "1" keeps it (first look) and "0" shows the steady state after the three
second fade — deterministic for screenshots, while the browser page still fades it by itself.
"""

import subprocess
from pathlib import Path

CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
HTML = Path(r"D:\Open-work\artifacts\zcontrol-mock\mock.html")
OUT = Path(r"D:\Open-work\artifacts\zcontrol-mock")

# name, state id, virtual-time budget, guide hint (1 = visible, 0 = faded)
STATES = [
    ("默认侧边栏", "default", 4200, "0"),
    ("两列按钮", "columns", 4200, "0"),
    ("长按菜单", "menu", 4200, "0"),
    ("控制面板-1-键盘方向游戏操作", "panel1", 4200, "0"),
    ("控制面板-2-键区F1F12", "panel2", 4200, "0"),
    ("控制面板-3-实用工具含攻略", "panel3", 4200, "0"),
    ("悬浮图标", "float", 4200, "0"),
    ("悬浮图标展开", "floatOpen", 4200, "0"),
    ("攻略浮窗-长条图", "guideImage", 4200, "0"),
    ("攻略浮窗-长条图-提示可见", "guideImage", 300, "1"),
    ("攻略浮窗-PDF", "guidePdf", 4200, "0"),
    ("攻略浮窗-网页", "guideWeb", 4200, "0"),
    ("攻略侧栏", "guideSide", 4200, "0"),
    ("攻略胶囊", "guideCapsule", 4200, "0"),
    ("攻略胶囊菜单", "guideMenu", 4200, "0"),
]


def main() -> int:
    if not HTML.is_file():
        print("missing", HTML)
        return 2
    failures = 0
    for name, state, budget, hint in STATES:
        target = OUT / f"{name}.png"
        url = HTML.as_uri() + f"?shot=1&hint={hint}#{state}"
        completed = subprocess.run([
            str(CHROME), "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--force-device-scale-factor=1", "--default-background-color=00000000",
            f"--virtual-time-budget={budget}",
            "--window-size=1565,720", f"--screenshot={target}", url,
        ], capture_output=True, text=True, timeout=120)
        if not target.is_file():
            print("FAIL", name, completed.stderr[-200:])
            failures += 1
            continue
        print(f"{target.name} {target.stat().st_size} bytes")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
