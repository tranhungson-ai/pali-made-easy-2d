# Lesson content schema (v1)

Contract between the Python content pipeline and the Godot game. One file per
lesson: `data/lessons/lesson_NN.json` (`NN` = zero-padded lesson number, 01-20).

Drafts produced by `build_lessons.py` are named `lesson_NN.draft.json` and are
**ignored by the game and by the validator** unless `--all` is passed.

Validate with:

```powershell
python tools/pali_extract/validate_content.py            # ready lessons only
python tools/pali_extract/validate_content.py --lessons 1 2 3 4 5
python tools/pali_extract/validate_content.py --all       # include drafts
```

A lesson file must pass validation before the game will load it.

## Hard rules

1. **Diacritics are mandatory and must be exact.** Pali distinguishes
   `a/ā`, `i/ī`, `u/ū`, `n/ṇ/ṅ/ñ`, `t/ṭ`, `d/ḍ`, `l/`, `ṃ`. A missing macron
   turns a real word into a different or meaningless word.
   The only correct way to obtain the text is `extract.py` (pdfplumber).
   **Never regenerate content with `pdftotext`** — it silently deletes every
   diacritic in this book (see the header of `extract.py`).
2. **Text must be NFC-normalised** (precomposed: `ā` = U+0101, not `a` + U+0304).
   The validator rejects combining marks as illegal characters.
3. **Never invent Pali.** Anything quoted from the book must appear verbatim in
   `data/raw/`. The validator enforces this for source-derived fields.
4. **Answer keys are authored, not extracted.** The book prints no answers, so
   every key is written by us and marked `key_status: "authored"`. Items whose
   key is not written yet use `key_status: "pending"` and the game shows them in
   self-check practice mode instead of grading them.
5. **Translation answers are arrays.** Pali verb endings already carry person and
   number, so the subject pronoun is optional (`Uttiṭṭhāmi` ≡ `Ahaṃ uttiṭṭhāmi`),
   and English admits several valid renderings. List every acceptable answer.

## Enums

| Field | Values |
|---|---|
| `status` | `ready` \| `draft` |
| `key_status` | `authored` \| `pending` \| `book` |
| `exercises[].kind` | `find_base`, `conjugate`, `decline`, `identify_case`, `translate_pali_to_en`, `translate_en_to_pali`, `answer_in_pali`, `table_cell`, `cloze`, `word_order`, `form_choice` |
| `drills[].kind` | `table_fill`, `vocab_match`, `vocab_recall`, `memory_hide`, `translate` |
| `vocabulary[].pos` | `verb`, `noun`, `adj`, `adv`, `pron`, `particle`, `indeclinable` |
| `punna source` | `dana`, `sila`, `bhavana` |

Adding a new `kind` requires updating `grading.gd` and `DrillHost.tscn` too.

## Shape

```jsonc
{
  "schema_version": 1,
  "id": "lesson_01",              // must equal filename stem
  "number": 1,                    // must equal id
  "title_en": "Verbs — Present Tense (Indicative Mood)",
  "title_vi": "Động từ — Thì hiện tại",   // required, Vietnamese UI
  "status": "ready",
  "source": { "pdf_pages": [14, 15] },     // pages must be within 11-62
  "content_notes": [],            // e.g. book errata worth surfacing

  "grammar": [
    {
      "ref": "§11",               // book paragraph number, or a local ref
      "text_en": "...",           // English rule statement
      "text_vi": "...",           // Vietnamese explanation (required)
      "examples": [ { "pali": "dhāvāmi", "en": "I run", "vi": "tôi chạy" } ]
    }
  ],

  "tables": [
    {
      "id": "pres_terminations",
      "caption_vi": "Đuôi động từ thì hiện tại",
      "columns": ["Ngôi", "Số ít", "Số nhiều"],
      "rows": [ ["1", "-mi", "-ma"], ["2", "-si", "-tha"], ["3", "-ti", "-(a)nti"] ]
    }
  ],

  "vocabulary": [
    {
      "id": "v_dhavati",
      "pali": "dhāvati",
      "en": "(he) runs",
      "vi": "chạy",
      "pos": "verb",
      "tags": ["present", "3sg"],
      "source_verbatim": true     // set false ONLY for derived/constructed forms
    }
  ],

  "exercises": [ /* see below */ ],

  "drills": [
    { "id": "d_l1_terms",  "kind": "table_fill",   "source": "table:pres_terminations" },
    { "id": "d_l1_match",  "kind": "vocab_match",  "pairs": 6 },
    { "id": "d_l1_recall", "kind": "vocab_recall", "direction": "en_to_pali" },
    { "id": "d_l1_memory", "kind": "memory_hide",  "text": "dhāvāmi dhāvāma" }
  ]
}
```

