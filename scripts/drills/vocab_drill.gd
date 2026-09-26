extends Control

## Vocabulary drills: two of the five drill types.
##
##   mode "recall" - the meaning is shown and the learner types the Pali word.
##   mode "match"  - pair Pali words with their meanings by clicking.
##
## Both are driven by the lesson's own vocabulary list, and both feed the
## spaced-repetition store, so the items the learner keeps getting wrong come
## back sooner. That is the "vocabulary" pillar working together with the memory
## pillar rather than as separate mini-games.

const Grading := preload("res://scripts/systems/grading.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

const ITEMS_PER_ROUND := 6

@export var lesson_number: int = -1
## "recall" or "match"
@export var mode: String = "recall"

var _items: Array = []
var _index := 0
var _asked := 0
var _right := 0
var _answered := false
var _done := false

# recall widgets
var _prompt: Label
var _input: LineEdit
var _check: Button
var _next: Button
# match widgets
var _match_box: HBoxContainer
var _left_buttons: Array[Button] = []
var _right_buttons: Array[Button] = []
var _picked_left: Button = null
var _pairs_left := 0

var _feedback: Label
var _progress: Label
var _title: Label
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
	if _match_box != null:
		var match_sep := 6 if vp_w <= 400.0 else clampi(roundi(h_margin * 20.0 / 58.0), 6, 40)
		_match_box.add_theme_constant_override("separation", match_sep)
		var pad_lr: float = 8.0 if vp_w <= 400.0 else 16.0
		var all_match_btns: Array[Button] = []
		all_match_btns.append_array(_left_buttons)
		all_match_btns.append_array(_right_buttons)
		for b in all_match_btns:
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb := DesignTokens.get_button_stylebox(state)
				sb.content_margin_left = pad_lr
				sb.content_margin_right = pad_lr
				b.add_theme_stylebox_override(state, sb)


func _ready() -> void:
	if lesson_number < 0:
		lesson_number = GameState.pending_lesson if GameState.pending_lesson >= 0 \
				else GameState.max_unlocked_lesson()
	_pick_items()
	_build_ui()
	if mode == "match":
		_start_match()
	else:
		_show_recall()


## Prefer vocabulary that is due for review, hardest (lowest box) first.
func _pick_items() -> void:
	var vocab := ContentDB.get_vocabulary(lesson_number)
	var due_ids := {}
	for id in GameState.srs_due(lesson_number):
		due_ids[id] = true
	var due := []
	var rest := []
	for v in vocab:
		if due_ids.has(String(v.get("id", ""))):
			due.append(v)
		else:
			rest.append(v)
	_items = due + rest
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
	_title.text = ("Từ vựng - nối cặp" if mode == "match" else "Từ vựng - nhớ lại") \
			+ " · " + Strings.tf(Strings.LESSON_LABEL, [lesson_number])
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
	_prompt.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	_prompt.add_theme_font_size_override("font_size", 28)
	_prompt.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

	_match_box = HBoxContainer.new()
	var match_sep := clampi(roundi(h_margin * 20.0 / 58.0), 6, 40)
	_match_box.add_theme_constant_override("separation", match_sep)
	_match_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_box.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_match_box)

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


func _refresh_progress() -> void:
	_progress.text = "%s: %d  ·  %s: %d/%d" % [
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(),
		Strings.t(Strings.CORRECT), _right, _asked]


# ------------------------------------------------------------ recall mode

func _show_recall() -> void:
	_answered = false
	_feedback.text = ""
	_next.disabled = true
	_input.editable = true
	_check.disabled = false
	if _index >= _items.size():
		_finish()
		return
	var v: Dictionary = _items[_index]
	# Ask from the meaning; the Pali is the answer.
		# Vietnamese-first gloss: show the book's Vietnamese meaning when present,
	# English only as fallback.
	var vi := String(v.get("vi", ""))
	_prompt.text = "%s → ?" % (vi if vi != "" else String(v.get("en", "")))
	_input.text = ""
	_publish_ime_text("")
	_input.grab_focus()
	_refresh_progress()


