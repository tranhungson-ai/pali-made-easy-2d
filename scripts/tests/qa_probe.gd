extends Node

## QA probe: exposes `qa_*` helpers that Hera's `game qa discover` finds and that a
## QA scenario asserts against.
##
## Kept out of the gameplay scenes so QA-only code never ships inside a game node,
## while still running with the real autoloads and the real curated content - which
## is the point of asserting here instead of only in Python.
##
## `game.assert` checks node PROPERTIES, so every requirement verdict is published
## as a boolean property. A scenario asserts `qa_ok_x eq true`, which fails loudly
## rather than recording a dictionary nobody inspects.
##
## The checks are split into one runner per requirement on purpose: evaluating
## everything in a single call instantiates five drill scenes, the whole world and
## does file I/O, which can exceed Hera's default 5s request timeout. One fast call
## per requirement keeps every scenario step comfortably inside it.
##
## Two ways to run it:
##   headless (no editor; prints a report and exits non-zero on failure):
##     Godot --headless --path <project> --quit-after 300 res://scenes/tests/QaProbe.tscn
##     or: pwsh -File tools/qa/run_headless.ps1
##   interactive (for `hera game qa --file tools/qa/vertical_slice.json`), where it
##     stays alive so the scenario can call the runners and assert on the results.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const FontAudit := preload("res://scripts/tests/font_audit.gd")

var qa_ok_content := false
var qa_ok_font := false
var qa_ok_grading := false
var qa_ok_punna := false
var qa_ok_save := false
var qa_ok_drills := false
var qa_ok_world := false
var qa_ok_pool := false
var qa_summary := ""
var qa_drill_report := ""
var qa_world_report := ""
var qa_pool_report := ""


# ------------------------------------------------------------- observations

## Content actually loaded, with the counts a lesson course must have.
func qa_content() -> Dictionary:
	return {
		"lessons": ContentDB.ready_numbers.size(),
		"lesson_numbers": str(ContentDB.ready_numbers),
		"exercises": ContentDB.count_exercises(),
		"authored": ContentDB.count_authored(),
		"load_errors": ContentDB.load_errors.size(),
	}


## Every non-ASCII character the content uses must be renderable by the theme font.
func qa_font() -> Dictionary:
	var audit: Dictionary = FontAudit.new().audit()
	var missing := ""
	var font: Font = load("res://resources/theme/pali_font.tres")
	var content_chars := ContentDB.collect_non_ascii_chars()
	for ch in content_chars:
		if not font.has_char(ch.unicode_at(0)):
			missing += ch
	return {
		"baseline_ok": audit.get("ok", false),
		"baseline_missing": String(audit.get("missing", "")),
		"content_chars": content_chars.length(),
		"content_missing": missing,
		"resolved_font": String(audit.get("resolved_font", "")),
	}


## The grading contract, probed with Pali the book actually teaches.
func qa_grading() -> Dictionary:
	var ex := {"id": "qa", "kind": "translate_en_to_pali",
			"key_status": "authored",
			"accepted_pali": ["Uttiṭṭhāmi.", "Ahaṃ uttiṭṭhāmi."]}
	var exact := Grading.grade(ex, "Uttiṭṭhāmi.")
	var pronoun := Grading.grade(ex, "Ahaṃ uttiṭṭhāmi.")
	var sloppy := Grading.grade(ex, "Uttitthami.")
	var wrong := Grading.grade(ex, "Gacchāmi.")
	var pending := Grading.grade(
			{"id": "p", "kind": "translate_en_to_pali", "key_status": "pending",
			"accepted_pali": []}, "x")
	var marks: PackedStringArray = sloppy["missing_marks"]
	# ḷ specifically: this letter was once missing from a duplicate copy of the
	# mark list inside the grader, so a dropped ḷ went unnamed. It must be named.
	var ldot := Grading.grade(
			{"id": "ldot", "kind": "find_base", "key_status": "authored",
			"answer": "ka\u1E37\u0101"}, "kala")
	var ldot_marks: PackedStringArray = ldot["missing_marks"]
	return {
		"exact": String(exact["verdict"]),
		"pronoun_optional": String(pronoun["verdict"]),
		"sloppy": String(sloppy["verdict"]),
		"sloppy_marks": " ".join(marks),
		"wrong": String(wrong["verdict"]),
		"pending": String(pending["verdict"]),
		"ldot_verdict": String(ldot["verdict"]),
		"ldot_marks": " ".join(ldot_marks),
	}


