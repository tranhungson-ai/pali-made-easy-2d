# AGY_PLAN_CURATE_00_05.md — Bài 0 (GIỚI THIỆU) + nâng text_vi bài 1–5 lên nguyên văn sách

Planner: ZCode 2026-09-15. Đọc trước: `tools/pali_extract/SCHEMA.md` (hợp đồng
schema) + `data/lessons_vi/PROGRAM.md`. Dữ liệu thô: `data/raw_vi/pages.jsonl`
(771 trang đã decode từ bản FINAL). Không thấy hội thoại của planner.

## Baseline

- Repo git `main`; planner vừa commit `6435e8b` — tree sạch trừ file plan này
  (untracked, thuộc planner).
- `data/lessons/lesson_01..05.json`: curated READY từ bản Anh
  (`source.kind` mặc định `en_original`, pdf_pages 14–15...). Nội dung Pali
  đã verify — KHÔNG đổi exercises/drills/vocabulary/examples.
- GIỚI THIỆU của bản FINAL nằm ở PDF 45–50 (mục lục: GIỚI THIỆU trang sách 3,
  Bài 1 trang sách 9 → PDF 51). Nội dung sẵn có: 42 chữ cái (8 nguyên âm +
  33 phụ âm), bảng phân nhóm phát âm, Bảng Đánh Vần.
- Validator đã hỗ trợ `source.kind: "vi_final"` (range 45–476) + key_status
  `book`.

## Goal

(a) `data/lessons/lesson_00.json` (Bài 0 — GIỚI THIỆU) READY, schema v1;
(b) `data/lessons/lesson_01..05.json` đổi nguồn sang FINAL + text_vi/text_en
nguyên văn sách, giữ toàn bộ exercises/drills/vocabulary/tables như cũ.

## Allowed scope

- `data/lessons/lesson_00.json` (mới)
- `data/lessons/lesson_01.json` … `lesson_05.json` (sửa)

## Forbidden scope

`data/lessons/lesson_06..10.json`, `data/lessons_vi/**`, `scripts/**`,
`scenes/**`, `project.godot`, `tools/**`, `backend/**`. Không commit.

## Execution envelope

- Tree sạch trừ file plan này (untracked — thuộc planner).
- Chỉ đụng Allowed scope. Không commit. Không chạy Godot/hera/vercel/gcloud.

## Tasks

### Task A — `data/lessons/lesson_00.json` (Bài 0: GIỚI THIỆU)
- **Behaviour:** file READY theo schema v1: `id "lesson_00"`, `number 0`,
  `title_vi` (vd. "GIỚI THIỆU — Mẫu tự và thuật ngữ"), `status: "ready"`,
  `source: {"pdf_pages": [45..50 theo nội dung thực], "kind": "vi_final"}`.
- **Direction:** đọc `data/raw_vi/pages.jsonl` trang 45–50. Nội dung:
  (1) `tables[]` — bảng nguyên âm (a ā i ī u ū e o), bảng phụ âm theo nhóm
  vị trí phát âm (Cổ Họng/Vòm Họng/Uốn Lưỡi/Răng/Bặm Môi/Bán Nguyên Âm...),
  Bảng Đánh Vần nếu có — `caption_vi` tự đặt ngắn gọn, hàng/cột khớp
  nguyên văn bảng trong sách.
  (2) `grammar[]` — các mục đánh số § của phần GIỚI THIỆU: `text_vi` nguyên
  văn trang Việt, `text_en` nguyên văn trang Anh đôi, `examples[]` các từ
  Pali mẫu trong phần đó (verbatim, kèm en/vi gloss từ cột gloss).
  (3) `vocabulary[]` — các từ Pali mẫu có trong phần giới thiệu (nếu có);
  nếu phần chỉ có chữ cái không có từ — có thể dùng các chữ cái as
  vocabulary items với `pos: "particle"`, `pali` = chữ cái đơn, `en` =
  tên đọc, `vi` = vị trí phát âm; `source_verbatim: true`.
  (4) `exercises[]` — 6–10 bài tự soạn nhận diện chữ cái/nhóm âm:
  `kind` ∈ {identify_case→đổi thành find_base? KHÔNG — dùng `vocab_recall`
  kiểu drill thay thế} — exercises dùng `kind: "translate_en_to_pali"`
  kiểu "viết chữ Pali cho âm X"? Nếu không khớp kind hợp lệ thì chọn từ
  EXERCISE_KINDS hiện có sao cho HONEST: ưu tiên
  `find_base`/`identify_case` kiểu nhận diện nhóm âm của chữ cái
  (given: "ṭ", answer: "Uốn Lưỡi"), `key_status: "authored"` (GIỚI THIỆU
  không có Bài Giải).
  (5) `drills[]` — ≥3: `vocab_match` (chữ cái ↔ nhóm phát âm),
  `vocab_recall` (en→pali chữ cái), `memory_hide` (một dòng Pali trong
  phần giới thiệu, verbatim).
