extends Control

## Table drill (the fifth drill type): fill in a conjugation or declension table.
##
## The lesson's table is shown with its last column hidden - that column holds the
## target forms, while the remaining columns supply the grammatical context (person
## and number, or stem and case). The learner supplies each hidden cell in turn.
##
## This is the drill that most directly practises the paradigm tables the textbook
## is built around, and it grades with the same diacritic-aware rules as everything
## else, so "dhāvasi" for "dhāvasi" and "dhavasi" are told apart.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

@export var lesson_number: int = -1
## Optional: a specific table id. Empty means "the lesson's first table".
@export var table_id: String = ""

var _table: Dictionary = {}
var _hidden_col := 0
var _rows: Array = []
var _index := 0
var _asked := 0
var _right := 0
var _answered := false
var _done := false

var _caption: Label
var _grid: GridContainer
var _prompt: Label
var _input: LineEdit
var _check: Button
var _next: Button
var _feedback: Label
var _progress: Label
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
	_pick_table()
	_build_ui()
	_render_grid()
	_show_cell()


func _pick_table() -> void:
	var tables: Array = ContentDB.get_lesson(lesson_number).get("tables", [])
	if table_id != "":
		_table = ContentDB.get_table(lesson_number, table_id)
	elif tables.size() > 0:
		_table = tables[0]
	if _table.is_empty():
		return
	var cols: Array = _table.get("columns", [])
	_hidden_col = maxi(0, cols.size() - 1)
	for r in _table.get("rows", []):
		if typeof(r) == TYPE_ARRAY and (r as Array).size() == cols.size():
			_rows.append(r)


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

	var title := Label.new()
	title.text = "Bảng chia · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
	title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)

	_progress = Label.new()
	_progress.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_progress.add_theme_font_size_override("font_size", 15)
	_progress.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_progress)

	_caption = Label.new()
	_caption.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	_caption.add_theme_font_size_override("font_size", 18)
	_caption.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	_caption.text = String(_table.get("caption_vi", ""))
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_caption)

	_grid = GridContainer.new()
	_grid.columns = maxi(1, (_table.get("columns", []) as Array).size())
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid_sep := clampi(roundi(h_margin * 20.0 / 58.0), 8, 28)
	_grid.add_theme_constant_override("h_separation", grid_sep)
	_grid.add_theme_constant_override("v_separation", 10)
	col.add_child(_grid)

	_prompt = Label.new()
	_prompt.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	col.add_child(_prompt)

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
	col.add_child(_feedback)


## Draw the whole table; the hidden column shows a placeholder that fills in as
## the learner answers, so the paradigm is built up on screen.
func _render_grid() -> void:
	for child in _grid.get_children():
		child.queue_free()
	if _table.is_empty():
		return
	for c in _table.get("columns", []):
		_grid.add_child(_cell(String(c), DesignTokens.get_color("ink_soft")))
	for i in _rows.size():
		var r: Array = _rows[i]
		for j in r.size():
			var text := String(r[j])
			var colour := DesignTokens.get_color("ink")
			if j == _hidden_col:
				if i < _index:
					colour = DesignTokens.get_color("ok")   # already answered
				else:
					text = "?"
					colour = DesignTokens.get_color("nila")
			_grid.add_child(_cell(text, colour))


func _cell(text: String, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", colour)
	return l


func _refresh_progress() -> void:
	_progress.text = "%s: %d  ·  %s: %d/%d" % [
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(),
		Strings.t(Strings.CORRECT), _right, _asked]


func _show_cell() -> void:
	_answered = false
	_feedback.text = ""
	_next.disabled = true
	_input.text = ""
	_publish_ime_text("")
	_input.editable = true
	_check.disabled = false
	_render_grid()
	if _index >= _rows.size():
		_finish()
		return
	var r: Array = _rows[_index]
	var context := []
	for j in r.size():
		if j != _hidden_col:
			context.append(String(r[j]))
	_prompt.text = "%s → ?" % " · ".join(context)
	_input.grab_focus()
	_refresh_progress()


func _on_check() -> void:
	if _answered or _index >= _rows.size():
		return
	_answered = true
	_asked += 1
	var want := String((_rows[_index] as Array)[_hidden_col])
	var exercise := {"id": "table", "kind": "find_base",
			"key_status": "authored", "answer": want}
	var r := Grading.grade(exercise, _input.text)
	var verdict := String(r["verdict"])
	var known: bool = Grading.counts_as_known(verdict)
	if known:
		_right += 1
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
	else:
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG, [want])
	if verdict == Grading.VERDICT_ALMOST:
		var marks: PackedStringArray = r["missing_marks"]
		_feedback.modulate = DesignTokens.get_color("nila")
		_feedback.text = Strings.tf(Strings.FB_ALMOST,
				[" ".join(marks) if marks.size() > 0 else want])
	GameState.note_answer(known)
	_input.editable = false
	_check.disabled = true
	_next.disabled = false
	_refresh_progress()


func _on_next() -> void:
	_index += 1
	_show_cell()


func _finish() -> void:
	if _done:
		return
	_done = true
	_input.editable = false
	_check.disabled = true
	_next.disabled = true
	_prompt.text = ""
	_render_grid()
	var reward := GameState.register_drill_result(
			"table_l%02d" % lesson_number, _right, _asked, Punna.SOURCE_BHAVANA)
	GameState.save_progress()
	_feedback.modulate = DesignTokens.get_color("ok")
	_feedback.text = "%s  (%d/%d)" % [
		Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]), _right, _asked]
	_refresh_progress()


func _publish_ime_text(t: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__imeEngineText=" + JSON.stringify(t) + ";")