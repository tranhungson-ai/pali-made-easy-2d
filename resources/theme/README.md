# resources/theme

## `pali_font.tres` — why SystemFont and not a bundled `.ttf`

Pali needs characters from Unicode **Latin Extended Additional**:

| group | characters |
|---|---|
| Latin-1 / Extended-A | `ñ` `ā` `ī` `ū` |
| **Latin Extended Additional** | `ṅ` `ṭ` `ḍ` `ṇ` `ḷ` `ṃ` |

Many otherwise-fine UI fonts contain the first group and **silently lack the
second**, which renders Pali as tofu boxes (`□`) and destroys the whole point of
a Pali learning game.

Coverage was measured on this machine by parsing each font's `cmap` table
(the same 21 characters the book uses, including the `„‟` quote marks):

| font | coverage | verdict |
|---|---|---|
| Arial | 21/21 | usable |
| Segoe UI | 21/21 | usable |
| Times New Roman | 21/21 | usable |
| Calibri | 21/21 | usable |
| Tahoma | 21/21 | usable |
| Verdana | 9/21 | **missing** ṅ ṭ ḍ ṇ ḷ ṃ |
| Arial Narrow | 8/21 | **missing** ṅ ṭ ḍ ṇ ḷ ṃ |

`font_names` is therefore ordered by **verified** coverage, not preference:
Segoe UI → Arial → Calibri → Tahoma, then libre families (Noto Sans, DejaVu
Sans) in case they are installed.

Using `SystemFont` resolves glyphs from the OS, so no proprietary font file is
redistributed inside this project. Note that the extracted PDF carries an
explicit *non-commercial, internal-study* notice, so this project is for
personal use anyway.

**If this project is ever shipped**, bundle a libre font (Noto Serif, Charis
SIL or Gentium — the last two are designed for exactly this kind of
transliteration) and re-run the glyph audit in `scripts/tests/`, which asserts
`Font.has_char()` for every Pali character that appears in `data/lessons/`.

## `main_theme.tres`

Project-wide theme. Sets `default_font` to the resource above so that **every**
Control in the game — including Labels created ad hoc through `hera` — renders
Pali correctly without per-node setup.
