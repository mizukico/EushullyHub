#!/usr/bin/env python3
"""Collect the `ours-<state>.png|json` attachments into artifacts/ours/<state>.png|json.

`xcresulttool export attachments` writes opaque UUID file names and a manifest that keeps the human name,
so this renames them back. Runs in the workflow right after the export.
"""
import argparse
import json
import os
import shutil


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    os.makedirs(args.out, exist_ok=True)
    if not os.path.isfile(args.manifest):
        print(f"no manifest at {args.manifest}: nothing captured")
        return

    with open(args.manifest, "r", encoding="utf-8") as handle:
        entries = json.load(handle)

    written = []
    for entry in entries if isinstance(entries, list) else []:
        for attachment in entry.get("attachments") or []:
            suggested = str(attachment.get("suggestedHumanReadableName") or "")
            exported = str(attachment.get("exportedFileName") or "")
            if not suggested.startswith("ours-") or not exported:
                continue
            # "ours-collapsed_0_<uuid>.png" -> "ours-collapsed.png"；"…_0_<uuid>.json" -> "…json"
            name = suggested.split("_0_")[0]
            suffix = suggested.rsplit(".", 1)[-1].lower() if "." in suggested else "txt"
            name = f"{name}.{suffix}"
            source = os.path.join(args.source, exported)
            if not os.path.isfile(source):
                continue
            shutil.copyfile(source, os.path.join(args.out, name))
            written.append(name)

    print("collected:", sorted(written) or "nothing")
    if not written:
        raise SystemExit("no ours-*.png/json attachment was exported")


if __name__ == "__main__":
    main()
