#!/usr/bin/env python3
"""Normalized containment check that exported HTML contains ime_shim.js."""

import os
import re
import sys


def normalize_js(source: str) -> str:
    # Strip block comments /* ... */
    clean = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    # Collapse multiple whitespace characters into a single space
    lines = [line.strip() for line in clean.splitlines() if line.strip()]
    return re.sub(r"\s+", " ", " ".join(lines)).strip()


def check_embedded(html_path: str, shim_path: str) -> int:
    if not os.path.exists(html_path):
        print(f"Error: HTML file not found: {html_path}", file=sys.stderr)
        return 1
    if not os.path.exists(shim_path):
        print(f"Error: Shim file not found: {shim_path}", file=sys.stderr)
        return 1

    with open(html_path, "r", encoding="utf-8") as f:
        html_content = f.read()

    with open(shim_path, "r", encoding="utf-8") as f:
        shim_content = f.read()

    norm_html = normalize_js(html_content)
    norm_shim = normalize_js(shim_content)

    if norm_shim in norm_html:
        print(f"PASS: ime_shim.js is properly embedded in {html_path}")
        return 0
    else:
        print(f"FAIL: ime_shim.js not found in {html_path}", file=sys.stderr)
        print(f"  Shim length: {len(norm_shim)}, HTML length: {len(norm_html)}", file=sys.stderr)
        return 1


def main() -> None:
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} <index.html> <ime_shim.js>")
        sys.exit(1)

    exit_code = check_embedded(sys.argv[1], sys.argv[2])
    sys.exit(exit_code)


if __name__ == "__main__":
    main()
