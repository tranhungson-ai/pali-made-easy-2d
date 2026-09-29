extends Control

## Memory drill (the "memory training" pillar).
##
## A Pali phrase is shown in full for a few seconds, then words are hidden one by
## one. The learner retypes the phrase from memory. Grading is diacritic-aware, so
## recalling the words but dropping a macron is reported as exactly that.
##
## Phrases come from the lesson's own content (the Pali sentences of its
## translation exercises, plus any memory_hide drill text), so this trains the
## material the book actually teaches rather than invented filler.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

## How long the whole phrase stays visible before hiding starts.
const MEMORISE_SECONDS := 5.0
## One more word disappears every this many seconds.
const HIDE_EVERY := 1.6

@export var lesson_number: int = -1

var _phrases: Array[String] = []
var _index := 0
var _attempted := 0
var _recalled := 0
var _phrase := ""
var _words: PackedStringArray = PackedStringArray()
var _hidden := 0
var _elapsed := 0.0
var _recall_started := false
var _answered := false
var _done := false

var _title: Label
var _display: Label
var _hint: Label
var _input: LineEdit
var _feedback: Label
var _progress: Label
var _check: Button
var _next: Button
var _margin: MarginContainer
var _scroll: ScrollContainer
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
		var col_sep := 12 if vp_w <= 400.0 else 16
		_col.add_theme_constant_override("separation", col_sep)


func _ready() -> void:
	if lesson_number < 0:
		lesson_number = GameState.pending_lesson if GameState.pending_lesson >= 0 \
				else GameState.max_unlocked_lesson()
	_build_ui()
	_collect_phrases()
	_show_phrase()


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
	var col_sep := 12 if vp_w <= 400.0 else 16
	_col.add_theme_constant_override("separation", col_sep)
	_scroll.add_child(_col)

	var col := _col

	_title = Label.new()
	_title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	col.add_child(_title)

	_progress = Label.new()
	_progress.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_progress.add_theme_font_size_override("font_size", 15)
	_progress.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	col.add_child(_progress)

	_hint = Label.new()
	_hint.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	col.add_child(_hint)

	_display = Label.new()
	_display.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_display.add_theme_font_size_override("font_size", 30)
	_display.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_display.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_display)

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
	_input.editable = false
	_input.text_submitted.connect(func(_t): _on_check())
	_input.text_changed.connect(func(t: String): _publish_ime_text(t))
	col.add_child(_input)

	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	col.add_child(row)

	_check = Button.new()
	_check.text = Strings.t(Strings.CHECK)
	_check.disabled = true
	_check.pressed.connect(_on_check)
	DesignTokens.apply_button_style(_check)
	DesignTokens.apply_min_touch_size(_check)
	row.add_child(_check)

	_next = Button.new()
	_next.text = Strings.t(Strings.NEXT)
	_next.disabled = true
	_next.pressed.connect(_on_next)
	DesignTokens.apply_button_style(_next)
	DesignTokens.apply_min_touch_size(_next)
	row.add_child(_next)

	var back := Button.new()
	back.text = Strings.t(Strings.BACK)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/world/World.tscn"))
	DesignTokens.apply_button_style(back)
	DesignTokens.apply_min_touch_size(back)
	row.add_child(back)

	_feedback = Label.new()
	_feedback.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_feedback.add_theme_font_size_override("font_size", 18)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_feedback)


# ----------------------------------------------------------------- phrases

func _collect_phrases() -> void:
	var seen := {}
	# Pali sentences the lesson already teaches
	for e in ContentDB.get_exercises(lesson_number):
		if String(e.get("kind", "")) == "translate_pali_to_en":
			var g := String(e.get("given", "")).strip_edges()
			# A single-word item has nothing to memoise word-by-word: hiding
			# "all but the last word" would hide the entire phrase and there
			# would be no context left to recall it from.
			if g != "" and g.split(" ", false).size() >= 2 and not seen.has(g):
				seen[g] = true
				_phrases.append(g)
	# explicit memory_hide drill texts
	for d in ContentDB.get_drills(lesson_number):
		if String(d.get("kind", "")) == "memory_hide":
			var t := String(d.get("text", "")).strip_edges()
			if t != "" and not seen.has(t) and t.split(" ").size() >= 2:
				seen[t] = true
				_phrases.append(t)
	# Some early lessons only teach single-word forms, which would leave the drill
	# with almost nothing to memorise. Top up from the other ready lessons so the
	# exercise is always substantial, while still preferring this lesson's text.
	if _phrases.size() < 3:
		for n in ContentDB.ready_numbers:
			if n == lesson_number:
				continue
			for e in ContentDB.get_exercises(n):
				if String(e.get("kind", "")) != "translate_pali_to_en":
					continue
				var g2 := String(e.get("given", "")).strip_edges()
				if g2 != "" and g2.split(" ", false).size() >= 2 and not seen.has(g2):
					seen[g2] = true
					_phrases.append(g2)
			if _phrases.size() >= 8:
				break
	_title.text = "Trí nhớ - %s" % Strings.tf(Strings.LESSON_LABEL, [lesson_number])


