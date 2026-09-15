#!/usr/bin/env python3
"""Split the raw extraction into per-lesson draft JSON.

Input : data/raw/pages.jsonl   (written by extract.py)
Output: data/lessons/lesson_XX.draft.json   (draft - needs human curation)
        tools/pali_extract/out/digest_lessons_XX_YY.txt  (curation digest)

The draft is deliberately conservative: anything it cannot parse with
confidence is marked "needs_review" instead of being guessed.  A human (or a
careful curator pass) turns the draft into data/lessons/lesson_XX.json.

Line-break hyphenation is repaired when joining wrapped lines, which is how the
book splits words such as "Apagac-/chāmi" across lines.  Real hyphens that
occur inside a line (e.g. "-mi", "pāṭha-sālā") are preserved.
"""

from __future__ import annotations

import argparse
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
RAW_DIR = os.path.join(PROJECT_ROOT, "data", "raw")
LESSON_DIR = os.path.join(PROJECT_ROOT, "data", "lessons")
OUT_DIR = os.path.join(HERE, "out")

LESSON_RE = re.compile(r"^LESSON\s+(\d+)\s*$")
PART_RE = re.compile(r"^\(([a-z])\)\s*(.*)$")
NUM_ITEM_RE = re.compile(r"(\d{1,2})\.\s+")
PAGE_NO_RE = re.compile(r"^\d{1,3}$")
EXERCISE_RE = re.compile(r"^(Exercises?|EXERCISE)\s*$")

# headings that introduce a vocabulary block inside a lesson
VOCAB_HEADINGS = {
    "vocabulary", "nouns", "verbs", "adjectives", "adverbs", "pronouns",
    "masculine nouns", "feminine nouns", "neuter nouns",
    "indeclinables", "participles",
}


def load_pages(first: int, last: int) -> list[tuple[int, list[str]]]:
    """Return [(pdf_page, [clean lines])] for the requested page range."""
    out = []
    with open(os.path.join(RAW_DIR, "pages.jsonl"), encoding="utf-8") as fh:
        for line in fh:
            rec = json.loads(line)
            n = rec["pdf_page"]
            if not (first <= n <= last):
                continue
            lines = []
            for raw in rec["text"].splitlines():
                s = raw.strip()
                if not s or PAGE_NO_RE.match(s):
                    continue          # blank line or printed page number
                lines.append(s)
            out.append((n, lines))
    return out


def join_wrapped(lines: list[str]) -> list[str]:
    """Rejoin lines the PDF wrapped, repairing end-of-line hyphenation."""
    joined: list[str] = []
    for s in lines:
        if not joined:
            joined.append(s)
            continue
        prev = joined[-1]
        if prev.endswith("-"):
            joined[-1] = prev[:-1] + s          # de-hyphenate a split word
        elif prev.endswith((",", ";", ":")) or s[:1].islower():
            joined[-1] = prev + " " + s         # continuation of the same item
        else:
            joined.append(s)
    return joined


def smart_join(lines: list[str]) -> str:
    """Join wrapped lines, repairing end-of-line hyphenation.

    Used for grammar paragraphs, where the PDF breaks words such as
    "termina-/tions".  Only a hyphen that ends a line is removed; hyphens that
    occur inside a line (e.g. "-mi", "pāṭha-sālā") are preserved.
    """
    out = ""
    for s in lines:
        if not out:
            out = s
        elif out.endswith("-"):
            out = out[:-1] + s
        else:
            out = out + " " + s
    return out


def split_numbered(block: list[str]) -> list[str]:
    """Split a numbered exercise block ('1. .. 2. ..') into item strings."""
    text = " ".join(block)
    parts = NUM_ITEM_RE.split(text)
    items = []
    # parts = ['', '1', 'text1', '2', 'text2', ...]
    for i in range(1, len(parts) - 1, 2):
        body = parts[i + 1].strip()
        if body:
            items.append(body)
    return items


