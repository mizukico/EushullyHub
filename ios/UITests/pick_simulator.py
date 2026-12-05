#!/usr/bin/env python3
"""Print the UDID of a usable iPhone simulator.

Uses the newest installed iOS runtime and prefers a current iPhone name, so the run does not depend on
guessing which device Apple ships with this Xcode. Optionally takes a `simctl list devices available -j`
dump as the first argument; otherwise it asks simctl itself.
"""
import json
import subprocess
import sys

PREFERRED = ["iPhone 17", "iPhone 17 Pro", "iPhone 17 Pro Max", "iPhone 16", "iPhone 16 Pro", "iPhone 15"]


def runtime_version(runtime: str):
    """com.apple.CoreSimulator.SimRuntime.iOS-26-0 -> (26, 0)."""
    tail = runtime.split("iOS-")[-1]
    return tuple(int(part) for part in tail.split("-") if part.isdigit()) or (0,)


def load(path: str):
    if path:
        with open(path, "r", encoding="utf-8") as handle:
            return json.load(handle)
    output = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "-j"],
                            capture_output=True, text=True, check=True).stdout
    return json.loads(output)


def main():
    data = load(sys.argv[1] if len(sys.argv) > 1 else "")
    candidates = []
    for runtime, devices in data.get("devices", {}).items():
        if ".iOS-" not in runtime:
            continue
        iphones = [device for device in devices
                   if device.get("name", "").startswith("iPhone") and device.get("isAvailable", True)]
        if iphones:
            candidates.append((runtime_version(runtime), runtime, iphones))
    if not candidates:
        sys.exit("no available iPhone simulator")

    candidates.sort(key=lambda entry: entry[0])
    _, runtime, iphones = candidates[-1]
    by_name = {device["name"]: device for device in iphones}
    chosen = next((by_name[name] for name in PREFERRED if name in by_name), iphones[0])
    print(f"# {runtime} {chosen['name']}", file=sys.stderr)
    print(chosen["udid"])


if __name__ == "__main__":
    main()
