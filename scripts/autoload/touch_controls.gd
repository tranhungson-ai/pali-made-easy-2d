extends CanvasLayer

## TouchControls: On-screen touch layer for mobile web play.
## Built entirely in code. Registered in project.godot autoload after GameState.
## D-pad (~240x240) + E button in World only. Menu button in all scenes except MainMenu/Boot.
## Visibility rule: BẬT or (TỰ ĐỘNG and DisplayServer.is_touchscreen_available()).

const Strings := preload("res://scripts/l10n/strings_vi.gd")

const PAD_SIZE := Vector2(220, 220)
const DEADZONE_RADIUS := 14.0
const BASE_MAX_DRAG_RADIUS := 90.0

var _dpad: Control = null
var _btn_e: Button = null
var _btn_menu: Button = null

# D-pad state
var _touch_index := -1
var _knob_offset := Vector2.ZERO
var _active_actions: PackedStringArray = []

# Action list for cleanup
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]


func _init() -> void:
	layer = 10


func _ready() -> void:
	_build_ui()
	get_tree().root.size_changed.connect(_on_viewport_resized)
	get_tree().tree_changed.connect(update_visibility)
	update_visibility()


static func get_pad_size_for_viewport(vw: float) -> Vector2:
	# At desktop (1280), size is 220x220 (>= 200 as asserted by qa_probe).
	# At narrow viewports (e.g. 366), pad size is at least 200x200 (ADR 0004 contract)
	# while remaining within the 55% viewport width bound (200 / 366 = 54.6% <= 55%).
	var dim := clampf(vw * 0.50, 200.0, 220.0)
	return Vector2(dim, dim)


func get_pad_width(vw: float = -1.0) -> float:
	if vw <= 0.0:
		if get_viewport() != null:
			vw = get_viewport().get_visible_rect().size.x
		else:
			vw = 1280.0
	return get_pad_size_for_viewport(vw).x


# ---------------------------------------------------------------- visibility

## Matrix rule: BẬT (1) or (TỰ ĐỘNG (0) and DisplayServer.is_touchscreen_available()).
func is_touch_active() -> bool:
	if GameState.touch_ui == 1:
		return true
	elif GameState.touch_ui == 0:
		return DisplayServer.is_touchscreen_available()
	return false


# Alias for caller compatibility
func is_touch_enabled() -> bool:
	return is_touch_active()


func update_visibility() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var active := is_touch_active()
	if not active:
		if _dpad != null: _dpad.visible = false
		if _btn_e != null: _btn_e.visible = false
		if _btn_menu != null: _btn_menu.visible = false
		_release_all_move_actions()
		return

	var cur: Node = get_tree().current_scene
	var path := cur.scene_file_path if cur != null else ""
	var is_boot := path.ends_with("Boot.tscn")
	var is_menu := path.ends_with("MainMenu.tscn")
	var is_world := path.ends_with("World.tscn") or (cur != null and cur.name == "World")

	if _btn_menu != null:
		_btn_menu.visible = (not is_boot) and (not is_menu)
	if _dpad != null:
		_dpad.visible = is_world
		if not is_world:
			_release_all_move_actions()
	if _btn_e != null:
		_btn_e.visible = is_world


func _process(_delta: float) -> void:
	# Continuously verify scene visibility state in case current_scene changed without signal
	update_visibility()


# ---------------------------------------------------------------- direction fn

## Pure direction fn: quantizes drag angle to 8 directions -> exactly 1 or 2 move_* actions.
static func pad_actions_for(offset: Vector2) -> PackedStringArray:
	if offset.length_squared() < 0.0001:
		return PackedStringArray()

	var angle := offset.angle()
	var octant := posmod(roundi(angle / (PI / 4.0)), 8)
	match octant:
		0:
			return PackedStringArray(["move_right"])
		1:
			return PackedStringArray(["move_down", "move_right"])
		2:
			return PackedStringArray(["move_down"])
		3:
			return PackedStringArray(["move_down", "move_left"])
		4:
			return PackedStringArray(["move_left"])
		5:
			return PackedStringArray(["move_up", "move_left"])
		6:
			return PackedStringArray(["move_up"])
		7:
			return PackedStringArray(["move_up", "move_right"])
	return PackedStringArray()


