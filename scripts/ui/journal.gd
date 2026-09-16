extends Control

## The journal: where the learner sees what they have earned and how far they have
## come. Lists the merit ledger by its three grounds (dana / sila / bhavana),
## the lesson progression chain, and the state of the memory queue.
##
## Built in code for the same reason as the drill UI: it is a list rendered from
## data, so there is no benefit to a hand-authored scene tree.

const Strings := preload("res://scripts/l10n/strings_vi.gd")
const Punna := preload("res://scripts/systems/punna.gd")
const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

const WORLD_SCENE := "res://scenes/world/World.tscn"

var _body: VBoxContainer


func _ready() -> void:
	_build_ui()
	_refresh()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = DesignTokens.get_color("ground")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var title := Label.new()
	title.text = "Nhật ký"
	title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	col.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

	var back := Button.new()
	back.text = Strings.t(Strings.BACK)
	back.pressed.connect(_on_back)
	DesignTokens.apply_button_style(back)
	col.add_child(back)


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", DesignTokens.get_color("ink"))
	_body.add_child(l)


func _line(text: String, colour: Color = DesignTokens.get_color("ink")) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(l)


func _refresh() -> void:
	for child in _body.get_children():
		child.queue_free()

	# --- merit ------------------------------------------------------------
	_heading("%s: %d  -  %s" % [
		Strings.t(Strings.PUNNA_LABEL), GameState.punna_total(), GameState.punna_title()])
	var ledger: Dictionary = GameState.punna.by_source
	_line("%s: %d" % [Strings.t(Strings.MERIT_DANA), int(ledger.get(Punna.SOURCE_DANA, 0))])
	_line("%s: %d" % [Strings.t(Strings.MERIT_SILA), int(ledger.get(Punna.SOURCE_SILA, 0))])
	_line("%s: %d" % [Strings.t(Strings.MERIT_BHAVANA), int(ledger.get(Punna.SOURCE_BHAVANA, 0))])
	_line("Chuỗi trả lời đúng liên tiếp: %d" % GameState.streak)

	# --- lessons ----------------------------------------------------------
	_heading("Bài học")
	for n in ContentDB.ready_numbers:
		var lesson := ContentDB.get_lesson(n)
		var mark := "[ ]"
		var colour := DesignTokens.get_color("ink_faint")
		if GameState.is_lesson_complete(n):
			mark = "[x]"
			colour = DesignTokens.get_color("ok")
		elif GameState.is_lesson_unlocked(n):
			mark = "[>]"
			colour = DesignTokens.get_color("kim")
		_line("%s Bài %d - %s  (%d bài tập)" % [
			mark, n, String(lesson.get("title_vi", "")),
			ContentDB.get_exercises(n).size()], colour)

	# --- memory queue -----------------------------------------------------
	_heading("Trí nhớ")
	var due_total := 0
	for n in ContentDB.ready_numbers:
		due_total += GameState.srs_due(n).size()
	_line("Độ bền trí nhớ: %d%%" % int(round(GameState.srs_strength() * 100.0)))
	_line("Mục cần ôn: %d" % due_total)
	_line("Từ vựng đã học: %d" % GameState.srs.size())

	# --- region -----------------------------------------------------------
	_heading("Vùng đất")
	_line("Vùng hiện tại: %s" % GameState.current_region)


func _on_back() -> void:
	if ResourceLoader.exists(WORLD_SCENE):
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")