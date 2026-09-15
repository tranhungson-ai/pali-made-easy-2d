#!/usr/bin/env python3
"""Extract the FINAL Vietnamese edition (Pāḷi Dễ Học, 771 pp) into raw text.

Companion to extract.py, which is tuned to the English original (327 pp,
lessons on pp. 14-62).  This one writes a SEPARATE raw dir so the English
raw data stays intact:

    data/raw_vi/pages.jsonl      - one {"pdf_page","text"} per page
    data/raw_vi/toc_10_20.txt    - the TOC dump (lesson map)

Layout facts for this edition (measured 2026-09-15):
- 771 pages; bilingual layout (English page, then its Vietnamese page).
- Lesson headings appear as "BÀI HỌC N" (Vietnamese pages) and
  "LESSON N" (English pages); first occurrences start at PDF page ~51.
- Front matter is Roman-numbered; first real lesson content ~PDF p.51.
"""

from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
DEFAULT_PDF = os.path.join(HERE, "source", "pali_du_hoc_final.pdf")
RAW_DIR = os.path.join(PROJECT_ROOT, "data", "raw_vi")

DIACRITICS = "āīūṅñṭḍṇḷṃĀĪŪÑṬḌḶṂ"
VIET = "ăâđêôơưĂÂĐÊÔƯ"


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass

    import pdfplumber

    os.makedirs(RAW_DIR, exist_ok=True)
    pages: list[str] = []
    with pdfplumber.open(DEFAULT_PDF) as pdf:
        total = len(pdf.pages)
        print("pages total:", total)
        for page in pdf.pages:
            try:
                pages.append(page.extract_text() or "")
            except Exception as exc:                      # pragma: no cover
                print("WARNING page failed:", exc)
                pages.append("")

    jsonl_path = os.path.join(RAW_DIR, "pages.jsonl")
    with open(jsonl_path, "w", encoding="utf-8") as fh:
        for i, text in enumerate(pages):
            fh.write(json.dumps({"pdf_page": i + 1, "text": text},
                                ensure_ascii=False) + "\n")

    body = "\n".join(pages[14:770])          # skip front matter scans
    tally = {c: body.count(c) for c in DIACRITICS if body.count(c)}
    viet = sum(body.count(c) for c in VIET)
    print("pages text:", sum(len(t) for t in pages))
    print("pali diacritics:", sum(tally.values()))
    print("vietnamese marks:", viet)
    print("U+FFFD:", body.count("\ufffd"))
    print("wrote:", jsonl_path)

    if sum(tally.values()) < 5000:
        print("FAIL: too few Pali diacritics - check pdfplumber output",
              file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
