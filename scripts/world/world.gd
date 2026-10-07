extends Node2D

## The Savatthi region: a top-down open area built in code.
##
## Everything is constructed programmatically rather than in the .tscn, for the
## same reason as the drill UI: the layout is data (a list of places), and keeping
## it in one file avoids scene/script drift. The .tscn is a single Node2D that
## attaches this script.
##
## Places are named from the textbook's own vocabulary (nagara "city", arama
## "park", kuti "hut", patha-sala "school", Ganga), so the world teaches the words
## it is built from.

const PlayerScript := preload("res://scripts/world/player.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")
const DrillScene := "res://scenes/drills/DrillHost.tscn"
const MemoryScene := "res://scenes/drills/MemoryDrill.tscn"
const VocabRecallScene := "res://scenes/drills/VocabRecall.tscn"
const VocabMatchScene := "res://scenes/drills/VocabMatch.tscn"
const TableScene := "res://scenes/drills/TableDrill.tscn"
const WordOrderScene := "res://scenes/drills/WordOrder.tscn"
const FormChoiceScene := "res://scenes/drills/FormChoice.tscn"
const PlaceArt := preload("res://scripts/world/place_art.gd")
const YSort := preload("res://scripts/world/ysort.gd")

const GROUND := Color(0.16, 0.20, 0.14)
const WALL := Color(0.28, 0.24, 0.18)

## Ground plane dimensions: 4000 x 2800 centered at origin.
const GROUND_SIZE := Vector2(4000.0, 2800.0)
const GROUND_POS := Vector2(-2000.0, -1400.0)

## Inner yard dimensions: 2600 x 1500 (half-extents 1300 x 750).
const YARD_SIZE := Vector2(2600.0, 1500.0)

## Player clamp limits inside the enclosure: +/-1260 in x, +/-710 in y.
const PLAY_HALF_EXTENTS := Vector2(1260.0, 710.0)

## Forest bounds: 800 x 500 area in the south.
const FOREST_SIZE := Vector2(800.0, 500.0)
const FOREST_CENTER := Vector2(0.0, 460.0)
const FOREST_RECT := Rect2(-400.0, 210.0, 800.0, 500.0)

## Cost in merit to open the city gate.
const GATE_COST := 40

## Whether activating places triggers engine scene transitions.
## Probe sets this to false to inspect destinations without unloading the test runner.
var transition_scenes: bool = true

var ysort: YSort
var _player: CharacterBody2D
var _prompt: Label
var _punna_label: Label
var _toast: Label
var _toast_timer := 0.0
var _gate_unlocked := false
var _focus: Node = null


func _ready() -> void:
	print("[world] build start")
	_build_ground()
	ysort = YSort.new()
	add_child(ysort)
	_build_walls()
	_build_forest()
	_build_yard_trees()
	_build_player()
	_build_places()
	_build_hud()
	_restore_position()
	print("[world] build done")


# ------------------------------------------------------------------ terrain

func _build_ground() -> void:
	var ground := ColorRect.new()
	ground.color = GROUND
	ground.position = GROUND_POS
	ground.size = GROUND_SIZE
	ground.z_index = -10
	add_child(ground)


## A rectangle of solid scenery. `art_kind` swaps the flat block for drawn scenery
## (a hut, a grove); the collision stays this same rectangle either way.
func _wall(centre: Vector2, size: Vector2, art_kind: String = "") -> void:
	var body := StaticBody2D.new()
	body.position = centre
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	if art_kind != "" and art_kind != "wall":
		body.set_meta("kind", art_kind)
		var art := PlaceArt.new()
		art.kind = art_kind
		art.size_hint = size
		art.position = centre
		ysort.add_child(art)
		body.set_meta("art", art)
	else:
		var vis := ColorRect.new()
		vis.color = WALL
		vis.position = -size * 0.5
		vis.size = size
		body.add_child(vis)
	add_child(body)


