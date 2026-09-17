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
##   * every form column cell in paradigm tables -> 1 4-choice form question
##   * every Pali sentence >= 3 words in exercises -> 1 cloze + 1 word order drill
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
const PUNCTUATION_CHARS := " .,;:!?'\"„‟“”‘’()-–—/√"

const FORM_HEADER_ALLOWLIST := [
	"số ít", "số nhiều", "sg", "pl",
	"cách", "chủ cách", "đối cách", "sử dụng cách", "xuất xứ", "chỉ định", "sở thuộc", "định sở", "hô cách",
	"nominative", "accusative", "instrumental", "dative", "ablative", "genitive", "locative", "vocative",
	"thì", "hiện tại", "tương lai", "quá khứ", "mệnh lệnh",
	"present", "future", "past", "imperative", "aorist", "optative",
	"danh động từ", "nguyên thể", "phân từ", "bị động",
	"gerund", "infinitive", "participle", "passive",
	"đuôi", "biến đổi đuôi", "ending", "termination",
	"dạng kết hợp",
]

const VIETNAMESE_SPECIFIC_CHARS := "đĐáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ"


## All extra exercises for one lesson, in a stable order.
static func generate_for_lesson(lesson: Dictionary) -> Array:
	var out := []
	var n := int(lesson.get("number", 0))
	var tag := "l%02d" % n

	for v in lesson.get("vocabulary", []):
		out.append_array(_from_vocab(v, tag))

	for t in lesson.get("tables", []):
		out.append_array(_from_table(t, tag))
		out.append_array(_from_table_form_choice(t, tag))

	for e in lesson.get("exercises", []):
		out.append_array(_from_exercise_sentence(e, tag))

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


## 4-choice form questions from paradigm tables.
## Only columns matching the form header allowlist and containing valid Pali forms are accepted.
## Lesson 0 (alphabet/pronunciation tables) and non-form columns are excluded.
## Distractors: 2 from same column in different rows + 1 from same row in different column.
## If 3 distinct distractors cannot be gathered or the cell reveals its own answer, it is skipped.
static func _from_table_form_choice(t: Dictionary, tag: String) -> Array:
	var cols: Array = t.get("columns", [])
	var rows: Array = t.get("rows", [])
	if cols.size() < 2 or rows.is_empty():
		return []

	var tid := String(t.get("id", "table"))
	var form_cols: Array[int] = []
	for j in range(1, cols.size()):
		if _is_form_header(String(cols[j])):
			form_cols.append(j)

	if form_cols.is_empty():
		return []

	var out := []
	for r_idx in rows.size():
		var r: Variant = rows[r_idx]
		if typeof(r) != TYPE_ARRAY or (r as Array).size() != cols.size():
			continue
		var row_arr := r as Array
		var row_label := String(row_arr[0]).strip_edges()
		var row_lower := row_label.to_lower()

		for c_idx in form_cols:
			var ans := String(row_arr[c_idx]).strip_edges()
			if ans == "" or not _is_pali_form_cell(ans):
				continue

			# Reject items that reveal their own answer in the row label (e.g. stem equals inflected form)
			var is_self_revealing := false
			var form_part := ans.split(" (")[0].strip_edges()
			for part in form_part.split(","):
				if part.strip_edges().to_lower() == row_lower:
					is_self_revealing = true
					break
			if is_self_revealing:
				continue

			# Candidates from same column in different rows
			var same_col: Array[String] = []
			for other_r_idx in rows.size():
				if other_r_idx == r_idx:
					continue
				var other_r: Variant = rows[other_r_idx]
				if typeof(other_r) != TYPE_ARRAY or (other_r as Array).size() != cols.size():
					continue
				var val := String((other_r as Array)[c_idx]).strip_edges()
				if val != "" and val != ans and _is_pali_form_cell(val) and not same_col.has(val):
					same_col.append(val)

			# Candidates from same row in different form columns
			var same_row: Array[String] = []
			for other_c_idx in form_cols:
				if other_c_idx == c_idx:
					continue
				var val := String(row_arr[other_c_idx]).strip_edges()
				if val != "" and val != ans and _is_pali_form_cell(val) and not same_row.has(val):
					same_row.append(val)

			# Require 2 distinct from same_col and 1 from same_row, all distinct from ans and each other.
			# For single-column form tables (e.g. Sandhi), take all 3 distractors from same_col if available.
			var d1 := ""
			var d2 := ""
			var d3 := ""
			if same_col.size() >= 2 and same_row.size() >= 1:
				for sr in same_row:
					var sc_valid: Array[String] = []
					for sc in same_col:
						if sc != sr:
							sc_valid.append(sc)
					if sc_valid.size() >= 2:
						d1 = sc_valid[0]
						d2 = sc_valid[1]
						d3 = sr
						break
			elif same_col.size() >= 3 and same_row.is_empty():
				d1 = same_col[0]
				d2 = same_col[1]
				d3 = same_col[2]

			if d1 == "" or d2 == "" or d3 == "":
				continue

			var item_id := "%s%s_fc_%s_r%d_c%d" % [PREFIX, tag, _slug(tid), r_idx + 1, c_idx]
			var choices_raw: Array = [ans, d1, d2, d3]
			var choices := _deterministic_shuffle(choices_raw, item_id.hash())
			var col_header := String(cols[c_idx]).strip_edges()
			var context_desc := "%s · %s" % [row_label, col_header]

			out.append({
				"id": item_id,
				"kind": "form_choice",
				"prompt_vi": "Chọn dạng đúng: %s (%s)" % [String(t.get("caption_vi", "")), context_desc],
				"given": context_desc,
				"choices": choices,
				"answer": ans,
				"key_status": "authored",
				"generated": true,
				"table_id": tid,
			})

	return out


