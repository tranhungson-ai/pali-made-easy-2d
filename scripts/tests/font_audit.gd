extends RefCounted

## Font glyph audit for Pali.
##
## Pali needs characters from Latin Extended Additional (ṭ ḍ ṇ ḷ ṃ ṅ). If the
## active theme font lacks them the game shows tofu boxes and the language
## content becomes unreadable - and nothing else in the test suite would catch
## it, because the strings themselves are perfectly correct.
##
## This script asks the *engine* whether the font can render every character we
## actually depend on, rather than trusting the font's documentation.
##
## Run through the live editor:
##   hera eval 'load("res://scripts/tests/font_audit.gd").new().audit()'

const FONT_PATH := "res://resources/theme/pali_font.tres"

## Every character the textbook content uses: the full Pali alphabet the book
## teaches (front matter, page 11) plus the „ ‟ quotation marks it prints.
const PALI_ALPHABET := "aāiīuūeo" \
	+ "k kh g gh ṅ " \
	+ "c ch j jh ñ " \
	+ "ṭ h ḍ h ṇ " \
	+ "t th d dh n " \
	+ "p ph b bh m " \
	+ "y v r l s h ḷ ṃ"

const QUOTE_MARKS := "„‟"


func expected_chars() -> String:
	## The alphabet string is written with spaces for readability; strip them.
	var out := ""
	for ch in PALI_ALPHABET:
		if ch != " ":
			out += ch
	return out + QUOTE_MARKS


func audit() -> Dictionary:
	var font: Font = load(FONT_PATH)
	if font == null:
		return {"ok": false, "error": "could not load " + FONT_PATH}

	var missing := ""
	var checked := 0
	for ch in expected_chars():
		checked += 1
		if not font.has_char(ch.unicode_at(0)):
			missing += ch

	return {
		"ok": missing.is_empty(),
		"font_path": FONT_PATH,
		"resolved_font": font.get_font_name(),
		"checked": checked,
		"missing": missing,
	}