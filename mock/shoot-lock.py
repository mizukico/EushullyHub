"""Renders the 10 layout-lock screenshots at 3x (2622 x 1206) and writes measure.json.

The page (`mock/layout-lock.html`) lays the implementation's point values out on an 874 x 402 pt canvas with the same
rules the Swift uses (docked edge -> open to the inside, flip + clamp for the floating form and the menu, dialogue band
kept clear). 3x gives 2622 x 1206, the iPhone's physical resolution.
"""

import json
import subprocess
from pathlib import Path

CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
PAGE = Path(r"D:\Open-work\bots\eushullyhub\mock\layout-lock.html")
OUT = Path(r"D:\Open-work\artifacts\zcontrol-lock")

STATES = [
    ("01-贴右", "dock-right"),
    ("02-贴左", "dock-left"),
    ("03-贴上", "dock-top"),
    ("04-贴下", "dock-bottom"),
    ("05-悬浮贴右上角", "float-expand"),
    ("06-贴右展开-单侧朝内", "expand"),
    ("07-长按菜单-内侧7项", "menu"),
    ("08-控制面板", "panel"),
    ("09-修改器玻璃sheet", "sheet"),
    ("10-攻略浮窗与胶囊", "guide"),
]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    failures = 0
    for name, state in STATES:
        target = OUT / f"{name}.png"
        url = PAGE.as_uri() + f"#{state}"
        completed = subprocess.run([
            str(CHROME), "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--force-device-scale-factor=3", "--default-background-color=00000000",
            "--virtual-time-budget=1200",
            "--window-size=874,402", f"--screenshot={target}", url,
        ], capture_output=True, text=True, timeout=120)
        if not target.is_file():
            print("FAIL", name, completed.stderr[-200:])
            failures += 1
            continue
        print(f"{target.name} {target.stat().st_size} bytes")

    # measure.json: expected vs measured for every measured control, straight out of the page.
    dom = subprocess.run([
        str(CHROME), "--headless=new", "--disable-gpu", "--dump-dom",
        "--virtual-time-budget=1500", PAGE.as_uri() + "?measure=1",
    ], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120).stdout
    marker = '<pre id="measure-out">'
    start = dom.find(marker)
    if start < 0:
        print("FAIL measure: no output element")
        return 1
    start += len(marker)
    end = dom.find("</pre>", start)
    payload = dom[start:end].replace("&quot;", '"').replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">")
    data = json.loads(payload)
    (OUT / "measure.json").write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    print("measure.json bytes", (OUT / "measure.json").stat().st_size, "controls", len(data["controls"]))
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
