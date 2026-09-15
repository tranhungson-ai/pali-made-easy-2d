#!/usr/bin/env python3
"""Regression tests for validate_content.py.

These exist because the checker itself was once broken in a way that made it
report a false all-clear:

  * `in_source()` stripped diacritics before comparing, so a corrupted
    "uttitthami" compared EQUAL to the book's "uttiṭṭhāmi" and the round-trip
    check could never fail.  That is precisely the corruption the whole
    pipeline exists to prevent (see extract.py), so the safety net was inert.
  * `source_forms()` split words AFTER all separators had been removed, so it
    returned the entire book as one giant "word" and the lost-diacritic
    warning could never fire either.

Run:  python tools/pali_extract/test_validator.py
"""

from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import validate_content as V  # noqa: E402

failures: list[str] = []


def check(label: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {label}")
    else:
        failures.append(f"{label} {detail}".strip())
        print(f"  FAIL {label} {detail}")


def main() -> None:
    V.init_blob()

    print("source corpus")
    check("raw blob is non-trivial", len(V.RAW_BLOB) > 50_000,
          f"(len={len(V.RAW_BLOB)})")
    check("word list is not degenerate", len(V.source_forms()) > 500,
          f"(len={len(V.source_forms())}) - if 1, the word splitter is broken again")

    print("diacritic-exact round trip")
    check("accepts the correct spelling", V.in_source("uttiṭṭhāmi"))
    # THE critical property: dropping the diacritics must NOT be accepted.
    check("REJECTS a diacritic-stripped form", not V.in_source("uttitthami"),
          "- round trip is blind to lost diacritics")
    check("REJECTS a macron-stripped form", not V.in_source("gacchama"))
    check("accepts the macron form", V.in_source("gacchāma"))
    # Line-break hyphenation in the PDF must still match.
    check("matches across PDF hyphenation", V.in_source("apagacchāmi"))

    print("lost-diacritic heuristic")
    warnings: list[str] = []
    V.check_authored_pali("t.field", "uttitthami", [], warnings)
    check("warns on a diacritic-free twin", len(warnings) > 0,
          f"(warnings={warnings})")

    warnings = []
    V.check_authored_pali("t.field", "uttiṭṭhāmi", [], warnings)
    check("stays silent on a correctly marked form", not warnings,
          f"(warnings={warnings})")

    print("charset guard")
    issues: list[str] = []
    V.check_charset("t.field", "gacchati", issues, warnings)
    check("accepts plain Pali", not issues, f"(issues={issues})")
    issues = []
    V.check_charset("t.field", "ga\u0301cchati", issues, warnings)
    check("rejects combining-mark (non-NFC) text", len(issues) > 0)

    print()
    if failures:
        print(f"{len(failures)} check(s) FAILED:")
        for f in failures:
            print(f"  - {f}")
        sys.exit(1)
    print("all validator self-tests passed")


if __name__ == "__main__":
    main()