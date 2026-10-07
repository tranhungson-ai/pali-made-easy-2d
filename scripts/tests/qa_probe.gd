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
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")
const ExerciseGen := preload("res://scripts/systems/exercise_gen.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")

var qa_ok_content := false
var qa_ok_font := false
var qa_ok_font_roles := false
var qa_ok_palettes := false
var qa_ok_grading := false
var qa_ok_punna := false
var qa_ok_save := false
var qa_ok_drills := false
var qa_ok_world := false
var qa_ok_pool := false
var qa_ok_lesson_bound := false
var qa_ok_art := false
var qa_ok_touch := false
var qa_ok_ysort := false
var qa_ysort_covers_landmarks_and_player := false
var qa_summary := ""
var qa_font_roles_report := ""
var qa_palettes_report := ""
var qa_drill_report := ""
var qa_world_report := ""
var qa_pool_report := ""
var qa_lesson_bound_report := ""
var qa_art_report := ""
var qa_touch_report := ""
var qa_ysort_report := ""



# ------------------------------------------------------------- observations

## Content actually loaded, with the counts a lesson course must have.
func qa_content() -> Dictionary:
	var disk_files := 0
	var dir := DirAccess.open(ContentDB.LESSON_DIR)
	if dir != null:
		for f in dir.get_files():
			if f.begins_with("lesson_") and f.ends_with(".json") and not f.ends_with(".draft.json"):
				disk_files += 1

	var ready_contiguous := not ContentDB.ready_numbers.is_empty() and ContentDB.ready_numbers[0] == ContentDB.MIN_LESSON
	for i in range(ContentDB.ready_numbers.size()):
		if ContentDB.ready_numbers[i] != ContentDB.MIN_LESSON + i:
			ready_contiguous = false
			break

	var ready_pools_ok := not ContentDB.ready_numbers.is_empty()
	for n in ContentDB.ready_numbers:
		if ContentDB.pool_size(n) <= 0:
			ready_pools_ok = false
			break
	return {
		"lessons": ContentDB.ready_numbers.size(),
		"total_lessons": ContentDB.lessons.size(),
		"disk_files": disk_files,
		"disk_files_match": disk_files > 0 and disk_files == ContentDB.lessons.size(),
		"ready_contiguous": ready_contiguous,
		"lesson_numbers": str(ContentDB.ready_numbers),
		"exercises": ContentDB.count_exercises(),
		"authored": ContentDB.count_authored(),
		"load_errors": ContentDB.load_errors.size(),
		"ready_pools_ok": ready_pools_ok,
	}


## Every non-ASCII character the content uses must be renderable by the theme font.
func qa_font() -> Dictionary:
	var font: Font = DesignTokens.get_font(DesignTokens.ROLE_PALI)
	if font == null:
		font = load("res://resources/theme/pali_font.tres")
	var missing := ""
	var content_chars := ContentDB.collect_non_ascii_chars()
	for ch in content_chars:
		if font != null and not font.has_char(ch.unicode_at(0)):
			missing += ch
	return {
		"content_chars": content_chars.length(),
		"content_missing": missing,
		"resolved_font": font.get_font_name() if font != null else "",
	}


## Each typography role must render its required character set.
func qa_font_roles() -> Dictionary:
	return FontAudit.new().audit()


static func _linearize_srgb(val: float) -> float:
	val = clampf(val, 0.0, 1.0)
	return val / 12.92 if val <= 0.03928 else pow((val + 0.055) / 1.055, 2.4)


static func _rel_luminance(c: Color) -> float:
	return 0.2126 * _linearize_srgb(c.r) + 0.7152 * _linearize_srgb(c.g) + 0.0722 * _linearize_srgb(c.b)


static func _contrast_ratio(c1: Color, c2: Color) -> float:
	var l1 := _rel_luminance(c1)
	var l2 := _rel_luminance(c2)
	var hi := maxf(l1, l2)
	var lo := minf(l1, l2)
	return (hi + 0.05) / (lo + 0.05)


