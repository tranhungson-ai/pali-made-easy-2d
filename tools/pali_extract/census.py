#!/usr/bin/env python3
"""Print a census of the curated lesson JSON: structure, keys, NFC health.

Used to eyeball content consistency across lessons and to sanity-check that
nothing was silently lost.  Read-only.

Run:  python tools/pali_extract/census.py
"""

from __future__ import annotations

import glob
import json
import os
import sys
import unicodedata
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(os.path.dirname(HERE))
LESSON_DIR = os.path.join(PROJECT_ROOT, "data", "lessons")


def main() -> None:
    # Windows consoles default to a legacy code page (cp1252) that cannot encode
    # Pali diacritics, so printing the very warnings this tool exists to report
    # would crash. Force UTF-8 on the report streams.
    for _stream in (sys.stdout, sys.stderr):
        try:
            _stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    paths = sorted(glob.glob(os.path.join(LESSON_DIR, "lesson_[0-9][0-9].json")))
    if not paths:
        print("no curated lessons found")
        return

    tot_ex = tot_auth = tot_vocab = 0
    ex_kinds: Counter = Counter()
    drill_kinds: Counter = Counter()

    for p in paths:
        text = open(p, encoding="utf-8").read()
        L = json.loads(text)
        nfc = unicodedata.is_normalized("NFC", text)
        keys = Counter(e.get("key_status", "?") for e in L["exercises"])
        n_ex = len(L["exercises"])
        n_auth = keys.get("authored", 0)
        tot_ex += n_ex
        tot_auth += n_auth
        tot_vocab += len(L["vocabulary"])
        for e in L["exercises"]:
            ex_kinds[e.get("kind", "?")] += 1
        for d in L["drills"]:
            drill_kinds[d.get("kind", "?")] += 1

        print(f"--- {L['id']}  pages={L['source']['pdf_pages']}  "
              f"NFC={'yes' if nfc else 'NO!'}  status={L.get('status')}")
        print(f"    title_en : {L['title_en']}")
        print(f"    title_vi : {L['title_vi']}")
        print(f"    grammar={len(L['grammar'])}  tables={len(L['tables'])}  "
              f"vocab={len(L['vocabulary'])}  exercises={n_ex}  drills={len(L['drills'])}")
        print(f"    keys     : authored={n_auth} pending={keys.get('pending', 0)}")
        notes = L.get("content_notes") or []
        if notes:
            print(f"    notes    : {len(notes)}")
            for n in notes:
                print(f"      - {n[:150]}")

    print()
    print(f"lessons         : {len(paths)}")
    print(f"vocabulary      : {tot_vocab}")
    print(f"exercises       : {tot_ex} (authored {tot_auth}, "
          f"pending {tot_ex - tot_auth})")
    print(f"exercise kinds  : {dict(ex_kinds)}")
    print(f"drill kinds     : {dict(drill_kinds)}")


if __name__ == "__main__":
    main()