def parse_lesson(lines: list[str], pages: list[int]) -> dict:
    # split body vs exercises
    ex_idx = None
    for i, s in enumerate(lines):
        if EXERCISE_RE.match(s):
            ex_idx = i
            break
    body = lines if ex_idx is None else lines[:ex_idx]
    ex_lines = [] if ex_idx is None else lines[ex_idx + 1:]

    # title = leading non-recipe lines before the first numbered paragraph
    title_lines = []
    for s in body:
        if re.match(r"^\d{1,3}\.\s", s):
            break
        title_lines.append(s)

    # numbered grammar paragraphs
    sections = []
    cur_num, cur_buf = None, []
    for s in body:
        m = re.match(r"^(\d{1,3})\.\s+(.*)$", s)
        if m:
            if cur_num is not None:
                sections.append({"ref": f"§{cur_num}", "text": smart_join(cur_buf).strip()})
            cur_num, cur_buf = m.group(1), [m.group(2)]
        elif cur_num is not None:
            cur_buf.append(s)
    if cur_num is not None:
        sections.append({"ref": f"§{cur_num}", "text": smart_join(cur_buf).strip()})

    # vocabulary blocks
    vocab_raw = []
    grab = False
    for s in body:
        low = s.lower().rstrip(":")
        if low in VOCAB_HEADINGS:
            grab = True
            continue
        if grab:
            if re.match(r"^\d{1,3}\.\s", s) or low in ("declension", "conjugation"):
                grab = False
                continue
            vocab_raw.append(s)

    # exercises: parts, then items
    parts = []
    cur = None
    for s in ex_lines:
        m = PART_RE.match(s)
        if m:
            if cur:
                parts.append(cur)
            cur = {"part": m.group(1), "header": m.group(2).strip(), "raw": []}
        elif cur is not None:
            cur["raw"].append(s)
    if cur:
        parts.append(cur)

    exercises = []
    for p in parts:
        block = join_wrapped(p["raw"])
        items = split_numbered(block)
        exercises.append({
            "part": p["part"],
            "header": p["header"],
            "items": items,
            "items_raw": block,
            "needs_review": not items,
        })

    return {
        "schema_version": 1,
        "id": None,                      # filled by caller
        "number": None,
        "title_en": " / ".join(title_lines[:2]),
        "title_vi": "",
        "status": "draft",
        "source": {"pdf_pages": pages},
        "content_notes": [],
        "grammar": sections,
        "tables": [],
        "vocabulary": [],
        "vocabulary_raw": vocab_raw,
        "exercises": exercises,
        "drills": [],
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--first", type=int, default=14)
    ap.add_argument("--last", type=int, default=62)
    ap.add_argument("--digest-from", type=int, default=1)
    ap.add_argument("--digest-to", type=int, default=5)
    args = ap.parse_args()

    os.makedirs(LESSON_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)

    # lesson -> (lines, pages)
    buckets: dict[int, dict] = {}
    current = None
    for page_no, lines in load_pages(args.first, args.last):
        for s in lines:
            m = LESSON_RE.match(s)
            if m:
                num = int(m.group(1))
                current = buckets.setdefault(num, {"lines": [], "pages": []})
                continue
            if current is None:
                continue
            current["lines"].append(s)
            if page_no not in current["pages"]:
                current["pages"].append(page_no)

    written = []
    for num in sorted(buckets):
        data = parse_lesson(buckets[num]["lines"], buckets[num]["pages"])
        data["number"] = num
        data["id"] = f"lesson_{num:02d}"
        path = os.path.join(LESSON_DIR, f"lesson_{num:02d}.draft.json")
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(data, fh, ensure_ascii=False, indent=2)
        written.append((num, path, len(data["exercises"]),
                        sum(len(e["items"]) for e in data["exercises"])))

    print(f"{'lesson':>7} {'parts':>6} {'items':>6}  file")
    for num, path, nparts, nitems in written:
        flag = "  <-- digest" if args.digest_from <= num <= args.digest_to else ""
        print(f"{num:>7} {nparts:>6} {nitems:>6}  {os.path.basename(path)}{flag}")

    # curation digest for the vertical-slice lessons
    dg = []
    for num in sorted(buckets):
        if not (args.digest_from <= num <= args.digest_to):
            continue
        data = parse_lesson(buckets[num]["lines"], buckets[num]["pages"])
        dg.append("=" * 72)
        dg.append(f"LESSON {num}   pdf_pages={buckets[num]['pages']}")
        dg.append(f"title_en: {data['title_en']}")
        dg.append("-" * 72)
        for sec in data["grammar"]:
            dg.append(f"{sec['ref']} {sec['text']}")
        dg.append("-" * 72)
        dg.append("VOCAB RAW:")
        dg.extend("  " + s for s in data["vocabulary_raw"])
        dg.append("-" * 72)
        for ex in data["exercises"]:
            dg.append(f"({ex['part']}) {ex['header']}"
                      + ("   [needs_review]" if ex["needs_review"] else ""))
            for i, it in enumerate(ex["items"], 1):
                dg.append(f"    {i:>2}. {it}")
        dg.append("")
    digest = "\n".join(dg)
    dpath = os.path.join(OUT_DIR,
                         f"digest_lessons_{args.digest_from:02d}_{args.digest_to:02d}.txt")
    with open(dpath, "w", encoding="utf-8") as fh:
        fh.write(digest)
    print(f"\nwrote digest: {dpath}  ({len(digest)} chars)")


if __name__ == "__main__":
    main()