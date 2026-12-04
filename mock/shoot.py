"""Screenshots every state of the clickable prototype into D:\\Open-work\\artifacts\\zcontrol-mock."""

import subprocess
from pathlib import Path

CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
HTML = Path(r"D:\Open-work\bots\eushullyhub\mock\zcontrol-prototype.html")
OUT = Path(r"D:\Open-work\artifacts\zcontrol-mock")

STATES = [
    ("01-default-sidebar", "default"),
    ("02-columns-squircle", "columns"),
    ("03-longpress-menu", "menu"),
    ("04-panel-1-keys-dpad-actions", "panel1"),
    ("05-panel-2-keyblock-fkeys", "panel2"),
    ("06-panel-3-utilities-guide", "panel3"),
    ("07-floating-capsule", "float"),
    ("08-floating-open", "floatOpen"),
    ("09-guide-window-image", "guideImage"),
    ("10-guide-window-pdf", "guidePdf"),
    ("11-guide-window-web", "guideWeb"),
    ("12-guide-side-panel", "guideSide"),
    ("13-guide-capsule", "guideCapsule"),
    ("14-guide-capsule-menu", "guideMenu"),
]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    failures = 0
    for name, state in STATES:
        target = OUT / f"{name}.png"
        url = HTML.as_uri() + f"?shot=1#{state}"
        completed = subprocess.run([
            str(CHROME), "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--force-device-scale-factor=1", "--default-background-color=00000000",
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