func _show_phrase() -> void:
	_feedback.text = ""
	_input.text = ""
	_publish_ime_text("")
	_input.editable = false
	_check.disabled = true
	_next.disabled = true
	_answered = false
	_recall_started = false
	_hidden = 0
	_elapsed = 0.0
	if _index >= _phrases.size():
		_finish()
		return
	_phrase = _phrases[_index]
	_words = PackedStringArray(_phrase.split(" ", false))
	_display.text = _phrase
	_hint.text = "Ghi nhớ câu này…"
	_refresh_progress()


func _refresh_progress() -> void:
	_progress.text = "%d/%d  ·  %s: %d" % [
		_index + 1, _phrases.size(),
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()]


## Replace the first `_hidden` words with blanks, keeping the rest readable.
func _render_masked() -> void:
	var out := PackedStringArray()
	for i in _words.size():
		if i < _hidden:
			out.append("_".repeat(maxi(2, _words[i].length())))
		else:
			out.append(_words[i])
	_display.text = " ".join(out)


func _process(delta: float) -> void:
	if _done or _index >= _phrases.size():
		return
	_elapsed += delta
	if not _recall_started:
		if _elapsed >= MEMORISE_SECONDS:
			_recall_started = true
			_hidden = 1
			_render_masked()
			_hint.text = "Nhớ lại và gõ cả câu:"
			_input.editable = true
			_check.disabled = false
			_input.grab_focus()
		return
	# keep hiding words over time, but never the last one
	var want := 1 + int((_elapsed - MEMORISE_SECONDS) / HIDE_EVERY)
	want = mini(want, maxi(1, _words.size() - 1))
	if want != _hidden:
		_hidden = want
		_render_masked()


# ------------------------------------------------------------------ grading

func _on_check() -> void:
	if _answered or _index >= _phrases.size():
		return
	_answered = true
	_attempted += 1
	# Reuse the translator's grader by presenting the phrase as a Pali answer.
	var exercise := {
		"id": "memory", "kind": "translate_en_to_pali",
		"key_status": "authored", "accepted_pali": [_phrase],
	}
	var r := Grading.grade(exercise, _input.text)
	if Grading.counts_as_known(String(r["verdict"])):
		_recalled += 1
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
	else:
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG, [_phrase])
	if String(r["verdict"]) == Grading.VERDICT_ALMOST:
		var marks: PackedStringArray = r["missing_marks"]
		_feedback.modulate = DesignTokens.get_color("nila")
		_feedback.text = Strings.tf(Strings.FB_ALMOST,
				[" ".join(marks) if marks.size() > 0 else _phrase])
	GameState.note_answer(Grading.counts_as_known(String(r["verdict"])))
	_input.editable = false
	_check.disabled = true
	_next.disabled = false
	_display.text = _phrase          # reveal the true text for comparison
	_refresh_progress()


func _on_next() -> void:
	_index += 1
	_show_phrase()


func _finish() -> void:
	if _done:
		return
	_done = true
	_input.editable = false
	_check.disabled = true
	_next.disabled = true
	_display.text = ""
	_hint.text = ""
	var reward := GameState.register_drill_result(
			"memory_l%02d" % lesson_number, _recalled, _attempted,
			Punna.SOURCE_BHAVANA)
	GameState.save_progress()
	_feedback.modulate = DesignTokens.get_color("ok")
	_feedback.text = "%s  (nhớ đúng %d/%d)" % [
		Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]),
		_recalled, _attempted,
	]
	_progress.text = "%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()]


func _publish_ime_text(t: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__imeEngineText=" + JSON.stringify(t) + ";")