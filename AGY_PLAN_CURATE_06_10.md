# AGY_PLAN_CURATE_06_10.md — curate lessons 6–10 from the FINAL Vietnamese edition

Planner: ZCode 2026-09-15. Source of truth for the content contract:
`SCHEMA.md` (same dir) and the pipeline layout in `data/lessons_vi/PROGRAM.md`.
Read both first. The worker cannot see the planner's conversation.

## Baseline

- Not a git repo... correction: the repo IS a git repo now (`main`, clean tree;
  commits only via the planner — see Execution envelope).
- `data/lessons/lesson_01..05.json` are curated READY lessons (source: English
  original). Do not touch them.
- `data/lessons_vi/lesson_06..10.draft.json` exist: machine drafts from the
  decoded FINAL edition (`decode_vi.py` + `build_lessons_vi.py`), each with
  `grammar[].{ref,text}` (Vietnamese text from VN pages AND the same §-numbered
  English text from the EN twin pages), `source.pdf_pages`, `answer_key` pointer.
- `data/raw_vi/pages.jsonl` = the whole decoded book (`{"pdf_page","text"}`),
  lessons on PDF 51–476, answer key ("BÀI GIẢI") from PDF 477.
- Validator now supports `source.kind: "vi_final"` (page range 51–476,
  round-trip corpus includes `data/raw_vi`) and `key_status: "book"`.

## Goal

`data/lessons/lesson_06.json … lesson_10.json` exist, pass
`python tools/pali_extract/validate_content.py --lessons 6 7 8 9 10` with
`status: "ready"`, are built from the FINAL edition only (Pali strings verbatim
from the raw pages), and follow SCHEMA.md exactly. The game's ContentDB then
serves 10 lessons.

## Allowed scope

- `data/lessons/lesson_06.json`, `lesson_07.json`, `lesson_08.json`,
  `lesson_09.json`, `lesson_10.json` (new files)
- `data/lessons/lesson_06..10.draft.json` — you may refresh these from
  `data/lessons_vi` so draft and final agree on source pages (rename the
  vi-final draft content into this dir); optional, low priority.

## Forbidden scope

- `data/lessons/lesson_01..05.json` (ready), `scripts/**`, `scenes/**`,
  `project.godot`, `tools/pali_extract/**`, `data/raw*/**`, `backend/**`,
  `AGY_PLAN*.md`. Never run Godot/hera/vercel/gcloud. No commits.

## Execution envelope

- Tree was clean at baseline (protected: untracked files belong to the planner).
- Authority: write only Allowed scope. Never commit; never stash/reset/merge.
- Never call `git` for anything except read-only `git status`/`git diff`.

## Material (exact)

| Bài | Tiêu đề (TOC, dùng làm `title_vi`) | Trang PDF bài | § sách | Trang BÀI GIẢI |
|---|---|---|---|---|
| 6 | Mệnh Lệnh Cách (Pañcamī) [18]; mạo từ mā [19] | 65–70 | 485 (+486 EN) |
| 7 | Mong Mỏi Cách (Sattamī): √as; sace, yadi [23] | 71–74 | 487 (+488 EN) |
| 8 | Thì Quá Khứ (Ajjatanī) [20-22]; mạo từ mā | 75–78 | 489 (+490 EN) |
| 9 | Phủ định. Nghi vấn; Danh động từ; Động từ Nguyên thể… | 79–86 | 491 (+492 EN) |
| 10 | Danh từ Nam tánh tận cùng a, i, ī, u, o (Chủ Cách) [24-29] | 87–90 | 493 (+494 EN) |

Draft title lines are noisy ("-1") — set `title_vi` from the table above
(keep the full TOC sentence; it is on `data/raw_vi` PDF p.11).

## Tasks

For each lesson N in 6..10 (behaviour-first):

### Task N — produce `data/lessons/lesson_NN.json` (READY)

- **Behaviour:** the file parses, passes the validator, and carries every
  SCHEMA-required field; the game can load it without warnings.
