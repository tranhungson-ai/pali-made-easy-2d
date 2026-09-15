extends RefCounted

## Answer grading for the language drills, including diacritic-aware feedback.
##
## WHY NOT A SIMPLE == COMPARISON
## ------------------------------
## Pali distinguishes a/ā, i/ī, u/ū, n/ṇ/ṅ/ñ, t/ṭ, d/ḍ, l/ḷ, m/ṃ. Dropping a
## diacritic does not create a typo, it creates a different - or meaningless -
## word. Typing "uttitthami" for "uttiṭṭhāmi" is the single most common mistake a
## learner makes, and it deserves a *specific* message ("missing ṭ, ā"), not a
## flat "wrong".
##
## So every answer is compared twice: once exactly, and once ignoring diacritics.
## When only the diacritics differ the verdict is "almost" and the differing
## marks are named, which turns the hardest part of Pali into targeted feedback.
## This applies in BOTH directions: a dropped mark and an added mark are both
## "almost", because both mean the learner knew the word but not its spelling.
##
## Godot exposes no Unicode normalisation API, so diacritic stripping uses an
## explicit table of exactly the characters this textbook prints. Content is
## authored in NFC (enforced by tools/pali_extract/validate_content.py).
##
## The table is lowercase-only and strip_marks() lowercases before looking up,
## so there is exactly one canonical spelling per letter.
##
## Used as:  const Grading := preload("res://scripts/systems/grading.gd")

const VERDICT_CORRECT := "correct"
const VERDICT_ALMOST := "almost"
const VERDICT_WRONG := "wrong"
const VERDICT_NO_KEY := "no_key"

## Pali letter carrying a diacritic -> its unmarked base letter.
## Several deliberately share a base (ṇ//ñ -> n): they are equally easy to
## confuse, and the useful message is "you got the marks wrong", not a lecture on
## the three nasals.
const MARKS := {
	"ā": "a", "ī": "i", "ū": "u",
	"ṅ": "n", "ñ": "n", "ṇ": "n",
	"ṭ": "t", "ḍ": "d",
	"ḷ": "l", "ṃ": "m",
}


## Punctuation ignored when comparing answers, including the German-style quotes
## the book prints around Pali words. Written as escapes to keep this file ASCII
## apart from the table above.
const PUNCTUATION := [
	"\"", "'", "\u2018", "\u2019", "\u201c", "\u201d", "\u201e", "\u201f",
	".", ",", ";", ":", "!", "?", "\u00b7", "\u2026",
]

## Short-answer kinds whose key lives in "answer".
const SHORT_KINDS := ["find_base", "conjugate", "decline", "identify_case",
		"table_cell"]

## Translation / free-answer kinds eligible for LLM fallback.
const LLM_KINDS := ["translate_pali_to_en", "translate_en_to_pali", "answer_in_pali"]



## Lowercase, strip punctuation, collapse whitespace. Hyphens are kept: they are
## meaningful inside endings such as "-mi" and "-(a)nti".
static func normalize(text: String) -> String:
	var s := text.strip_edges().to_lower()
	for p in PUNCTUATION:
		s = s.replace(p, "")
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s.strip_edges()


## Replace every diacritic-bearing letter with its base letter.
static func strip_marks(text: String) -> String:
	var out := ""
	for i in text.length():
		var ch := text[i]
		out += String(MARKS.get(ch.to_lower(), ch))
	return out


## True when two answers differ only in their diacritics.
static func marks_only_difference(expected: String, actual: String) -> bool:
	var e := normalize(expected)
	var a := normalize(actual)
	return e != a and strip_marks(e) == strip_marks(a)


## Which marked letters in `expected` are not spelled the same in `actual`.
## Handles both a dropped mark ("uttitthami") and an added one ("vāsa").
## Returns empty when the two are not a marks-only difference.
static func differing_marks(expected: String, actual: String) -> PackedStringArray:
	var out := PackedStringArray()
	var e := normalize(expected)
	var a := normalize(actual)
	if e.length() != a.length() or strip_marks(e) != strip_marks(a):
		return out
	for i in e.length():
		var ce := e[i]
		var ca := a[i]
		if ce == ca:
			continue
		# record whichever side carries the mark
		if MARKS.has(ce) and not out.has(ce):
			out.append(ce)
		elif MARKS.has(ca) and not out.has(ca):
			out.append(ca)
	return out


static func matches_any(candidate: String, accepted: Array) -> bool:
	var c := normalize(candidate)
	for a in accepted:
		if normalize(String(a)) == c:
			return true
	return false


