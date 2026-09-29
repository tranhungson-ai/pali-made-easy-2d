extends Control

## Form choice drill: 4-option multiple choice for table cell paradigm forms.
##
## The learner picks the correct inflected Pali form from 4 choices
## (1 correct answer + 3 distractors from the same paradigm table).
##
## Used by scenes/drills/FormChoice.tscn.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

const ITEMS_PER_ROUND := 6

@export var lesson_number: int = -1

var _items: Array = []
var _index := 0
var _asked := 0
var _right := 0
var _answered := false
var _done := false

var _choice_buttons: Array[Button] = []

var _title: Label
var _progress: Label
var _prompt: Label
var _context_label: Label
var _choices_container: VBoxContainer
var _next_button: Button
var _feedback: Label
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
	_pick_items()
	_build_ui()
	_show_current()


func _pick_items() -> void:
	var items: Array = []
	for e in ContentDB.get_exercise_pool(lesson_number):
		if String(e.get("kind", "")) == "form_choice":
			items.append(e)

	# If this lesson has fewer questions, top up from other ready lessons
	if items.size() < ITEMS_PER_ROUND:
		for n in ContentDB.ready_numbers:
			if n == lesson_number:
				continue
			for e in ContentDB.get_exercise_pool(n):
				if String(e.get("kind", "")) == "form_choice" and not items.has(e):
					items.append(e)
			if items.size() >= ITEMS_PER_ROUND:
				break

	_items = items
	if _items.size() > ITEMS_PER_ROUND:
		_items = _items.slice(0, ITEMS_PER_ROUND)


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
	_title.text = "Trắc nghiệm biến tố · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
	_title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)

	_progress = Label.new()
	_progress.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_progress.add_theme_font_size_override("font_size", 15)
	_progress.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_progress)

	_prompt = Label.new()
	_prompt.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_prompt)

	_context_label = Label.new()
	_context_label.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_context_label.add_theme_font_size_override("font_size", 24)
	_context_label.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	col.add_child(_context_label)

	_choices_container = VBoxContainer.new()
	_choices_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_container.add_theme_constant_override("separation", 10)
	col.add_child(_choices_container)

	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	col.add_child(row)

	_next_button = Button.new()
	_next_button.text = Strings.t(Strings.NEXT)
	_next_button.pressed.connect(_on_next)
	_next_button.disabled = true
	DesignTokens.apply_button_style(_next_button)
	DesignTokens.apply_min_touch_size(_next_button)
	row.add_child(_next_button)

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


func _show_current() -> void:
	_answered = false
	_feedback.text = ""
	_next_button.disabled = true

	if _index >= _items.size():
		_finish()
		return

	var item: Dictionary = _items[_index]
	GameState.mark_asked(String(item.get("id", "")))

	_title.text = "Trắc nghiệm biến tố · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
	_prompt.text = String(item.get("prompt_vi", "Chọn dạng đúng"))
	_context_label.text = String(item.get("given", ""))

	for child in _choices_container.get_children():
		child.queue_free()
	_choice_buttons.clear()

	var choices: Array = item.get("choices", [])
	for c in choices:
		var btn := Button.new()
		var choice_str := String(c)
		btn.text = choice_str
		DesignTokens.apply_button_style(btn)
		DesignTokens.apply_min_touch_size(btn)
		btn.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_on_choice_clicked.bind(btn, choice_str))
		_choices_container.add_child(btn)
		_choice_buttons.append(btn)

	_refresh_progress()


func _on_choice_clicked(btn: Button, choice_str: String) -> void:
	if _answered:
		return
	_answered = true
	_asked += 1

	var item: Dictionary = _items[_index]
	var correct_ans := String(item.get("answer", ""))
	var r := Grading.grade(item, choice_str)
	var verdict := String(r.get("verdict", ""))
	var known := Grading.counts_as_known(verdict)

	GameState.note_answer(known)

	for b in _choice_buttons:
		b.disabled = true
		if b.text == correct_ans:
			b.modulate = DesignTokens.get_color("ok")

	if known:
		_right += 1
		btn.modulate = DesignTokens.get_color("ok")
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
	else:
		btn.modulate = DesignTokens.get_color("bad")
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG, [correct_ans])

	_next_button.disabled = false
	_next_button.grab_focus()
	_refresh_progress()


func _on_next() -> void:
	_index += 1
	_show_current()


func _refresh_progress() -> void:
	_progress.text = "%d/%d  ·  %s: %d  ·  %s: %d" % [
		mini(_index + 1, _items.size()), _items.size(),
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(),
		Strings.t(Strings.CORRECT), _right,
	]


func _finish() -> void:
	if _done:
		return
	_done = true
	_next_button.disabled = true
	_prompt.text = ""
	_context_label.text = ""
	var reward := GameState.register_drill_result(
			"form_choice_l%02d" % lesson_number, _right, _asked,
			Punna.SOURCE_BHAVANA)
	GameState.save_progress()
	_feedback.modulate = DesignTokens.get_color("ok")
	_feedback.text = "%s  (%d/%d)\n%s" % [
		Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]), _right, _asked,
		Strings.t(Strings.BACK),
	]
	_refresh_progress()