- **Direction:**
  1. **Grammar**: from the draft's `grammar[]` — consecutive entries repeat the
     same §ref once per language (VN page text + EN twin text). Pair them by
     ref: first occurrence after a VN page = `text_vi`, the EN twin = `text_en`
     (extract from `data/raw_vi/pages.jsonl` directly when the draft lacks it).
     Every grammar entry needs `examples` (Pali sentence from that § block,
     verbatim; en/vi gloss from the adjacent gloss column). Do not invent Pali.
  2. **Tables**: declension/conjugation blocks ("Biến Cách", case tables) →
     `tables[].{id, caption_vi, columns, rows}` matching SCHEMA.
  3. **Vocabulary**: from the lesson's vocab rows (`word (nghĩa) -suffix …`).
     `pos` ∈ {verb,noun,adj,adv,pron,particle,indeclinable}; Pali verbatim
     (`source_verbatim: true`); `en` from the English twin page.
  4. **Exercises**: the lesson's exercise items (numbered) → `exercises[]`
     with `kind` from EXERCISE_KINDS, `key_status: "book"` where the key is in
     the BÀI GIẢI page (copy the key VERBATIM, diacritics exact — round-trip
     enforces it); `key_status: "pending"` only if no key exists.
  5. **Drills**: ≥3 per lesson from {table_fill, vocab_match, vocab_recall,
     memory_hide} per SCHEMA, referencing the tables/vocab you created.
  6. `status: "ready"`, `key_status: "book"`/`"authored"` on every item,
     `title_vi` from the table above, `title_en` from the EN TOC (p.11-12),
     `source: {"pdf_pages": [...], "kind": "vi_final"}`.
- **Files:** `data/lessons/lesson_06.json` … `lesson_10.json`
- **Focused verification:** per lesson, run
  `python tools/pali_extract/validate_content.py --lessons N` → PASS with no
  new errors (pre-existing warnings on lessons 1–5 style are tolerable; a WARN
  about a constructed answer must be intentional and noted in `content_notes`).

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| 5 ready lesson files exist and parse | `python -c json.load` each | File written as .draft.json only — game ignores it | (worker) |
| Validator passes 6..10 | `python tools/pali_extract/validate_content.py --lessons 6 7 8 9 10` → all valid, exit 0 | A lesson whose Pali strings fail round-trip (invented or lost diacritics) — validator RED | (worker) |
| Keys for graded items come from BÀI GIẢI verbatim | spot-read `answer`/`accepted_pali` against PDF p.485-494 text | A plausible wrong key that paraphrases the book (not verbatim) — grep the key text in pages.jsonl | (worker) |
| No fabrication: every `given`/vocab `pali` string is verbatim | validator round-trip (enforced) | A vocab entry not present in the raw pages — validator RED | (worker) |
| Drills reference real tables/vocab | validator (enforced) | Drill referencing a non-existent table id — validator RED | (worker) |
| No regression on 1–5 | `--lessons 1 2 3 4 5` still all valid | — | (planner) |

## Stop conditions

- **NEEDS_REPLAN**: the draft/raw text for a lesson is unreadable or a BÀI GIẢI
  page is missing; an exercise cannot be mapped to any EXERCISE_KIND honestly;
  scope needs to grow beyond the two ready-file sets.
- **BLOCKED**: validator crashes or cannot build its corpus
  (`data/raw_vi/pages.jsonl` missing); 2 failed fix attempts on a gate.

## Closure gates

From `D:\Project\Godot-Game`:
1. `python -c "import json;[json.load(open(f'data/lessons/lesson_{n:02d}.json',encoding='utf-8')) for n in range(6,11)];print('parse OK')"`
2. `python tools/pali_extract/validate_content.py --lessons 6 7 8 9 10` → exit 0
3. `python tools/pali_extract/validate_content.py --lessons 1 2 3 4 5` → exit 0
4. Files exist: data/lessons/lesson_06.json … lesson_10.json

Report `git_state` as `main clean (git status --porcelain: empty)` and name
that check in any "nothing left" residue claim.

## RULES (binding)

1. Follow the plan literally. No redesign, rename, refactor, or "improvement"
   beyond it. Record any deviation in `deviations` as it happens; an empty
   list means none.
2. The contract contradicts the code, is ambiguous, or work outside the
   allowed scope becomes necessary: STOP, return `NEEDS_REPLAN`, one precise
   statement per item in `blockers`. Do not improvise an alternative.
3. Environment, dependency, or authority blocks you, or verification fails
   after at most 2 fix attempts: return `BLOCKED` with the failing output in
   `summary`; preserve the candidate (no revert, no commit).
4. Never stash, reset, merge, force-push, or clean. Touch only allowed scope.
   Commit only if the execution envelope authorizes it.
5. A residue claim of nothing left must name the check that returned empty
   (e.g. `git status --porcelain` output). Fill `git_state` and `residue`.