## The accepted answer the candidate differs from only by marks, if any.
static func mark_twin(candidate: String, accepted: Array) -> String:
	for a in accepted:
		if marks_only_difference(String(a), candidate):
			return String(a)
	return ""


## Grade one exercise against player input.
##
## Returns:
##   { "verdict": "correct"|"almost"|"wrong"|"no_key",
##     "missing_marks": PackedStringArray,
##     "expected": String,          # the answer to show
##     "accepted": Array }          # every acceptable answer
static func grade(exercise: Dictionary, input: String) -> Dictionary:
	if String(exercise.get("key_status", "pending")) != "authored":
		return _no_key()

	var kind := String(exercise.get("kind", ""))

	if kind == "translate_en_to_pali":
		var accepted: Array = exercise.get("accepted_pali", [])
		if accepted.is_empty():
			return _no_key()
		return _verdict_for(input, accepted)

	if kind == "translate_pali_to_en":
		# A trilingual drill accepts the meaning in Vietnamese as well as English:
		# the learner should not be marked wrong for answering in their own
		# language. Both lists are merged and compared the same way.
		var accepted: Array = []
		for key in ["accepted_en", "accepted_vi"]:
			for a in exercise.get(key, []):
				var s := String(a).strip_edges()
				if s != "" and not accepted.has(s):
					accepted.append(s)
		# The primary answer the drill reveals is the Vietnamese one; the
		# English renderings stay in the accepted set as lenient extras.
		var primary := String(exercise.get("answer_vi", "")).strip_edges()
		if primary == "":
			primary = String(exercise.get("answer_en", "")).strip_edges()
		if primary != "" and not accepted.has(primary):
			accepted.insert(0, primary)
		if not accepted.has(String(exercise.get("answer_en", ""))) and String(exercise.get("answer_en", "")) != "":
			accepted.append(String(exercise.get("answer_en", "")).strip_edges())
		if accepted.is_empty():
			return _no_key()
		# Neither language carries diacritics, so a marks-only verdict cannot arise.
		return _verdict_for(input, accepted, primary)

	if kind == "answer_in_pali":
		var accepted: Array = exercise.get("accepted_pali", [])
		if accepted.is_empty() and exercise.has("answer"):
			accepted = [exercise["answer"]]
		if accepted.is_empty():
			return _no_key()
		return _verdict_for(input, accepted)

	if SHORT_KINDS.has(kind):
		var answer := String(exercise.get("answer", ""))
		if answer == "":
			return _no_key()
		return _verdict_for(input, [answer])

	return _no_key()


## Shared comparison used by every kind: exact match wins, a marks-only
## difference is "almost", anything else is "wrong".
## Vietnamese glosses are phrased freely: Pali person endings do not encode
## gender, so "ông ấy đi" / "anh ấy đi" / "nó đi" are all correct renderings
## of gacchati.  Expand the accepted strings with pronoun-equivalents so any
## natural phrasing scores as correct.
const GLOSS_SYNONYM_GROUPS := [
	["ông ấy", "ông ta", "anh ấy", "anh ta", "cô ấy", "cô ta", "bà ấy", "nó", "hắn", "y"],
	["tôi", "mình", "tôi đây", "con"],
	["chúng tôi", "chúng ta", "chúng mình"],
	["họ", "các ông ấy", "các anh ấy", "chúng nó", "chúng"],
]


static func _gloss_variants(text: String) -> Array:
	var variants: Array = [text]
	var lower := text.to_lower()
	for group in GLOSS_SYNONYM_GROUPS:
		for phrase in group:
			if text.to_lower().contains(phrase):
				for other in group:
					if other != phrase:
						var v := text.replace(phrase, other)
						if not variants.has(v):
							variants.append(v)
	return variants



static func _verdict_for(input: String, accepted: Array, primary: String = "") -> Dictionary:
	var exp := primary
	if exp == "" and accepted.size() > 0:
		exp = String(accepted[0])

	var expanded: Array = accepted.duplicate()
	for a in accepted:
		for v in _gloss_variants(String(a)):
			if not expanded.has(v):
				expanded.append(v)
	if matches_any(input, expanded):
		return _result(VERDICT_CORRECT, PackedStringArray(), accepted, exp)

	var twin := mark_twin(input, accepted)
	if twin != "":
		var marks := differing_marks(twin, input)
		return _result(VERDICT_ALMOST, marks, accepted, twin)

	return _result(VERDICT_WRONG, PackedStringArray(), accepted, exp)


static func is_correct(verdict: String) -> bool:
	return verdict == VERDICT_CORRECT


## True for anything that should count as a win for the streak and merit: the
## learner clearly knew the answer and only the marks were off.
static func counts_as_known(verdict: String) -> bool:
	return verdict == VERDICT_CORRECT or verdict == VERDICT_ALMOST