## A scenery building with three collision shapes creating a doorway gap.
## `door_width` defines the opening along the bottom side (`door_side`).
func _wall_with_door(centre: Vector2, size: Vector2, art_kind: String, door_width: float = 80.0, door_side: String = "bottom") -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = centre
	if art_kind != "":
		body.set_meta("kind", art_kind)

	var door_height := 70.0

	if door_width >= size.x:
		# Door covers full width -> solid wall blocking doorway (Mutation B trigger)
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		body.add_child(shape)
	else:
		# 1. Rectangle shape above doorway opening
		var top_shape := CollisionShape2D.new()
		var top_rect := RectangleShape2D.new()
		var top_h := size.y - door_height
		top_rect.size = Vector2(door_width, top_h)
		top_shape.shape = top_rect
		top_shape.position = Vector2(0.0, -size.y * 0.5 + top_h * 0.5)
		body.add_child(top_shape)

		# 2 & 3. Two rectangle shapes on either side of the doorway
		var side_w := (size.x - door_width) * 0.5
		var left_shape := CollisionShape2D.new()
		var left_rect := RectangleShape2D.new()
		left_rect.size = Vector2(side_w, size.y)
		left_shape.shape = left_rect
		left_shape.position = Vector2(-size.x * 0.5 + side_w * 0.5, 0.0)
		body.add_child(left_shape)

		var right_shape := CollisionShape2D.new()
		var right_rect := RectangleShape2D.new()
		right_rect.size = Vector2(side_w, size.y)
		right_shape.shape = right_rect
		right_shape.position = Vector2(size.x * 0.5 - side_w * 0.5, 0.0)
		body.add_child(right_shape)

	if art_kind != "" and art_kind != "wall":
		var art := PlaceArt.new()
		art.kind = art_kind
		art.size_hint = size
		art.position = centre
		ysort.add_child(art)
		body.set_meta("art", art)

	add_child(body)
	return body


func _build_walls() -> void:
	# North and South outer boundary walls: 2600 wide, 40 thick.
	_wall(Vector2(0, -730), Vector2(2600, 40), "wall")
	_wall(Vector2(0, 730), Vector2(2600, 40), "wall")

	# West outer boundary wall: 40 thick, 1500 tall.
	_wall(Vector2(-1280, 0), Vector2(40, 1500), "wall")

	# East outer boundary wall with a real gap (160 px opening) for the city gate.
	# Wall runs y from -750 to -80 (length 670) and y from 80 to 750 (length 670).
	_wall(Vector2(1280, -415), Vector2(40, 670), "wall")
	_wall(Vector2(1280, 415), Vector2(40, 670), "wall")

	# Scenery structures at human scale: two huts (>= 240 x 190) and a grove.
	_wall_with_door(Vector2(-680, -440), Vector2(240, 190), "hut", 80.0, "bottom")
	_wall_with_door(Vector2(-680, 420), Vector2(240, 190), "hut", 80.0, "bottom")
	_wall(Vector2(540, -420), Vector2(240, 190), "grove")


## Builds a tranquil southern forest (~800 x 500) containing 36 trees across four forms,
## with a central walkable clearing leading to the memory drill sanctuary.
func _build_forest() -> void:
	var tree_coords := [
		# West wing (18 trees)
		Vector2(-350, 250), Vector2(-250, 260), Vector2(-140, 250),
		Vector2(-320, 330), Vector2(-210, 340), Vector2(-110, 320),
		Vector2(-360, 410), Vector2(-260, 400), Vector2(-160, 420),
		Vector2(-310, 490), Vector2(-220, 480), Vector2(-120, 500),
		Vector2(-350, 570), Vector2(-250, 560), Vector2(-150, 580),
		Vector2(-320, 650), Vector2(-210, 640), Vector2(-110, 650),
		# East wing (18 trees)
		Vector2(140, 250), Vector2(250, 260), Vector2(350, 250),
		Vector2(110, 320), Vector2(210, 340), Vector2(320, 330),
		Vector2(160, 420), Vector2(260, 400), Vector2(360, 410),
		Vector2(120, 500), Vector2(220, 480), Vector2(310, 490),
		Vector2(150, 580), Vector2(250, 560), Vector2(350, 570),
		Vector2(110, 650), Vector2(210, 640), Vector2(320, 650),
	]

	var forms := PlaceArt.TREE_FORMS
	for i in tree_coords.size():
		var tree := PlaceArt.new()
		tree.kind = forms[i % forms.size()]
		tree.position = tree_coords[i]
		ysort.add_child(tree)