- **Focused verification:** `python tools/pali_extract/validate_content.py --lessons 0` → PASS.

### Task B — nâng `lesson_01..05.json` lên nguồn FINAL
- **Direction:** với mỗi bài N (1→51, 2→53, 3→57, 4→59, 5→61; range đến bài
  kế tiếp trừ 1): 
  1. Đổi `source` thành `{"pdf_pages": [...trang thật của bài trong
     raw_vi...], "kind": "vi_final"}` (các trang gồm cả trang Anh đôi).
  2. **text_vi**: thay bằng nguyên văn lời giải tiếng Việt của § tương ứng
     trong raw_vi (khớp số §; giữ nguyên dấu). Nếu § không có trên trang Việt
     (sách trình bày lệch), giữ text_vi cũ nhưng ghi `content_notes` ghi rõ.
  3. **text_en**: đối chiếu với trang Anh đôi trong raw_vi — nếu text_en hiện
     tại lệch so với bản FINAL, sửa theo bản FINAL (nguyên văn).
  4. `examples[].pali/en/vi`: pali PHẢI round-trip trong raw_vi; en/vi lấy từ
     cột gloss.
  5. KHÔNG đổi: exercises, drills, vocabulary (trừ khi gloss trong bản FINAL
     hiển nhiên khác — khi đó đổi vocab `.vi` theo bản FINAL và ghi
     content_notes).
  6. `title_vi`: theo mục lục bản FINAL (trang 11–13) nếu khác hiện tại.
- **Focused verification:** `python tools/pali_extract/validate_content.py --lessons 1 2 3 4 5` → PASS.

## Acceptance

| Requirement | Instrument | Counterexample |
|---|---|---|
| lesson_00.json READY + hợp lệ | `validate --lessons 0` | bài không có tables/grammar đúng schema → RED |
| 1–5 READY với kind=vi_final + text_vi nguyên văn | `validate --lessons 1 2 3 4 5` + grep text_vi trong raw_vi | text_vi tự chế không round-trip → RED |
| exercises/drills 1–5 không đổi | `git diff`/so sánh: mảng exercises/drills giữ nguyên | đổi mảng bài tập → RED |
| Không hồi quy game | planner chạy boot sau (ngoài worker) | — |

## Stop conditions

- NEEDS_REPLAN: phần GIỚI THIỆU thiếu dữ liệu để dựng bảng/exercise trung
  thực; § không khớp giữa hai bản; cần đụng forbidden scope.
- BLOCKED: raw_vi/pages.jsonl thiếu; validator fail sau 2 lần sửa.

## Closure gates

Từ `D:\Project\Godot-Game`:
1. `python -c "import json;[json.load(open(f'data/lessons/lesson_{n:02d}.json',encoding='utf-8')) for n in range(0,6)];print('parse OK')"`
2. `python tools/pali_extract/validate_content.py --lessons 0 1 2 3 4 5` → exit 0
3. `python tools/pali_extract/validate_content.py --lessons 6 7 8 9 10` → exit 0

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
