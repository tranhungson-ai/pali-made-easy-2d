extends RefCounted

## Generates extra exercises from already-curated lesson data.
##
## The hand-authored exercises cover the book's own drills (143 of them across the
## first five lessons). This module multiplies that pool from data that is already
## curated and already checked, so a learner does not meet the same question twice
## in a session:
##
##   * every vocabulary item  -> 2 questions
##       (English+Vietnamese -> Pali, and Pali -> Vietnamese/English)
##   * every row of every paradigm table -> 1 fill-in-the-cell question
##
## Nothing here invents language: the Pali, the English and the Vietnamese all come
## from `data/lessons/*.json`, which the Python validator round-trips against the
## book. Generated items are therefore marked `key_status: "authored"` (the key is
## the curated value) and carry `generated: true` so they can be told apart.
##
## Ids are deterministic and namespaced (`gen_l01_v_vasati_e2p`) so the
## no-repeat bookkeeping in GameState can track them across sessions.
##
## Used as:  const ExerciseGen := preload("res://scripts/systems/exercise_gen.gd")

const PREFIX := "gen_"


## All extra exercises for one lesson, in a stable order.
static func generate_for_lesson(lesson: Dictionary) -> Array:
	var out := []
	var n := int(lesson.get("number", 0))
	var tag := "l%02d" % n

	for v in lesson.get("vocabulary", []):
		out.append_array(_from_vocab(v, tag))

	for t in lesson.get("tables", []):
		out.append_array(_from_table(t, tag))

	return out


# --------------------------------------------------------------- vocabulary

static func _from_vocab(v: Dictionary, tag: String) -> Array:
	var pali := String(v.get("pali", "")).strip_edges()
	var en := String(v.get("vi", "")).strip_edges()
	if en == "":
		en = String(v.get("en", "")).strip_edges()
	var vi := String(v.get("vi", "")).strip_edges()
	if pali == "" or (en == "" and vi == ""):
		return []

	var vid := String(v.get("id", pali))
	var base := "%s%s_v_%s" % [PREFIX, tag, _slug(vid)]
	var prompt := "Dịch sang tiếng Pali (Anh – Việt)"

	# 1. meaning -> Pali. Both the English and the Vietnamese are shown, so the
	#    learner has to recall the Pali form from the meaning in either language.
	var to_pali := {
		"id": base + "_e2p",
		"kind": "translate_en_to_pali",
		"prompt_vi": prompt,
		"given_en": en,
		"given_vi": vi,
		"accepted_pali": [pali],
		"answer_vi": pali,
		"key_status": "authored",
		"generated": true,
		"vocab_id": vid,
	}

	# 2. Pali -> meaning. Answered in Vietnamese or English; both lists are
	#    accepted, which is the whole point of a trilingual drill.
	var to_meaning := {
		"id": base + "_p2m",
		"kind": "translate_pali_to_en",
		"prompt_vi": "Dịch sang tiếng Việt hoặc tiếng Anh",
		"given": pali,
		"answer_en": en,
		"answer_vi": vi,
		"accepted_en": _variants(en),
		"accepted_vi": _variants(vi),
		"key_status": "authored",
		"generated": true,
		"vocab_id": vid,
	}

	return [to_pali, to_meaning]


# ------------------------------------------------------------------- tables

## One question per row: the final column is the answer, the other columns are the
## grammatical context (person/number, or stem/case).
static func _from_table(t: Dictionary, tag: String) -> Array:
	var cols: Array = t.get("columns", [])
	var rows: Array = t.get("rows", [])
	if cols.size() < 2 or rows.is_empty():
		return []
	var hide := cols.size() - 1
	var tid := String(t.get("id", "table"))
	var out := []
	var i := 0
	for r in rows:
		i += 1
		if typeof(r) != TYPE_ARRAY or (r as Array).size() != cols.size():
			continue
		var want := String(r[hide]).strip_edges()
		if want == "":
			continue
		var context := PackedStringArray()
		for j in cols.size():
			if j != hide:
				context.append(String(r[j]))
		out.append({
			"id": "%s%s_t_%s_r%d" % [PREFIX, tag, _slug(tid), i],
			"kind": "table_cell",
			"prompt_vi": "Điền vào ô trống của bảng: %s" % String(t.get("caption_vi", "")),
			"given": " · ".join(context),
			"answer": want,
			"key_status": "authored",
			"generated": true,
			"table_id": tid,
		})
	return out


# ------------------------------------------------------------------ helpers

## Answer variants, so a learner is not marked wrong for giving a shorter form.
## "(he) dwells, lives" yields the full gloss plus each comma-separated part with
## and without the parenthetical subject.
static func _variants(gloss: String) -> Array:
	var out := []
	var full := gloss.strip_edges()
	if full != "":
		out.append(full)

	# split on commas / semicolons into alternative senses
	for part in full.replace(";", ",").split(",", false):
		var p := part.strip_edges()
		if p == "" or out.has(p):
			continue
		out.append(p)
		# also without a leading "(he) " / "(tôi) " style parenthetical
		var stripped := p
		while stripped.begins_with("("):
			var close := stripped.find(")")
			if close < 0:
				break
			stripped = stripped.substr(close + 1).strip_edges()
		if stripped != "" and stripped != p and not out.has(stripped):
			out.append(stripped)
	return out


## A filesystem/id-friendly slug of a vocab or table id.
static func _slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == "_" or ch == "-":
			out += "_"
	return out if out != "" else "x"