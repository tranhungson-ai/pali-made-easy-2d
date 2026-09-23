extends Node

## Player progress, the merit ledger and the spaced-repetition store.
## Autoload name: `GameState`.
##
## Owns a `Punna` instance instead of exposing the ledger as its own autoload:
## merit only ever changes as a consequence of progress, so keeping them in one
## object guarantees a save is internally consistent.
##
## Scripts are reached with `preload()` rather than `class_name` so that symbol
## resolution never depends on the editor's global class cache being warm.

const Punna := preload("res://scripts/systems/punna.gd")
const InputSetup := preload("res://scripts/systems/input_setup.gd")

signal punna_changed(total: int, delta: int, source: String)
signal streak_changed(streak: int)
signal progress_changed()

const DEFAULT_REGION := "savatthi"

## Spaced-repetition intervals in seconds, indexed by Leitner box 0-5.
## This is the engine behind the "memory training" pillar.
const SRS_INTERVALS := [300, 900, 3600, 86400, 259200, 604800]
const SRS_MAX_BOX := 5

## A wrong answer used to set `due` to *now*, which made the same question come
## straight back - the same item could reappear immediately, which is discouraging
## and wastes the learner's attention. Instead a wrong answer parks the item for a
## short cooldown, long enough that it is not repeated in the same sitting.
const SRS_WRONG_COOLDOWN := 600

## How long a question stays out of rotation after being asked, so the drill does
## not serve the same question twice in a row. Fifteen minutes covers a sitting.
const RECENT_WINDOW := 900

## exercise id -> unix time it was last asked. Persisted, so restarting the game
## does not immediately repeat what the learner just saw.
var recent_ids: Dictionary = {}

var punna                                    ## Punna instance
var streak: int = 0
var completed_lessons: Dictionary = {}       ## lesson number -> true
var completed_drills: Dictionary = {}        ## drill id -> true
var srs: Dictionary = {}                     ## vocab id -> {box,due,seen,right}
var current_region: String = DEFAULT_REGION
var player_position: Vector2 = Vector2.ZERO
var last_drill_id: String = ""
var touch_ui: int = 0
## Sentinel value indicating no pending lesson has been chosen in the world.
const UNSET_LESSON: int = -1
## Lesson picked in the world; DrillHost uses it when none is set explicitly.
var pending_lesson: int = UNSET_LESSON
## Exercise kind filter set before opening DrillHost (e.g. "cloze"); empty means no filter.
var pending_kind_filter: String = ""


func _ready() -> void:
	punna = Punna.new()
	InputSetup.ensure_actions()
	# Push the current save once the player signs in, so the leaderboard
	# reflects them right away.
	CloudSync.signed_in.connect(_on_cloud_signed_in)


# ------------------------------------------------------------------- merit

func award_punna(amount: int, source: String) -> int:
	var got: int = punna.award(amount, source)
	if got > 0:
		punna_changed.emit(punna.total, got, source)
		progress_changed.emit()
	return got


func spend_punna(amount: int) -> bool:
	var ok: bool = punna.spend(amount)
	if ok:
		punna_changed.emit(punna.total, -amount, "dedicated")
		progress_changed.emit()
	return ok


func punna_total() -> int:
	return punna.total


func punna_title() -> String:
	return punna.titre()


# ------------------------------------------------------------------ streak

func note_answer(correct: bool) -> void:
	if correct:
		streak += 1
	else:
		streak = 0
	streak_changed.emit(streak)


# ------------------------------------------------------- drill completion

## Records a finished drill and pays out merit.  Returns a summary Dictionary
## the results screen can render.
func register_drill_result(drill_id: String, correct: int, total: int,
		source: String = Punna.SOURCE_BHAVANA) -> Dictionary:
	var accuracy := 0.0 if total <= 0 else float(correct) / float(total)
	var first_time := not completed_drills.has(drill_id)
	var times_done := int(completed_drills.get(drill_id, false)) + 1
	var amount: int = punna.compute_reward(accuracy, first_time, streak, times_done)
	var awarded := award_punna(amount, source)
	completed_drills[drill_id] = times_done
	last_drill_id = drill_id
	return {
		"drill_id": drill_id,
		"correct": correct,
		"total": total,
		"accuracy": accuracy,
		"first_time": first_time,
		"award": awarded,
	}