## Merit must accumulate, never go negative, and refuse overspending.
func qa_punna() -> Dictionary:
	var p = Punna.new()
	p.award(100, Punna.SOURCE_BHAVANA)
	p.award(20, Punna.SOURCE_DANA)
	var total_after_award: int = p.total
	var spent: bool = p.spend(50)
	var overspend: bool = p.spend(9999)
	return {
		"total_after_award": total_after_award,
		"spent": spent,
		"total_after_spend": p.total,
		"overspend_refused": not overspend,
		"never_negative": p.total >= 0,
		"dana_ledger": int(p.by_source[Punna.SOURCE_DANA]),
	}


## A save must survive a round trip, including int-keyed lesson progress.
func qa_save_roundtrip() -> Dictionary:
	GameState.reset_progress()
	GameState.award_punna(77, Punna.SOURCE_BHAVANA)
	GameState.complete_lesson(1)
	GameState.srs_record("qa_vocab", true)
	var wrote: bool = GameState.save_progress()
	var merit_before: int = GameState.punna_total()
	GameState.reset_progress()
	var merit_cleared: int = GameState.punna_total()
	var read_ok: bool = GameState.load_progress()
	var result := {
		"wrote": wrote,
		"cleared_on_reset": merit_cleared == 0,
		"reloaded": read_ok,
		"merit_restored": GameState.punna_total() == merit_before,
		"lesson_restored": GameState.is_lesson_complete(1),
		"srs_restored": GameState.srs.has("qa_vocab"),
	}
	# leave no save behind
	SaveSystem.delete_save()
	GameState.reset_progress()
	return result


## Instantiate a drill scene, read one of its internal arrays, and free it.
func _probe_drill(scene_path: String, var_name: String) -> int:
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return -1
	var inst: Node = packed.instantiate()
	add_child(inst)
	var value: Variant = inst.get(var_name)
	var count := -1
	if typeof(value) == TYPE_ARRAY:
		count = (value as Array).size()
	inst.queue_free()
	return count


## Each drill must actually gather its content, not merely load.
func qa_drills() -> Dictionary:
	return {
		"drill_host": _probe_drill("res://scenes/drills/DrillHost.tscn", "_queue"),
		"memory": _probe_drill("res://scenes/drills/MemoryDrill.tscn", "_phrases"),
		"vocab_recall": _probe_drill("res://scenes/drills/VocabRecall.tscn", "_items"),
		"vocab_match": _probe_drill("res://scenes/drills/VocabMatch.tscn", "_items"),
		"table_rows": _probe_drill("res://scenes/drills/TableDrill.tscn", "_rows"),
	}


## Ids of the questions a fresh DrillHost for `lesson` would ask.
func _drill_queue_ids(lesson: int) -> Array:
	var packed: PackedScene = load("res://scenes/drills/DrillHost.tscn")
	if packed == null:
		return []
	var inst: Node = packed.instantiate()
	inst.set("lesson_number", lesson)
	add_child(inst)
	var out := []
	for e in inst.get("_queue"):
		out.append(String(e.get("id", "")))
	inst.queue_free()
	return out


## Directly proves the point of the whole exercise: open the same lesson twice and
## the second sitting must not repeat the first.
func qa_no_repeat() -> Dictionary:
	GameState.reset_progress()
	var first := _drill_queue_ids(1)
	for id in first:
		GameState.mark_asked(id)
	var second := _drill_queue_ids(1)

	var overlap := 0
	for id in second:
		if first.has(id):
			overlap += 1
	var per_lesson := {}
	for n in ContentDB.ready_numbers:
		per_lesson[n] = ContentDB.pool_size(n)

	# The trilingual prompt must actually carry both languages.
	var trilingual := false
	for e in ContentDB.get_exercise_pool(1):
		if String(e.get("kind", "")) == "translate_en_to_pali" \
				and String(e.get("given_en", "")) != "" \
				and String(e.get("given_vi", "")) != "":
			trilingual = true
			break

	GameState.reset_progress()
	return {
		"first_size": first.size(),
		"second_size": second.size(),
		"overlap": overlap,
		"pool_per_lesson": str(per_lesson),
		"trilingual_prompt": trilingual,
	}


