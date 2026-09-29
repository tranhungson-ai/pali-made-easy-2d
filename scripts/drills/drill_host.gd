extends Control

## Runs a study session over one lesson's exercises and pays out merit.
##
## The UI is built in code rather than in a .tscn on purpose: the drill layout is
## repetitive (prompt / answer / feedback / progress) and building it here keeps
## the whole drill in one reviewable file, with no scene/script drift.
##
## Feedback is the point of this screen. Because Grading separates "wrong" from
## "right word, wrong diacritics", a learner who types "uttitthami" is told
## exactly which marks are missing instead of being told they are wrong.
##
## Used by scenes/drills/DrillHost.tscn.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

## Which lesson to drill. Defaults to the first unlocked lesson.
@export var lesson_number: int = -1
## Restrict to one exercise kind; empty means "all translatable items".
@export var kind_filter: String = ""
## Longest session to serve; 0 means "everything in the pool". The pool now runs to
## hundreds of questions, so a session is capped to keep it a sitting rather than a
## marathon, while the no-repeat window keeps successive sittings varied.
@export var max_items: int = 20

var _queue: Array = []
var _index := 0
var _correct := 0
var _attempted := 0
var _streak := 0
var _answered := false
var _session_done := false
var _margin: MarginContainer
var _scroll: ScrollContainer

var _title: Label
var _prompt: Label
var _given: Label
var _input: LineEdit
var _feedback: Label
var _progress: Label
var _check_button: Button
var _next_button: Button
var _col: VBoxContainer


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_margins()


func _update_responsive_margins() -> void:
	if _margin == null or not is_inside_tree():
		return
	var vp_w := size.x if size.x > 0 else get_viewport_rect().size.x
	var h_margin := DesignTokens.get_responsive_horizontal_margin(vp_w)
	var v_margin := roundi(h_margin * 48.0 / 64.0)
	var v_bar_w := 0
	if _scroll != null:
		var v_bar := _scroll.get_v_scroll_bar()
		if v_bar != null and v_bar.is_visible():
			v_bar_w = roundi(v_bar.size.x)
	_margin.add_theme_constant_override("margin_left", h_margin + v_bar_w)
	_margin.add_theme_constant_override("margin_right", h_margin)
	_margin.add_theme_constant_override("margin_top", v_margin)
	_margin.add_theme_constant_override("margin_bottom", v_margin)
	if _col != null:
		var sep := 12 if vp_w <= 400.0 else 16
		_col.add_theme_constant_override("separation", sep)


func _ready() -> void:
	if lesson_number < 0:
		lesson_number = GameState.pending_lesson if GameState.pending_lesson >= 0 else GameState.max_unlocked_lesson()
	if not GameState.pending_kind_filter.is_empty():
		kind_filter = GameState.pending_kind_filter
		GameState.pending_kind_filter = ""
	_build_ui()
	_build_queue()
	_show_current()


# ------------------------------------------------------------------- layout

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = DesignTokens.get_color("ground")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp_w := size.x if size.x > 0 else (get_viewport_rect().size.x if is_inside_tree() else -1.0)
	var h_margin := DesignTokens.get_responsive_horizontal_margin(vp_w)
	var v_margin := roundi(h_margin * 48.0 / 64.0)
	_margin.add_theme_constant_override("margin_left", h_margin)
	_margin.add_theme_constant_override("margin_right", h_margin)
	_margin.add_theme_constant_override("margin_top", v_margin)
	_margin.add_theme_constant_override("margin_bottom", v_margin)
	add_child(_margin)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_margin.add_child(_scroll)

	var v_bar := _scroll.get_v_scroll_bar()
	if v_bar != null:
		v_bar.visibility_changed.connect(_update_responsive_margins)

	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	var init_sep := 12 if vp_w <= 400.0 else 16
	_col.add_theme_constant_override("separation", init_sep)
	_scroll.add_child(_col)

	_title = Label.new()
	_title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_col.add_child(_title)

	_progress = Label.new()
	_progress.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_progress.add_theme_font_size_override("font_size", 15)
	_progress.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_col.add_child(_progress)

	_prompt = Label.new()
	_prompt.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_prompt.add_theme_font_size_override("font_size", 17)
	_prompt.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_prompt)

	_given = Label.new()
	_given.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_given.add_theme_font_size_override("font_size", 30)
	_given.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_given.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_given)

	_input = LineEdit.new()
	_input.name = "Input"
	_input.custom_minimum_size = Vector2(0, 48)
	_input.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_input.add_theme_font_size_override("font_size", 22)
	_input.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_input.add_theme_color_override("font_placeholder_color", DesignTokens.get_color("ink_soft"))
	_input.add_theme_stylebox_override("normal", DesignTokens.button_box(DesignTokens.get_color("surface"), DesignTokens.get_color("line_strong")))
	_input.add_theme_stylebox_override("focus", DesignTokens.button_box(DesignTokens.get_color("surface"), DesignTokens.get_color("kim")))
	_input.placeholder_text = Strings.t(Strings.TYPING_HINT)
	_input.text_submitted.connect(func(_t): _on_check())
	_input.text_changed.connect(func(t: String): _publish_ime_text(t))
	_col.add_child(_input)

	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	_col.add_child(row)

	_check_button = Button.new()
	_check_button.text = Strings.t(Strings.CHECK)
	_check_button.pressed.connect(_on_check)
	DesignTokens.apply_button_style(_check_button)
	DesignTokens.apply_min_touch_size(_check_button)
	row.add_child(_check_button)

	_next_button = Button.new()
	_next_button.text = Strings.t(Strings.NEXT)
	_next_button.pressed.connect(_on_next)
	_next_button.disabled = true
	DesignTokens.apply_button_style(_next_button)
	DesignTokens.apply_min_touch_size(_next_button)
	row.add_child(_next_button)

	var back := Button.new()
	back.text = Strings.t(Strings.BACK)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	DesignTokens.apply_button_style(back)
	DesignTokens.apply_min_touch_size(back)
	row.add_child(back)

	_feedback = Label.new()
	_feedback.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_feedback.add_theme_font_size_override("font_size", 18)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_feedback)


