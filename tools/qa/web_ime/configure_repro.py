#!/usr/bin/env python3
"""Configure repro export_presets.cfg between stock and shim variants."""

import argparse
import os
import re
import sys

DEFAULT_PRESET = os.path.join(os.path.dirname(__file__), "repro", "export_presets.cfg")
DEFAULT_SHIM = os.path.join(os.path.dirname(__file__), "ime_shim.js")


def minify_js(source: str) -> str:
    # Remove block comments /* ... */
    clean = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    # Strip each line and join with single space
    lines = [line.strip() for line in clean.splitlines() if line.strip()]
    one_line = re.sub(r"\s+", " ", " ".join(lines)).strip()
    return one_line


def configure(mode: str, preset_path: str = DEFAULT_PRESET, shim_path: str = DEFAULT_SHIM) -> None:
    if not os.path.exists(preset_path):
        print(f"Error: preset file not found: {preset_path}", file=sys.stderr)
        sys.exit(1)

    with open(preset_path, "r", encoding="utf-8") as f:
        content = f.read()

    if mode == "stock":
        new_head = 'html/head_include=""'
    elif mode == "shim":
        if not os.path.exists(shim_path):
            print(f"Error: shim file not found: {shim_path}", file=sys.stderr)
            sys.exit(1)
        with open(shim_path, "r", encoding="utf-8") as f:
            shim_src = f.read()
        minified = minify_js(shim_src)
        new_head = f'html/head_include="<script>{minified}</script>"'
    else:
        print(f"Error: unknown mode: {mode}", file=sys.stderr)
        sys.exit(1)

    pattern = r'html/head_include=.*'
    if not re.search(pattern, content):
        print("Error: html/head_include not found in preset file", file=sys.stderr)
        sys.exit(1)

    updated = re.sub(pattern, lambda _: new_head, content)
    with open(preset_path, "w", encoding="utf-8") as f:
        f.write(updated)

    print(f"Successfully configured repro preset for: {mode}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Configure repro export_presets.cfg variant")
    parser.add_argument("mode", choices=["stock", "shim"], help="Preset variant: stock or shim")
    parser.add_argument("--preset", default=DEFAULT_PRESET, help="Path to repro export_presets.cfg")
    parser.add_argument("--shim", default=DEFAULT_SHIM, help="Path to ime_shim.js")
    args = parser.parse_args()

    configure(args.mode, args.preset, args.shim)


if __name__ == "__main__":
    main()
