#!/usr/bin/env python3
"""Extract *Pali Made Easy* (Ananda Metteyya) into raw text for the game pipeline.

WHY THIS SCRIPT EXISTS / DO NOT "SIMPLIFY" IT
---------------------------------------------
The obvious tool, ``pdftotext`` (xpdf/Poppler), SILENTLY DROPS EVERY PALI
DIACRITIC on this book.  The PDF draws the diacritic glyphs with Type0 /
Identity-H subset fonts (C2_0, C2_1) whose glyph ids only resolve through a
ToUnicode CMap.  pdftotext ignores that mapping here, so:

    correct  ->  what pdftotext returns
    tiṭṭhati ->  tihanti      (ṭ lost)
    gacchāma ->  gacchma      (ā lost)
    suṇanti  ->  suanti       (ṇ lost)
    a ā i ī u ū e o -> a i  ueo

Verified: the CMaps are complete and correct, e.g.
    <0197> -> U+0101 ā      <012B> -> ī        <016B> -> ū
    <1E45> -> ṅ             <1E47> -> ṇ        <1E6D> -> ṭ
    <1E0D> -> ḍ             <1E37> -> ḷ        <1E43> -> ṃ
so ``pdfplumber`` (which honours ToUnicode) recovers the text exactly.

Requirements: pdfplumber.  Never substitute pdftotext.
"""

from __future__ import annotations

import argparse
import json
import os
import sys

# --- fixed layout facts about this specific book -------------------------
TOTAL_PAGES = 327
FIRST_TEXT_PAGE = 11      # pages 1-10 are page scans with no text layer
LESSON_FIRST_PAGE = 14    # LESSON 1
LESSON_LAST_PAGE = 62     # end of LESSON 20 (LESSON 21 starts on p.63)

DIACRITICS = "āīūṅñṭḍṇḷṃĀĪŪÑṬḌḶṂ"

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
DEFAULT_PDF = os.path.join(HERE, "source", "pali-made-easy.pdf")
RAW_DIR = os.path.join(PROJECT_ROOT, "data", "raw")


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def extract(pdf_path: str, layout: bool) -> list[str]:
    try:
        import pdfplumber
    except ImportError:
        fail("pdfplumber is required (pip install pdfplumber). "
             "Do NOT fall back to pdftotext: it destroys Pali diacritics.")

    pages: list[str] = []
    with pdfplumber.open(pdf_path) as pdf:
        if len(pdf.pages) != TOTAL_PAGES:
            print(f"WARNING: expected {TOTAL_PAGES} pages, found {len(pdf.pages)}")
        for page in pdf.pages:
            try:
                text = page.extract_text(layout=layout) or ""
            except Exception as exc:                      # pragma: no cover
                print(f"WARNING: page failed to extract: {exc}")
                text = ""
            pages.append(text)
    return pages


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pdf", default=DEFAULT_PDF, help="path to the source PDF")
    ap.add_argument("--out", default=RAW_DIR, help="output directory for raw text")
    ap.add_argument("--layout", action="store_true",
                    help="use pdfplumber layout mode (default: positional)")
    args = ap.parse_args()

    if not os.path.isfile(args.pdf):
        fail(f"source PDF not found: {args.pdf}")

    os.makedirs(args.out, exist_ok=True)
    pages = extract(args.pdf, args.layout)

    # 1. per-page JSONL - the durable intermediate every later step reads
    jsonl_path = os.path.join(args.out, "pages.jsonl")
    with open(jsonl_path, "w", encoding="utf-8") as fh:
        for i, text in enumerate(pages):
            fh.write(json.dumps({"pdf_page": i + 1, "text": text},
                                ensure_ascii=False) + "\n")

    # 2. human-readable verbatim dumps
    def dump(name: str, first: int, last: int) -> str:
        buf = []
        for i in range(first - 1, last):
            buf.append(f"\n===== PDF PAGE {i + 1} =====\n{pages[i]}")
        blob = "".join(buf)
        with open(os.path.join(args.out, name), "w", encoding="utf-8") as fh:
            fh.write(blob)
        return blob

    front = dump("frontmatter_11_13.txt", FIRST_TEXT_PAGE, LESSON_FIRST_PAGE - 1)
    lessons = dump("lessons_01_20.txt", LESSON_FIRST_PAGE, LESSON_LAST_PAGE)

    # 3. report - this is the check that proves diacritics survived
    tally = {c: lessons.count(c) for c in DIACRITICS if lessons.count(c)}
    print(f"pdf            : {args.pdf}")
    print(f"pages total    : {len(pages)}")
    print(f"pages 1-10 text: {sum(len(t) for t in pages[:10])} chars "
          f"(expected 0 - they are scans)")
    print(f"frontmatter    : pages {FIRST_TEXT_PAGE}-{LESSON_FIRST_PAGE - 1}, "
          f"{len(front)} chars")
    print(f"lessons        : pages {LESSON_FIRST_PAGE}-{LESSON_LAST_PAGE}, "
          f"{len(lessons)} chars")
    print(f"diacritics     : {tally}")
    print(f"total diacritics: {sum(tally.values())}")
    print(f"U+FFFD         : {lessons.count(chr(0xFFFD))}")
    print(f"wrote          : {jsonl_path}")
    print(f"wrote          : {os.path.join(args.out, 'frontmatter_11_13.txt')}")
    print(f"wrote          : {os.path.join(args.out, 'lessons_01_20.txt')}")

    if sum(tally.values()) < 1000:
        fail("too few diacritics recovered - extraction is wrong. "
             "Check that pdfplumber (not pdftotext) produced this output.")


if __name__ == "__main__":
    main()