## Builds scattered trees in the outer yard outside FOREST_RECT, across four forms.
func _build_yard_trees() -> void:
	var yard_tree_coords: Array[Vector2] = [
		# West perimeter (6 trees)
		Vector2(-1200, -620),
		Vector2(-1230, -380),
		Vector2(-1150, -120),
		Vector2(-1200, 100),
		Vector2(-1210, 400),
		Vector2(-1150, 620),

		# North yard (6 trees)
		Vector2(-480, -620),
		Vector2(-180, -620),
		Vector2(180, -620),
		Vector2(480, -620),
		Vector2(850, -620),
		Vector2(1150, -620),

		# East perimeter (4 trees)
		Vector2(1150, -400),
		Vector2(1180, -180),
		Vector2(1190, 240),
		Vector2(1180, 400),

		# South yard outside forest (4 trees)
		Vector2(1180, 620),
		Vector2(500, 620),
		Vector2(-520, 650),
		Vector2(-910, 640),
	]

	var forms := PlaceArt.TREE_FORMS
	for i in yard_tree_coords.size():
		var tree := PlaceArt.new()
		tree.kind = forms[i % forms.size()]
		tree.position = yard_tree_coords[i]
		ysort.add_child(tree)


# ------------------------------------------------------------------- actor

func _build_player() -> void:
	_player = CharacterBody2D.new()
	_player.set_script(PlayerScript)
	_player.position = Vector2(0, 0)
	ysort.add_child(_player)


# ------------------------------------------------------------------ places

## An interactable marker with a floating label.
func _place(kind: String, pos: Vector2, caption: String, lesson: int = 0) -> CollisionObject2D:
	if kind in ["shrine", "table", "vocab_recall", "vocab_match", "gate"]:
		var body := _wall_with_door(pos, Vector2(240.0, 190.0), kind, 80.0, "bottom")
		body.set_meta("caption", caption)
		body.set_meta("lesson", lesson)

		var label := Label.new()
		label.text = caption
		label.add_theme_font_size_override("font_size", 14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)

		var label_w := maxf(160.0, label.get_minimum_size().x)
		label.size = Vector2(label_w, 24)
		label.position = Vector2(-label_w * 0.5, PlaceArt.LABEL_TOP)

		var trigger := Area2D.new()
		trigger.name = "InteractArea"
		trigger.set_meta("kind", kind)
		trigger.set_meta("caption", caption)
		trigger.set_meta("lesson", lesson)
		var trigger_shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 45.0
		trigger_shape.shape = circle
		trigger.position = Vector2(0.0, 30.0)
		trigger.add_child(trigger_shape)
		body.add_child(trigger)
		return body

	var area := Area2D.new()
	area.position = pos
	area.set_meta("kind", kind)
	area.set_meta("caption", caption)
	area.set_meta("lesson", lesson)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	area.add_child(shape)

	var art := PlaceArt.new()
	art.kind = kind
	art.position = pos
	ysort.add_child(art)
	area.set_meta("art", art)

	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	area.add_child(label)
	add_child(area)

	var label_w := maxf(160.0, label.get_minimum_size().x)
	label.size = Vector2(label_w, 24)
	label.position = Vector2(-label_w * 0.5, PlaceArt.LABEL_TOP)
	return area


## An NPC interactable with distinguished posture, robe tint, and attire type.
func _place_npc(meta_kind: String, posture: String, robe_color: Color, pos: Vector2, caption: String, lesson: int = 0, is_lay: bool = false, character_id: String = "") -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.set_meta("kind", meta_kind)
	area.set_meta("caption", caption)
	area.set_meta("lesson", lesson)
	area.set_meta("posture", posture)
	area.set_meta("tint", robe_color)
	if not character_id.is_empty():
		area.set_meta("character_id", character_id)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	area.add_child(shape)

	var art := PlaceArt.new()
	art.kind = posture
	art.tint = robe_color
	art.is_lay = is_lay
	art.character_id = character_id
	art.position = pos
	ysort.add_child(art)
	area.set_meta("art", art)

	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	area.add_child(label)
	add_child(area)

	var label_w := maxf(160.0, label.get_minimum_size().x)
	label.size = Vector2(label_w, 24)
	label.position = Vector2(-label_w * 0.5, PlaceArt.LABEL_TOP)
	return area