# ----------------------------------------------------------- sentence drills

## Generates cloze and word_order drills from exercises with Pali sentences >= 3 words.
static func _from_exercise_sentence(e: Dictionary, tag: String) -> Array:
	var kind := String(e.get("kind", ""))
	var sentence := ""
	var vi_gloss := ""

	if kind == "translate_pali_to_en":
		sentence = String(e.get("given", "")).strip_edges()
		vi_gloss = String(e.get("answer_vi", "")).strip_edges()
		if vi_gloss == "":
			vi_gloss = String(e.get("answer_en", "")).strip_edges()
	elif kind == "translate_en_to_pali":
		var ap: Array = e.get("accepted_pali", [])
		if ap.size() > 0:
			sentence = String(ap[0]).strip_edges()
		vi_gloss = String(e.get("given_vi", "")).strip_edges()
		if vi_gloss == "":
			vi_gloss = String(e.get("given_en", "")).strip_edges()

	if sentence == "":
		return []

	var tokens := sentence.split(" ", false)
	if tokens.size() < 3:
		return []

	var eid := String(e.get("id", ""))
	var out := []

	# 1. Cloze: hide longest word that occurs exactly once
	var cleaned_words: Array[String] = []
	for tok in tokens:
		cleaned_words.append(_clean_word(tok))

	var counts := {}
	for cw in cleaned_words:
		if cw != "":
			var low := cw.to_lower()
			counts[low] = int(counts.get(low, 0)) + 1

	var best_idx := -1
	var max_len := -1
	for i in tokens.size():
		var cw := cleaned_words[i]
		if cw != "" and int(counts.get(cw.to_lower(), 0)) == 1:
			if cw.length() > max_len:
				max_len = cw.length()
				best_idx = i

	if best_idx >= 0:
		var target_raw := tokens[best_idx]
		var target_clean := cleaned_words[best_idx]
		var lead := _leading_punct(target_raw)
		var trail := _trailing_punct(target_raw)
		var blanked_tokens := Array(tokens).duplicate()
		blanked_tokens[best_idx] = "%s___%s" % [lead, trail]
		var blanked_sentence := " ".join(blanked_tokens)

		var cloze_id := "%s%s_c_%s" % [PREFIX, tag, _slug(eid)]
		var cloze_prompt := "Điền từ còn thiếu vào chỗ trống"
		if vi_gloss != "":
			cloze_prompt += " (%s)" % vi_gloss

		out.append({
			"id": cloze_id,
			"kind": "cloze",
			"prompt_vi": cloze_prompt,
			"given": blanked_sentence,
			"answer": target_clean,
			"gloss_vi": vi_gloss,
			"source_sentence": sentence,
			"key_status": "authored",
			"generated": true,
		})

	# 2. Word order: deterministic shuffle of sentence words based on item id
	var wo_id := "%s%s_wo_%s" % [PREFIX, tag, _slug(eid)]
	var words_arr := Array(tokens).duplicate()
	var shuffled := _deterministic_shuffle(words_arr, wo_id.hash())
	if shuffled == words_arr and words_arr.size() > 1:
		var tmp = shuffled[0]
		shuffled[0] = shuffled[1]
		shuffled[1] = tmp

	var wo_prompt := "Sắp xếp các từ thành câu đúng"
	if vi_gloss != "":
		wo_prompt += " (%s)" % vi_gloss

	out.append({
		"id": wo_id,
		"kind": "word_order",
		"prompt_vi": wo_prompt,
		"given": " / ".join(shuffled),
		"words": shuffled,
		"answer": sentence,
		"gloss_vi": vi_gloss,
		"key_status": "authored",
		"generated": true,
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


static func _clean_word(token: String) -> String:
	var start := 0
	var end := token.length()
	while start < end and PUNCTUATION_CHARS.contains(token[start]):
		start += 1
	while end > start and PUNCTUATION_CHARS.contains(token[end - 1]):
		end -= 1
	return token.substr(start, end - start)


static func _leading_punct(token: String) -> String:
	var start := 0
	while start < token.length() and PUNCTUATION_CHARS.contains(token[start]):
		start += 1
	return token.substr(0, start)


static func _trailing_punct(token: String) -> String:
	var end := token.length()
	while end > 0 and PUNCTUATION_CHARS.contains(token[end - 1]):
		end -= 1
	return token.substr(end)


static func _deterministic_shuffle(items: Array, seed_val: int) -> Array:
	var arr := items.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
	return arr


static func _is_form_header(header: String) -> bool:
	var h := header.to_lower()
	if h.contains("nghĩa") or h.contains("ý nghĩa") or h.contains("meaning"):
		return false
	for kw in FORM_HEADER_ALLOWLIST:
		if h.contains(kw):
			return true
	return false


static func _is_pali_form_cell(cell: String) -> bool:
	var s := cell.strip_edges()
	if s == "":
		return false
	# Validate the form part before " (" that opens a gloss
	var form_part := s.split(" (")[0].strip_edges()
	if form_part == "":
		return false
	for ch in VIETNAMESE_SPECIFIC_CHARS:
		if form_part.contains(ch):
			return false
	if form_part.contains("?") or form_part.contains("/") or form_part.contains("+"):
		return false
	return true