# ---------------------------------------------------------------- pulse

## Pulses an action via Input.parse_input_event, releasing >= 1 frame later.
func pulse_action(action: StringName) -> void:
	var ev_press := InputEventAction.new()
	ev_press.action = action
	ev_press.pressed = true
	Input.parse_input_event(ev_press)

	await get_tree().process_frame
	var ev_release := InputEventAction.new()
	ev_release.action = action
	ev_release.pressed = false
	Input.parse_input_event(ev_release)


# ---------------------------------------------------------------- pad rect

func get_pad_rect() -> Rect2:
	if _dpad != null:
		return _dpad.get_global_rect()
	var pad_sz := get_pad_size_for_viewport(1280.0)
	return Rect2(Vector2(20, 720.0 - 20.0 - pad_sz.y), pad_sz)


# ---------------------------------------------------------------- UI construction

func _build_ui() -> void:
	var pad_sz := get_pad_size_for_viewport(get_viewport().get_visible_rect().size.x if get_viewport() else 1280.0)
	# 1. D-pad container
	_dpad = Control.new()
	_dpad.name = "Dpad"
	_dpad.custom_minimum_size = pad_sz
	_dpad.size = pad_sz
	_dpad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	_dpad.offset_left = 20.0
	_dpad.offset_bottom = -20.0
	_dpad.offset_top = -20.0 - pad_sz.y
	_dpad.offset_right = 20.0 + pad_sz.x
	_dpad.gui_input.connect(_on_dpad_gui_input)
	_dpad.draw.connect(_on_dpad_draw)
	add_child(_dpad)

	# 2. E button (interact)
	_btn_e = Button.new()
	_btn_e.name = "EButton"
	_btn_e.text = "E"
	_btn_e.custom_minimum_size = Vector2(80, 80)
	_btn_e.size = Vector2(80, 80)
	_btn_e.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	_btn_e.offset_right = -30.0
	_btn_e.offset_bottom = -30.0
	_btn_e.offset_left = -110.0
	_btn_e.offset_top = -110.0
	_btn_e.add_theme_font_size_override("font_size", 30)
	_style_round_button(_btn_e)
	_btn_e.pressed.connect(func(): pulse_action(&"interact"))
	add_child(_btn_e)

	# 3. Menu button
	_btn_menu = Button.new()
	_btn_menu.name = "MenuButton"
	_btn_menu.text = "Menu"
	_btn_menu.custom_minimum_size = Vector2(64, 48)
	_btn_menu.size = Vector2(64, 48)
	_btn_menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	_btn_menu.offset_right = -20.0
	_btn_menu.offset_top = 18.0
	_btn_menu.offset_left = -84.0
	_btn_menu.offset_bottom = 66.0
	_btn_menu.add_theme_font_size_override("font_size", 16)
	_style_menu_button(_btn_menu)
	_btn_menu.pressed.connect(func(): GameState.return_to_menu())
	add_child(_btn_menu)


func _style_round_button(btn: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.16, 0.24, 0.75)
	sb.border_color = Color(0.85, 0.75, 0.55, 0.85)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(40)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_press := sb.duplicate() as StyleBoxFlat
	sb_press.bg_color = Color(0.35, 0.30, 0.45, 0.90)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86, 1.0))


func _style_menu_button(btn: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.16, 0.24, 0.75)
	sb.border_color = Color(0.85, 0.75, 0.55, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_press := sb.duplicate() as StyleBoxFlat
	sb_press.bg_color = Color(0.35, 0.30, 0.45, 0.90)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86, 1.0))


func _on_viewport_resized() -> void:
	_update_dpad_layout()
	update_visibility()