static func _no_key() -> Dictionary:
	return {
		"verdict": VERDICT_NO_KEY,
		"missing_marks": PackedStringArray(),
		"expected": "",
		"accepted": [],
	}


static func _result(verdict: String, marks: PackedStringArray, accepted: Array,
		expected: String = "") -> Dictionary:
	var exp := expected
	if exp == "" and accepted.size() > 0:
		exp = String(accepted[0])
	return {
		"verdict": verdict,
		"missing_marks": marks,
		"expected": exp,
		"accepted": accepted,
	}


## Returns true if the exercise kind is suitable for LLM fallback grading.
static func is_llm_eligible(exercise: Dictionary) -> bool:
	return LLM_KINDS.has(String(exercise.get("kind", "")))


## Prepares the JSON payload for backend POST /grade.
static func build_grade_payload(exercise: Dictionary, input: String, local_result: Dictionary = {}) -> Dictionary:
	var kind := String(exercise.get("kind", ""))
	var prompt_str := ""
	var pvi := String(exercise.get("prompt_vi", ""))
	if kind == "translate_pali_to_en":
		var g := String(exercise.get("given", ""))
		prompt_str = "%s: %s" % [pvi if pvi != "" else "Dịch sang tiếng Việt hoặc Anh", g]
	elif kind == "translate_en_to_pali":
		var gvi := String(exercise.get("given_vi", ""))
		var g := gvi if gvi != "" else String(exercise.get("given_en", ""))
		prompt_str = "%s: %s" % [pvi if pvi != "" else "Dịch sang tiếng Pali", g]
	elif kind == "answer_in_pali":
		var g := String(exercise.get("given", ""))
		prompt_str = "%s: %s" % [pvi if pvi != "" else "Trả lời bằng tiếng Pali", g]
	else:
		var g := String(exercise.get("given", ""))
		prompt_str = g if g != "" else "Trả lời"

	var expected: Array = []
	if local_result.has("accepted") and typeof(local_result["accepted"]) == TYPE_ARRAY and not (local_result["accepted"] as Array).is_empty():
		expected = (local_result["accepted"] as Array).duplicate()
	else:
		if kind == "translate_en_to_pali":
			expected = (exercise.get("accepted_pali", []) as Array).duplicate()
		elif kind == "translate_pali_to_en":
			var primary := String(exercise.get("answer_vi", "")).strip_edges()
			if primary != "":
				expected.append(primary)
			for key in ["accepted_vi", "accepted_en"]:
				for a in exercise.get(key, []):
					var s := String(a).strip_edges()
					if s != "" and not expected.has(s):
						expected.append(s)
			var en := String(exercise.get("answer_en", "")).strip_edges()
			if en != "" and not expected.has(en):
				expected.append(en)
		elif kind == "answer_in_pali":
			expected = (exercise.get("accepted_pali", []) as Array).duplicate()
			if expected.is_empty() and exercise.has("answer"):
				expected.append(String(exercise["answer"]))
		elif exercise.has("answer"):
			expected.append(String(exercise["answer"]))

	if expected.size() > 20:
		expected = expected.slice(0, 20)

	var str_expected: Array[String] = []
	for item in expected:
		str_expected.append(String(item))

	return {
		"prompt": prompt_str,
		"expected": str_expected,
		"given": input.strip_edges()
	}


## Merges LLM response into local grading result.
## Local correct or almost is authoritative and is never overwritten.
## If LLM failed, returned fallback or invalid shape, local result is preserved.
static func merge_llm_result(local_result: Dictionary, llm_response: Dictionary) -> Dictionary:
	if local_result.get("verdict", "") != VERDICT_WRONG:
		return local_result

	if llm_response.is_empty() or bool(llm_response.get("fallback", false)):
		return local_result

	var v := String(llm_response.get("verdict", "")).strip_edges().to_lower()
	if v != VERDICT_CORRECT and v != VERDICT_ALMOST and v != VERDICT_WRONG:
		return local_result

	var merged := local_result.duplicate()
	merged["verdict"] = v

	var acc: float = 0.0
	if llm_response.has("accuracy"):
		acc = clampf(float(llm_response["accuracy"]), 0.0, 1.0)
	else:
		if v == VERDICT_CORRECT:
			acc = 1.0
		elif v == VERDICT_ALMOST:
			acc = 0.7
		else:
			acc = 0.0
	merged["accuracy"] = acc

	var fb := String(llm_response.get("feedback", "")).strip_edges()
	if fb.length() > 200:
		fb = fb.left(200)
	merged["feedback"] = fb
	merged["llm_used"] = true

	return merged