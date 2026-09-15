extends Node

## Loads and sanity-checks the curated lesson JSON. Autoload name: ContentDB.
##
## The Python validator in tools/pali_extract is the real gate, but it only runs
## when a human runs it. This class re-checks the shape at runtime so a malformed
## lesson can never crash the game mid-play: bad files go into load_errors and are
## skipped, and the rest of the content still loads.

const LESSON_DIR := "res://data/lessons"
## Lesson 0 is GIỚI THIỆU (the book's introduction: alphabet, pronunciation,
## terminology) and is always unlocked for new players.
const MIN_LESSON := 0
const MAX_LESSON := 20

## Builds the extra questions for a lesson from its vocabulary and tables.
const ExerciseGen := preload("res://scripts/systems/exercise_gen.gd")

const REQUIRED_KEYS := [
	"schema_version", "id", "number", "title_en", "title_vi",
	"source", "grammar", "tables", "vocabulary", "exercises", "drills",
]

signal content_loaded(count: int)

var lessons: Dictionary = {}
var load_errors: PackedStringArray = []
var ready_numbers: Array[int] = []

## lesson number -> combined authored + generated exercise list
var _pool_cache: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	lessons.clear()
	load_errors.clear()
	ready_numbers.clear()
	_pool_cache.clear()
	for path in _candidate_paths():
		var lesson := _load_one(path)
		if lesson.is_empty():
			continue
		var n := int(lesson["number"])
		if lessons.has(n):
			load_errors.append("%s: duplicate lesson number %d" % [path, n])
			continue
		lessons[n] = lesson
		if String(lesson.get("status", "")) == "ready":
			ready_numbers.append(n)
	ready_numbers.sort()
	content_loaded.emit(ready_numbers.size())


func _candidate_paths() -> PackedStringArray:
	var out := PackedStringArray()
	var files := DirAccess.get_files_at(LESSON_DIR)
	if files.size() > 0:
		for f in files:
			if f.begins_with("lesson_") and f.ends_with(".json") and not f.ends_with(".draft.json"):
				out.append(LESSON_DIR.path_join(f))
	if out.size() > 0:
		out.sort()
		return out
	for n in range(MIN_LESSON, MAX_LESSON + 1):
		var p := "%s/lesson_%02d.json" % [LESSON_DIR, n]
		if FileAccess.file_exists(p):
			out.append(p)
	return out


func _load_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var fh := FileAccess.open(path, FileAccess.READ)
	if fh == null:
		load_errors.append("%s: cannot open" % path)
		return {}
	var text := fh.get_as_text()
	fh.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		load_errors.append("%s: not valid JSON object" % path)
		return {}
	var lesson: Dictionary = parsed
	var problems := validate_shape(lesson, path)
	if problems.size() > 0:
		for p in problems:
			load_errors.append(p)
		return {}
	return lesson