func _build_places() -> void:
	# Six visually distinct character archetypes across postures and robe colors:
	# 0. Acariya (lesson 0): anjali, warm saffron robe (welcoming newcomer at spawn)
	_place_npc("npc", "npc_anjali", Color(0.94, 0.58, 0.16), Vector2(0, -160), "Ācariya - Bài 0 — Mẫu tự", 0, false, "acariya")
	# 1. Acariya (lesson 1): anjali, saffron robe
	_place_npc("npc", "npc_anjali", Color(0.95, 0.55, 0.15), Vector2(-960, -220), "Acariya - Bài 1 — Hiện Tại", 1, false, "acariya")
	# 2. Bhikkhu (lesson 2): bowl, ochre robe
	_place_npc("npc", "npc_bowl", Color(0.80, 0.40, 0.10), Vector2(-420, -180), "Bhikkhu - Bài 2 — Hiện Tại", 2, false, "bhikkhu")
	# 3. Upasaka (lesson 3): standing, white attire (lay follower)
	_place_npc("npc", "npc", Color(0.95, 0.95, 0.95), Vector2(-420, 180), "Upasaka - Bài 3 — Bất Quy Tắc", 3, true, "upasaka")
	# 4. Samanera (lesson 4): anjali, pale saffron robe
	_place_npc("npc", "npc_anjali", Color(0.96, 0.72, 0.28), Vector2(0, 180), "Sāmaṇera - Bài 4 — Đại Từ Nhân Xưng", 4, false, "samanera")
	# 5. Bhikkhuni (lesson 5): seated meditation, reddish brown robe
	_place_npc("npc", "npc_sit", Color(0.60, 0.25, 0.18), Vector2(420, 360), "Bhikkhunī - Bài 5 — Thì Tương Lai", 5, false, "bhikkhuni")
	# 6. Acariya (lesson 6): anjali, bright saffron robe
	_place_npc("npc", "npc_anjali", Color(0.92, 0.50, 0.12), Vector2(680, 500), "Ācariya - Bài 6 — Mệnh Lệnh Cách", 6, false, "acariya")
	# 7. Bhikkhu (lesson 7): bowl, ochre robe
	_place_npc("npc", "npc_bowl", Color(0.78, 0.38, 0.10), Vector2(940, 460), "Bhikkhu - Bài 7 — Mong Mỏi Cách", 7, false, "bhikkhu")
	# 8. Acariya elder (lesson 8): bowl, deep saffron robe
	_place_npc("npc", "npc_bowl", Color(0.65, 0.26, 0.08), Vector2(1040, 240), "Ācariya - Bài 8 — Thì Quá Khứ", 8, false, "acariya_elder")
	# 9. Bhikkhuni (lesson 9): standing, dark terracotta robe
	_place_npc("npc", "npc", Color(0.52, 0.22, 0.14), Vector2(980, 0), "Bhikkhunī - Bài 9 — Phủ Định & Nghi Vấn", 9, false, "bhikkhuni")
	# 10. Upasaka (lesson 10): standing, white attire (lay follower)
	_place_npc("npc", "npc", Color(0.92, 0.90, 0.85), Vector2(1040, -240), "Upāsaka - Bài 10 — Danh Từ Nam Tánh", 10, true, "upasaka")
	# 11. Bhikkhu (lesson 11): bowl, ochre robe
	_place_npc("npc", "npc_bowl", Color(0.76, 0.36, 0.09), Vector2(960, -480), "Bhikkhu - Bài 11 — Chủ Ngữ", 11, false, "bhikkhu")
	# 12. Samanera (lesson 12): anjali, pale saffron robe
	_place_npc("npc", "npc_anjali", Color(0.97, 0.76, 0.32), Vector2(720, -520), "Sāmaṇera - Bài 12 — Tính Từ", 12, false, "samanera")
	# 13. Upasaka (lesson 13): standing, white lay attire
	_place_npc("npc", "npc", Color(0.90, 0.88, 0.82), Vector2(340, -520), "Upāsaka - Bài 13 — Hô Cách", 13, true, "upasaka")
	# 14. Bhikkhuni (lesson 14): seated meditation, reddish brown robe
	_place_npc("npc", "npc_sit", Color(0.58, 0.24, 0.16), Vector2(60, -520), "Bhikkhunī - Bài 14 — Sử Dụng & Xuất Xứ Cách", 14, false, "bhikkhuni")
	# 15. Acariya elder (lesson 15): bowl, deep saffron robe
	_place_npc("npc", "npc_bowl", Color(0.62, 0.24, 0.07), Vector2(-380, -520), "Ācariya - Bài 15 — Quá Khứ Phân Từ", 15, false, "acariya_elder")
	# Station 1: Acariya elder (cloze station): bowl, deep saffron robe
	_place_npc("cloze", "npc_bowl", Color(0.70, 0.28, 0.08), Vector2(-220, -320), "Ācariya - Điền khuyết", 0, false, "acariya_elder")
	# Station 2: Bhikkhuni (word order station): seated meditation, reddish brown robe
	_place_npc("word_order", "npc_sit", Color(0.55, 0.20, 0.15), Vector2(520, 80), "Bhikkhunī - Sắp xếp câu", 0, false, "bhikkhuni")
	# Station 3: Samanera (form choice station): anjali, pale saffron robe
	_place_npc("form_choice", "npc_anjali", Color(0.98, 0.75, 0.30), Vector2(-960, -40), "Sāmaṇera - Biến tố", 0, false, "samanera")

	# Landmarks arranged by function: teaching quarter west, market east, forest south
	# The shrine (Cetiya) where merit is offered
	_place("shrine", Vector2(-960, -520), "Cetiya")
	# The lecture hall for inflection table study
	_place("table", Vector2(-960, 220), "Giảng đường - Bảng chia")
	# The library for vocabulary recall
	_place("vocab_recall", Vector2(-200, 50), "Thư viện - Từ vựng")
	# The market for vocabulary matching
	_place("vocab_match", Vector2(780, -200), "Chợ - Nối cặp")
	# The gate into the city at the east wall gap
	_place("gate", Vector2(1240, 0), "Cổng Savatthi")
	# The quiet grove in the forest for memory training
	_place("memory", Vector2(0, 520), "Rừng tịnh - Trí nhớ")