# ---------------------------------------------------------------- lessons

func is_lesson_unlocked(n: int) -> bool:
	return ContentDB.ready_numbers.has(n)


func is_lesson_complete(n: int) -> bool:
	return completed_lessons.has(n)


func complete_lesson(n: int) -> void:
	if completed_lessons.has(n):
		return
	completed_lessons[n] = true
	progress_changed.emit()


## Suggested or fallback lesson for study sessions when pending_lesson is unset.
## In open progression all lessons are open, but a beginner starts at lesson 1,
## and a player who finished lessons 0–5 lands on lesson 6 rather than the final lesson.
## Returns the lowest incomplete ready lesson (skipping lesson 0 which has no drills),
## or falls back to the maximum ready lesson when all are completed.
func fallback_lesson() -> int:
	var max_ready: int = ContentDB.ready_numbers.max() if not ContentDB.ready_numbers.is_empty() else 1
	for n in ContentDB.ready_numbers:
		if n < 1:
			continue
		if not is_lesson_complete(n):
			return n
	return max_ready


## Fallback study lesson for drills when pending_lesson is unset.
## Historically named max_unlocked_lesson; delegates to fallback_lesson()
## to keep drills opening the player's active study lesson rather than lesson 15.
func max_unlocked_lesson() -> int:
	return fallback_lesson()


func completed_lesson_count() -> int:
	return completed_lessons.size()


# -------------------------------------------------------------------- SRS

func srs_record(vocab_id: String, correct: bool) -> void:
	var e: Dictionary = srs.get(vocab_id,
			{"box": 0, "due": 0, "seen": 0, "right": 0})
	e["seen"] = int(e["seen"]) + 1
	if correct:
		e["right"] = int(e["right"]) + 1
		e["box"] = mini(int(e["box"]) + 1, SRS_MAX_BOX)
		e["due"] = _now() + SRS_INTERVALS[int(e["box"])]
	else:
		# Back to the start of the ladder, but NOT due immediately: repeating a
		# question the learner just got wrong is what makes a drill feel like it is
		# picking on them. Park it for the cooldown instead.
		e["box"] = 0
		e["due"] = _now() + SRS_WRONG_COOLDOWN
	srs[vocab_id] = e


# ------------------------------------------------------- repeat suppression

## Remember that a question has just been asked.
func mark_asked(exercise_id: String) -> void:
	if exercise_id == "":
		return
	recent_ids[exercise_id] = _now()


## True when this question was asked within the recent window, so a drill should
## prefer something else. Falls back to allowing it once everything is exhausted.
func is_recent(exercise_id: String) -> bool:
	if not recent_ids.has(exercise_id):
		return false
	return _now() - int(recent_ids[exercise_id]) < RECENT_WINDOW


## Split a candidate list into "fresh" and "recently asked", preserving order.
## Drills serve the fresh ones first and only fall back to the rest when they run
## out, which is what keeps a small lesson from becoming unplayable.
func split_by_recency(exercises: Array) -> Dictionary:
	var fresh := []
	var seen := []
	for e in exercises:
		if is_recent(String(e.get("id", ""))):
			seen.append(e)
		else:
			fresh.append(e)
	return {"fresh": fresh, "recent": seen}


## Forget the repeat history (used when starting a new game).
func clear_recent() -> void:
	recent_ids.clear()


## Vocabulary ids from a lesson that are due for review, hardest first.
func srs_due(lesson_number: int) -> Array:
	var now := _now()
	var due := []
	for v in ContentDB.get_vocabulary(lesson_number):
		var id := String(v.get("id", ""))
		var e: Dictionary = srs.get(id, {})
		if e.is_empty() or int(e.get("due", 0)) <= now:
			due.append(id)
	due.sort_custom(func(a, b):
		var ea: Dictionary = srs.get(a, {})
		var eb: Dictionary = srs.get(b, {})
		return int(ea.get("box", 0)) < int(eb.get("box", 0)))
	return due


func srs_strength() -> float:
	## Average box across all studied items, 0.0-1.0. Purely for the HUD.
	if srs.is_empty():
		return 0.0
	var sum := 0
	for id in srs:
		sum += int(srs[id].get("box", 0))
	return float(sum) / float(srs.size() * SRS_MAX_BOX)