# -------------------------------------------------------------------- queue

## Build the session from the FULL exercise pool - the book's own drills plus the
## ones generated from vocabulary and tables - so there are enough questions that a
## sitting does not repeat itself.
##
## Questions asked within the recent window are held back and only used if the fresh
## ones run out, which is what makes "answer wrong, and it does not come straight
## back" work even in a small lesson.
func _build_queue() -> void:
	_queue.clear()
	var kinds := ["translate_en_to_pali", "translate_pali_to_en", "find_base",
			"conjugate", "decline", "identify_case", "table_cell", "answer_in_pali",
			"cloze"]
	var usable := []
	for e in ContentDB.get_exercise_pool(lesson_number):
		var k := String(e.get("kind", ""))
		if not kinds.has(k):
			continue
		if kind_filter != "" and k != kind_filter:
			continue
		# Items whose key we have not written yet cannot be graded, so they are
		# left out of a scored session rather than silently counted wrong.
		# "book" keys are verbatim from the FINAL edition's Bài Giải - graded
		# exactly like authored ones.
		if not String(e.get("key_status", "pending")) in ["authored", "book"]:
			continue
		usable.append(e)

	var split := GameState.split_by_recency(usable)
	var fresh: Array = split["fresh"]
	var recent: Array = split["recent"]
	fresh.shuffle()
	recent.shuffle()

	# Prefer questions the learner has not just seen, but never refuse to run a
	# session: if the lesson is small, the recently-seen ones fill in behind.
	_queue = fresh + recent
	if max_items > 0 and _queue.size() > max_items:
		_queue = _queue.slice(0, max_items)
	_title.text = Strings.tf(Strings.LESSON_LABEL, [lesson_number])


func _show_current() -> void:
	_answered = false
	_next_button.disabled = true
	_feedback.text = ""
	if _index >= _queue.size():
		_finish()
		return
	var e: Dictionary = _queue[_index]
	# Record that this question is on screen now, so the next session skips it.
	GameState.mark_asked(String(e.get("id", "")))
	_prompt.text = _prompt_for(e)
	_given.text = _stimulus_for(e)
	_input.text = ""
	_publish_ime_text("")
	_input.editable = true
	_input.grab_focus()
	_check_button.disabled = false
	_progress.text = "%d/%d  ·  %s: %d  ·  %s: %d" % [
		_index + 1, _queue.size(),
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(),
		Strings.t(Strings.CORRECT), _correct,
	]


func _prompt_for(e: Dictionary) -> String:
	var vi := String(e.get("prompt_vi", ""))
	if vi != "":
		return vi
	match String(e.get("kind", "")):
		"translate_pali_to_en": return "Dịch sang tiếng Anh"
		"translate_en_to_pali": return "Dịch sang tiếng Pali"
		"find_base": return "Tìm căn (base)"
		"table_cell": return "Điền vào ô trống của bảng"
		"answer_in_pali": return "Trả lời bằng tiếng Pali"
		"cloze": return "Điền từ còn thiếu vào chỗ trống"
	return "Trả lời"