func _update_dpad_layout() -> void:
	if _dpad == null:
		return
	var vw := get_viewport().get_visible_rect().size.x if get_viewport() else 1280.0
	var pad_sz := get_pad_size_for_viewport(vw)
	_dpad.custom_minimum_size = pad_sz
	_dpad.size = pad_sz
	_dpad.offset_left = 20.0
	_dpad.offset_bottom = -20.0
	_dpad.offset_top = -20.0 - pad_sz.y
	_dpad.offset_right = 20.0 + pad_sz.x
	_dpad.queue_redraw()


# ---------------------------------------------------------------- D-pad input & draw

func _on_dpad_draw() -> void:
	if _dpad == null:
		return
	var pad_sz := _dpad.size
	var center := pad_sz * 0.5
	var scale_factor := pad_sz.x / 240.0
	var max_drag := BASE_MAX_DRAG_RADIUS * scale_factor

	# Outer disc
	_dpad.draw_circle(center, max_drag + 15.0 * scale_factor, Color(0.12, 0.11, 0.16, 0.55))
	_dpad.draw_arc(center, max_drag + 15.0 * scale_factor, 0, TAU, 48, Color(0.85, 0.75, 0.55, 0.65), 2.5)

	# 4 Cardinal tick marks
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var dir := Vector2(cos(angle), sin(angle))
		_dpad.draw_line(center + dir * (max_drag - 10.0 * scale_factor), center + dir * (max_drag + 10.0 * scale_factor), Color(0.85, 0.75, 0.55, 0.7), 2.0)

	# Inner knob
	var knob_pos := center + _knob_offset
	var knob_radius := 32.0 * scale_factor
	_dpad.draw_circle(knob_pos, knob_radius, Color(0.25, 0.22, 0.32, 0.85))
	_dpad.draw_arc(knob_pos, knob_radius, 0, TAU, 32, Color(0.95, 0.90, 0.80, 0.85), 2.0)


func _on_dpad_gui_input(event: InputEvent) -> void:
	if _dpad == null:
		return
	var center := _dpad.size * 0.5

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_index = st.index
			_update_dpad_drag(st.position - center)
		elif st.index == _touch_index:
			_touch_index = -1
			_reset_dpad()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch_index:
			_update_dpad_drag(sd.position - center)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_touch_index = 0
				_update_dpad_drag(mb.position - center)
			else:
				_touch_index = -1
				_reset_dpad()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _touch_index == 0:
			_update_dpad_drag(mm.position - center)


func _update_dpad_drag(raw_offset: Vector2) -> void:
	var scale_factor := (_dpad.size.x / 240.0) if _dpad != null else 1.0
	var max_drag := BASE_MAX_DRAG_RADIUS * scale_factor
	if raw_offset.length() > max_drag:
		_knob_offset = raw_offset.normalized() * max_drag
	else:
		_knob_offset = raw_offset

	if raw_offset.length() < DEADZONE_RADIUS:
		_release_all_move_actions()
		_active_actions = PackedStringArray()
	else:
		var new_actions := pad_actions_for(raw_offset)
		_apply_actions(new_actions)

	if _dpad != null:
		_dpad.queue_redraw()


func _reset_dpad() -> void:
	_knob_offset = Vector2.ZERO
	_release_all_move_actions()
	_active_actions = PackedStringArray()
	if _dpad != null:
		_dpad.queue_redraw()


func _apply_actions(new_actions: PackedStringArray) -> void:
	for act in MOVE_ACTIONS:
		var should_press: bool = new_actions.has(String(act))
		var is_currently_active: bool = _active_actions.has(String(act))
		if should_press and not is_currently_active:
			Input.action_press(act)
		elif not should_press and is_currently_active:
			Input.action_release(act)
	_active_actions = new_actions


func _release_all_move_actions() -> void:
	for act in MOVE_ACTIONS:
		Input.action_release(act)