func validate_shape(lesson: Dictionary, path: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	var where := path if path != "" else String(lesson.get("id", "?"))
	for key in REQUIRED_KEYS:
		if not lesson.has(key):
			out.append("%s: missing key %s" % [where, key])
	if out.size() > 0:
		return out
	if int(lesson["schema_version"]) != 1:
		out.append("%s: unsupported schema_version %s" % [where, lesson["schema_version"]])
	var n := int(lesson["number"])
	if n < MIN_LESSON or n > MAX_LESSON:
		out.append("%s: number %d out of range" % [where, n])
	if String(lesson["id"]) != "lesson_%02d" % n:
		out.append("%s: id %s does not match number %d" % [where, lesson["id"], n])
	if String(lesson["title_vi"]).strip_edges() == "":
		out.append("%s: title_vi is empty" % where)
	var ids := {}
	for group in ["grammar", "tables", "vocabulary", "exercises", "drills"]:
		var arr: Variant = lesson.get(group, [])
		if typeof(arr) != TYPE_ARRAY:
			out.append("%s: %s must be an array" % [where, group])
			continue
		for item in arr:
			if typeof(item) != TYPE_DICTIONARY:
				out.append("%s: %s contains a non-object entry" % [where, group])
				continue
			var id := String(item.get("id", ""))
			if id != "":
				if ids.has(id):
					out.append("%s: duplicate id %s" % [where, id])
				ids[id] = true
	for e in lesson.get("exercises", []):
		var kind := String(e.get("kind", ""))
		var status := String(e.get("key_status", ""))
		# "book" = key copied verbatim from the FINAL edition's Bài Giải
		# section; graded exactly like an authored key.
		if status != "authored" and status != "pending" and status != "book":
			out.append("%s/%s: bad key_status %s" % [where, e.get("id", "?"), status])
		if status == "authored" or status == "book":
			if kind == "translate_en_to_pali" and (e.get("accepted_pali", []) as Array).is_empty():
				out.append("%s/%s: authored but accepted_pali empty" % [where, e.get("id", "?")])
			if kind == "translate_pali_to_en" and String(e.get("answer_en", "")).strip_edges() == "":
				out.append("%s/%s: authored but answer_en empty" % [where, e.get("id", "?")])
	return out


func has_lesson(n: int) -> bool:
	return lessons.has(n)


func get_lesson(n: int) -> Dictionary:
	return lessons.get(n, {})


func lesson_numbers() -> Array:
	var keys := lessons.keys()
	keys.sort()
	return keys


func get_vocabulary(n: int) -> Array:
	return get_lesson(n).get("vocabulary", [])


func get_exercises(n: int) -> Array:
	return get_lesson(n).get("exercises", [])


## Everything a drill may ask: the hand-authored exercises plus the ones generated
## from vocabulary and tables. Built once per lesson and cached, since the pool is
## rebuilt every time a drill opens.
##
## This pool is what makes "many questions, no immediate repeats" possible at all:
## the book's own drills are 143 items across five lessons, far too few to avoid
## meeting the same question again.
func get_exercise_pool(n: int) -> Array:
	if _pool_cache.has(n):
		return _pool_cache[n]
	var lesson := get_lesson(n)
	if lesson.is_empty():
		return []
	var pool: Array = (lesson.get("exercises", []) as Array).duplicate()
	pool.append_array(ExerciseGen.generate_for_lesson(lesson))
	_pool_cache[n] = pool
	return pool


func pool_size(n: int) -> int:
	return get_exercise_pool(n).size()


func get_exercises_of_kind(n: int, kind: String) -> Array:
	var out := []
	for e in get_exercises(n):
		if String(e.get("kind", "")) == kind:
			out.append(e)
	return out


func get_drills(n: int) -> Array:
	return get_lesson(n).get("drills", [])


func get_table(lesson_number: int, table_id: String) -> Dictionary:
	for t in get_lesson(lesson_number).get("tables", []):
		if String(t.get("id", "")) == table_id:
			return t
	return {}


func count_exercises() -> int:
	var total := 0
	for n in lessons:
		total += (lessons[n].get("exercises", []) as Array).size()
	return total


func count_authored() -> int:
	var total := 0
	for n in lessons:
		for e in lessons[n].get("exercises", []):
			var st := String(e.get("key_status", ""))
			if st == "authored" or st == "book":
				total += 1
	return total


func collect_non_ascii_chars() -> String:
	var seen := {}
	for n in lessons:
		_collect_chars(lessons[n], seen)
	var keys := seen.keys()
	keys.sort()
	return "".join(keys)


func _collect_chars(value: Variant, into: Dictionary) -> void:
	match typeof(value):
		TYPE_STRING:
			for ch in String(value):
				if ch.unicode_at(0) > 127:
					into[ch] = true
		TYPE_DICTIONARY:
			for k in value:
				_collect_chars(value[k], into)
		TYPE_ARRAY:
			for item in value:
				_collect_chars(item, into)