## What the learner is shown. For the trilingual vocabulary questions both the
## Vietnamese and the English meaning are shown, so the Pali has to be recalled
## from either language rather than from one fixed prompt.
func _stimulus_for(e: Dictionary) -> String:
	match String(e.get("kind", "")):
		"translate_pali_to_en":
			return String(e.get("given", ""))
		"translate_en_to_pali":
			# Vietnamese-first prompt: the player translates a Vietnamese
			# sentence into Pali. English shows only when the book gives no
			# Vietnamese wording for this item.
			var vi := String(e.get("given_vi", ""))
			return vi if vi != "" else String(e.get("given_en", ""))
		"table_cell":
			return String(e.get("given", ""))
		"cloze":
			return String(e.get("given", ""))
	return String(e.get("given", ""))
	return String(e.get("given", ""))


# ------------------------------------------------------------------ grading

func _on_check() -> void:
	if _answered or _index >= _queue.size():
		return
	_answered = true
	var e: Dictionary = _queue[_index]
	var input_text := _input.text
	var r := Grading.grade(e, input_text)
	_attempted += 1

	if String(r.get("verdict", "")) != Grading.VERDICT_WRONG or not Grading.is_llm_eligible(e) or not CloudSync.is_authenticated():
		_apply_grading_result(r)
		return

	# Fallback to backend LLM grading
	_input.editable = false
	_check_button.disabled = true
	_next_button.disabled = true
	_feedback.text = "Đang kiểm tra…"
	_feedback.modulate = DesignTokens.get_color("ink_soft")

	var http := HTTPRequest.new()
	http.timeout = 25.0
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if not is_inside_tree():
				return
			var final_res := r
			if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
				var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed) == TYPE_DICTIONARY:
					final_res = Grading.merge_llm_result(r, parsed as Dictionary)
			_apply_grading_result(final_res)
	)

	var payload := Grading.build_grade_payload(e, input_text, r)
	var body_json := JSON.stringify(payload)
	var token: String = CloudSync._current_id_token
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Authorization: Bearer " + token
	])
	var err := http.request(CloudSync.api_base() + "/grade", headers, HTTPClient.METHOD_POST, body_json)
	if err != OK:
		http.queue_free()
		_apply_grading_result(r)


func _apply_grading_result(r: Dictionary) -> void:
	var verdict := String(r.get("verdict", Grading.VERDICT_WRONG))
	var fb := String(r.get("feedback", "")).strip_edges()

	if Grading.is_correct(verdict):
		_correct += 1
		_streak += 1
		if fb != "":
			_feedback.text = fb
		else:
			_feedback.text = Strings.t(Strings.FB_CORRECT)
		_feedback.modulate = DesignTokens.get_color("ok")
	elif verdict == Grading.VERDICT_ALMOST:
		_streak += 1
		if fb != "":
			_feedback.text = fb
		else:
			var marks: PackedStringArray = r.get("missing_marks", PackedStringArray())
			var which := " ".join(marks) if marks.size() > 0 else String(r.get("expected", ""))
			_feedback.text = Strings.tf(Strings.FB_ALMOST, [which])
		_feedback.modulate = DesignTokens.get_color("nila")
	else:
		_streak = 0
		if fb != "":
			_feedback.text = fb
		else:
			_feedback.text = Strings.tf(Strings.FB_WRONG, [String(r.get("expected", ""))])
		_feedback.modulate = DesignTokens.get_color("bad")

	GameState.note_answer(_streak > 0)
	_input.editable = false
	_check_button.disabled = false
	_next_button.disabled = false
	_next_button.grab_focus()
	_progress.text = "%d/%d  ·  %s: %d  ·  %s: %d" % [
		_index + 1, _queue.size(),
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(),
		Strings.t(Strings.CORRECT), _correct,
	]


func _on_next() -> void:
	_index += 1
	_show_current()


## Award merit once, then show the summary. Called when the queue is exhausted.
func _finish() -> void:
	if _session_done:
		return
	_session_done = true
	_input.editable = false
	_check_button.disabled = true
	_next_button.disabled = true
	_prompt.text = ""
	_given.text = ""
	if _attempted > 0:
		var reward := GameState.register_drill_result(
				"drill_l%02d" % lesson_number, _correct, _attempted,
				Punna.SOURCE_BHAVANA)
		GameState.complete_lesson(lesson_number)
		GameState.save_progress()
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = "%s  (%d/%d)\n%s" % [
			Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]),
			_correct, _attempted,
			Strings.t(Strings.BACK),
		]
	else:
		_feedback.modulate = DesignTokens.get_color("ink_soft")
		_feedback.text = "%s\n%s" % [
			"Chưa có câu hỏi nào được hoàn thành.",
			Strings.t(Strings.BACK),
		]
	_progress.text = "%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()]


func _publish_ime_text(t: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__imeEngineText=" + JSON.stringify(t) + ";")