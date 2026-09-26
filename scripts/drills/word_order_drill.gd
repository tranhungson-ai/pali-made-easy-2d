extends Control

## Word order drill: construct the Pali sentence by clicking words in order.
##
## Words are presented shuffled with a deterministic seed derived from the item id.
## The learner clicks word chips to arrange them into the correct sentence.
##
## Used by scenes/drills/WordOrder.tscn.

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

var _selected_words: Array[String] = []
var _word_buttons: Array[Button] = []

var _title: Label
var _progress: Label
var _prompt: Label
var _assembled_label: Label
var _words_container: HFlowContainer
var _check_button: Button
var _reset_button: Button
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
		if String(e.get("kind", "")) == "word_order":
			items.append(e)

	# If this lesson has fewer sentences, top up from other ready lessons
	if items.size() < ITEMS_PER_ROUND:
		for n in ContentDB.ready_numbers:
			if n == lesson_number:
				continue
			for e in ContentDB.get_exercise_pool(n):
				if String(e.get("kind", "")) == "word_order" and not items.has(e):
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
	_title.text = "Sắp xếp câu · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
	_title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	col.add_child(_title)

	_progress = Label.new()
	_progress.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_progress.add_theme_font_size_override("font_size", 15)
	_progress.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	col.add_child(_progress)

	_prompt = Label.new()
	_prompt.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_prompt)

	_assembled_label = Label.new()
	_assembled_label.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_assembled_label.add_theme_font_size_override("font_size", 26)
	_assembled_label.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_assembled_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_assembled_label)

	_words_container = HFlowContainer.new()
	_words_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words_container.alignment = FlowContainer.ALIGNMENT_CENTER
	_words_container.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	_words_container.add_theme_constant_override("h_separation", 10)
	_words_container.add_theme_constant_override("v_separation", 10)
	col.add_child(_words_container)

	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	col.add_child(row)

	_check_button = Button.new()
	_check_button.text = Strings.t(Strings.CHECK)
	_check_button.pressed.connect(_on_check)
	DesignTokens.apply_button_style(_check_button)
	DesignTokens.apply_min_touch_size(_check_button)
	row.add_child(_check_button)

	_reset_button = Button.new()
	_reset_button.text = "Xếp lại"
	_reset_button.pressed.connect(_on_reset)
	DesignTokens.apply_button_style(_reset_button)
	DesignTokens.apply_min_touch_size(_reset_button)
	row.add_child(_reset_button)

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
	_selected_words.clear()
	_feedback.text = ""
	_next_button.disabled = true
	_check_button.disabled = false
	_reset_button.disabled = false

	if _index >= _items.size():
		_finish()
		return

	var item: Dictionary = _items[_index]
	GameState.mark_asked(String(item.get("id", "")))

	_title.text = "Sắp xếp câu · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
	_prompt.text = String(item.get("prompt_vi", "Sắp xếp các từ thành câu đúng"))
	_assembled_label.text = "..."

	for child in _words_container.get_children():
		child.queue_free()
	_word_buttons.clear()

	var words: Array = item.get("words", [])
	for w in words:
		var btn := Button.new()
		var word_str := String(w)
		btn.text = word_str
		DesignTokens.apply_button_style(btn)
		DesignTokens.apply_min_touch_size(btn)
		btn.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_on_word_clicked.bind(btn, word_str))
		_words_container.add_child(btn)
		_word_buttons.append(btn)

	_refresh_progress()


func _on_word_clicked(btn: Button, word_str: String) -> void:
	if _answered or btn.disabled:
		return
	btn.disabled = true
	_selected_words.append(word_str)
	_assembled_label.text = " ".join(_selected_words)


func _on_reset() -> void:
	if _answered:
		return
	_selected_words.clear()
	_assembled_label.text = "..."
	for btn in _word_buttons:
		btn.disabled = false


func _on_check() -> void:
	if _answered or _index >= _items.size():
		return
	if _selected_words.is_empty():
		_feedback.modulate = DesignTokens.get_color("ink_soft")
		_feedback.text = "Hãy bấm vào các từ để sắp xếp trước khi kiểm tra."
		return

	_answered = true
	_asked += 1
	var item: Dictionary = _items[_index]
	var player_answer := " ".join(_selected_words)
	var r := Grading.grade(item, player_answer)
	var verdict := String(r.get("verdict", ""))
	var known := Grading.counts_as_known(verdict)

	GameState.note_answer(known)
	if known:
		_right += 1
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
	else:
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG, [String(r.get("expected", item.get("answer", "")))])

	if verdict == Grading.VERDICT_ALMOST:
		var marks: PackedStringArray = r.get("missing_marks", PackedStringArray())
		_feedback.modulate = DesignTokens.get_color("nila")
		_feedback.text = Strings.tf(Strings.FB_ALMOST, [" ".join(marks)])

	for btn in _word_buttons:
		btn.disabled = true
	_check_button.disabled = true
	_reset_button.disabled = true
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
	_check_button.disabled = true
	_reset_button.disabled = true
	_next_button.disabled = true
	_prompt.text = ""
	_assembled_label.text = ""
	var reward := GameState.register_drill_result(
			"word_order_l%02d" % lesson_number, _right, _asked,
			Punna.SOURCE_BHAVANA)
	GameState.save_progress()
	_feedback.modulate = DesignTokens.get_color("ok")
	_feedback.text = "%s  (%d/%d)\n%s" % [
		Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]), _right, _asked,
		Strings.t(Strings.BACK),
	]
	_refresh_progress()