# --------------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_punna_label = Label.new()
	_punna_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_punna_label.offset_left = 24.0
	_punna_label.offset_top = 18.0
	_punna_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_punna_label)

	_prompt = Label.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.offset_left = -300.0
	_prompt.offset_right = 300.0
	_prompt.offset_top = -54.0
	_prompt.offset_bottom = -24.0
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.add_theme_font_size_override("font_size", 19)
	layer.add_child(_prompt)

	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_toast.size = Vector2(700, 32)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.offset_left = -350.0
	_toast.offset_right = 350.0
	_toast.offset_top = -92.0
	_toast.offset_bottom = -60.0
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 19)
	layer.add_child(_toast)

	get_tree().root.size_changed.connect(_update_hud_layout)
	_update_hud_layout()

	GameState.punna_changed.connect(func(_t, _d, _s): _refresh())
	_refresh()


func _update_hud_layout() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var vw := get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
	var prompt_half := minf(300.0, maxf(120.0, (vw - 32.0) * 0.5))
	var touch: Node = get_node_or_null("/root/TouchControls")
	var pad_h: float = 220.0
	if touch != null and touch.has_method("get_pad_width"):
		pad_h = touch.get_pad_width(vw)
	elif touch != null and "PAD_SIZE" in touch:
		pad_h = touch.PAD_SIZE.y

	var overlap_x: bool = ((vw * 0.5) - prompt_half) < (20.0 + pad_h)

	if _prompt != null:
		_prompt.offset_left = -prompt_half
		_prompt.offset_right = prompt_half
		if overlap_x:
			_prompt.offset_bottom = -pad_h - 28.0
			_prompt.offset_top = -pad_h - 58.0
		else:
			_prompt.offset_bottom = -24.0
			_prompt.offset_top = -54.0

	var toast_half := minf(350.0, maxf(140.0, (vw - 32.0) * 0.5))
	if _toast != null:
		_toast.offset_left = -toast_half
		_toast.offset_right = toast_half
		_toast.size.x = toast_half * 2.0
		if overlap_x:
			_toast.offset_bottom = -pad_h - 66.0
			_toast.offset_top = -pad_h - 98.0
		else:
			_toast.offset_bottom = -60.0
			_toast.offset_top = -92.0



func _refresh() -> void:
	_punna_label.text = "%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()]


func _toast_msg(msg: String) -> void:
	if _toast != null:
		_toast.text = msg
	_toast_timer = 3.0


# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.text = ""

	var list: Array = _player.nearby()
	_focus = list[0] if list.size() > 0 else null
	if _focus == null:
		_prompt.text = ""
	else:
		_prompt.text = "[E] %s" % String(_focus.get_meta("caption", ""))

	if _focus != null and Input.is_action_just_pressed("interact"):
		_activate(_focus)


func _activate(area: Node) -> String:
	match String(area.get_meta("kind", "")):
		"npc":
			if _talk(area):
				return DrillScene
			return ""
		"cloze":
			return DrillScene if _cloze() else ""
		"word_order":
			_word_order()
			return WordOrderScene
		"form_choice":
			_form_choice()
			return FormChoiceScene
		"shrine":
			_shrine()
			return ""
		"gate":
			_gate()
			return ""
		"memory":
			_memory()
			return MemoryScene
		"vocab_recall":
			_go(VocabRecallScene)
			return VocabRecallScene
		"vocab_match":
			_go(VocabMatchScene)
			return VocabMatchScene
		"table":
			_go(TableScene)
			return TableScene
	return ""