## Both light and dark palettes must be distinct in ink/ground and meet WCAG AA contrast (>=4.5:1).
func qa_palettes() -> Dictionary:
	var light: Dictionary = DesignTokens.LIGHT_PALETTE
	var dark: Dictionary = DesignTokens.DARK_PALETTE

	var distinct_keys := ["ground", "surface", "ink", "ink_soft"]
	var distinct_ok := true
	for k in distinct_keys:
		if not light.has(k) or not dark.has(k) or light[k] == dark[k]:
			distinct_ok = false
			break

	var text_pairs := [
		["ink", "ground", false],
		["ink_soft", "ground", false],
		["ok", "ground", false],
		["nila", "ground", false],
		["bad", "ground", false],
		["son", "ground", false],
		["ink", "surface", false],
		["ink_soft", "surface", false],
		["son", "surface", false],
	]

	var light_fails: Array[String] = []
	var dark_fails: Array[String] = []

	for p in text_pairs:
		var fg_k: String = p[0]
		var bg_k: String = p[1]
		var is_large: bool = p[2]
		var min_ratio := 3.0 if is_large else 4.5

		if not light.has(fg_k) or not light.has(bg_k):
			light_fails.append("missing %s or %s" % [fg_k, bg_k])
		else:
			var cr_l := _contrast_ratio(light[fg_k], light[bg_k])
			if cr_l < min_ratio:
				light_fails.append("%s/%s=%.2f:1 < %.1f" % [fg_k, bg_k, cr_l, min_ratio])

		if not dark.has(fg_k) or not dark.has(bg_k):
			dark_fails.append("missing %s or %s" % [fg_k, bg_k])
		else:
			var cr_d := _contrast_ratio(dark[fg_k], dark[bg_k])
			if cr_d < min_ratio:
				dark_fails.append("%s/%s=%.2f:1 < %.1f" % [fg_k, bg_k, cr_d, min_ratio])

	var ok: bool = distinct_ok and light_fails.is_empty() and dark_fails.is_empty()
	var rep := "ok=%s (distinct=%s, light_pairs=%d/%d, dark_pairs=%d/%d)" % [
		ok, distinct_ok,
		text_pairs.size() - light_fails.size(), text_pairs.size(),
		text_pairs.size() - dark_fails.size(), text_pairs.size()
	]
	if not light_fails.is_empty():
		rep += " light_fails=[%s]" % ", ".join(light_fails)
	if not dark_fails.is_empty():
		rep += " dark_fails=[%s]" % ", ".join(dark_fails)

	return {
		"ok": ok,
		"distinct": distinct_ok,
		"light_fails": light_fails,
		"dark_fails": dark_fails,
		"report": rep,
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

	# Probes for three new exercise kinds: correct, almost, wrong
	var ex_cloze := {"id": "qa_c", "kind": "cloze", "key_status": "authored", "answer": "vihāro"}
	var cloze_exact := Grading.grade(ex_cloze, "vihāro")
	var cloze_almost := Grading.grade(ex_cloze, "viharo")
	var cloze_wrong := Grading.grade(ex_cloze, "gacchati")

	var ex_wo := {"id": "qa_wo", "kind": "word_order", "key_status": "authored", "answer": "Buddho vihāraṃ gacchati."}
	var wo_exact := Grading.grade(ex_wo, "Buddho vihāraṃ gacchati.")
	var wo_almost := Grading.grade(ex_wo, "Buddho viharam gacchati.")
	var wo_wrong := Grading.grade(ex_wo, "gacchati Buddho vihāraṃ.")

	var ex_fc := {"id": "qa_fc", "kind": "form_choice", "key_status": "authored", "answer": "buddhā"}
	var fc_exact := Grading.grade(ex_fc, "buddhā")
	var fc_almost := Grading.grade(ex_fc, "buddha")
	var fc_wrong := Grading.grade(ex_fc, "dhammo")

	# Sentence-cased accepted answer with synonymous pronoun:
	# "Ông ấy đi." must accept "Anh ấy đi." as correct via _gloss_variants,
	# while a genuinely different answer must still grade wrong.
	var ex_syn := {
		"id": "qa_syn",
		"kind": "translate_pali_to_en",
		"key_status": "authored",
		"accepted_vi": ["Ông ấy đi."],
	}
	var syn_swap := Grading.grade(ex_syn, "Anh ấy đi.")
	var syn_diff := Grading.grade(ex_syn, "Ông ấy ngủ.")

	return {
		"exact": String(exact["verdict"]),
		"pronoun_optional": String(pronoun["verdict"]),
		"sloppy": String(sloppy["verdict"]),
		"sloppy_marks": " ".join(marks),
		"wrong": String(wrong["verdict"]),
		"pending": String(pending["verdict"]),
		"ldot_verdict": String(ldot["verdict"]),
		"ldot_marks": " ".join(ldot_marks),
		"cloze_ok": String(cloze_exact["verdict"]) == "correct" and String(cloze_almost["verdict"]) == "almost" and String(cloze_wrong["verdict"]) == "wrong",
		"wo_ok": String(wo_exact["verdict"]) == "correct" and String(wo_almost["verdict"]) == "almost" and String(wo_wrong["verdict"]) == "wrong",
		"fc_ok": String(fc_exact["verdict"]) == "correct" and String(fc_almost["verdict"]) == "almost" and String(fc_wrong["verdict"]) == "wrong",
		"syn_swap": String(syn_swap["verdict"]),
		"syn_diff": String(syn_diff["verdict"]),
		"synonym_ok": String(syn_swap["verdict"]) == "correct" and String(syn_diff["verdict"]) == "wrong",
	}


## Merit must accumulate, never go negative, and refuse overspending.
func qa_punna() -> Dictionary:
	var p = Punna.new()
	p.award(100, Punna.SOURCE_BHAVANA)
	p.award(20, Punna.SOURCE_DANA)
	var total_after_award: int = p.total
	var spent: bool = p.spend(50)
	var spent_after: int = p.spent_total()
	var available_after: int = p.available()
	var overspend: bool = p.spend(9999)
	return {
		"total_after_award": total_after_award,
		"spent": spent,
		"spent_after": spent_after,
		"available_after": available_after,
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
		"word_order": _probe_drill("res://scenes/drills/WordOrder.tscn", "_items"),
		"form_choice": _probe_drill("res://scenes/drills/FormChoice.tscn", "_items"),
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
## prove the region contains what the design says it does:
## - Enclosure >= 2600 x 1500, ground 4000 x 2800, player clamp agreed
## - Camera zoom at 1.3
## - Scenery huts >= 240 x 190 px
## - Forest holding >= 30 trees across 4 distinct forms
## - Six distinct NPCs with >= 5 distinct robe tints and discriminating postures
## - Three new review stations (cloze, word_order, form_choice) present and activating to correct scenes
## - Cloze station arriving at DrillHost with kind_filter == "cloze" and filtered queue
func qa_world() -> Dictionary:
	var packed: PackedScene = load("res://scenes/world/World.tscn")
	if packed == null:
		return {"places": -1, "has_player": false, "all_kinds_present": false}
	var world: Node = packed.instantiate()
	add_child(world)

	var PlaceArtClass = load("res://scripts/world/place_art.gd")

	var kinds := {}
	var places := 0
	var has_player := false
	var player_node: CharacterBody2D = null
	var npc_areas: Array[Area2D] = []
	var interaction_areas: Array[Area2D] = []
	var hut_size_hints: Array[Vector2] = []
	var forest_trees: Array = []
	var yard_trees: Array = []
	var tree_forms_found: Dictionary = {}
	var yard_tree_forms: Dictionary = {}
	var memory_pos := Vector2.ZERO

	var target_scenery_kinds := ["hut", "shrine", "vocab_recall", "vocab_match", "table", "grove", "gate"]
	var scenery_size_hints: Dictionary = {}
	var scenery_drawn_rects: Dictionary = {}

	var forest_rect_check: Rect2 = world.get("FOREST_RECT") if world.get("FOREST_RECT") != null else Rect2()

	var ysort_node: Node = null
	for child in world.get_children():
		if child.name == "YSort" or (child is Node2D and child.y_sort_enabled and child != world):
			ysort_node = child
			break

	var candidate_nodes: Array[Node] = []
	candidate_nodes.append_array(world.get_children())
	if ysort_node != null:
		candidate_nodes.append_array(ysort_node.get_children())

	for child in candidate_nodes:
		if child is CharacterBody2D:
			has_player = true
			player_node = child
		if child.has_meta("kind") and (child is StaticBody2D or child is Area2D):
			places += 1
			var k := String(child.get_meta("kind"))
			kinds[k] = true
			if child is Area2D:
				interaction_areas.append(child as Area2D)
			if k == "memory" and child is Area2D:
				memory_pos = (child as Area2D).position
			if ["npc", "cloze", "word_order", "form_choice"].has(k) and child is Area2D:
				npc_areas.append(child as Area2D)
		if child.get_script() == PlaceArtClass:
			if child.kind == "hut":
				hut_size_hints.append(child.size_hint)
			if target_scenery_kinds.has(child.kind):
				scenery_size_hints[child.kind] = child.size_hint
				scenery_drawn_rects[child.kind] = child.get_rect()
			if PlaceArtClass.TREE_FORMS.has(child.kind):
				if forest_rect_check.has_point(child.position):
					forest_trees.append(child)
					tree_forms_found[child.kind] = true
				else:
					yard_trees.append(child)
					yard_tree_forms[child.kind] = true
		if child is StaticBody2D or child is Area2D:
			for sub in child.get_children():
				if sub.get_script() == PlaceArtClass:
					if sub.kind == "hut":
						hut_size_hints.append(sub.size_hint)
					if target_scenery_kinds.has(sub.kind):
						scenery_size_hints[sub.kind] = sub.size_hint
						scenery_drawn_rects[sub.kind] = sub.get_rect()

	# 1. Required core kinds and three stations exist
	var required := ["npc", "shrine", "gate", "memory", "vocab_recall",
			"vocab_match", "table", "cloze", "word_order", "form_choice"]
	var all_present := true
	for k in required:
		if not kinds.has(k):
			all_present = false

	var stations_exist: bool = kinds.has("cloze") and kinds.has("word_order") and kinds.has("form_choice")

	# 2. Lesson NPCs (1 per lesson in ContentDB.ready_numbers) and 3 review stations
	var expected_lesson_npcs: int = ContentDB.ready_numbers.size()
	var lesson_counts: Dictionary = {}
	var lesson_npc_count := 0
	var station_npc_count := 0
	var raw_lesson_sequence: Array[int] = []
	var lesson_npc_nodes: Array[Area2D] = []
	var caption_mapping_ok := true

	# Derive caption keywords for each ready lesson from ContentDB lesson data
	var derived_caption_keywords: Dictionary = {}
	for num in ContentDB.ready_numbers:
		var ldata: Dictionary = ContentDB.get_lesson(num)
		var kws: Array[String] = ["bài %d" % num]
		var title_vi: String = String(ldata.get("title_vi", "")).to_lower()
		var raw_title: String = title_vi
		for delim in ["—", "-", ".", ",", ";", "(", ")", "[", "]"]:
			raw_title = raw_title.replace(delim, "|")
		for phrase in raw_title.split("|", false):
			var p := phrase.strip_edges()
			if p.begins_with("§"):
				var space_pos := p.find(" ")
				if space_pos != -1:
					p = p.substr(space_pos).strip_edges()
			if p.length() >= 3 and not p.is_valid_int():
				kws.append(p)
		for sep in ["—", "-", ".", ",", ";", "/", "(", ")", "[", "]"]:
			title_vi = title_vi.replace(sep, " ")
		for token in title_vi.split(" ", false):
			var t := token.strip_edges()
			if t.length() >= 3 and not t.is_valid_int() and not ["căn", "tận", "cùng", "bằng", "vài", "của", "một", "các", "như"].has(t):
				kws.append(t)
		derived_caption_keywords[num] = kws

	for npc in npc_areas:
		var k := String(npc.get_meta("kind", ""))
		if k == "npc":
			lesson_npc_count += 1
			lesson_npc_nodes.append(npc)
			var l := int(npc.get_meta("lesson", -1))
			raw_lesson_sequence.append(l)
			lesson_counts[l] = lesson_counts.get(l, 0) + 1

			# Validate caption corresponds to this lesson using derived keywords
			var cap := String(npc.get_meta("caption", "")).to_lower()
			if derived_caption_keywords.has(l):
				var matched := false
				for kw in derived_caption_keywords[l]:
					if cap.contains(kw):
						matched = true
						break
				if not matched:
					caption_mapping_ok = false
			else:
				caption_mapping_ok = false
		elif ["cloze", "word_order", "form_choice"].has(k):
			station_npc_count += 1

	# A1: Count must match derived ready_numbers count, exactly 1 per ready lesson
	var lesson_npcs_ok := lesson_npc_count == expected_lesson_npcs and station_npc_count == 3
	for l in ContentDB.ready_numbers:
		if lesson_counts.get(l, 0) != 1:
			lesson_npcs_ok = false
			break
	for l in lesson_counts.keys():
		if not ContentDB.ready_numbers.has(l):
			lesson_npcs_ok = false
			break

	# A2: Set of lesson values must equal ContentDB.ready_numbers exactly,
	# and mapping (both sequence progression and caption correspondence) must hold
	var lesson_set_ok := true
	var npc_lesson_keys: Array = lesson_counts.keys()
	npc_lesson_keys.sort()
	var ready_sorted: Array = ContentDB.ready_numbers.duplicate()
	ready_sorted.sort()
	if npc_lesson_keys != ready_sorted:
		lesson_set_ok = false

	var lesson_sequence_ok: bool = raw_lesson_sequence == ContentDB.ready_numbers

	# Activation-path assertion: simulate activating each lesson NPC and confirm DrillHost receives the exact expected lesson
	var lesson_activation_ok := true
	var orig_completed: Dictionary = GameState.completed_lessons.duplicate()
	var orig_pending: int = GameState.pending_lesson
	var orig_filter: String = GameState.pending_kind_filter
	var drill_scene: PackedScene = load("res://scenes/drills/DrillHost.tscn")

	for n in ContentDB.ready_numbers:
		GameState.completed_lessons[n] = true

	world.set("transition_scenes", false)

	for i in range(lesson_npc_nodes.size()):
		var npc_node: Area2D = lesson_npc_nodes[i]
		var expected_lesson: int = ContentDB.ready_numbers[i] if i < ContentDB.ready_numbers.size() else -99
		var dest: String = world._activate(npc_node)
		if dest != "res://scenes/drills/DrillHost.tscn":
			lesson_activation_ok = false
			break
		if drill_scene != null:
			var drill_inst: Node = drill_scene.instantiate()
			world.add_child(drill_inst)
			var received_lesson: int = int(drill_inst.get("lesson_number"))
			drill_inst.queue_free()
			if received_lesson != expected_lesson:
				lesson_activation_ok = false
				break

	GameState.completed_lessons = orig_completed
	GameState.pending_lesson = orig_pending
	GameState.pending_kind_filter = orig_filter

	var lesson_mapping_ok: bool = lesson_set_ok and lesson_sequence_ok and caption_mapping_ok and lesson_activation_ok

	var npc_count_ok: bool = lesson_npcs_ok and (npc_areas.size() == expected_lesson_npcs + 3)
	var npc_tints: Dictionary = {}
	var npc_postures: Dictionary = {}
	for npc in npc_areas:
		var art_sub: Node = npc.get_meta("art", null)
		if art_sub != null and art_sub.get_script() == PlaceArtClass:
			var t: Color = art_sub.tint
			npc_tints[t] = true
			var p: String = art_sub.kind
			npc_postures[p] = true
		for sub in npc.get_children():
			if sub.get_script() == PlaceArtClass:
				var t: Color = sub.tint
				npc_tints[t] = true
				var p: String = sub.kind
				npc_postures[p] = true
	var npc_tints_ok: bool = npc_tints.size() >= 5
	var npc_postures_ok: bool = npc_postures.size() >= 4

	# A3: True rendered geometry spacing between interaction points:
	# Measure the true rendered width of each label rather than assuming a fixed 160px width.
	# Ensures:
	# 1. Labels are properly centered (no mis-centering offset > 1.0 px).
	# 2. Minimum center-to-center distance >= 180.0 px (satisfied by the closest pair Acariya L1 and Samanera form_choice).
	# 3. Collision circles (diameter 52 px) do not intersect (dist >= 52 px).
	# 4. Same-row horizontal separation >= (true_w_i + true_w_j) * 0.5.
	# 5. Label bounding boxes do not intersect.
	var spacing_ok := true
	var min_spacing_found := 999999.0
	var label_rects: Array[Rect2] = []
	var rendered_widths: Array[float] = []

	for area in interaction_areas:
		var lbl: Label = null
		for child in area.get_children():
			if child is Label:
				lbl = child
				break
		if lbl != null:
			var font: Font = lbl.get_theme_font("font")
			var fsize: int = lbl.get_theme_font_size("font_size")
			var text_w: float = font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x if font != null else lbl.size.x
			var true_w: float = maxf(lbl.size.x, text_w)
			rendered_widths.append(true_w)
			# Check centering: label center should align with area center (offset <= 1.0 px)
			var center_err: float = absf(lbl.position.x + lbl.size.x * 0.5)
			if center_err > 1.0:
				spacing_ok = false
			label_rects.append(Rect2(area.position.x + lbl.position.x, area.position.y + lbl.position.y, true_w, lbl.size.y))
		else:
			rendered_widths.append(52.0)
			label_rects.append(Rect2(area.position.x - 26.0, area.position.y - 26.0, 52.0, 52.0))

	for i in range(interaction_areas.size()):
		for j in range(i + 1, interaction_areas.size()):
			var dist: float = interaction_areas[i].position.distance_to(interaction_areas[j].position)
			if dist < min_spacing_found:
				min_spacing_found = dist
			# Minimum center-to-center threshold (closest pair is 180 px apart)
			if dist < 180.0:
				spacing_ok = false
			# Collision circles (radius 26 px) must not overlap
			if dist < 52.0:
				spacing_ok = false
			# Same-row check: if interaction areas are on the same horizontal line (dy < 30),
			# horizontal distance must strictly satisfy half-width sum derived from true rendered width
			var dy: float = absf(interaction_areas[i].position.y - interaction_areas[j].position.y)
			if dy < 30.0:
				var dx: float = absf(interaction_areas[i].position.x - interaction_areas[j].position.x)
				var req_sep: float = (rendered_widths[i] + rendered_widths[j]) * 0.5
				if dx < req_sep:
					spacing_ok = false
			# Bounding boxes of labels must not intersect
			if label_rects[i].intersects(label_rects[j]):
				spacing_ok = false

	# Player spawn must not overlap any place's interaction radius (26 px)
	var spawn_clear := true
	if player_node != null:
		for child in interaction_areas:
			var d := player_node.position.distance_to(child.position)
			if d < 60.0:
				spawn_clear = false
				break

	# 3. Ground, yard extent, player clamp, wall rectangles, and camera zoom
	var yard_size: Vector2 = world.get("YARD_SIZE") if world.get("YARD_SIZE") != null else Vector2.ZERO
	var ground_size: Vector2 = world.get("GROUND_SIZE") if world.get("GROUND_SIZE") != null else Vector2.ZERO
	var play_half: Vector2 = world.get("PLAY_HALF_EXTENTS") if world.get("PLAY_HALF_EXTENTS") != null else Vector2.ZERO
	var yard_extent_ok: bool = yard_size.x >= 2600.0 and yard_size.y >= 1500.0 and ground_size.x >= 4000.0 and ground_size.y >= 2800.0

	var yard_half := yard_size * 0.5

	# Probe reads the actual boundary wall collision shapes stopping the player
	var north_wall_inner := -9999.0
	var south_wall_inner := 9999.0
	var west_wall_inner := -9999.0
	var east_wall_inner := 9999.0
	for child in world.get_children():
		if child is StaticBody2D:
			for c in child.get_children():
				if c is CollisionShape2D and c.shape is RectangleShape2D:
					var sz: Vector2 = c.shape.size
					var pos: Vector2 = child.position
					# North wall: y ~ -730, thickness 40 -> inner edge = pos.y + sz.y * 0.5 = -710
					if pos.y < -500.0 and sz.x >= 2000.0:
						north_wall_inner = pos.y + sz.y * 0.5
					# South wall: y ~ 730, thickness 40 -> inner edge = pos.y - sz.y * 0.5 = 710
					elif pos.y > 500.0 and sz.x >= 2000.0:
						south_wall_inner = pos.y - sz.y * 0.5
					# West wall: x ~ -1280, thickness 40 -> inner edge = pos.x + sz.x * 0.5 = -1260
					elif pos.x < -1000.0 and sz.y >= 1000.0:
						west_wall_inner = pos.x + sz.x * 0.5
					# East wall: x ~ 1280, thickness 40 -> inner edge = pos.x - sz.x * 0.5 = 1260
					elif pos.x > 1000.0 and sz.x <= 50.0:
						east_wall_inner = pos.x - sz.x * 0.5

	var walls_match_clamp: bool = is_equal_approx(north_wall_inner, -play_half.y) \
			and is_equal_approx(south_wall_inner, play_half.y) \
			and is_equal_approx(west_wall_inner, -play_half.x) \
			and is_equal_approx(east_wall_inner, play_half.x)

	var clamp_agrees_with_yard: bool = play_half.x >= 1260.0 and play_half.y >= 710.0 \
			and play_half.x < yard_half.x and play_half.y < yard_half.y \
			and walls_match_clamp

	# Forest trees checked individually: every tree position must fall inside FOREST_RECT
	var forest_rect: Rect2 = world.get("FOREST_RECT") if world.get("FOREST_RECT") != null else Rect2()
	var all_trees_in_forest: bool = forest_trees.size() >= 30
	for t in forest_trees:
		if not forest_rect.has_point(t.position):
			all_trees_in_forest = false
			break

	var forest_in_bounds: bool = forest_rect.size.x >= 800.0 and forest_rect.size.y >= 480.0 \
			and absf(forest_rect.position.x) <= play_half.x \
			and (forest_rect.position.x + forest_rect.size.x) <= play_half.x + 1.0 \
			and forest_rect.end.y <= play_half.y + 1.0 \
			and memory_pos.y <= play_half.y \
			and all_trees_in_forest

	var cam_zoom := Vector2.ZERO
	if player_node != null:
		for c in player_node.get_children():
			if c is Camera2D:
				cam_zoom = (c as Camera2D).zoom
	var camera_zoom_ok: bool = cam_zoom.is_equal_approx(Vector2(1.3, 1.3))

	# 4. Huts size hint >= 240 x 190
	var huts_size_ok: bool = hut_size_hints.size() >= 2
	for sz in hut_size_hints:
		if sz.x < 240.0 or sz.y < 190.0:
			huts_size_ok = false

	# 5. Forest tree count >= 30 across 4 forms
	var forest_trees_count: int = forest_trees.size()
	var forest_trees_ok: bool = forest_trees_count >= 30 and tree_forms_found.size() >= 4

	# 5b. Scenery structures size_hint == Vector2(240, 190) for all 7 kinds
	var required_scenery_kinds := ["hut", "shrine", "vocab_recall", "vocab_match", "table", "grove", "gate"]
	var scenery_sizes_ok := true
	for k in required_scenery_kinds:
		if not scenery_size_hints.has(k) or scenery_size_hints[k] != Vector2(240.0, 190.0):
			scenery_sizes_ok = false
			break

	# 5c. Scenery structures drawn rect bounds within size_hint +- 2px and centered at local origin
	var scenery_rects_ok := true
	for k in required_scenery_kinds:
		if not scenery_drawn_rects.has(k):
			scenery_rects_ok = false
			break
		var r: Rect2 = scenery_drawn_rects[k]
		var exp_sz := Vector2(240.0, 190.0)
		var exp_pos := Vector2(-exp_sz.x * 0.5, -exp_sz.y * 0.5)
		if absf(r.size.x - exp_sz.x) > 2.0 or absf(r.size.y - exp_sz.y) > 2.0:
			scenery_rects_ok = false
			break
		if absf(r.position.x - exp_pos.x) > 2.0 or absf(r.position.y - exp_pos.y) > 2.0:
			scenery_rects_ok = false
			break

	# 5d. Yard trees count 15..25 across 4 forms
	var yard_trees_count: int = yard_trees.size()
	var yard_trees_ok: bool = yard_trees_count >= 15 and yard_trees_count <= 25 and yard_tree_forms.size() >= 4

	# 5d-bis. Tree height: drawn rect of yard canopy trees must be >= 100px tall (~1.25x NPC 80px),
	# while shrubs (low spreading bushes) must be >= 60px tall.
	var tree_height_ok := true
	for yt in yard_trees:
		var tree_local: Rect2 = yt.get_rect()
		var min_height := 60.0 if yt.kind == "shrub" else 100.0
		if tree_local.size.y < min_height:
			tree_height_ok = false
			break

	# 5e. Yard trees clearance >= 40px against structures and NPCs (measured between bounding rects)
	var yard_trees_clearance_ok := true
	var min_yard_tree_clearance := 999999.0
	var obstacle_structures: Array[Vector2] = [
		Vector2(-680, -440), # hut 1
		Vector2(-680, 420),  # hut 2
		Vector2(540, -420),  # grove
		Vector2(-960, -520), # shrine
		Vector2(-960, 220),  # table
		Vector2(-200, 50),   # vocab_recall
		Vector2(780, -200),  # vocab_match
		Vector2(1240, 0),    # gate
		Vector2(0, 520),     # memory
	]

	for yt in yard_trees:
		var tree_local: Rect2 = yt.get_rect()
		var tree_r := Rect2(yt.position + tree_local.position, tree_local.size)
		for npc in npc_areas:
			var npc_r := Rect2(npc.position.x - 26.0, npc.position.y - 26.0, 52.0, 52.0)
			var dx_npc: float = maxf(0.0, maxf(tree_r.position.x - (npc_r.position.x + npc_r.size.x), npc_r.position.x - (tree_r.position.x + tree_r.size.x)))
			var dy_npc: float = maxf(0.0, maxf(tree_r.position.y - (npc_r.position.y + npc_r.size.y), npc_r.position.y - (tree_r.position.y + tree_r.size.y)))
			var d_npc: float = sqrt(dx_npc * dx_npc + dy_npc * dy_npc)
			if d_npc < min_yard_tree_clearance:
				min_yard_tree_clearance = d_npc
			if d_npc < 40.0:
				yard_trees_clearance_ok = false
		for spos in obstacle_structures:
			var struct_r := Rect2(spos.x - 120.0, spos.y - 95.0, 240.0, 190.0)
			var dx_struct: float = maxf(0.0, maxf(tree_r.position.x - (struct_r.position.x + struct_r.size.x), struct_r.position.x - (tree_r.position.x + tree_r.size.x)))
			var dy_struct: float = maxf(0.0, maxf(tree_r.position.y - (struct_r.position.y + struct_r.size.y), struct_r.position.y - (tree_r.position.y + tree_r.size.y)))
			var d_struct: float = sqrt(dx_struct * dx_struct + dy_struct * dy_struct)
			if d_struct < min_yard_tree_clearance:
				min_yard_tree_clearance = d_struct
			if d_struct < 40.0:
				yard_trees_clearance_ok = false

	# 6. Station activation and destination checks
	var cloze_npc: Area2D = null
	var wo_npc: Area2D = null
	var fc_npc: Area2D = null
	for a in npc_areas:
		var k := String(a.get_meta("kind"))
		if k == "cloze":
			cloze_npc = a
		elif k == "word_order":
			wo_npc = a
		elif k == "form_choice":
			fc_npc = a

	var stations_found := cloze_npc != null and wo_npc != null and fc_npc != null
	var cloze_dest := ""
	var wo_dest := ""
	var fc_dest := ""
	var cloze_kind_set := false
	var cloze_arrives_filtered := false
	var cloze_empty_lesson_guarded := false
	var cloze_fallback_opens := false
	var cloze_fresh_dest := ""
	var cloze_fresh_lesson := -1
	var cloze_fresh_queue_size := -1

	if stations_found:
		# Suppress actual scene transition inside QA runner
		world.set("transition_scenes", false)

		# Save state to isolate probe mutations
		var l1_was_complete: bool = GameState.is_lesson_complete(1)
		GameState.completed_lessons.erase(1)

		# A. Test arriving at cloze station from a lesson with NO cloze items (lesson 1)
		GameState.pending_lesson = 1
		GameState.pending_kind_filter = ""
		var cloze_no_items_dest: String = String(world._activate(cloze_npc))
		# Must not complete lesson 1 and must not open empty screen (dest == "")
		var l1_still_incomplete := not GameState.is_lesson_complete(1)
		var no_empty_screen := cloze_no_items_dest == ""

		# Also test DrillHost _finish() guard directly on empty queue
		var empty_drill_guarded := false
		var drill_packed: PackedScene = load("res://scenes/drills/DrillHost.tscn")
		if drill_packed != null:
			var drill_empty: Node = drill_packed.instantiate()
			drill_empty.set("lesson_number", 1)
			drill_empty.set("kind_filter", "cloze")
			add_child(drill_empty)
			empty_drill_guarded = not GameState.is_lesson_complete(1)
			drill_empty.queue_free()

		cloze_empty_lesson_guarded = no_empty_screen and l1_still_incomplete and empty_drill_guarded

		# Restore lesson 1 completion if it was completed prior
		if l1_was_complete:
			GameState.completed_lessons[1] = true

		# B. Test arriving at cloze station for a lesson WITH cloze items (lesson 6)
		GameState.pending_lesson = 6
		GameState.pending_kind_filter = ""
		cloze_dest = String(world._activate(cloze_npc))
		cloze_kind_set = GameState.pending_kind_filter == "cloze"

		if drill_packed != null:
			var drill_inst: Node = drill_packed.instantiate()
			drill_inst.set("lesson_number", 6)
			add_child(drill_inst)
			var active_filter: String = String(drill_inst.get("kind_filter"))
			var q: Variant = drill_inst.get("_queue")
			var queue: Array = q if typeof(q) == TYPE_ARRAY else []
			var all_cloze := not queue.is_empty()
			for it in queue:
				if String(it.get("kind", "")) != "cloze":
					all_cloze = false
					break
			cloze_arrives_filtered = active_filter == "cloze" and all_cloze
			drill_inst.queue_free()

		# C. Brand-new player with pending_lesson unset reaches cloze station
		var saved_completed: Dictionary = GameState.completed_lessons.duplicate()
		GameState.completed_lessons.clear()
		GameState.pending_lesson = GameState.UNSET_LESSON
		GameState.pending_kind_filter = ""
		cloze_fresh_dest = String(world._activate(cloze_npc))
		cloze_fresh_lesson = GameState.pending_lesson
		var cloze_fresh_kind_set := GameState.pending_kind_filter == "cloze"
		if drill_packed != null and cloze_fresh_dest != "":
			var drill_fresh: Node = drill_packed.instantiate()
			drill_fresh.set("lesson_number", cloze_fresh_lesson)
			drill_fresh.set("kind_filter", "cloze")
			add_child(drill_fresh)
			var q: Variant = drill_fresh.get("_queue")
			if typeof(q) == TYPE_ARRAY:
				cloze_fresh_queue_size = (q as Array).size()
			drill_fresh.queue_free()
		cloze_fallback_opens = cloze_fresh_dest == "res://scenes/drills/DrillHost.tscn" \
				and cloze_fresh_kind_set \
				and cloze_fresh_queue_size > 0
		GameState.completed_lessons = saved_completed
		GameState.save_progress()

		wo_dest = String(world._activate(wo_npc))
		fc_dest = String(world._activate(fc_npc))

		GameState.pending_kind_filter = ""
		GameState.pending_lesson = GameState.UNSET_LESSON

	var stations_dest_ok: bool = cloze_dest == "res://scenes/drills/DrillHost.tscn" \
			and wo_dest == "res://scenes/drills/WordOrder.tscn" \
			and fc_dest == "res://scenes/drills/FormChoice.tscn" \
			and cloze_kind_set \
			and cloze_arrives_filtered \
			and cloze_empty_lesson_guarded \
			and cloze_fallback_opens

	# 5f. Scenery collision: all 7 target scenery kinds must be StaticBody2D with doorway openings (solid grove)
	var scenery_collision_ok := true
	var found_scenery_body_kinds: Dictionary = {}

	for child in world.get_children():
		if child is StaticBody2D:
			var art_node: Node = child.get_meta("art", null)
			if art_node == null:
				for sub in child.get_children():
					if sub.get_script() == PlaceArtClass:
						art_node = sub
						break
			if art_node != null:
				var k: String = art_node.kind
				# 1. PlaceArt child of StaticBody2D must belong to target 7 kinds
				if not target_scenery_kinds.has(k):
					scenery_collision_ok = false
					break
				found_scenery_body_kinds[k] = true

				# Collect RectangleShape2D collision shapes
				var rect_shapes: Array[Dictionary] = []
				var total_rect_width := 0.0
				for c in child.get_children():
					if c is CollisionShape2D and c.shape is RectangleShape2D:
						var rshape: RectangleShape2D = c.shape
						rect_shapes.append({"pos": c.position, "size": rshape.size})
						total_rect_width += rshape.size.x

				# 2. Total width of all RectangleShape2D children equals size_hint.x
				if not is_equal_approx(total_rect_width, art_node.size_hint.x):
					scenery_collision_ok = false
					break

				# 3. Doorway hit-test: every building except grove must have a doorway gap at bottom-center
				# Point (centre.x, ground_y) in child's local coordinates is (0.0, art_node.size_hint.y * 0.5)
				var ground_pt := Vector2(0.0, art_node.size_hint.y * 0.5)
				var hit_ground := false
				for rs in rect_shapes:
					var hpos: Vector2 = rs["pos"]
					var hsz: Vector2 = rs["size"]
					var half: Vector2 = hsz * 0.5
					if absf(ground_pt.x - hpos.x) <= half.x and absf(ground_pt.y - hpos.y) <= half.y:
						hit_ground = true
						break

				if k == "grove":
					# Grove is solid (no door), must hit ground point
					if not hit_ground:
						scenery_collision_ok = false
						break
				else:
					# Buildings must NOT hit ground_pt (doorway opening)
					if hit_ground:
						scenery_collision_ok = false
						break

	# 1b. Every one of the 7 target scenery kinds must be present on a StaticBody2D
	for k in target_scenery_kinds:
		if not found_scenery_body_kinds.has(k):
			scenery_collision_ok = false
			break

	# 7. YSort covers landmarks and player assertion
	var ysort_has_player := false
	var ysort_place_arts: Array[Node] = []
	if ysort_node != null:
		for c in ysort_node.get_children():
			if c is CharacterBody2D:
				ysort_has_player = true
			if c.get_script() == PlaceArtClass:
				ysort_place_arts.append(c)

	# Scan entire world tree to ensure NO PlaceArt is outside ysort_node
	var stray_place_arts: Array[Node] = []
	var all_world_place_arts: Array[Node] = []
	var scan_stack: Array[Node] = [world]
	while not scan_stack.is_empty():
		var curr: Node = scan_stack.pop_back()
		for c in curr.get_children():
			scan_stack.append(c)
			if c.get_script() == PlaceArtClass:
				all_world_place_arts.append(c)
				if ysort_node == null or c.get_parent() != ysort_node:
					stray_place_arts.append(c)

	var hut_art_count := 0
	for a in ysort_place_arts:
		if a.kind == "hut":
			hut_art_count += 1

	var ysort_covers_landmarks_and_player: bool = ysort_node != null \
			and ysort_has_player \
			and stray_place_arts.is_empty() \
			and ysort_place_arts.size() > 0 \
			and ysort_place_arts.size() == all_world_place_arts.size() \
			and hut_art_count >= 2

	qa_ysort_covers_landmarks_and_player = ysort_covers_landmarks_and_player
	qa_ok_ysort = ysort_covers_landmarks_and_player
	qa_ysort_report = "ok=%s (has_ysort=%s, has_player=%s, arts=%d, strays=%d, huts=%d)" % [
		ysort_covers_landmarks_and_player,
		ysort_node != null,
		ysort_has_player,
		ysort_place_arts.size(),
		stray_place_arts.size(),
		hut_art_count
	]

	world.queue_free()

	var all_ok: bool = places >= 12 and has_player and all_present and stations_exist \
			and npc_count_ok and lesson_npcs_ok and lesson_mapping_ok and spacing_ok \
			and npc_tints_ok and npc_postures_ok and spawn_clear \
			and yard_extent_ok and clamp_agrees_with_yard \
			and forest_in_bounds and camera_zoom_ok and huts_size_ok and forest_trees_ok \
			and stations_dest_ok and scenery_sizes_ok and scenery_rects_ok \
			and yard_trees_ok and yard_trees_clearance_ok and tree_height_ok \
			and scenery_collision_ok and ysort_covers_landmarks_and_player

	return {
		"ok": all_ok,
		"ysort_covers_landmarks_and_player": ysort_covers_landmarks_and_player,
		"ysort_place_arts_count": ysort_place_arts.size(),
		"stray_place_arts_count": stray_place_arts.size(),
		"scenery_collision_ok": scenery_collision_ok,
		"places": places,
		"has_player": has_player,
		"all_kinds_present": all_present,
		"stations_exist": stations_exist,
		"npc_count": npc_areas.size(),
		"npc_count_ok": npc_count_ok,
		"lesson_npcs_ok": lesson_npcs_ok,
		"lesson_npc_count": lesson_npc_count,
		"expected_lesson_npcs": expected_lesson_npcs,
		"lesson_mapping_ok": lesson_mapping_ok,
		"lesson_activation_ok": lesson_activation_ok,
		"spacing_ok": spacing_ok,
		"min_spacing": min_spacing_found,
		"distinct_tints": npc_tints.size(),
		"npc_tints_ok": npc_tints_ok,
		"distinct_postures": npc_postures.size(),
		"npc_postures_ok": npc_postures_ok,
		"spawn_clear": spawn_clear,
		"yard_size": yard_size,
		"yard_extent_ok": yard_extent_ok,
		"play_half_extents": play_half,
		"clamp_agrees_with_yard": clamp_agrees_with_yard,
		"forest_in_bounds": forest_in_bounds,
		"camera_zoom": cam_zoom,
		"camera_zoom_ok": camera_zoom_ok,
		"huts_count": hut_size_hints.size(),
		"huts_size_ok": huts_size_ok,
		"forest_trees_count": forest_trees_count,
		"forest_trees_ok": forest_trees_ok,
		"tree_forms_count": tree_forms_found.size(),
		"scenery_sizes_ok": scenery_sizes_ok,
		"scenery_rects_ok": scenery_rects_ok,
		"yard_trees_count": yard_trees_count,
		"yard_trees_ok": yard_trees_ok,
		"tree_height_ok": tree_height_ok,
		"yard_tree_forms_count": yard_tree_forms.size(),
		"yard_trees_clearance_ok": yard_trees_clearance_ok,
		"min_yard_tree_clearance": min_yard_tree_clearance,
		"stations_dest_ok": stations_dest_ok,
		"cloze_dest": cloze_dest,
		"cloze_fresh_dest": cloze_fresh_dest,
		"cloze_fresh_lesson": cloze_fresh_lesson,
		"cloze_fresh_queue_size": cloze_fresh_queue_size,
		"wo_dest": wo_dest,
		"fc_dest": fc_dest,
		"cloze_arrives_filtered": cloze_arrives_filtered,
		"cloze_empty_lesson_guarded": cloze_empty_lesson_guarded,
		"cloze_fallback_opens": cloze_fallback_opens,
		"kinds": str(kinds.keys()),
	}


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
			var st := String(e.get("key_status", ""))
			if st != "authored" and st != "book":
				unusable += 1

	# --- book-keyed exercise grading probe -------------------------------
	var book_ex: Dictionary = {}
	for num in ContentDB.ready_numbers:
		for e in ContentDB.get_exercises(num):
			if String(e.get("key_status", "")) == "book":
				var k := String(e.get("kind", ""))
				if k == "translate_pali_to_en" and (not (e.get("accepted_en", []) as Array).is_empty() or String(e.get("answer_en", "")) != ""):
					book_ex = e
					break
		if not book_ex.is_empty():
			break
	var book_sample_found := not book_ex.is_empty()
	var book_correct_verdict := ""
	var book_vi_correct_verdict := ""
	var book_wrong_verdict := ""
	if book_sample_found:
		var accepted_list: Array = book_ex.get("accepted_en", [])
		var good_ans := String(accepted_list[0]) if not accepted_list.is_empty() else String(book_ex.get("answer_en", "")).strip_edges()
		book_correct_verdict = String(Grading.grade(book_ex, good_ans).get("verdict", ""))
		var good_vi := String(book_ex.get("answer_vi", "")).strip_edges()
		if good_vi == "":
			var vi_list: Array = book_ex.get("accepted_vi", [])
			if not vi_list.is_empty():
				good_vi = String(vi_list[0]).strip_edges()
		if good_vi != "":
			book_vi_correct_verdict = String(Grading.grade(book_ex, good_vi).get("verdict", ""))
		else:
			book_vi_correct_verdict = "correct"
		book_wrong_verdict = String(Grading.grade(book_ex, "xyz wrong answer").get("verdict", ""))
	var pending_ex := {"id": "pending_probe", "kind": "translate_en_to_pali", "key_status": "pending", "accepted_pali": ["Uttiṭṭhāmi."]}
	var pending_verdict := String(Grading.grade(pending_ex, "Uttiṭṭhāmi.").get("verdict", ""))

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

	# --- three new exercise kinds checks ---------------------------------
	var cloze_count: int = int(kinds.get("cloze", 0))
	var wo_count: int = int(kinds.get("word_order", 0))
	var fc_count: int = int(kinds.get("form_choice", 0))

	# 1. Inspect form_choice items directly and independently of the generator:
	#    - Rejects answers from Lesson 0 (alphabet/phonetics, no paradigm forms)
	#    - Rejects answers/choices containing Vietnamese characters or tone marks (in the form part)
	#    - Rejects answers/choices with English grammar labels or question marks
	#    - Rejects self-revealing items (row label / stem matches answer)
	#    - Verifies all paradigm tables with form columns contribute exercises
	const VIETNAMESE_PROBE_CHARS := "đĐáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ"
	const ENGLISH_LABELS := ["gutturals", "palatals", "cerebrals", "dentals", "labials"]

	var fc_tables_expected := 0
	for num in ContentDB.ready_numbers:
		var lesson: Dictionary = ContentDB.get_lesson(num)
		for t in lesson.get("tables", []):
			var cols: Array = t.get("columns", [])
			var rows: Array = t.get("rows", [])
			if cols.size() < 2 or rows.is_empty():
				continue
			var has_form_col := false
			for j in range(1, cols.size()):
				if ExerciseGen._is_form_header(String(cols[j])):
					has_form_col = true
					break
			if has_form_col:
				fc_tables_expected += 1

	var fc_contributing_tables := {}
	var fc_meaning_leak := 0
	var fc_l0_count := 0
	var cloze_dup_words := 0
	for num in ContentDB.ready_numbers:
		for e in ContentDB.get_exercise_pool(num):
			var k := String(e.get("kind", ""))
			if k == "form_choice":
				var tid := String(e.get("table_id", ""))
				if tid != "":
					fc_contributing_tables[tid] = true

				var ans := String(e.get("answer", "")).strip_edges().to_lower()
				var form_part := ans.split(" (")[0].strip_edges()
				var is_leak := false

				if num == 0:
					is_leak = true
					fc_l0_count += 1

				if not is_leak:
					for i in VIETNAMESE_PROBE_CHARS.length():
						if form_part.contains(VIETNAMESE_PROBE_CHARS[i]):
							is_leak = true
							break

				if not is_leak:
					if form_part.contains("?") or ENGLISH_LABELS.has(form_part):
						is_leak = true

				if not is_leak:
					var given_str := String(e.get("given", ""))
					var row_label := given_str.split(" · ")[0].strip_edges().to_lower() if given_str.contains(" · ") else ""
					if row_label != "":
						for part in form_part.split(","):
							if part.strip_edges().to_lower() == row_label:
								is_leak = true
								break

				if not is_leak:
					var choices: Array = e.get("choices", [])
					for c in choices:
						var c_str := String(c).strip_edges().to_lower()
						var c_form := c_str.split(" (")[0].strip_edges()
						if c_form.contains("?") or ENGLISH_LABELS.has(c_form):
							is_leak = true
							break
						for i in VIETNAMESE_PROBE_CHARS.length():
							if c_form.contains(VIETNAMESE_PROBE_CHARS[i]):
								is_leak = true
								break
						if is_leak:
							break

				if is_leak:
					fc_meaning_leak += 1
			elif k == "cloze":
				var hidden := String(e.get("answer", "")).strip_edges().to_lower()
				var src := String(e.get("source_sentence", ""))
				if src != "":
					var word_matches := 0
					for tok in src.split(" ", false):
						var cleaned := ExerciseGen._clean_word(tok).to_lower()
						if cleaned == hidden:
							word_matches += 1
					if word_matches != 1:
						cloze_dup_words += 1

	# 2. word_order deals the same item identically twice
	var wo_deterministic := true
	for num in ContentDB.ready_numbers:
		var lesson_dict: Dictionary = ContentDB.get_lesson(num)
		var gen1 := ExerciseGen.generate_for_lesson(lesson_dict)
		var gen2 := ExerciseGen.generate_for_lesson(lesson_dict)
		var wo_map1 := {}
		for item in gen1:
			if String(item.get("kind", "")) == "word_order":
				wo_map1[String(item.get("id", ""))] = item.get("words", [])
		for item in gen2:
			if String(item.get("kind", "")) == "word_order":
				var iid := String(item.get("id", ""))
				if not wo_map1.has(iid) or wo_map1[iid] != item.get("words", []):
					wo_deterministic = false
					break
		if not wo_deterministic:
			break

	var target_5 := ["table_l6_dhav", "table_l6_as", "table_l6_ki", "table_l8_dhav", "table_l8_as"]
	var target_5_ok := true
	for t_id in target_5:
		if not fc_contributing_tables.has(t_id):
			target_5_ok = false
			break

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
		"book_gradable": book_sample_found and book_correct_verdict == "correct" and book_vi_correct_verdict == "correct",
		"book_wrong_works": book_wrong_verdict == "wrong",
		"pending_rejected": pending_verdict == "no_key",
		"cloze_count": cloze_count,
		"word_order_count": wo_count,
		"form_choice_count": fc_count,
		"cloze_min_ok": cloze_count >= 20,
		"word_order_min_ok": wo_count >= 20,
		"form_choice_min_ok": fc_count >= 20,
		"form_choice_exact_ok": fc_count >= 200,
		"fc_tables_expected": fc_tables_expected,
		"fc_tables_contributing": fc_contributing_tables.size(),
		"fc_all_tables_contribute": fc_contributing_tables.size() == fc_tables_expected,
		"fc_target_5_ok": target_5_ok,
		"fc_meaning_leak": fc_meaning_leak,
		"fc_l0_count": fc_l0_count,
		"fc_l0_ok": fc_l0_count == 0,
		"cloze_dup_words": cloze_dup_words,
		"wo_deterministic": wo_deterministic,
	}


## Bound on lesson unlock and progression against content that actually exists.
func qa_lesson_bound() -> Dictionary:
	var saved_state := GameState.to_dict()

	GameState.reset_progress()
	for n in ContentDB.ready_numbers:
		GameState.complete_lesson(n)

	var max_unlocked := GameState.max_unlocked_lesson()
	var max_unlocked_ready := ContentDB.ready_numbers.has(max_unlocked)

	var max_ready: int = ContentDB.ready_numbers.max() if not ContentDB.ready_numbers.is_empty() else 1
	var out_of_bounds_lesson := max_ready + 1
	var out_of_bounds_unlocked := GameState.is_lesson_unlocked(out_of_bounds_lesson)
	var lesson_1_unlocked := GameState.is_lesson_unlocked(1)

	# Progression check (open progression contract): every ready lesson is unlocked from a fresh save;
	# unready / out-of-bounds lessons remain locked.
	GameState.reset_progress()
	var all_ready_unlocked := true
	for n in ContentDB.ready_numbers:
		if not GameState.is_lesson_unlocked(n):
			all_ready_unlocked = false
			break

	# Fallback verification (Important #1):
	# 1. Fresh save: a beginner should land on lesson 1, never on the last lesson (15).
	var fresh_fallback_is_1 := GameState.fallback_lesson() == 1 and GameState.max_unlocked_lesson() == 1
	var drill_packed: PackedScene = load("res://scenes/drills/DrillHost.tscn")
	var fresh_drill_lesson := -1
	if drill_packed != null:
		var drill_fresh: Node = drill_packed.instantiate()
		add_child(drill_fresh)
		fresh_drill_lesson = int(drill_fresh.get("lesson_number"))
		drill_fresh.queue_free()
	var fresh_lands_on_1 := (fresh_drill_lesson == 1) and fresh_fallback_is_1

	# 2. Player with lessons 0–5 complete should land on lesson 6, not 15.
	for n in range(6):
		GameState.complete_lesson(n)
	var mid_course_fallback_is_6 := GameState.fallback_lesson() == 6 and GameState.max_unlocked_lesson() == 6
	var mid_drill_lesson := -1
	if drill_packed != null:
		var drill_mid: Node = drill_packed.instantiate()
		add_child(drill_mid)
		mid_drill_lesson = int(drill_mid.get("lesson_number"))
		drill_mid.queue_free()
	var mid_lands_on_6 := (mid_drill_lesson == 6) and mid_course_fallback_is_6

	# Prove lesson 12 opens from a fresh save (predecessor lesson 11 incomplete)
	GameState.reset_progress()
	var l11_incomplete_fresh := not GameState.is_lesson_complete(11)
	var l12_unlocked_fresh := GameState.is_lesson_unlocked(12)
	var l12_opens_drill := false
	var world_scene_res: PackedScene = load("res://scenes/world/World.tscn")
	if world_scene_res != null:
		var w_inst = world_scene_res.instantiate()
		w_inst.set("transition_scenes", false)
		add_child(w_inst)
		for c in w_inst.get_children():
			if c is Area2D and int(c.get_meta("lesson", -1)) == 12:
				var dest_l12: String = w_inst._activate(c)
				l12_opens_drill = (dest_l12 == "res://scenes/drills/DrillHost.tscn") and (GameState.pending_lesson == 12)
				break
		w_inst.queue_free()
	var l12_fresh_opens := l11_incomplete_fresh and l12_unlocked_fresh and l12_opens_drill

	# Prove an unready lesson is still refused
	var unready_lesson_locked := not GameState.is_lesson_unlocked(out_of_bounds_lesson)
	var unready_refused := false
	if world_scene_res != null:
		var w_inst = world_scene_res.instantiate()
		w_inst.set("transition_scenes", false)
		add_child(w_inst)
		var fake_npc := Area2D.new()
		fake_npc.set_meta("kind", "npc")
		fake_npc.set_meta("lesson", out_of_bounds_lesson)
		w_inst.add_child(fake_npc)
		var dest_unready: String = w_inst._activate(fake_npc)
		unready_refused = (dest_unready == "")
		w_inst.queue_free()
	var unready_guarded := unready_lesson_locked and unready_refused

	# Prove the wipe is gone: with a valid save present, Start button is hidden, Continue button is enabled,
	# and _on_start() guards against resetting progress.
	GameState.reset_progress()
	GameState.complete_lesson(1)
	GameState.save_progress()
	var menu_scene_res: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu_start_hidden := false
	var menu_continue_enabled := false
	var menu_no_reset := false
	var menu_llm_status_ok := false
	if menu_scene_res != null:
		var m_inst = menu_scene_res.instantiate()
		add_child(m_inst)
		var start_btn: Button = m_inst.get_node("Margin/Center/VBox/Buttons/StartButton")
		var continue_btn: Button = m_inst.get_node("Margin/Center/VBox/Buttons/ContinueButton")
		var llm_btn: Button = m_inst.get_node_or_null("Margin/Center/VBox/Buttons/LlmStatusButton")
		var llm_connected := false
		if llm_btn != null:
			for conn in llm_btn.pressed.get_connections():
				var callable: Callable = conn.get("callable", Callable())
				if callable.get_object() == m_inst and callable.get_method() == &"_on_llm_status":
					llm_connected = true
					break
			var menu_source := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
			var cs_source := FileAccess.get_file_as_string("res://scripts/autoload/cloud_sync.gd")
			var handler_static_ok := false
			var fn_idx := menu_source.find("func _on_llm_status")
			if fn_idx != -1:
				var next_fn := menu_source.find("\nfunc ", fn_idx + 1)
				var fn_body := menu_source.substr(fn_idx, next_fn - fn_idx) if next_fn != -1 else menu_source.substr(fn_idx)
				var has_endpoint := fn_body.contains("\"/llm-status\"")
				var has_api_base := fn_body.contains("CloudSync.api_base()")
				var has_status_text := fn_body.contains("Status.text")
				var has_branches := fn_body.contains("LLM hoạt động") and fn_body.contains("LLM lỗi")
				handler_static_ok = has_endpoint and has_api_base and has_status_text and has_branches

			var cs_static_ok := false
			var cs_fn_idx := cs_source.find("func api_base")
			if cs_fn_idx != -1:
				var cs_next_fn := cs_source.find("\nfunc ", cs_fn_idx + 1)
				var cs_body := cs_source.substr(cs_fn_idx, cs_next_fn - cs_fn_idx) if cs_next_fn != -1 else cs_source.substr(cs_fn_idx)
				cs_static_ok = cs_body.contains("return _api_base")

			menu_llm_status_ok = not llm_btn.text.is_empty() and llm_connected and handler_static_ok and cs_static_ok
		menu_start_hidden = not start_btn.visible
		menu_continue_enabled = not continue_btn.disabled
		m_inst._on_start()
		menu_no_reset = GameState.is_lesson_complete(1)
		m_inst.queue_free()
	var menu_wipe_prevented := menu_start_hidden and menu_continue_enabled and menu_no_reset

	# Prove corrupt save does not soft-lock the menu (Important #2):
	# An unparseable save file must treat save as non-existent so Start remains visible.
	SaveSystem.delete_save()
	var corrupt_file := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
	if corrupt_file != null:
		corrupt_file.store_string("{ corrupt json unclosed")
		corrupt_file.close()
	var corrupt_allows_start := false
	var corrupt_continue_disabled := false
	var corrupt_recovery_visible := false
	var corrupt_notice_survives_refresh := false
	var status_before := ""
	var status_after := ""
	var status_after_sync := ""
	if menu_scene_res != null:
		var m_corrupt = menu_scene_res.instantiate()
		add_child(m_corrupt)
		var start_b: Button = m_corrupt.get_node("Margin/Center/VBox/Buttons/StartButton")
		var continue_b: Button = m_corrupt.get_node("Margin/Center/VBox/Buttons/ContinueButton")
		corrupt_allows_start = start_b.visible
		corrupt_continue_disabled = continue_b.disabled
		status_before = (m_corrupt.get_node("Margin/Center/VBox/Status") as Label).text
		m_corrupt._on_continue()
		status_after = (m_corrupt.get_node("Margin/Center/VBox/Status") as Label).text
		m_corrupt._refresh()
		status_after_sync = (m_corrupt.get_node("Margin/Center/VBox/Status") as Label).text
		var expected_err: String = Strings.t(Strings.ERR_SAVE_LOAD_FAILED)
		corrupt_recovery_visible = start_b.visible and status_after == expected_err
		corrupt_notice_survives_refresh = status_after_sync == expected_err
		m_corrupt.queue_free()
	SaveSystem.delete_save()
	var corrupt_save_handled := corrupt_allows_start and corrupt_continue_disabled and corrupt_recovery_visible and corrupt_notice_survives_refresh

	# Prove leaderboard handlers clear _notice so stale error is never resurrected (Minor #2):
	var leaderboard_clears_notice := false
	if menu_scene_res != null:
		var m_lb = menu_scene_res.instantiate()
		add_child(m_lb)
		m_lb.set("_notice", Strings.t(Strings.ERR_SAVE_LOAD_FAILED))
		m_lb._on_leaderboard_loaded([{"email": "qa@example.com", "punna_total": 10, "lessons_completed": 2}])
		var notice_cleared_on_loaded: bool = String(m_lb.get("_notice")).is_empty()
		m_lb.set("_notice", Strings.t(Strings.ERR_SAVE_LOAD_FAILED))
		m_lb._on_leaderboard_failed("network error")
		var notice_cleared_on_failed: bool = String(m_lb.get("_notice")).is_empty()
		m_lb._refresh()
		var status_not_resurrected: bool = (m_lb.get_node("Margin/Center/VBox/Status") as Label).text != Strings.t(Strings.ERR_SAVE_LOAD_FAILED)
		leaderboard_clears_notice = notice_cleared_on_loaded and notice_cleared_on_failed and status_not_resurrected
		m_lb.queue_free()

	# Fully-progressed player opening drill with unset pending_lesson -> falls back to max_ready
	for n in ContentDB.ready_numbers:
		GameState.complete_lesson(n)
	GameState.pending_lesson = GameState.UNSET_LESSON

	var selected_lesson := -1
	var drill_queue_size := -1
	if drill_packed != null:
		var drill: Node = drill_packed.instantiate()
		add_child(drill)
		selected_lesson = int(drill.get("lesson_number"))
		var q: Variant = drill.get("_queue")
		if typeof(q) == TYPE_ARRAY:
			drill_queue_size = (q as Array).size()
		drill.queue_free()

	# Explicit check: opening drill with pending_lesson == 0 opens lesson 0
	GameState.pending_lesson = 0
	var l0_drill_lesson := -1
	if drill_packed != null:
		var drill_l0: Node = drill_packed.instantiate()
		add_child(drill_l0)
		l0_drill_lesson = int(drill_l0.get("lesson_number"))
		drill_l0.queue_free()
	GameState.pending_lesson = GameState.UNSET_LESSON

	var drill_lesson_ready := ContentDB.ready_numbers.has(selected_lesson)
	var drill_queue_non_empty := drill_queue_size > 0
	var lesson_0_opens_lesson_0 := l0_drill_lesson == 0

	# Restore state completely and delete any save created during probe
	GameState.reset_progress()
	GameState.from_dict(saved_state)
	SaveSystem.delete_save()

	return {
		"out_of_bounds_lesson": out_of_bounds_lesson,
		"out_of_bounds_locked": not out_of_bounds_unlocked,
		"lesson_1_unlocked": lesson_1_unlocked,
		"all_ready_unlocked": all_ready_unlocked,
		"progression_works": all_ready_unlocked and unready_lesson_locked,
		"fresh_fallback_lesson": fresh_drill_lesson,
		"mid_course_fallback_lesson": mid_drill_lesson,
		"fresh_lands_on_1": fresh_lands_on_1,
		"mid_lands_on_6": mid_lands_on_6,
		"l12_fresh_opens": l12_fresh_opens,
		"unready_guarded": unready_guarded,
		"menu_wipe_prevented": menu_wipe_prevented,
		"menu_llm_status_ok": menu_llm_status_ok,
		"corrupt_save_handled": corrupt_save_handled,
		"corrupt_notice_survives_refresh": corrupt_notice_survives_refresh,
		"leaderboard_clears_notice": leaderboard_clears_notice,
		"status_after": status_after,
		"status_after_sync": status_after_sync,
		"selected_lesson": selected_lesson,
		"drill_lesson_ready": drill_lesson_ready,
		"drill_queue_size": drill_queue_size,
		"drill_queue_non_empty": drill_queue_non_empty,
		"lesson_0_opens_lesson_0": lesson_0_opens_lesson_0,
	}


## Visual art and structure proportion audit at human scale:
## Player height ~80 px, stupa height >= 190 px, four distinct tree forms,
## and distinguishable NPC kinds with tint and distinct postures.
func qa_art() -> Dictionary:
	var PlayerClass = load("res://scripts/world/player.gd")
	var PlaceArtClass = load("res://scripts/world/place_art.gd")

	# 1. Player proportions measured from real geometry used by drawing calls
	var player_h: float = absf(PlayerClass.HEAD_Y) + PlayerClass.HEAD_RADIUS
	var player_head_diam: float = PlayerClass.HEAD_RADIUS * 2.0
	var player_shoulder_y: float = PlayerClass.SHOULDER_Y
	var player_hip_y: float = PlayerClass.HIP_Y

	var player_height_ok: bool = player_h >= 78.0 and player_h <= 85.0
	var player_head_diam_ok: bool = player_head_diam >= 13.5 and player_head_diam <= 14.5
	var player_head_ratio: float = player_head_diam / player_h if player_h > 0.0 else 0.0
	var player_head_ratio_ok: bool = player_head_ratio >= 0.165 and player_head_ratio <= 0.185

	# NPC head radius from PlaceArtClass
	var has_npc_head_radius: bool = "HEAD_RADIUS" in PlaceArtClass
	var npc_head_diam: float = PlaceArtClass.HEAD_RADIUS * 2.0 if has_npc_head_radius else 0.0
	var npc_head_diam_ok: bool = has_npc_head_radius and npc_head_diam >= 13.5 and npc_head_diam <= 14.5

	var player_proportions_ok: bool = player_shoulder_y <= -60.0 and player_hip_y <= -32.0 \
			and player_head_diam_ok and player_head_ratio_ok and npc_head_diam_ok
	var player_colors_ok: bool = PlayerClass.ROBE != PlayerClass.SKIN \
			and PlayerClass.ROBE != PlayerClass.ROBE_SHADOW \
			and PlayerClass.SKIN != PlayerClass.SKIN_SHADOW

	# 2. Stupa proportions (>= 190 px tall, >= 115 px base)
	var stupa_h: float = PlaceArtClass.STUPA_HEIGHT
	var stupa_w: float = PlaceArtClass.STUPA_BASE_WIDTH
	var stupa_ok: bool = stupa_h >= 190.0 and stupa_w >= 115.0

	# 3. Tree forms (at least 4 distinct forms)
	var tree_forms: Array = PlaceArtClass.TREE_FORMS
	var tree_forms_ok: bool = tree_forms.size() >= 4 \
			and tree_forms.has("timber") \
			and tree_forms.has("palm") \
			and tree_forms.has("shrub") \
			and tree_forms.has("bamboo")

	# 4. NPC variants, tint support, and discriminating postures
	var dummy_art = PlaceArtClass.new()
	var has_tint: bool = "tint" in dummy_art
	var has_is_lay: bool = "is_lay" in dummy_art
	var postures_seen: Dictionary = {}
	for k in PlaceArtClass.NPC_POSTURES:
		dummy_art.kind = k
		var p: String = dummy_art.get_npc_posture()
		postures_seen[p] = k
	dummy_art.free()
	var npc_postures_ok: bool = postures_seen.size() == 4

	# 5. Distinct NPC character identities across the six NPCs placed in the real World scene.
	# Note: This assertion verifies that the six character_id identities resolved on PlaceArt
	# nodes in the live World scene are distinct. It does NOT prove that drawn faces differ
	# visually; drawn faces are judged by a human reading a render, not here.
	var char_ids_seen: Dictionary = {}
	var world_packed: PackedScene = load("res://scenes/world/World.tscn")
	if world_packed != null:
		var world_inst: Node = world_packed.instantiate()
		add_child(world_inst)
		for child in world_inst.get_children():
			if child is Area2D and child.has_meta("kind"):
				var k := String(child.get_meta("kind"))
				if ["npc", "cloze", "word_order", "form_choice"].has(k):
					var art_node: Node = child.get_meta("art", null)
					if art_node != null and art_node.get_script() == PlaceArtClass:
						var cid: String = art_node.get_character_id()
						char_ids_seen[cid] = true
					for sub in child.get_children():
						if sub.get_script() == PlaceArtClass:
							var cid: String = sub.get_character_id()
							char_ids_seen[cid] = true
		var ysort_inst: Node = world_inst.get_node_or_null("YSort")
		if ysort_inst != null:
			for yc in ysort_inst.get_children():
				if yc.get_script() == PlaceArtClass and not String(yc.get("character_id")).is_empty():
					char_ids_seen[yc.get_character_id()] = true
		world_inst.queue_free()
	var npc_identities_distinct_ok: bool = char_ids_seen.size() == 6

	var all_ok: bool = player_height_ok and player_proportions_ok and player_colors_ok \
			and stupa_ok and tree_forms_ok and has_tint and has_is_lay and npc_postures_ok \
			and npc_identities_distinct_ok

	return {
		"ok": all_ok,
		"player_height": player_h,
		"player_height_ok": player_height_ok,
		"player_head_diam": player_head_diam,
		"player_head_ratio": player_head_ratio,
		"npc_head_diam": npc_head_diam,
		"player_proportions_ok": player_proportions_ok,
		"player_colors_ok": player_colors_ok,
		"stupa_height": stupa_h,
		"stupa_base_width": stupa_w,
		"stupa_ok": stupa_ok,
		"tree_forms": tree_forms,
		"tree_forms_count": tree_forms.size(),
		"tree_forms_ok": tree_forms_ok,
		"has_tint": has_tint,
		"has_is_lay": has_is_lay,
		"npc_postures_ok": npc_postures_ok,
		"npc_identities_distinct_ok": npc_identities_distinct_ok,
		"npc_distinct_characters": char_ids_seen.keys(),
	}


static func _qa_collect_buttons(root: Node) -> Array[Button]:
	var result: Array[Button] = []
	if root is Button:
		result.append(root as Button)
	for child in root.get_children():
		result.append_array(_qa_collect_buttons(child))
	return result


static func _qa_collect_line_edits(root: Node) -> Array[LineEdit]:
	var result: Array[LineEdit] = []
	if root is LineEdit:
		result.append(root as LineEdit)
	for child in root.get_children():
		result.append_array(_qa_collect_line_edits(child))
	return result


static func _qa_collect_vboxes(root: Node, out: Array[VBoxContainer]) -> void:
	if root is VBoxContainer:
		out.append(root as VBoxContainer)
	for child in root.get_children():
		_qa_collect_vboxes(child, out)


static func _qa_find_main_content(root: Node) -> Control:
	if root.scene_file_path.ends_with("MainMenu.tscn"):
		return root.find_child("VBox", true, false) as Control
	var candidates: Array[VBoxContainer] = []
	_qa_collect_vboxes(root, candidates)
	for vb in candidates:
		var has_interactive := false
		for c in vb.get_children():
			if c is Button or c is LineEdit or (c is HBoxContainer and c.get_child_count() > 0 and c.get_child(0) is Button) or (c is HFlowContainer and c.get_child_count() > 0 and c.get_child(0) is Button):
				has_interactive = true
				break
		if has_interactive:
			return vb
	return null


static func _qa_find_scroll_container(root: Node) -> ScrollContainer:
	if root is ScrollContainer:
		return root as ScrollContainer
	for child in root.get_children():
		var sc := _qa_find_scroll_container(child)
		if sc != null:
			return sc
	return null


static func _qa_find_margin_container(root: Node) -> MarginContainer:
	if root is MarginContainer:
		return root as MarginContainer
	for child in root.get_children():
		var mc := _qa_find_margin_container(child)
		if mc != null:
			return mc
	return null


## Đo bounding rect của cụm nội dung thực sự vẽ (visual cluster) để assert căn giữa.
## Bỏ qua các container/control rỗng bị kéo giãn (Control.SIZE_EXPAND) để không che giấu sự lệch tâm thực sự.
static func _qa_measure_visual_rect(content: Control) -> Rect2:
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	var count := 0
	for c in content.get_children():
		var ctrl := c as Control
		if ctrl != null and ctrl.visible and ctrl.size.x > 0.0 and ctrl.size.y > 0.0:
			if (ctrl.size_flags_vertical & Control.SIZE_EXPAND) != 0:
				continue
			var r: Rect2 = ctrl.get_global_rect()
			min_pos.x = minf(min_pos.x, r.position.x)
			min_pos.y = minf(min_pos.y, r.position.y)
			max_pos.x = maxf(max_pos.x, r.position.x + r.size.x)
			max_pos.y = maxf(max_pos.y, r.position.y + r.size.y)
			count += 1
	if count == 0:
		return Rect2()
	return Rect2(min_pos, max_pos - min_pos)


## Đo bounding rect của toàn bộ nội dung sau layout (full layout content bounds).
## Tính TẤT CẢ các control con hiển thị (kể cả có SIZE_EXPAND) để đo chiều cao thật và kiểm tra cuộn đáy.
static func _qa_measure_full_layout_rect(content: Control) -> Rect2:
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	var count := 0
	for c in content.get_children():
		var ctrl := c as Control
		if ctrl != null and ctrl.visible and ctrl.size.x > 0.0 and ctrl.size.y > 0.0:
			var r: Rect2 = ctrl.get_global_rect()
			min_pos.x = minf(min_pos.x, r.position.x)
			min_pos.y = minf(min_pos.y, r.position.y)
			max_pos.x = maxf(max_pos.x, r.position.x + r.size.x)
			max_pos.y = maxf(max_pos.y, r.position.y + r.size.y)
			count += 1
	if count == 0:
		return Rect2()
	return Rect2(min_pos, max_pos - min_pos)


## Lấy chiều cao nội dung thật sau layout để quyết định tràn viewport.
## Kết hợp chiều cao bao phủ của tất cả các con và combined_minimum_size của content.
static func _qa_get_content_layout_height(content: Control) -> float:
	var full_r := _qa_measure_full_layout_rect(content)
	return maxf(full_r.size.y, content.get_combined_minimum_size().y)


## Phát hiện lỗi con trực tiếp dùng SIZE_EXPAND ngang khiến bố cục bị kéo giãn lệch tâm hoặc tràn ngoài cửa sổ cuộn.
static func _qa_detect_child_size_expand(scroll: ScrollContainer, content: Control, visual_r: Rect2, full_r: Rect2) -> bool:
	# 1. Visual rect rỗng do mọi con đều mang cờ SIZE_EXPAND dọc
	if visual_r.size.x <= 0.0:
		return true

	# 2. Kiểm tra hình học: content hoặc con trực tiếp giãn ngang vượt cửa sổ scroll
	if scroll != null:
		var scroll_r := scroll.get_global_rect()
		var content_r := content.get_global_rect()
		if content_r.position.x < scroll_r.position.x - 0.5 or (content_r.position.x + content_r.size.x) > (scroll_r.position.x + scroll_r.size.x + 0.5):
			return true
		for child in content.get_children():
			var ctrl := child as Control
			if ctrl != null and ctrl.visible:
				var cr := ctrl.get_global_rect()
				if cr.position.x < scroll_r.position.x - 0.5 or (cr.position.x + cr.size.x) > (scroll_r.position.x + scroll_r.size.x + 0.5):
					return true

	# 3. Kiểm tra hình học: sự lệch tâm ngang đáng kể giữa visual cluster và full layout bounds (> 2 px)
	var has_expand_child := false
	for child in content.get_children():
		var ctrl := child as Control
		if ctrl != null and ctrl.visible:
			if (ctrl.size_flags_horizontal & Control.SIZE_EXPAND) != 0:
				has_expand_child = true
				break

	if has_expand_child and full_r.size.x > 0.0 and visual_r.size.x > 0.0:
		var visual_center_x := visual_r.position.x + visual_r.size.x / 2.0
		var full_center_x := full_r.position.x + full_r.size.x / 2.0
		if absf(visual_center_x - full_center_x) > 2.0:
			return true

	# 4. Fallback sang cờ hiệu khi hình học không nói được lời gì:
	# Con trực tiếp của ScrollContainer (chính là content) mang SIZE_EXPAND ngang nhưng thiếu SIZE_FILL
	if (content.size_flags_horizontal & Control.SIZE_EXPAND) != 0 and (content.size_flags_horizontal & Control.SIZE_FILL) == 0:
		return true

	for child in content.get_children():
		var ctrl := child as Control
		if ctrl != null and ctrl.visible and ctrl.size.x > 0.0 and ctrl.size.y > 0.0:
			var sf := ctrl.size_flags_horizontal
			if (sf & Control.SIZE_EXPAND) != 0 and (sf & Control.SIZE_FILL) == 0:
				return true

	return false


## Touch controls and mobile support assertions.
func qa_touch() -> Dictionary:
	# -------------------------------------------------- row 1: choke_returns_to_menu_ok
	# Live World tree: calling GameState.return_to_menu() must transition current scene
	# to MainMenu AND ensure progress was saved (save file touched on disk).
	var choke_returns_to_menu_ok := false
	if GameState.has_method("return_to_menu"):
		SaveSystem.delete_save()
		GameState.reset_progress()
		GameState.last_drill_id = "qa_touch_menu_test"

		var world_scene_res: PackedScene = load("res://scenes/world/World.tscn")
		var w_inst: Node = world_scene_res.instantiate() if world_scene_res != null else null
		var orig_current: Node = get_tree().current_scene
		if w_inst != null:
			w_inst.set("transition_scenes", false)
			get_tree().root.add_child(w_inst)
			get_tree().current_scene = w_inst

		GameState.return_to_menu()
		for _i in range(2):
			await get_tree().process_frame

		var cur_scene: Node = get_tree().current_scene
		var is_main_menu := (cur_scene != null and cur_scene.scene_file_path == "res://scenes/ui/MainMenu.tscn")
		var save_file_touched := FileAccess.file_exists(SaveSystem.SAVE_PATH)
		if save_file_touched:
			var loaded_data := SaveSystem.load_game()
			if String(loaded_data.get("last_drill_id", "")) != "qa_touch_menu_test":
				save_file_touched = false
		choke_returns_to_menu_ok = is_main_menu and save_file_touched

		# Clean up instantiated MainMenu and restore current_scene
		if cur_scene != null and cur_scene != orig_current and cur_scene != w_inst:
			cur_scene.queue_free()
		if w_inst != null and is_instance_valid(w_inst):
			w_inst.queue_free()
		get_tree().current_scene = orig_current
		SaveSystem.delete_save()
		GameState.reset_progress()

	# -------------------------------------------------- row 6: pref_persist_ok
	# touch_ui: 0=auto, 1=on, 2=off.
	# Persists across save/load round-trip, and legacy saves lacking the key default to 0.
	var pref_persist_ok := false
	if "touch_ui" in GameState:
		GameState.reset_progress()
		GameState.touch_ui = 2
		var wrote_pref: bool = GameState.save_progress()
		GameState.touch_ui = 0
		var reloaded_pref: bool = GameState.load_progress()
		var roundtrip_ok: bool = (GameState.touch_ui == 2)

		# Dict without "touch_ui" key loads as 0
		var legacy_dict: Dictionary = GameState.to_dict()
		legacy_dict.erase("touch_ui")
		GameState.touch_ui = 1
		GameState.from_dict(legacy_dict)
		var legacy_ok: bool = (GameState.touch_ui == 0)

		pref_persist_ok = wrote_pref and reloaded_pref and roundtrip_ok and legacy_ok
		GameState.reset_progress()
		SaveSystem.delete_save()

	# -------------------------------------------------- row 2: pad_actions_ok
	# 8 angles quantized by TouchControls.pad_actions_for(offset) -> exactly 1 or 2 move_* actions
	var pad_actions_ok := false
	var touch_node: Node = get_node_or_null("/root/TouchControls")
	if touch_node != null and touch_node.has_method("pad_actions_for"):
		var angles_test: Array[Dictionary] = [
			{"offset": Vector2(100, 0), "expected": ["move_right"]},
			{"offset": Vector2(100, 100), "expected": ["move_down", "move_right"]},
			{"offset": Vector2(0, 100), "expected": ["move_down"]},
			{"offset": Vector2(-100, 100), "expected": ["move_down", "move_left"]},
			{"offset": Vector2(-100, 0), "expected": ["move_left"]},
			{"offset": Vector2(-100, -100), "expected": ["move_up", "move_left"]},
			{"offset": Vector2(0, -100), "expected": ["move_up"]},
			{"offset": Vector2(100, -100), "expected": ["move_up", "move_right"]},
		]
		var all_angles_match := true
		for item in angles_test:
			var acts: PackedStringArray = touch_node.pad_actions_for(item["offset"])
			var exp_acts: Array = item["expected"]
			if acts.size() != exp_acts.size():
				all_angles_match = false
				break
			for exp_act in exp_acts:
				if not acts.has(exp_act):
					all_angles_match = false
					break
		var zero_acts: PackedStringArray = touch_node.pad_actions_for(Vector2.ZERO)
		var zero_ok := zero_acts.is_empty()
		pad_actions_ok = all_angles_match and zero_ok

	# -------------------------------------------------- row 3: interact_pulse_ok
	# TouchControls.pulse_action("interact") triggers Input.is_action_just_pressed("interact")
	# exactly once across frames with >= 1 frame release separation.
	var interact_pulse_ok := false
	if touch_node != null and touch_node.has_method("pulse_action"):
		Input.action_release("interact")
		await get_tree().process_frame

		touch_node.pulse_action("interact")
		await get_tree().process_frame
		var pressed_frame_1 := Input.is_action_just_pressed("interact")
		var is_down_frame_1 := Input.is_action_pressed("interact")

		await get_tree().process_frame
		var pressed_frame_2 := Input.is_action_just_pressed("interact")
		var is_down_frame_2 := Input.is_action_pressed("interact")

		interact_pulse_ok = pressed_frame_1 and is_down_frame_1 and (not pressed_frame_2) and (not is_down_frame_2)

	# -------------------------------------------------- row 4: visibility_matrix_ok
	# Headless: DisplayServer.is_touchscreen_available() == false
	# Matrix: AUTO(0) -> inactive, ON(1) -> active, OFF(2) -> inactive
	var visibility_matrix_ok := false
	if touch_node != null and touch_node.has_method("is_touch_active"):
		GameState.touch_ui = 0
		var auto_inactive: bool = not touch_node.is_touch_active()
		GameState.touch_ui = 1
		var on_active: bool = touch_node.is_touch_active()
		GameState.touch_ui = 2
		var off_inactive: bool = not touch_node.is_touch_active()
		GameState.touch_ui = 0
		visibility_matrix_ok = auto_inactive and on_active and off_inactive

	# -------------------------------------------------- row 5: renderer_ok
	# RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var renderer_ok: bool = (RenderingServer.get_current_rendering_method() == "gl_compatibility")

	# -------------------------------------------------- row 7: hud_layout_ok
	# In World with touch visibility forced ON: rect(_prompt) and rect(pad) must NOT intersect,
	# and every Button across the six drills, Journal, MainMenu and the TouchControls
	# layer itself must have custom_minimum_size >= DesignTokens.MIN_TOUCH_SIZE.
	var hud_layout_ok := false
	var failed_drills: Array[String] = []
	if touch_node != null and touch_node.has_method("get_pad_rect"):
		GameState.touch_ui = 1
		var orig_scene: Node = get_tree().current_scene
		var world_scene_res: PackedScene = load("res://scenes/world/World.tscn")
		var w_inst: Node = world_scene_res.instantiate() if world_scene_res != null else null
		var world_hud_ok := false
		var ui_scale_node: Node = get_node_or_null("/root/UiScale")
		if w_inst != null:
			w_inst.set("transition_scenes", false)
			get_tree().root.add_child(w_inst)
			get_tree().current_scene = w_inst
			if touch_node.has_method("update_visibility"):
				touch_node.update_visibility()

			# 1. Desktop Profile (1280x720, unscaled / factor = 1.0)
			get_tree().root.size = Vector2i(1280, 720)
			if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
				ui_scale_node.update_scale()
			await get_tree().process_frame
			await get_tree().process_frame

			var prompt_node: Control = w_inst.get("_prompt") as Control
			var prompt_rect_desk: Rect2 = prompt_node.get_global_rect() if prompt_node != null else Rect2()
			var pad_rect_desk: Rect2 = touch_node.get_pad_rect()
			var pad_valid_desk: bool = pad_rect_desk.size.x >= 200.0 and pad_rect_desk.size.y >= 200.0
			var prompt_valid_desk: bool = prompt_rect_desk.size.x > 0.0 and prompt_rect_desk.size.y > 0.0
			var no_overlap_desk: bool = not prompt_rect_desk.intersects(pad_rect_desk)

			if not pad_valid_desk:
				failed_drills.append("WorldHUD:desk_pad_invalid(%.1f<200)" % pad_rect_desk.size.x)
			if not prompt_valid_desk:
				failed_drills.append("WorldHUD:desk_prompt_invalid")
			if not no_overlap_desk:
				failed_drills.append("WorldHUD:desk_overlap")

			# 2. Mobile Profile (Pixel 7: window 412x915, content_scale_size=1280x720, scale_factor ~3.495)
			get_tree().root.size = Vector2i(412, 915)
			if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
				ui_scale_node.update_scale()
			await get_tree().process_frame
			await get_tree().process_frame

			var prompt_rect_mob: Rect2 = prompt_node.get_global_rect() if prompt_node != null else Rect2()
			var pad_rect_mob: Rect2 = touch_node.get_pad_rect()
			var mob_vw: float = get_tree().root.get_visible_rect().size.x
			var pad_valid_mob: bool = pad_rect_mob.size.x >= 200.0 and pad_rect_mob.size.y >= 200.0
			var prompt_valid_mob: bool = prompt_rect_mob.size.x > 0.0 and prompt_rect_mob.size.y > 0.0
			var no_overlap_mob: bool = not prompt_rect_mob.intersects(pad_rect_mob)
			var pad_ratio_mob: bool = (pad_rect_mob.size.x / mob_vw <= 0.57) if mob_vw > 0.0 else false

			if not pad_valid_mob:
				failed_drills.append("WorldHUD:mob_pad_invalid(%.1f<200)" % pad_rect_mob.size.x)
			if not prompt_valid_mob:
				failed_drills.append("WorldHUD:mob_prompt_invalid")
			if not no_overlap_mob:
				failed_drills.append("WorldHUD:mob_overlap")
			if not pad_ratio_mob:
				failed_drills.append("WorldHUD:mob_pad_ratio_exceeded(%.4f>0.57)" % (pad_rect_mob.size.x / mob_vw))

			# 3. Floor Profile (css_w <= 400 e.g. 400x800, factor touches cap 3.6, visible width = 355.5556)
			# Real entry point: root.size triggers UiScale calculation, never forcing content_scale_factor directly.
			get_tree().root.size = Vector2i(400, 800)
			if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
				ui_scale_node.update_scale()
			await get_tree().process_frame
			await get_tree().process_frame

			var prompt_rect_floor: Rect2 = prompt_node.get_global_rect() if prompt_node != null else Rect2()
			var pad_rect_floor: Rect2 = touch_node.get_pad_rect()
			var floor_vw: float = get_tree().root.get_visible_rect().size.x
			var pad_valid_floor: bool = pad_rect_floor.size.x >= 200.0 and pad_rect_floor.size.y >= 200.0
			var prompt_valid_floor: bool = prompt_rect_floor.size.x > 0.0 and prompt_rect_floor.size.y > 0.0
			var no_overlap_floor: bool = not prompt_rect_floor.intersects(pad_rect_floor)
			var pad_ratio_floor: bool = (pad_rect_floor.size.x / floor_vw <= 0.57) if floor_vw > 0.0 else false

			if not pad_valid_floor:
				failed_drills.append("WorldHUD:floor_pad_invalid(%.1f<200)" % pad_rect_floor.size.x)
			if not prompt_valid_floor:
				failed_drills.append("WorldHUD:floor_prompt_invalid")
			if not no_overlap_floor:
				failed_drills.append("WorldHUD:floor_overlap")
			if not pad_ratio_floor:
				failed_drills.append("WorldHUD:floor_pad_ratio_exceeded(%.4f>0.57)" % (pad_rect_floor.size.x / floor_vw))

			# 4. Restore Desktop Profile for subsequent probe tests
			get_tree().root.size = Vector2i(1280, 720)
			if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
				ui_scale_node.update_scale()
			await get_tree().process_frame
			await get_tree().process_frame

			world_hud_ok = (pad_valid_desk and prompt_valid_desk and no_overlap_desk
				and pad_valid_mob and prompt_valid_mob and no_overlap_mob and pad_ratio_mob
				and pad_valid_floor and prompt_valid_floor and no_overlap_floor and pad_ratio_floor)
			w_inst.queue_free()
		get_tree().current_scene = orig_scene

		# Measure touch targets across all drill screens and journal
		var saved_drill_state := GameState.to_dict()
		var drill_targets: Dictionary = {
			"DrillHost": "res://scenes/drills/DrillHost.tscn",
			"FormChoice": "res://scenes/drills/FormChoice.tscn",
			"WordOrder": "res://scenes/drills/WordOrder.tscn",
			"VocabRecall": "res://scenes/drills/VocabRecall.tscn",
			"VocabMatch": "res://scenes/drills/VocabMatch.tscn",
			"Memory": "res://scenes/drills/MemoryDrill.tscn",
			"Table": "res://scenes/drills/TableDrill.tscn",
			"Journal": "res://scenes/ui/Journal.tscn",
			"MainMenu": "res://scenes/ui/MainMenu.tscn",
		}
		for drill_name in drill_targets:
			var sc_path: String = drill_targets[drill_name]
			var packed: PackedScene = load(sc_path)
			if packed == null:
				failed_drills.append(drill_name + ":load_failed")
				continue
			var inst: Node = packed.instantiate()
			if "lesson_number" in inst:
				inst.set("lesson_number", 1)
			add_child(inst)
			var btns := _qa_collect_buttons(inst)
			if btns.is_empty():
				failed_drills.append(drill_name + ":no_buttons")
			else:
				for btn in btns:
					if btn.custom_minimum_size.x < DesignTokens.MIN_TOUCH_SIZE.x \
							or btn.custom_minimum_size.y < DesignTokens.MIN_TOUCH_SIZE.y:
						failed_drills.append("%s:%s" % [drill_name, btn.name])
						break
			var line_edit_expected_drills: Array[String] = ["DrillHost", "VocabRecall", "Table", "Memory"]
			var line_edits := _qa_collect_line_edits(inst)
			if line_edit_expected_drills.has(drill_name) and line_edits.is_empty():
				failed_drills.append("%s:missing_line_edit" % drill_name)
			for le in line_edits:
				if le.custom_minimum_size.y < 48.0:
					failed_drills.append("%s:%s:y=%.0f<48" % [drill_name, le.name, le.custom_minimum_size.y])
			inst.queue_free()

		# The TouchControls layer is itself a button surface (E + Menu), so it is
		# measured against the same token instead of being assumed correct.
		# Its visibility refresh must be callable from outside the layer: a private
		# name makes every caller's has_method() guard skip silently.
		if not touch_node.has_method("update_visibility"):
			failed_drills.append("TouchControls:update_visibility_not_public")
		for tc_btn in _qa_collect_buttons(touch_node):
			if tc_btn.custom_minimum_size.x < DesignTokens.MIN_TOUCH_SIZE.x \
					or tc_btn.custom_minimum_size.y < DesignTokens.MIN_TOUCH_SIZE.y:
				failed_drills.append("TouchControls:%s" % tc_btn.name)

		GameState.reset_progress()
		GameState.from_dict(saved_drill_state)

		hud_layout_ok = world_hud_ok and failed_drills.is_empty()

		GameState.touch_ui = 0
		if touch_node.has_method("update_visibility"):
			touch_node.update_visibility()

	# -------------------------------------------------- row 6: margin_responsive_ok
	# Responsive horizontal margin assertions measured on live scenes:
	# Both viewports (1280x720 desktop and 366x813 mobile) must match
	# DesignTokens.get_responsive_horizontal_margin across all 9 screens using MarginContainer.
	var ui_scale_node: Node = get_node_or_null("/root/UiScale")
	var failed_margins: Array[String] = []
	var margin_scene_paths: Dictionary = {
		"DrillHost": "res://scenes/drills/DrillHost.tscn",
		"FormChoice": "res://scenes/drills/FormChoice.tscn",
		"WordOrder": "res://scenes/drills/WordOrder.tscn",
		"VocabRecall": "res://scenes/drills/VocabRecall.tscn",
		"VocabMatch": "res://scenes/drills/VocabMatch.tscn",
		"Memory": "res://scenes/drills/MemoryDrill.tscn",
		"Table": "res://scenes/drills/TableDrill.tscn",
		"Journal": "res://scenes/ui/Journal.tscn",
		"MainMenu": "res://scenes/ui/MainMenu.tscn",
	}

	var m_wrapper := Control.new()
	add_child(m_wrapper)

	var margin_viewports: Array[Dictionary] = [
		{"name": "desk", "size": Vector2i(1280, 720), "expected": DesignTokens.get_responsive_horizontal_margin(1280.0)},
		{"name": "mobile", "size": Vector2i(366, 813), "expected": DesignTokens.get_responsive_horizontal_margin(366.0)},
	]

	for vp in margin_viewports:
		var vp_size: Vector2i = vp["size"]
		var vp_expected: int = vp["expected"]
		var vp_name: String = vp["name"]

		get_tree().root.size = vp_size
		if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
			ui_scale_node.update_scale()
		m_wrapper.size = Vector2(vp_size.x, vp_size.y)
		await get_tree().process_frame
		await get_tree().process_frame

		for sc_name in margin_scene_paths:
			var p_res: PackedScene = load(margin_scene_paths[sc_name])
			if p_res == null:
				failed_margins.append("%s:%s_load_failed" % [sc_name, vp_name])
				continue
			var inst: Control = p_res.instantiate()
			if "lesson_number" in inst:
				inst.set("lesson_number", 1)
			m_wrapper.add_child(inst)
			inst.set_anchors_preset(Control.PRESET_FULL_RECT)
			for _f in range(3):
				await get_tree().process_frame

			var mc := _qa_find_margin_container(inst)
			if mc == null:
				failed_margins.append("%s:%s_no_margin_container" % [sc_name, vp_name])
			else:
				var m_left := mc.get_theme_constant("margin_left")
				var m_right := mc.get_theme_constant("margin_right")
				var sc := _qa_find_scroll_container(inst)
				var v_bar_w := 0
				if sc != null and sc.get_parent() == mc:
					var v_bar := sc.get_v_scroll_bar()
					if v_bar != null and v_bar.is_visible():
						v_bar_w = roundi(v_bar.size.x)
				var expected_left := vp_expected + v_bar_w
				if m_left != expected_left:
					failed_margins.append("%s:%s_margin_left(%d!=%d)" % [sc_name, vp_name, m_left, expected_left])
				elif m_right != vp_expected:
					failed_margins.append("%s:%s_margin_right(%d!=%d)" % [sc_name, vp_name, m_right, vp_expected])
			inst.queue_free()
			await get_tree().process_frame

	m_wrapper.queue_free()

	# Restore Desktop Profile
	get_tree().root.size = Vector2i(1280, 720)
	if ui_scale_node != null and ui_scale_node.has_method("update_scale"):
		ui_scale_node.update_scale()
	await get_tree().process_frame
	await get_tree().process_frame

	var margin_1280 := DesignTokens.get_responsive_horizontal_margin(1280.0)
	var margin_366 := DesignTokens.get_responsive_horizontal_margin(366.0)
	var margin_responsive_ok := (margin_1280 >= 50 and margin_366 <= 20) and failed_margins.is_empty()

	# D-pad proportion assertion:
	# D-pad must not exceed 57% of viewport width (tested at 366 mobile viewport and 355.5556 floor)
	var dpad_ratio_ok := false
	if touch_node != null:
		var dpad_w_366: float = touch_node.get_pad_width(366.0) if touch_node.has_method("get_pad_width") else touch_node.PAD_SIZE.x
		var dpad_ratio := dpad_w_366 / 366.0
		var dpad_w_floor: float = touch_node.get_pad_width(355.5556) if touch_node.has_method("get_pad_width") else touch_node.PAD_SIZE.x
		var dpad_floor_ratio := dpad_w_floor / 355.5556
		dpad_ratio_ok = (dpad_ratio <= 0.57) and (dpad_floor_ratio <= 0.57)

	# -------------------------------------------------- row 8 & 9: centering & scroll
	# Center content (<= 2px diff on both axes) and scroll on overflow (low viewport height).
	var failed_centering: Array[String] = []
	var failed_scroll: Array[String] = []

	var root_wrapper := Control.new()
	add_child(root_wrapper)

	var center_scroll_targets: Dictionary = {
		"DrillHost": "res://scenes/drills/DrillHost.tscn",
		"FormChoice": "res://scenes/drills/FormChoice.tscn",
		"WordOrder": "res://scenes/drills/WordOrder.tscn",
		"VocabRecall": "res://scenes/drills/VocabRecall.tscn",
		"VocabMatch": "res://scenes/drills/VocabMatch.tscn",
		"Memory": "res://scenes/drills/MemoryDrill.tscn",
		"Table": "res://scenes/drills/TableDrill.tscn",
		"MainMenu": "res://scenes/ui/MainMenu.tscn",
	}

	# 1. Centering test at Desktop (1280x720)
	root_wrapper.size = Vector2(1280, 720)
	for sc_name in center_scroll_targets:
		var sc_res: PackedScene = load(center_scroll_targets[sc_name])
		if sc_res == null:
			failed_centering.append("%s:load_failed" % sc_name)
			continue
		var inst: Control = sc_res.instantiate()
		if "lesson_number" in inst:
			inst.set("lesson_number", 1)
		root_wrapper.add_child(inst)
		inst.set_anchors_preset(Control.PRESET_FULL_RECT)
		for _f in range(3):
			await get_tree().process_frame

		var content := _qa_find_main_content(inst)
		if content == null:
			failed_centering.append("%s:no_content_node" % sc_name)
		else:
			var r := _qa_measure_visual_rect(content)
			var actual_center := r.position + r.size / 2.0
			var vp_center := root_wrapper.size / 2.0
			var diff := actual_center - vp_center
			if absf(diff.x) > 2.0 or absf(diff.y) > 2.0:
				failed_centering.append("%s:desk_diff(%.1f,%.1f)" % [sc_name, diff.x, diff.y])
		inst.queue_free()
		await get_tree().process_frame

	# 2. Centering & horizontal boundary test at Mobile (366x813)
	root_wrapper.size = Vector2(366, 813)
	for sc_name in center_scroll_targets:
		var sc_res: PackedScene = load(center_scroll_targets[sc_name])
		if sc_res == null:
			continue
		var inst: Control = sc_res.instantiate()
		if "lesson_number" in inst:
			inst.set("lesson_number", 1)
		root_wrapper.add_child(inst)
		inst.set_anchors_preset(Control.PRESET_FULL_RECT)
		for _f in range(3):
			await get_tree().process_frame

		var content := _qa_find_main_content(inst)
		if content != null:
			var r := _qa_measure_visual_rect(content)
			var actual_center := r.position + r.size / 2.0
			var vp_center := root_wrapper.size / 2.0
			var diff := actual_center - vp_center
			if absf(diff.x) > 2.0 or absf(diff.y) > 2.0:
				failed_centering.append("%s:mobile_diff(%.1f,%.1f)" % [sc_name, diff.x, diff.y])
			var full_r := _qa_measure_full_layout_rect(content)
			if full_r.position.x < -0.5 or (full_r.position.x + full_r.size.x) > root_wrapper.size.x + 0.5:
				failed_centering.append("%s:mobile_overflow[%.1f,%.1f]" % [sc_name, full_r.position.x, full_r.position.x + full_r.size.x])
		inst.queue_free()
		await get_tree().process_frame

	# 3. Scroll on overflow test at Simulated Low Viewport (366x300)
	root_wrapper.size = Vector2(366, 300)
	for sc_name in center_scroll_targets:
		var sc_res: PackedScene = load(center_scroll_targets[sc_name])
		if sc_res == null:
			continue
		var inst: Control = sc_res.instantiate()
		if "lesson_number" in inst:
			inst.set("lesson_number", 1)
		root_wrapper.add_child(inst)
		inst.set_anchors_preset(Control.PRESET_FULL_RECT)
		for _f in range(3):
			await get_tree().process_frame

		var scroll := _qa_find_scroll_container(inst)
		var content := _qa_find_main_content(inst)
		if content == null:
			failed_centering.append("%s:no_content_node" % sc_name)
			inst.queue_free()
			await get_tree().process_frame
			continue

		var vp_center := root_wrapper.size / 2.0
		var available_h: float = scroll.size.y if scroll != null else root_wrapper.size.y
		var content_h := _qa_get_content_layout_height(content)
		var is_overflow := (content_h > available_h)

		if not is_overflow:
			# --- NHÁNH 1: Nội dung vừa viewport ---
			# Tâm lệch cả X và Y <= 2.0 px
			var r := _qa_measure_visual_rect(content)
			var full_center := r.position + r.size / 2.0
			var diff := full_center - vp_center
			if absf(diff.x) > 2.0 or absf(diff.y) > 2.0:
				failed_centering.append("%s:low_vp_diff(%.1f,%.1f)" % [sc_name, diff.x, diff.y])
			var full_r := _qa_measure_full_layout_rect(content)
			if full_r.position.x < -0.5 or (full_r.position.x + full_r.size.x) > root_wrapper.size.x + 0.5:
				failed_centering.append("%s:low_vp_overflow[%.1f,%.1f]" % [sc_name, full_r.position.x, full_r.position.x + full_r.size.x])
		else:
			# --- NHÁNH 2: Nội dung tràn viewport ---
			# Trục Y: coi như đạt về căn giữa dọc, KHÔNG assert trục Y của nội dung.
			# 1. Assert cửa sổ scroll không lệch ngang (<= 2.0 px)
			if scroll == null:
				failed_scroll.append("%s:no_scroll_container" % sc_name)
			else:
				var v_bar := scroll.get_v_scroll_bar()
				var v_bar_w: float = v_bar.size.x if (v_bar != null and v_bar.is_visible()) else 0.0
				var scroll_rect: Rect2 = scroll.get_global_rect()
				var client_w: float = scroll_rect.size.x - v_bar_w
				var scroll_client_center_x: float = scroll_rect.position.x + client_w / 2.0
				var scroll_diff_x: float = scroll_client_center_x - vp_center.x
				if absf(scroll_diff_x) > 2.0:
					failed_centering.append("%s:scroll_window_diff_x(%.1f)" % [sc_name, scroll_diff_x])
				if scroll_rect.position.x < -0.5 or (scroll_rect.position.x + scroll_rect.size.x) > root_wrapper.size.x + 0.5:
					failed_centering.append("%s:scroll_window_overflow[%.1f,%.1f]" % [sc_name, scroll_rect.position.x, scroll_rect.position.x + scroll_rect.size.x])
				# Cả nội dung bên trong scroll window cũng không lệch ngang và không tràn ngang
				var visual_r := _qa_measure_visual_rect(content)
				var full_r := _qa_measure_full_layout_rect(content)
				if _qa_detect_child_size_expand(scroll, content, visual_r, full_r):
					failed_centering.append("%s:child_size_expand" % sc_name)
				else:
					var content_diff_x: float = (visual_r.position.x + visual_r.size.x / 2.0) - vp_center.x
					if absf(content_diff_x) > 2.0:
						failed_centering.append("%s:content_diff_x(%.1f)" % [sc_name, content_diff_x])
				if full_r.position.x < -0.5 or (full_r.position.x + full_r.size.x) > root_wrapper.size.x + 0.5:
					failed_centering.append("%s:low_vp_overflow[%.1f,%.1f]" % [sc_name, full_r.position.x, full_r.position.x + full_r.size.x])

				# 2. Assert nội dung cuộn tới đáy được
				if scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
					failed_scroll.append("%s:v_scroll_disabled" % sc_name)
				elif v_bar == null or v_bar.max_value <= scroll.size.y:
					failed_scroll.append("%s:cannot_scroll_to_bottom" % sc_name)
				else:
					var max_scroll: float = v_bar.max_value - v_bar.page
					if max_scroll <= 0.0:
						failed_scroll.append("%s:cannot_scroll_to_bottom" % sc_name)
					else:
						# Kiểm tra cuộn thực sự xuống đáy
						scroll.scroll_vertical = int(max_scroll)
						await get_tree().process_frame
						var bottom_r := _qa_measure_full_layout_rect(content)
						var bottom_edge: float = bottom_r.position.y + bottom_r.size.y
						var scroll_bottom: float = scroll_rect.position.y + scroll_rect.size.y
						if bottom_edge > scroll_bottom + 0.5:
							failed_scroll.append("%s:bottom_not_reached(%.1f>%.1f)" % [sc_name, bottom_edge, scroll_bottom])
						scroll.scroll_vertical = 0
						await get_tree().process_frame
		inst.queue_free()
		await get_tree().process_frame

	root_wrapper.queue_free()
	await get_tree().process_frame

	var center_alignment_ok := failed_centering.is_empty()
	var scroll_on_overflow_ok := failed_scroll.is_empty()

	var ok := choke_returns_to_menu_ok and pref_persist_ok and pad_actions_ok and interact_pulse_ok and visibility_matrix_ok and renderer_ok and hud_layout_ok and margin_responsive_ok and dpad_ratio_ok and center_alignment_ok and scroll_on_overflow_ok
	return {
		"choke_returns_to_menu_ok": choke_returns_to_menu_ok,
		"pref_persist_ok": pref_persist_ok,
		"pad_actions_ok": pad_actions_ok,
		"interact_pulse_ok": interact_pulse_ok,
		"visibility_matrix_ok": visibility_matrix_ok,
		"renderer_ok": renderer_ok,
		"hud_layout_ok": hud_layout_ok,
		"margin_responsive_ok": margin_responsive_ok,
		"margin_1280": margin_1280,
		"margin_366": margin_366,
		"failed_margins": failed_margins,
		"dpad_ratio_ok": dpad_ratio_ok,
		"failed_drills": failed_drills,
		"center_alignment_ok": center_alignment_ok,
		"failed_centering": failed_centering,
		"scroll_on_overflow_ok": scroll_on_overflow_ok,
		"failed_scroll": failed_scroll,
		"ok": ok,
	}


# ---------------------------------------------------------------- runners
#
# One fast runner per requirement. Each publishes its verdict as a property and
# returns it, so a scenario can call them individually and then assert.

func qa_run_content() -> bool:
	var c := qa_content()
	qa_ok_content = int(c["lessons"]) > 0 \
			and bool(c["disk_files_match"]) \
			and bool(c["ready_contiguous"]) \
			and bool(c["ready_pools_ok"]) \
			and int(c["authored"]) == int(c["exercises"]) \
			and int(c["load_errors"]) == 0
	return qa_ok_content


func qa_run_font() -> bool:
	var f := qa_font()
	qa_ok_font = String(f["content_missing"]) == ""
	return qa_ok_font


func qa_run_font_roles() -> bool:
	var fr := qa_font_roles()
	qa_ok_font_roles = bool(fr.get("ok", false))
	qa_font_roles_report = String(fr.get("report", ""))
	return qa_ok_font_roles


func qa_run_palettes() -> bool:
	var p := qa_palettes()
	qa_ok_palettes = bool(p.get("ok", false))
	qa_palettes_report = String(p.get("report", ""))
	return qa_ok_palettes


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
			and String(g["pending"]) == "no_key" \
			and bool(g.get("cloze_ok", false)) \
			and bool(g.get("wo_ok", false)) \
			and bool(g.get("fc_ok", false)) \
			and bool(g.get("synonym_ok", false))
	return qa_ok_grading


func qa_run_punna() -> bool:
	var p := qa_punna()
	qa_ok_punna = int(p["total_after_award"]) == 120 \
			and int(p["total_after_spend"]) == 120 \
			and bool(p["spent"]) \
			and int(p["spent_after"]) == 50 \
			and int(p["available_after"]) == 70 \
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
			and int(d["table_rows"]) > 0 \
			and int(d["word_order"]) > 0 and int(d["form_choice"]) > 0
	return qa_ok_drills


func qa_run_world() -> bool:
	var w := qa_world()
	qa_world_report = str(w)
	qa_ok_world = bool(w.get("ok", false))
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
			and bool(r["trilingual_prompt"]) \
			and bool(p["book_gradable"]) \
			and bool(p["book_wrong_works"]) \
			and bool(p["pending_rejected"]) \
			and bool(p["cloze_min_ok"]) \
			and bool(p["word_order_min_ok"]) \
			and bool(p["form_choice_min_ok"]) \
			and bool(p["form_choice_exact_ok"]) \
			and bool(p["fc_all_tables_contribute"]) \
			and bool(p["fc_target_5_ok"]) \
			and int(p["fc_meaning_leak"]) == 0 \
			and int(p["fc_l0_count"]) == 0 \
			and int(p["cloze_dup_words"]) == 0 \
			and bool(p["wo_deterministic"])
	return qa_ok_pool


func qa_run_lesson_bound() -> bool:
	var lb := qa_lesson_bound()
	qa_lesson_bound_report = str(lb)
	qa_ok_lesson_bound = bool(lb["out_of_bounds_locked"]) \
			and bool(lb["lesson_1_unlocked"]) \
			and bool(lb["progression_works"]) \
			and bool(lb["fresh_lands_on_1"]) \
			and bool(lb["mid_lands_on_6"]) \
			and bool(lb["l12_fresh_opens"]) \
			and bool(lb["unready_guarded"]) \
			and bool(lb["menu_wipe_prevented"]) \
			and bool(lb.get("menu_llm_status_ok", false)) \
			and bool(lb["corrupt_save_handled"]) \
			and bool(lb.get("leaderboard_clears_notice", false)) \
			and bool(lb["drill_lesson_ready"]) \
			and bool(lb["drill_queue_non_empty"]) \
			and bool(lb.get("lesson_0_opens_lesson_0", false))
	return qa_ok_lesson_bound


func qa_run_art() -> bool:
	var a := qa_art()
	qa_art_report = str(a)
	qa_ok_art = bool(a.get("ok", false))
	return qa_ok_art


func qa_run_touch() -> bool:
	var t = await qa_touch()
	qa_touch_report = str(t)
	qa_ok_touch = bool(t.get("ok", false))
	return qa_ok_touch


func qa_ok_all() -> bool:
	return qa_ok_content and qa_ok_font and qa_ok_font_roles and qa_ok_palettes \
			and qa_ok_grading and qa_ok_punna and qa_ok_save and qa_ok_drills \
			and qa_ok_world and qa_ok_pool and qa_ok_lesson_bound and qa_ok_art \
			and qa_ok_touch


func _qa_summary() -> String:
	qa_summary = ("content=%s font=%s font_roles=%s palettes=%s grading=%s punna=%s save=%s drills=%s "
			+ "world=%s pool=%s lesson_bound=%s art=%s touch=%s") % [
		qa_ok_content, qa_ok_font, qa_ok_font_roles, qa_ok_palettes,
		qa_ok_grading, qa_ok_punna, qa_ok_save,
		qa_ok_drills, qa_ok_world, qa_ok_pool, qa_ok_lesson_bound, qa_ok_art,
		qa_ok_touch]
	return qa_summary


## Evaluate everything in one call (used by the headless report).
func qa_run_all() -> Dictionary:
	qa_run_content()
	qa_run_font()
	qa_run_font_roles()
	qa_run_palettes()
	qa_run_grading()
	qa_run_punna()
	qa_run_save()
	qa_run_drills()
	qa_run_world()
	qa_run_pool()
	qa_run_lesson_bound()
	qa_run_art()
	await qa_run_touch()
	_qa_summary()
	SaveSystem.delete_save()
	return {
		"content": qa_ok_content, "font": qa_ok_font, "font_roles": qa_ok_font_roles,
		"palettes": qa_ok_palettes,
		"grading": qa_ok_grading, "punna": qa_ok_punna, "save": qa_ok_save,
		"drills": qa_ok_drills, "world": qa_ok_world, "pool": qa_ok_pool,
		"lesson_bound": qa_ok_lesson_bound,
		"art": qa_ok_art,
		"touch": qa_ok_touch,
		"summary": qa_summary,
	}


func _exit_tree() -> void:
	SaveSystem.delete_save()


# ------------------------------------------------------------- headless run

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		print("[qa] interactive play: awaiting scenario calls")
		return
	_run_headless.call_deferred()


func _run_headless() -> void:
	await qa_run_all()
	print("=== QA probe ===")
	var c := qa_content()
	print("[content] lessons=%s exercises=%s authored=%s load_errors=%s" % [
		c["lessons"], c["exercises"], c["authored"], c["load_errors"]])
	var fnt := qa_font()
	print("[font] resolved='%s' content_chars=%s missing='%s'" % [
		fnt["resolved_font"], fnt["content_chars"], fnt["content_missing"]])
	var fr := qa_font_roles()
	if qa_font_roles_report.is_empty():
		qa_font_roles_report = String(fr.get("report", ""))
	print("[font_roles] %s" % qa_font_roles_report)
	var pal := qa_palettes()
	if qa_palettes_report.is_empty():
		qa_palettes_report = String(pal.get("report", ""))
	print("[palettes] %s" % qa_palettes_report)
	var g := qa_grading()
	print("[grading] exact=%s pronoun=%s sloppy=%s marks='%s' wrong=%s pending=%s ldot=%s/%s syn=%s/%s" % [
		g["exact"], g["pronoun_optional"], g["sloppy"], g["sloppy_marks"],
		g["wrong"], g["pending"], g["ldot_verdict"], g["ldot_marks"],
		g.get("syn_swap", ""), g.get("syn_diff", "")])
	var p := qa_punna()
	print("[punna] award=%s spend=%s spent_after=%s available=%s overspend_refused=%s never_negative=%s" % [
		p["total_after_award"], p["total_after_spend"],
		p["spent_after"], p["available_after"],
		p["overspend_refused"], p["never_negative"]])
	print("[drills] %s" % qa_drill_report)
	print("[world] %s" % qa_world_report)
	print("[pool] %s" % qa_pool_report)
	print("[lesson_bound] %s" % qa_lesson_bound_report)
	print("[art] %s" % qa_art_report)
	print("[touch] %s" % qa_touch_report)
	print("=== %s ===" % qa_summary)
	print("QA PROBE %s" % ("PASS" if qa_ok_all() else "FAIL"))
	SaveSystem.delete_save()
	get_tree().quit(0 if qa_ok_all() else 1)
