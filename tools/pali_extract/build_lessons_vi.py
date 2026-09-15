#!/usr/bin/env python3
"""Build per-lesson drafts from the FINAL Vietnamese edition (Pāḷi Dễ Học).

Same philosophy as build_lessons.py but reads data/raw_vi/pages.jsonl
(decoder output from decode_vi.py) and keys lessons on the Vietnamese
headings "BÀI HỌC N".  The running header "Bài Học N, ..." (mixed case,
trailing text) is deliberately NOT a lesson heading.

Output: data/lessons_vi/lesson_NN.draft.json  (does not touch data/lessons)
        tools/pali_extract/out/digest_vi_NN_MM.txt

Usage:
    python tools/pali_extract/build_lessons_vi.py                # all lessons
    python tools/pali_extract/build_lessons_vi.py --from 21 --to 30
"""

from __future__ import annotations

import argparse
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
RAW_PATH = os.path.join(PROJECT_ROOT, "data", "raw_vi", "pages.jsonl")
LESSON_DIR = os.path.join(PROJECT_ROOT, "data", "lessons_vi")
OUT_DIR = os.path.join(HERE, "out")

LESSON_RE = re.compile(r"^\s*BÀI HỌC\s+(\d{1,2})\s*$", re.M)
PAGE_NO_RE = re.compile(r"^\d{1,3}$")
GRAMMAR_NUM_RE = re.compile(r"^(\d{1,3})\.\s+(.*)$")
ANSWER_PTR_RE = re.compile(r"Bài Giải\s+(\d{1,2}),\s*tr\.\s*(\d{1,4})")


def load_pages() -> dict[int, str]:
    pages: dict[int, str] = {}
    with open(RAW_PATH, encoding="utf-8") as fh:
        for line in fh:
            rec = json.loads(line)
            pages[rec["pdf_page"]] = rec["text"]
    return pages


def lesson_map(pages: dict[int, str]) -> dict[int, int]:
    """lesson number -> first content page (TOC pages < 30 excluded)."""
    starts: dict[int, int] = {}
    for n in sorted(pages):
        if n < 30:
            continue
        for m in LESSON_RE.finditer(pages[n]):
            k = int(m.group(1))
            starts.setdefault(k, n)
    return starts


def split_lesson_text(pages: dict[int, str], starts: dict[int, int],
                      num: int) -> tuple[str, list[int]]:
    """Full text of lesson num (start page until the next lesson's start,
    never past the answer-key section at PDF 477)."""
    next_start = None
    for other, page in starts.items():
        if other > num and (next_start is None or page < next_start):
            next_start = page
    if next_start is None:
        next_start = 772
    next_start = min(next_start, 477)
    buf, pages_used = [], []
    for n in range(starts[num], next_start):
        t = pages.get(n, "")
        if t.strip():
            buf.append(t)
            pages_used.append(n)
    return "\n".join(buf), pages_used


def parse_lesson(text: str, pages: list[int], num: int) -> dict:
    lines = [s.strip() for s in text.splitlines()
             if s.strip() and not PAGE_NO_RE.match(s.strip())]
    # split off running headers ("Bài Học N, ...tr.") - but keep the
    # Bài Giải pointer each header carries
    answer_ptrs: list[str] = []
    body: list[str] = []
    for s in lines:
        if re.match(r"^Bài Học\s+\d{1,2},", s) or re.match(r"^Lesson\s+\d+,", s):
            if "Bài Giải" in s:
                answer_ptrs.append(s)
            continue
        body.append(s)

    title = body[0] if body else ""
    sections = []
    cur_num, cur_buf = None, []
    for s in body[1:]:
        m = re.match(r"^(\d{1,3})\.\s+(.*)$", s)
        if m:
            if cur_num is not None:
                sections.append({"ref": f"§{cur_num}", "text": " ".join(cur_buf).strip()})
            cur_num, cur_buf = m.group(1), [m.group(2)]
        elif cur_num is not None:
            cur_buf.append(s)
    if cur_num is not None:
        sections.append({"ref": f"§{cur_num}", "text": " ".join(cur_buf).strip()})

    answer_ptr = None
    for s in body:
        m = re.search(r"Bài Giải\s+(\d{1,2}),\s*tr\.\s*(\d{1,4})", s)
        if m:
            answer_ptr = {"lesson": int(m.group(1)), "trang": int(m.group(2))}
            break
    if answer_ptr is None and answer_ptrs:
        m = re.search(r"Bài Giải\s+(\d{1,2}),\s*tr\.\s*(\d{1,4})", answer_ptrs[0])
        if m:
            answer_ptr = {"lesson": int(m.group(1)), "trang": int(m.group(2))}

    return {
        "schema_version": 1,
        "id": f"lesson_{num:02d}",
        "number": num,
        "title_vi": title,
        "title_en": "",
        "status": "draft",
        "source": {"pdf_pages": pages, "kind": "vi_final"},
        "content_notes": [],
        "grammar": sections,
        "tables": [],
        "vocabulary": [],
        "exercises": [],
        "drills": [],
        "answer_key": answer_ptr,
        "needs_review": True,
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--from", dest="first", type=int, default=1)
    ap.add_argument("--to", dest="last", type=int, default=36)
    args = ap.parse_args()

    os.makedirs(LESSON_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    pages = load_pages()
    starts = lesson_map(pages)

    written = []
    for num in sorted(k for k in starts if args.first <= k <= args.last):
        text, pages_used = split_lesson_text(pages, starts, num)
        data = parse_lesson(text, pages_used, num)
        path = os.path.join(LESSON_DIR, f"lesson_{num:02d}.draft.json")
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(data, fh, ensure_ascii=False, indent=2)
        written.append((num, len(data["grammar"]), len(pages_used), path))

    print(f"{'bài':>5} {'§grammar':>8} {'pages':>6}  file")
    for num, ng, np_, path in written:
        print(f"{num:>5} {ng:>8} {np_:>6}  {os.path.basename(path)}")


if __name__ == "__main__":
    main()