func _on_check() -> void:
	if mode == "match" or _answered or _index >= _items.size():
		return
	_answered = true
	_asked += 1
	var v: Dictionary = _items[_index]
	var pali := String(v.get("pali", ""))
	var exercise := {"id": "vocab", "kind": "translate_en_to_pali",
			"key_status": "authored", "accepted_pali": [pali]}
	var r := Grading.grade(exercise, _input.text)
	var verdict := String(r["verdict"])
	var known: bool = Grading.counts_as_known(verdict)
	if known:
		_right += 1
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
	else:
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG, [pali])
	if verdict == Grading.VERDICT_ALMOST:
		var marks: PackedStringArray = r["missing_marks"]
		_feedback.modulate = DesignTokens.get_color("nila")
		_feedback.text = Strings.tf(Strings.FB_ALMOST,
				[" ".join(marks) if marks.size() > 0 else pali])
	GameState.note_answer(known)
	GameState.srs_record(String(v.get("id", "")), known)
	_input.editable = false
	_check.disabled = true
	_next.disabled = false
	_refresh_progress()


func _on_next() -> void:
	if mode == "match":
		return
	_index += 1
	_show_recall()


# ------------------------------------------------------------- match mode

func _start_match() -> void:
	_input.hide()
	_check.hide()
	_next.hide()
	_prompt.text = "Nối từ Pali với nghĩa của nó."
	if _items.size() < 2:
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = "Bài này không đủ từ để nối cặp."
		return
	_left_buttons.clear()
	_right_buttons.clear()
	_picked_left = null
	_pairs_left = _items.size()

	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	right.add_theme_constant_override("separation", 8)
	_match_box.add_child(left)
	_match_box.add_child(right)

	for v in _items:
		var b := Button.new()
		b.text = String(v.get("pali", ""))
		b.set_meta("vid", String(v.get("id", "")))
		b.pressed.connect(_on_left_pressed.bind(b))
		DesignTokens.apply_button_style(b)
		DesignTokens.apply_min_touch_size(b)
		b.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
		left.add_child(b)
		_left_buttons.append(b)

	# meanings in a different order, deterministically derived from the lesson
	var meanings := _items.duplicate()
	meanings.reverse()
	for v in meanings:
		var b := Button.new()
		var vvi := String(v.get("vi", ""))
		b.text = vvi if vvi != "" else String(v.get("en", ""))
		b.set_meta("vid", String(v.get("id", "")))
		b.pressed.connect(_on_right_pressed.bind(b))
		DesignTokens.apply_button_style(b)
		DesignTokens.apply_min_touch_size(b)
		b.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
		right.add_child(b)
		_right_buttons.append(b)

	_refresh_progress()
	_update_responsive_margins()


func _on_left_pressed(b: Button) -> void:
	if b.disabled:
		return
	if _picked_left != null:
		_picked_left.modulate = Color.WHITE
	_picked_left = b
	b.modulate = DesignTokens.get_color("kim")


func _on_right_pressed(b: Button) -> void:
	if b.disabled or _picked_left == null:
		return
	_asked += 1
	var want := String(_picked_left.get_meta("vid", ""))
	var got := String(b.get_meta("vid", ""))
	var ok := want == got
	GameState.srs_record(want, ok)
	GameState.note_answer(ok)
	if ok:
		_right += 1
		_picked_left.disabled = true
		b.disabled = true
		_picked_left.modulate = DesignTokens.get_color("ok")
		b.modulate = DesignTokens.get_color("ok")
		_feedback.modulate = DesignTokens.get_color("ok")
		_feedback.text = Strings.t(Strings.FB_CORRECT)
		_pairs_left -= 1
	else:
		_picked_left.modulate = DesignTokens.get_color("bad")
		b.modulate = DesignTokens.get_color("bad")
		_feedback.modulate = DesignTokens.get_color("bad")
		_feedback.text = Strings.tf(Strings.FB_WRONG,
				[String(_items[_idx_of(want)].get("pali", ""))])
	_picked_left = null
	_refresh_progress()
	if _pairs_left <= 0:
		_finish()


func _idx_of(vid: String) -> int:
	for i in _items.size():
		if String(_items[i].get("id", "")) == vid:
			return i
	return 0


# ---------------------------------------------------------------- finish

func _finish() -> void:
	if _done:
		return
	_done = true
	_input.editable = false
	_check.disabled = true
	_next.disabled = true
	var reward := GameState.register_drill_result(
			"vocab_%s_l%02d" % [mode, lesson_number], _right, _asked,
			Punna.SOURCE_BHAVANA)
	GameState.save_progress()
	_feedback.modulate = DesignTokens.get_color("ok")
	_feedback.text = "%s  (%d/%d)" % [
		Strings.tf(Strings.MERIT_EARNED, [int(reward["award"])]), _right, _asked]
	_prompt.text = ""
	_refresh_progress()


func _publish_ime_text(t: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__imeEngineText=" + JSON.stringify(t) + ";")