## The world builds its places in code, so instantiating it is the only way to
## prove the region contains what the design says it does.
func qa_world() -> Dictionary:
	var packed: PackedScene = load("res://scenes/world/World.tscn")
	if packed == null:
		return {"places": -1, "has_player": false, "all_kinds_present": false}
	var world: Node = packed.instantiate()
	add_child(world)

	var kinds := {}
	var places := 0
	var has_player := false
	for child in world.get_children():
		if child.has_meta("kind"):
			places += 1
			kinds[String(child.get_meta("kind"))] = true
		if child is CharacterBody2D:
			has_player = true

	var required := ["npc", "shrine", "gate", "memory", "vocab_recall",
			"vocab_match", "table"]
	var all_present := true
	for k in required:
		if not kinds.has(k):
			all_present = false

	world.queue_free()
	return {
		"places": places,
		"has_player": has_player,
		"all_kinds_present": all_present,
		"kinds": str(kinds.keys()),
	}


## The question pool, and the machinery that stops a wrong answer coming straight
## back. This is the check that the trilingual generator actually produced usable
## questions rather than, say, empty ones or duplicates.
func qa_pool() -> Dictionary:
	var per_lesson := {}
	var total_pool := 0
	var total_authored := 0
	var duplicates := 0
	var unusable := 0
	var generated := 0
	var kinds := {}
	for n in ContentDB.ready_numbers:
		var pool := ContentDB.get_exercise_pool(n)
		var authored: int = ContentDB.get_exercises(n).size()
		per_lesson[n] = pool.size()
		total_pool += pool.size()
		total_authored += authored
		var seen := {}
		for e in pool:
			var id := String(e.get("id", ""))
			if id == "":
				unusable += 1
				continue
			if seen.has(id):
				duplicates += 1
			seen[id] = true
			if bool(e.get("generated", false)):
				generated += 1
			var k := String(e.get("kind", ""))
			kinds[k] = int(kinds.get(k, 0)) + 1
			# every question must be gradable
			if String(e.get("key_status", "")) != "authored":
				unusable += 1

	# --- no-repeat bookkeeping -------------------------------------------
	GameState.mark_asked("qa_probe_item")
	var recent_works := GameState.is_recent("qa_probe_item")
	var split := GameState.split_by_recency([
		{"id": "qa_probe_item"}, {"id": "qa_probe_other"}])
	var split_works := (split["recent"] as Array).size() == 1 \
			and (split["fresh"] as Array).size() == 1

	# --- a wrong answer must not become due immediately ------------------
	GameState.reset_progress()
	GameState.srs_record("qa_probe_vocab", false)
	var due := int(GameState.srs["qa_probe_vocab"].get("due", 0))
	var now := int(Time.get_unix_time_from_system())
	var deferred := due - now
	GameState.reset_progress()

	return {
		"per_lesson": str(per_lesson),
		"total_pool": total_pool,
		"total_authored": total_authored,
		"generated": generated,
		"duplicates": duplicates,
		"unusable": unusable,
		"kinds": str(kinds),
		"recent_works": recent_works,
		"split_works": split_works,
		"wrong_deferred_seconds": deferred,
	}


# ---------------------------------------------------------------- runners
#
# One fast runner per requirement. Each publishes its verdict as a property and
# returns it, so a scenario can call them individually and then assert.

func qa_run_content() -> bool:
	var c := qa_content()
	qa_ok_content = int(c["lessons"]) == 5 \
			and int(c["authored"]) == int(c["exercises"]) \
			and int(c["load_errors"]) == 0
	return qa_ok_content


func qa_run_font() -> bool:
	var f := qa_font()
	qa_ok_font = String(f["content_missing"]) == "" and bool(f["baseline_ok"])
	return qa_ok_font


func qa_run_grading() -> bool:
	var g := qa_grading()
	qa_ok_grading = String(g["exact"]) == "correct" \
			and String(g["pronoun_optional"]) == "correct" \
			and String(g["sloppy"]) == "almost" \
			and String(g["sloppy_marks"]).contains("ṭ") \
			and String(g["sloppy_marks"]).contains("ā") \
			and String(g["ldot_verdict"]) == "almost" \
			and String(g["ldot_marks"]).contains("ḷ") \
			and String(g["wrong"]) == "wrong" \
			and String(g["pending"]) == "no_key"
	return qa_ok_grading


func qa_run_punna() -> bool:
	var p := qa_punna()
	qa_ok_punna = int(p["total_after_award"]) == 120 \
			and int(p["total_after_spend"]) == 70 \
			and bool(p["overspend_refused"]) \
			and bool(p["never_negative"])
	return qa_ok_punna


