#!/usr/bin/env python3
"""Decode the FINAL Vietnamese edition (Pāḷi Dễ Học) body text.

WHY
---
The PDF's main body fonts (GBDFOB+Cambria, GBDGEB+Cambria-Bold, GBDFOB+Calibri
- Type0/CID subsets) have NO ToUnicode CMap, so pdfplumber/pypdf/pdftotext all
emit "(cid:N)" garbage for body text.  Headers, the TOC and the Pali forms in
the declension tables use fonts that DO have ToUnicode, which is why those
extract fine.

The fix measured 2026-09-15: the embedded subsets kept the ORIGINAL system
glyph IDs, and the same fonts are installed on this machine.  So every cid
maps directly through the system font's cmap:

    Cambria        -> C:\\Windows\\Fonts\\Cambria.ttc (fontNumber 0)   [7614 glyphs]
    Cambria-Bold   -> C:\\Windows\\Fonts\\CambriaB.ttf
    Calibri        -> C:\\Windows\\Fonts\\Calibri.ttf

Verified: cid [23,192,144,138] -> "Tính", cid 3 -> space.

Output: data/raw_vi/pages.jsonl  ({"pdf_page", "text"}), readable text for all
771 pages, same shape extract.py/extract_vi.py produce.
"""

from __future__ import annotations

import json
import os
import re
import sys

from fontTools.ttLib import TTFont
import pdfplumber

HERE = os.path.dirname(os.path.abspath(__file__))
PDF_PATH = os.path.join(HERE, "source", "pali_du_hoc_final.pdf")
RAW_DIR = os.path.join(os.path.dirname(os.path.dirname(HERE)), "data", "raw_vi")

CID_RE = re.compile(r"^\(cid:(\d+)\)$")

FAMILY_GID_MAPS = {
    # basefont suffix -> gid -> unicode, filled in main()
}


def build_gid_map(path: str, font_number: int = 0) -> dict[int, str]:
    ttf = TTFont(path, fontNumber=font_number)
    gid2ch: dict[int, str] = {}
    for cp, gname in (ttf.getBestCmap() or {}).items():
        try:
            gid2ch[ttf.getGlyphID(gname)] = chr(cp)
        except Exception:
            continue
    return gid2ch


def decode_page(page, gid_maps: dict[str, dict[int, str]]) -> str:
    """Rebuild the page text from chars, decoding (cid:N) via the family map."""
    chars = page.chars
    if not chars:
        return ""
    # group into lines by vertical position: sort by doctop, merge consecutive
    # chars into one line while their baselines stay within 2.5pt
    ordered = sorted(chars, key=lambda c: (c["doctop"], c["x0"]))
    grouped: list[list] = []
    for c in ordered:
        if grouped and abs(c["doctop"] - grouped[-1][-1]["doctop"]) <= 2.5:
            grouped[-1].append(c)
        else:
            grouped.append([c])
    out_lines = []
    for row in grouped:
        row = sorted(row, key=lambda c: c["x0"])
        buf = []
        prev_x1 = None
        for c in row:
            text = c["text"]
            if text.startswith("(cid:"):
                n = int(text[5:-1])
                fam = c["fontname"].split("+")[-1]
                mapped = gid_maps.get(fam, {}).get(n)
                text = mapped if mapped is not None else ""
            if not text:
                continue
            if prev_x1 is not None and c["x0"] - prev_x1 > 1.2:
                buf.append(" ")                      # inter-glyph gap
            buf.append(text)
            prev_x1 = c["x1"]
        s = "".join(buf).rstrip()
        if s:
            out_lines.append(s)
    return "\n".join(out_lines)


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass

    gid_maps = {
        "Cambria": build_gid_map(r"C:\Windows\Fonts\Cambria.ttc", 0),
        "Cambria-Bold": build_gid_map(r"C:\Windows\Fonts\CambriaB.ttf"),
        "Calibri": build_gid_map(r"C:\Windows\Fonts\Calibri.ttf"),
    }

    out_dir = os.path.join(os.path.dirname(HERE), "..", "data", "raw_vi")
    out_dir = os.path.abspath(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    pali_total = 0
    viet_total = 0
    with pdfplumber.open(PDF_PATH) as pdf:
        total = len(pdf.pages)
        jsonl_path = os.path.join(out_dir, "pages.jsonl")
        with open(jsonl_path, "w", encoding="utf-8") as fh:
            for i, page in enumerate(pdf.pages):
                try:
                    text = decode_page(page, gid_maps)
                except Exception as exc:
                    print("WARNING page %d failed: %s" % (i + 1, exc))
                    text = ""
                fh.write(json.dumps({"pdf_page": i + 1, "text": text},
                                    ensure_ascii=False) + "\n")
                if 50 < i + 1 < 770:
                    pali_total += sum(text.count(c) for c in "āīūṅñṭḍṇḷṃ")
                    viet_total += sum(text.count(c) for c in "ăâêôơư")

    print("pages:", total)
    print("pali diacritics (pp.51-769):", pali_total)
    print("vietnamese marks  (pp.51-769):", viet_total)
    print("wrote:", jsonl_path)
    if pali_total < 5000:
        print("FAIL: too few Pali diacritics", file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