## Talking to a lesson NPC opens a study session for that lesson.
func _talk(area: Node) -> bool:
	var lesson := int(area.get_meta("lesson", 1))
	if not GameState.is_lesson_unlocked(lesson):
		_toast_msg("Bài %d chưa sẵn sàng." % lesson)
		return false
	GameState.pending_kind_filter = ""
	GameState.pending_lesson = lesson
	GameState.player_position = _player.position
	GameState.save_progress()
	if transition_scenes and get_tree() != null:
		get_tree().change_scene_to_file(DrillScene)
	return true


## Picks the study lesson for the cloze station.
## Unset pending_lesson picks the lowest incomplete ready lesson with cloze;
## if all completed, the lowest ready lesson with cloze.
func _pick_cloze_lesson() -> int:
	if GameState.pending_lesson >= 0:
		return GameState.pending_lesson
	var fallback_cloze := -1
	for n in ContentDB.ready_numbers:
		if n < 1:
			continue
		if _has_cloze_exercises(n):
			if fallback_cloze < 0:
				fallback_cloze = n
			if not GameState.is_lesson_complete(n):
				return n
	if fallback_cloze >= 0:
		return fallback_cloze
	return GameState.fallback_lesson()


## Opens the cloze station with kind filter restriction set.
func _cloze() -> bool:
	var lesson := _pick_cloze_lesson()
	if not _has_cloze_exercises(lesson):
		_toast_msg("Trạm điền từ chưa có bài tập cho Bài %d." % lesson)
		return false
	GameState.pending_kind_filter = "cloze"
	GameState.pending_lesson = lesson
	GameState.player_position = _player.position
	GameState.save_progress()
	if transition_scenes and get_tree() != null:
		get_tree().change_scene_to_file(DrillScene)
	return true


## Checks whether a lesson has any gradable cloze exercises.
func _has_cloze_exercises(lesson_num: int) -> bool:
	for e in ContentDB.get_exercise_pool(lesson_num):
		if String(e.get("kind", "")) == "cloze" and String(e.get("key_status", "pending")) in ["authored", "book"]:
			return true
	return false


## Opens the word order drill station.
func _word_order() -> void:
	_go(WordOrderScene)


## Opens the form choice drill station.
func _form_choice() -> void:
	_go(FormChoiceScene)


## Offering at the shrine turns merit into progress.
func _shrine() -> void:
	if GameState.punna_total() <= 0:
		_toast_msg("Chưa có phước để dâng.")
		return
	var given: int = GameState.punna_total()
	GameState.spend_punna(given)
	GameState.award_punna(given / 2, "dana")
	GameState.save_progress()
	_toast_msg("Đã dâng %d phước lên Cetiya." % given)
	_refresh()


## The gate needs both study progress and merit.
func _gate() -> void:
	if _gate_unlocked:
		_toast_msg("Cổng đã mở.")
		return
	if not GameState.is_lesson_complete(1):
		_toast_msg("Cần hoàn thành Bài 1 trước.")
		return
	if GameState.punna_total() < GATE_COST:
		_toast_msg(Strings.tf(Strings.SHRINE_LOCKED, [GATE_COST]))
		return
	if GameState.spend_punna(GATE_COST):
		_gate_unlocked = true
		GameState.current_region = "savatthi_city"
		GameState.save_progress()
		_toast_msg("Cổng Savatthi đã mở!")
		_refresh()


## Memory practice: retype a Pali phrase after it is progressively hidden.
func _memory() -> void:
	_go(MemoryScene)


## Open a study scene, resetting filters and remembering player position.
func _go(scene_path: String) -> void:
	GameState.pending_kind_filter = ""
	GameState.pending_lesson = GameState.UNSET_LESSON
	GameState.player_position = _player.position
	GameState.save_progress()
	if transition_scenes and get_tree() != null:
		get_tree().change_scene_to_file(scene_path)


func _restore_position() -> void:
	if GameState.player_position != Vector2.ZERO:
		_player.position = GameState.player_position
	_player.position = _player.position.clamp(-PLAY_HALF_EXTENTS, PLAY_HALF_EXTENTS)
