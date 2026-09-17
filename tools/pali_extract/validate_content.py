#!/usr/bin/env python3
"""Validate curated lesson JSON before the game is allowed to load it.

Run:  python tools/pali_extract/validate_content.py            # ready lessons
      python tools/pali_extract/validate_content.py --all      # include drafts

The single most important check is the DIACRITIC ROUND-TRIP: every piece of
Pali that is supposed to be quoted from the book must appear verbatim in the
raw extraction.  If someone ever re-generates content with pdftotext (which
destroys Pali diacritics), or hand-types a word and drops a macron, this check
fails loudly instead of shipping a language course full of wrong words.

Authored answers (translations the player must produce) cannot round-trip,
because the book never prints them.  They are checked for a legal Pali
character set, and additionally scanned for a "looks like a lost diacritic"
signature against the source vocabulary - reported as a warning.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import re
import sys
import unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
LESSON_DIR = os.path.join(PROJECT_ROOT, "data", "lessons")
RAW_DIR = os.path.join(PROJECT_ROOT, "data", "raw")

EXERCISE_KINDS = {
    "find_base", "conjugate", "decline", "translate_pali_to_en",
    "translate_en_to_pali", "identify_case", "answer_in_pali",
    "table_cell", "cloze", "word_order", "form_choice",
}
DRILL_KINDS = {"table_fill", "vocab_match", "vocab_recall", "memory_hide", "translate"}
KEY_STATUS = {"authored", "pending", "book"}

# letters the book actually uses, plus punctuation that appears in Pali lines
PALI_LETTERS = set("aāiīuūeo" "kghcjṭḍṇtdnpbmyvrlsṃṅñḷ" "AĀIĪUŪEOKGHCCJṬḌTDNPBMYVRLSṂÑḶ")
ALLOWED_EXTRA = set(" .,;:!?'\"„‟“”‘’()-–—/√0123456789\n")
ALLOWED = PALI_LETTERS | ALLOWED_EXTRA

DIACRITIC_CHARS = "āīūṅñṭḍṇḷṃĀĪŪÑṬḌḶṂ"

# Unicode letters only (no digits, no underscore).  Splits text into words while
# keeping diacritics attached to their base letter.
_WORD_RE = re.compile(r"[^\W\d_]+", re.UNICODE)


def strip_diacritics(s: str) -> str:
    d = unicodedata.normalize("NFD", s)
    d = "".join(c for c in d if unicodedata.category(c) != "Mn")
    return unicodedata.normalize("NFC", d)


def pali_letters_only(s: str) -> str:
    """Keep letters only, PRESERVING diacritics; lowercase.

    Separators (spaces, punctuation, the PDF's line-break hyphens) are dropped
    so that a phrase still matches across the book's line wrapping -- but
    diacritics are KEPT.

    This is deliberate and load-bearing.  If this stripped diacritics too, the
    round-trip check below could never catch the failure it exists for: a
    correctly-spelled "uttiṭṭhāmi" and a corrupted "uttitthami" would compare
    equal, and content silently regenerated with pdftotext would validate
    cleanly.  Do not "simplify" this by folding in strip_diacritics().
    """
    return "".join(ch for ch in unicodedata.normalize("NFC", s).lower()
                   if ch.isalpha())


def load_raw_blob() -> str:
    parts = []
    for name in ("lessons_01_20.txt", "frontmatter_11_13.txt"):
        p = os.path.join(RAW_DIR, name)
        if os.path.isfile(p):
            with open(p, encoding="utf-8") as fh:
                parts.append(fh.read())
    return "".join(parts)


VI_RAW_PATH = os.path.join(PROJECT_ROOT, "data", "raw_vi", "pages.jsonl")


def load_raw_vi_blob() -> str:
    """Whole decoded FINAL edition (decode_vi.py output), lessons + answers."""
    if not os.path.isfile(VI_RAW_PATH):
        return ""
    parts = []
    with open(VI_RAW_PATH, encoding="utf-8") as fh:
        for line in fh:
            rec = json.loads(line)
            parts.append(rec.get("text", ""))
    return "".join(parts)


# Diacritic-exact, separator-free, lowercased source text (English original +
# decoded FINAL Vietnamese edition — the same book, two extractions).
RAW_BLOB = ""
RAW_WORDS: set[str] = set()


def init_blob() -> None:
    """Build the comparison corpus from both source extractions.

    RAW_BLOB  : diacritic-exact and separator-free.  A source-derived string
                must appear here exactly, diacritics included.
    RAW_WORDS : the source's individual words, so that an authored
                diacritic-free form can be matched against a diacritic-bearing
                twin in the book.
    """
    global RAW_BLOB, RAW_WORDS
    combined = unicodedata.normalize("NFC", load_raw_blob() + "\n" + load_raw_vi_blob())
    RAW_BLOB = pali_letters_only(combined)
    RAW_WORDS = {m.group(0).lower() for m in _WORD_RE.finditer(combined)}


def in_source(text: str) -> bool:
    """True when `text` occurs in the book with identical diacritics."""
    probe = pali_letters_only(text)
    return bool(probe) and probe in RAW_BLOB


def source_forms() -> set[str]:
    return RAW_WORDS


def check_charset(path: str, value: str, issues: list[str], warnings: list[str]) -> None:
    bad = sorted({c for c in value if c not in ALLOWED})
    if bad:
        issues.append(f"illegal character(s) {bad!r} in {path}: {value[:70]!r}")


def check_authored_pali(field: str, value: str, issues: list[str],
                        warnings: list[str]) -> None:
    """Authored Pali: legal charset + lost-diacritic heuristic."""
    check_charset(field, value, issues, warnings)
    for w in _WORD_RE.findall(unicodedata.normalize("NFC", value)):
        if any(c in DIACRITIC_CHARS for c in w):
            continue          # already carries diacritics, nothing to suspect
        if in_source(w):
            # The diacritic-free spelling is itself attested in the book, so the
            # absence of marks is correct rather than suspicious.  This is the
            # "atthi" (√as, "he is") vs "aṭṭhi" (bone) homograph case, which
            # would otherwise warn on a perfectly correct answer.
            continue
        base = w.lower()
        # A source word that is the diacritic-stripped twin of this word, and
        # which itself DOES carry diacritics, is strong evidence that a
        # diacritic was dropped: "uttitthami" next to "uttiṭṭhāmi".
        cands = sorted({f for f in source_forms()
                        if any(c in DIACRITIC_CHARS for c in f)
                        and strip_diacritics(f).lower() == base})
        if cands:
            warnings.append(
                f"{field}: {w!r} has no diacritics but source has "
                f"{cands[:3]} - possible lost diacritics")


def validate_lesson(path: str) -> tuple[list[str], list[str]]:
    issues: list[str] = []
    warnings: list[str] = []
    with open(path, encoding="utf-8") as fh:
        raw = fh.read()

    if "\ufffd" in raw:
        issues.append("file contains U+FFFD (replacement character)")

    try:
        L = json.loads(raw)
    except json.JSONDecodeError as e:
        return [f"invalid JSON: {e}"], []

    name = os.path.basename(path)
    for key in ("schema_version", "id", "number", "title_en", "title_vi",
                "status", "source", "grammar", "tables", "vocabulary",
                "exercises", "drills"):
        if key not in L:
            issues.append(f"missing top-level key: {key}")
    if issues:
        return issues, warnings

    if L["schema_version"] != 1:
        issues.append(f"schema_version must be 1, got {L['schema_version']}")
    if f"lesson_{L['number']:02d}" != L["id"] or L["id"] != os.path.basename(path)[:-5]:
        issues.append(f"id/number/filename mismatch: id={L['id']} number={L['number']} file={name}")
    if not L["title_vi"].strip():
        issues.append("title_vi is empty (UI is Vietnamese)")

    pages = L["source"].get("pdf_pages", [])
    if not pages:
        issues.append("source.pdf_pages is empty")
    kind = str(L["source"].get("kind", "en_original"))
    if kind == "vi_final":
        lo, hi = 45, 476   # 45 = GIỚI THIỆU (Bài 0), 51 = Bài 1, ... 476 hết bài
    else:
        lo, hi = 11, 62
    for p in pages:
        if not (lo <= p <= hi):
            issues.append(f"pdf_page {p} outside the {kind} text range {lo}-{hi}")

    # ---- grammar ----
    for g in L["grammar"]:
        for key in ("ref", "text_en", "text_vi", "examples"):
            if key not in g:
                issues.append(f"grammar {g.get('ref','?')}: missing {key}")
        if not str(g.get("text_vi", "")).strip():
            issues.append(f"grammar {g.get('ref','?')}: text_vi empty")
        if g.get("examples") and not isinstance(g["examples"], list):
            issues.append(f"grammar {g.get('ref','?')}: examples must be a list")
        for ex in g.get("examples", []):
            check_charset(f"grammar {g['ref']} example", ex.get("pali", ""), issues, warnings)
            if ex.get("pali") and not in_source(ex["pali"]):
                issues.append(f"grammar {g['ref']}: example {ex['pali']!r} not found in source")

    # ---- tables ----
    table_ids = set()
    for t in L["tables"]:
        tid = t.get("id")
        if not tid:
            issues.append("table without id")
            continue
        if tid in table_ids:
            issues.append(f"duplicate table id: {tid}")
        table_ids.add(tid)
        cols = t.get("columns", [])
        if not cols:
            issues.append(f"table {tid}: no columns")
        for r in t.get("rows", []):
            if len(r) != len(cols):
                issues.append(f"table {tid}: row has {len(r)} cells, expected {len(cols)}")

    # ---- vocabulary ----
    vocab_ids = set()
    for v in L["vocabulary"]:
        vid = v.get("id")
        if not vid:
            issues.append(f"vocabulary entry without id: {v.get('pali')!r}")
            continue
        if vid in vocab_ids:
            issues.append(f"duplicate vocabulary id: {vid}")
        vocab_ids.add(vid)
        for key in ("pali", "en", "vi"):
            if not str(v.get(key, "")).strip():
                issues.append(f"vocabulary {vid}: missing/empty {key}")
        check_charset(f"vocabulary {vid}", v.get("pali", ""), issues, warnings)
        if v.get("pali") and v.get("source_verbatim", True) and not in_source(v["pali"]):
            issues.append(f"vocabulary {vid}: {v['pali']!r} not found in source "
                          f"(set source_verbatim=false if it is a derived form)")

    # ---- exercises ----
    ex_ids = set()
    for e in L["exercises"]:
        eid = e.get("id", "<no id>")
        if eid in ex_ids:
            issues.append(f"duplicate exercise id: {eid}")
        ex_ids.add(eid)
        kind = e.get("kind")
        if kind not in EXERCISE_KINDS:
            issues.append(f"{eid}: unknown kind {kind!r}")
        status = e.get("key_status")
        if status not in KEY_STATUS:
            issues.append(f"{eid}: key_status must be one of {sorted(KEY_STATUS)}, got {status!r}")

        given = e.get("given") or e.get("given_en") or ""
        if kind in ("find_base", "conjugate", "decline", "identify_case", "table_cell", "cloze", "word_order") and not given:
            issues.append(f"{eid}: missing 'given'")

        if kind == "translate_pali_to_en":
            if not e.get("given"):
                issues.append(f"{eid}: missing given (Pali sentence)")
            check_charset(f"{eid}.given", e.get("given", ""), issues, warnings)
            if e.get("given") and not in_source(e["given"]):
                issues.append(f"{eid}: given {e['given']!r} not found in source")
            if status in ("authored", "book"):
                if not str(e.get("answer_en", "")).strip() and not str(e.get("answer_vi", "")).strip():
                    issues.append(f"{eid}: authored but answer_en/answer_vi empty")
                if not isinstance(e.get("accepted_en", []), list) and not isinstance(e.get("accepted_vi", []), list):
                    issues.append(f"{eid}: accepted_en/accepted_vi must be a list")
        elif kind == "translate_en_to_pali":
            if not str(e.get("given_en", "")).strip() and not str(e.get("given_vi", "")).strip():
                issues.append(f"{eid}: missing given_en/given_vi")
            if status in ("authored", "book"):
                ap = e.get("accepted_pali", [])
                if not isinstance(ap, list):
                    issues.append(f"{eid}: accepted_pali must be a list")
                elif not ap:
                    issues.append(f"{eid}: authored but accepted_pali is empty")
                else:
                    for a in ap:
                        check_authored_pali(f"{eid}.accepted_pali", a, issues, warnings)
                    if not in_source(ap[0]):
                        warnings.append(
                            f"{eid}: primary answer {ap[0]!r} is not verbatim in the "
                            f"source (expected for a constructed form; please eyeball it)")
        elif kind in ("find_base", "conjugate", "decline", "identify_case", "table_cell", "cloze", "word_order", "form_choice"):
            if status in ("authored", "book") and not str(e.get("answer", "")).strip():
                issues.append(f"{eid}: authored but answer empty")
            if e.get("answer"):
                check_authored_pali(f"{eid}.answer", e["answer"], issues, warnings)
            if kind == "form_choice":
                choices = e.get("choices")
                if choices is not None and (not isinstance(choices, list) or len(choices) < 2):
                    issues.append(f"{eid}: choices must be a list of at least 2 items")
            elif kind == "word_order":
                words = e.get("words")
                if words is not None and (not isinstance(words, list) or len(words) < 2):
                    issues.append(f"{eid}: words must be a list of at least 2 items")

    # ---- drills ----
    drill_ids = set()
    for d in L["drills"]:
        did = d.get("id", "<no id>")
        if did in drill_ids:
            issues.append(f"duplicate drill id: {did}")
        drill_ids.add(did)
        kind = d.get("kind")
        if kind not in DRILL_KINDS:
            issues.append(f"{did}: unknown drill kind {kind!r}")
        src = d.get("source", "")
        if kind == "table_fill":
            ref = src.split(":", 1)[1] if ":" in src else ""
            if ref not in table_ids:
                issues.append(f"{did}: references unknown table {ref!r}")
        if kind in ("vocab_match", "vocab_recall") and not L["vocabulary"]:
            issues.append(f"{did}: needs vocabulary but lesson has none")
        if kind == "memory_hide" and not str(d.get("text", "")).strip():
            issues.append(f"{did}: memory_hide needs 'text'")

    return issues, warnings


def main() -> None:
    # Windows consoles default to a legacy code page (cp1252) that cannot encode
    # Pali diacritics, so printing the very warnings this tool exists to report
    # would crash. Force UTF-8 on the report streams.
    for _stream in (sys.stdout, sys.stderr):
        try:
            _stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true", help="include *.draft.json")
    ap.add_argument("--lessons", type=int, nargs="*", help="only these lesson numbers")
    args = ap.parse_args()

    init_blob()
    if not RAW_BLOB:
        print("ERROR: data/raw is empty - run extract.py first", file=sys.stderr)
        sys.exit(2)

    pattern = "lesson_*.json" if args.all else "lesson_[0-9][0-9].json"
    paths = sorted(glob.glob(os.path.join(LESSON_DIR, pattern)))
    if args.lessons:
        want = {f"lesson_{n:02d}.json" for n in args.lessons}
        paths = [p for p in paths if os.path.basename(p) in want]

    if not paths:
        print("no lesson files found to validate")
        sys.exit(0)

    total_issues = 0
    for p in paths:
        issues, warnings = validate_lesson(p)
        name = os.path.basename(p)
        if issues:
            total_issues += len(issues)
            print(f"FAIL {name}")
            for i in issues:
                print(f"   ERROR   {i}")
        else:
            print(f"PASS {name}")
        for w in warnings:
            print(f"   WARN    {w}")

    print()
    if total_issues:
        print(f"{total_issues} error(s) across {len(paths)} file(s)")
        sys.exit(1)
    print(f"all {len(paths)} file(s) valid")


if __name__ == "__main__":
    main()