# ------------------------------------------------------------- persistence

func reset_progress() -> void:
	punna = Punna.new()
	streak = 0
	completed_lessons.clear()
	completed_drills.clear()
	srs.clear()
	recent_ids.clear()
	current_region = DEFAULT_REGION
	player_position = Vector2.ZERO
	last_drill_id = ""
	touch_ui = 0
	progress_changed.emit()
	punna_changed.emit(0, 0, "")
	streak_changed.emit(0)


func to_dict() -> Dictionary:
	return {
		"punna": punna.to_dict(),
		"streak": streak,
		"completed_lessons": completed_lessons.duplicate(),
		"completed_drills": completed_drills.duplicate(),
		"srs": srs.duplicate(true),
		"recent_ids": recent_ids.duplicate(),
		"current_region": current_region,
		"player_position": [player_position.x, player_position.y],
		"last_drill_id": last_drill_id,
		"touch_ui": touch_ui,
		"pending_lesson": pending_lesson,
		"pending_sentinel": true,
		"pending_kind_filter": pending_kind_filter,
	}


func from_dict(data: Dictionary) -> void:
	punna = Punna.new()
	punna.from_dict(data.get("punna", {}))
	streak = int(data.get("streak", 0))
	# JSON object keys are always strings, so an int-keyed Dictionary comes back
	# as {"1": true}. Convert the keys back to int, otherwise every lookup by
	# lesson number silently fails after a load.
	completed_lessons = {}
	var raw_lessons: Dictionary = data.get("completed_lessons", {})
	for k in raw_lessons:
		completed_lessons[int(k)] = bool(raw_lessons[k])
	completed_drills = {}
	for k in (data.get("completed_drills", {}) as Dictionary):
		var v: Variant = data["completed_drills"][k]
		completed_drills[k] = maxi(int(v) if typeof(v) != TYPE_BOOL else (1 if bool(v) else 0), 1 if bool(v) else int(v))
	srs = (data.get("srs", {}) as Dictionary).duplicate(true)
	recent_ids = (data.get("recent_ids", {}) as Dictionary).duplicate()
	current_region = String(data.get("current_region", DEFAULT_REGION))
	var pos: Variant = data.get("player_position", [0.0, 0.0])
	if typeof(pos) == TYPE_ARRAY and (pos as Array).size() == 2:
		player_position = Vector2(float(pos[0]), float(pos[1]))
	last_drill_id = String(data.get("last_drill_id", ""))
	touch_ui = int(data.get("touch_ui", 0))
	if data.has("pending_sentinel"):
		pending_lesson = int(data.get("pending_lesson", UNSET_LESSON))
	else:
		# Migration: old saves used 0 as "unset" because lesson 0 had no NPC.
		# A stored value <= 0 maps to UNSET_LESSON (-1), while positive values
		# (lessons 1..15) are preserved.
		var raw_pending: int = int(data.get("pending_lesson", 0))
		pending_lesson = raw_pending if raw_pending > 0 else UNSET_LESSON
	pending_kind_filter = String(data.get("pending_kind_filter", ""))
	progress_changed.emit()
	punna_changed.emit(punna.total, 0, "")
	streak_changed.emit(streak)


func save_progress() -> bool:
	var ok := SaveSystem.save_game(to_dict())
	if ok and CloudSync.is_authenticated():
		CloudSync.push_save(to_dict())
	return ok


func _on_cloud_signed_in(_uid: String) -> void:
	CloudSync.push_save(to_dict())


func load_progress() -> bool:
	var data := SaveSystem.load_game()
	if data.is_empty():
		return false
	from_dict(data)
	return true


## Returns true if a usable, loadable save exists on disk.
## A corrupt file or unsupported schema version is treated as no save.
func has_usable_save() -> bool:
	if not SaveSystem.has_save():
		return false
	var data := SaveSystem.load_game()
	return not data.is_empty()


func _now() -> int:
	return int(Time.get_unix_time_from_system())

func return_to_menu() -> void:
	save_progress()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	# Esc anywhere returns to the main menu (ui_cancel is the built-in
	# Escape action registered by the engine).
	if event.is_action_pressed("ui_cancel"):
		# Persist and sync before leaving: Esc always banks the session's
		# learning results to the local save and the leaderboard.
		return_to_menu()