func qa_run_save() -> bool:
	var s := qa_save_roundtrip()
	qa_ok_save = bool(s["wrote"]) and bool(s["cleared_on_reset"]) \
			and bool(s["reloaded"]) and bool(s["merit_restored"]) \
			and bool(s["lesson_restored"]) and bool(s["srs_restored"])
	return qa_ok_save


func qa_run_drills() -> bool:
	var d := qa_drills()
	qa_drill_report = str(d)
	qa_ok_drills = int(d["drill_host"]) > 0 and int(d["memory"]) > 0 \
			and int(d["vocab_recall"]) > 0 and int(d["vocab_match"]) > 0 \
			and int(d["table_rows"]) > 0
	return qa_ok_drills


func qa_run_world() -> bool:
	var w := qa_world()
	qa_world_report = str(w)
	qa_ok_world = int(w["places"]) >= 9 and bool(w["has_player"]) \
			and bool(w["all_kinds_present"])
	return qa_ok_world


## The question pool must be much bigger than the hand-written drills, every item
## must be gradable and uniquely identified, the second sitting of a lesson must not
## repeat the first, and a wrong answer must not be due again immediately.
func qa_run_pool() -> bool:
	var p := qa_pool()
	var r := qa_no_repeat()
	p["no_repeat"] = r
	qa_pool_report = str(p)
	qa_ok_pool = int(p["total_pool"]) >= 300 \
			and int(p["total_pool"]) > int(p["total_authored"]) * 2 \
			and int(p["generated"]) >= 200 \
			and int(p["duplicates"]) == 0 \
			and int(p["unusable"]) == 0 \
			and bool(p["recent_works"]) \
			and bool(p["split_works"]) \
			and int(p["wrong_deferred_seconds"]) > 60 \
			and int(r["first_size"]) > 0 \
			and int(r["overlap"]) == 0 \
			and bool(r["trilingual_prompt"])
	return qa_ok_pool


func qa_ok_all() -> bool:
	return qa_ok_content and qa_ok_font and qa_ok_grading and qa_ok_punna \
			and qa_ok_save and qa_ok_drills and qa_ok_world and qa_ok_pool


func _qa_summary() -> String:
	qa_summary = ("content=%s font=%s grading=%s punna=%s save=%s drills=%s "
			+ "world=%s pool=%s") % [
		qa_ok_content, qa_ok_font, qa_ok_grading, qa_ok_punna, qa_ok_save,
		qa_ok_drills, qa_ok_world, qa_ok_pool]
	return qa_summary


## Evaluate everything in one call (used by the headless report).
func qa_run_all() -> Dictionary:
	qa_run_content()
	qa_run_font()
	qa_run_grading()
	qa_run_punna()
	qa_run_save()
	qa_run_drills()
	qa_run_world()
	qa_run_pool()
	_qa_summary()
	return {
		"content": qa_ok_content, "font": qa_ok_font, "grading": qa_ok_grading,
		"punna": qa_ok_punna, "save": qa_ok_save, "drills": qa_ok_drills,
		"world": qa_ok_world, "pool": qa_ok_pool, "summary": qa_summary,
	}


# ------------------------------------------------------------- headless run

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		print("[qa] interactive play: awaiting scenario calls")
		return
	qa_run_all()
	print("=== QA probe ===")
	var c := qa_content()
	print("[content] lessons=%s exercises=%s authored=%s load_errors=%s" % [
		c["lessons"], c["exercises"], c["authored"], c["load_errors"]])
	var fnt := qa_font()
	print("[font] resolved='%s' content_chars=%s missing='%s'" % [
		fnt["resolved_font"], fnt["content_chars"], fnt["content_missing"]])
	var g := qa_grading()
	print("[grading] exact=%s pronoun=%s sloppy=%s marks='%s' wrong=%s pending=%s ldot=%s/%s" % [
		g["exact"], g["pronoun_optional"], g["sloppy"], g["sloppy_marks"],
		g["wrong"], g["pending"], g["ldot_verdict"], g["ldot_marks"]])
	var p := qa_punna()
	print("[punna] award=%s spend=%s overspend_refused=%s never_negative=%s" % [
		p["total_after_award"], p["total_after_spend"],
		p["overspend_refused"], p["never_negative"]])
	print("[drills] %s" % qa_drill_report)
	print("[world] %s" % qa_world_report)
	print("[pool] %s" % qa_pool_report)
	print("=== %s ===" % qa_summary)
	print("QA PROBE %s" % ("PASS" if qa_ok_all() else "FAIL"))
	get_tree().quit(0 if qa_ok_all() else 1)