### Exercise shapes

```jsonc
// find_base / conjugate / decline / identify_case
{
  "id": "e_l1_a_1", "part": "a", "kind": "find_base",
  "prompt_vi": "Tìm căn (base) của động từ",
  "given": "vasati", "gloss_en": "(he) dwells",
  "answer": "vasa",                 // base, or a full conjugation string
  "key_status": "authored"
}

// Pali -> English
{
  "id": "e_l1_b_1", "part": "b", "kind": "translate_pali_to_en",
  "given": "Uttiṭṭhāmi.",
  "answer_en": "I stand up.",
  "answer_vi": "Tôi đứng dậy.",
  "accepted_en": ["I stand.", "I get up."],
  "key_status": "authored"
}

// English -> Pali
{
  "id": "e_l1_c_1", "part": "c", "kind": "translate_en_to_pali",
  "given_en": "I stand.", "given_vi": "Tôi đứng.",
  "accepted_pali": ["Uttiṭṭhāmi.", "Ahaṃ uttiṭṭhāmi."],
  "key_status": "authored"
}

// table_cell
{
  "id": "gen_l01_t_pres_terminations_r1", "kind": "table_cell",
  "prompt_vi": "Điền vào ô trống của bảng: Đuôi động từ thì hiện tại",
  "given": "1 · -mi",
  "answer": "-ma",
  "key_status": "authored", "generated": true,
  "table_id": "pres_terminations"
}

// cloze
{
  "id": "gen_l06_c_e_l6_a_1", "kind": "cloze",
  "prompt_vi": "Điền từ còn thiếu vào chỗ trống (Mong anh ấy ở đây; anh ấy có thể ở đây, hãy để anh ấy ở đây.)",
  "given": "So idha ___.",
  "answer": "vasatu",
  "gloss_vi": "Mong anh ấy ở đây; anh ấy có thể ở đây, hãy để anh ấy ở đây.",
  "source_sentence": "So idha vasatu.",
  "key_status": "authored", "generated": true
}

// word_order
{
  "id": "gen_l06_wo_e_l6_a_1", "kind": "word_order",
  "prompt_vi": "Sắp xếp các từ thành câu đúng (Mong anh ấy ở đây; anh ấy có thể ở đây, hãy để anh ấy ở đây.)",
  "given": "vasatu. / So / idha",
  "words": ["vasatu.", "So", "idha"],
  "answer": "So idha vasatu.",
  "gloss_vi": "Mong anh ấy ở đây; anh ấy có thể ở đây, hãy để anh ấy ở đây.",
  "key_status": "authored", "generated": true
}

// form_choice
{
  "id": "gen_l01_fc_pres_terminations_r1_c1", "kind": "form_choice",
  "prompt_vi": "Chọn dạng đúng: Đuôi động từ thì hiện tại (thức chỉ định) (Ngôi thứ nhất · Số ít)",
  "given": "Ngôi thứ nhất · Số ít",
  "choices": ["-ti", "-mi", "-si", "-ma"],
  "answer": "-mi",
  "key_status": "authored", "generated": true,
  "table_id": "pres_terminations"
}
```

## What the validator enforces

- File parses, `schema_version == 1`, `id`/`number`/filename agree, `title_vi` non-empty.
- No `U+FFFD`; only legal Pali characters (catches lost diacritics as illegal
  characters only when they are *added*, and as round-trip failures when dropped).
- **Round-trip**: `grammar[].examples[].pali`, `vocabulary[].pali`
  (`source_verbatim` only), and `exercises[].given` must appear verbatim in
  `data/raw/`, ignoring whitespace/hyphenation/quote marks.
- `pdf_pages` within 11-62; `tables` rows match `columns` width; ids unique.
- Every exercise has a valid `kind` and `key_status`; `authored` items carry keys.
- Authored Pali is legal-charset, and flagged with a **warning** when a word has
  no diacritics but the source has a diacritic-bearing twin
  (e.g. `uttitthami` vs `uttiṭṭhāmi`) — the exact signature of the
  `pdftotext` failure mode.
- Drills reference existing tables and non-empty vocabulary.

Warnings do not fail the run, but should be read: they usually mean a lost
diacritic or a constructed form that deserves a second look.