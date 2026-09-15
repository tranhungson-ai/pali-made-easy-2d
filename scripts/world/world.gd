extends Node2D

## The Savatthi region: a small top-down open area built in code.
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
const PlaceArt := preload("res://scripts/world/place_art.gd")

const GROUND := Color(0.16, 0.20, 0.14)
const WALL := Color(0.28, 0.24, 0.18)

## cost in merit to open the city gate
const GATE_COST := 40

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
	_build_walls()
	_build_player()
	_build_places()
	_build_hud()
	_restore_position()
	print("[world] build done")


# ------------------------------------------------------------------ terrain

func _build_ground() -> void:
	var ground := ColorRect.new()
	ground.color = GROUND
	ground.position = Vector2(-1400, -1000)
	ground.size = Vector2(2800, 2000)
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
		var art := PlaceArt.new()
		art.kind = art_kind
		art.size_hint = size
		body.add_child(art)
	else:
		var vis := ColorRect.new()
		vis.color = WALL
		vis.position = -size * 0.5
		vis.size = size
		body.add_child(vis)
	add_child(body)


func _build_walls() -> void:
	# A simple enclosure with a gap on the east side, where the city gate sits.
	# Laid as brick rather than a flat colour bar.
	_wall(Vector2(0, -420), Vector2(1600, 40), "wall")
	_wall(Vector2(0, 420), Vector2(1600, 40), "wall")
	_wall(Vector2(-800, 0), Vector2(40, 880), "wall")
	_wall(Vector2(800, -220), Vector2(40, 440), "wall")
	_wall(Vector2(800, 220), Vector2(40, 440), "wall")
	# scenery: two huts and a stand of trees
	_wall(Vector2(-420, -180), Vector2(120, 120), "hut")
	_wall(Vector2(-300, 200), Vector2(90, 90), "hut")
	_wall(Vector2(240, -240), Vector2(100, 80), "grove")


# ------------------------------------------------------------------- actor

func _build_player() -> void:
	_player = CharacterBody2D.new()
	_player.set_script(PlayerScript)
	_player.position = Vector2(-560, 300)
	add_child(_player)


# ------------------------------------------------------------------ places

## An interactable marker with a floating label.
func _place(kind: String, pos: Vector2, caption: String, lesson: int = 0) -> Area2D:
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

	# The place itself, drawn to match its name: a hall has a roof and a
	# board, the library has columns and shelves, the forest has trees.
	var art := PlaceArt.new()
	art.kind = kind
	area.add_child(art)

	var label := Label.new()
	label.text = caption
	label.position = Vector2(-80, PlaceArt.LABEL_TOP)
	label.size = Vector2(160, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	area.add_child(label)

	add_child(area)
	return area




func _build_places() -> void:
	# An acariya (teacher) at the school, who drills the current lesson.
	_place("npc", Vector2(-380, 120), "Acariya - Bài 1", 1)
	_place("npc", Vector2(-120, -300), "Bhikkhu - Bài 2", 2)
	_place("npc", Vector2(180, 240), "Upasaka - Bài 3", 3)
	# The shrine where merit is offered.
	_place("shrine", Vector2(-620, -280), "Cetiya")
	# The gate into the city, opened with merit.
	_place("gate", Vector2(740, 0), "Cổng Savatthi")
	# A quiet grove for memory practice.
	_place("memory", Vector2(-60, 330), "Rừng tịnh - Trí nhớ")
	# One place per remaining drill type, so all five are reachable on foot.
	_place("vocab_recall", Vector2(60, -160), "Thư viện - Từ vựng")
	_place("vocab_match", Vector2(360, 300), "Chợ - Nối cặp")
	_place("table", Vector2(-700, 300), "Giảng đường - Bảng chia")


# --------------------------------------------------------------------- HUD

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_punna_label = Label.new()
	_punna_label.position = Vector2(24, 18)
	_punna_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_punna_label)

	_prompt = Label.new()
	_prompt.position = Vector2(24, 640)
	_prompt.size = Vector2(900, 30)
	_prompt.add_theme_font_size_override("font_size", 19)
	layer.add_child(_prompt)

	_toast = Label.new()
	_toast.position = Vector2(24, 600)
	_toast.size = Vector2(1100, 30)
	_toast.add_theme_font_size_override("font_size", 19)
	_toast.modulate = Color(0.6, 1.0, 0.7)
	layer.add_child(_toast)

	GameState.punna_changed.connect(func(_t, _d, _s): _refresh())
	_refresh()


func _refresh() -> void:
	_punna_label.text = "%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()]


func _toast_msg(msg: String) -> void:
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


func _activate(area: Node) -> void:
	match String(area.get_meta("kind", "")):
		"npc": _talk(area)
		"shrine": _shrine()
		"gate": _gate()
		"memory": _memory()
		"vocab_recall": _go(VocabRecallScene)
		"vocab_match": _go(VocabMatchScene)
		"table": _go(TableScene)


## Talking to a person opens a study session for their lesson.
func _talk(area: Node) -> void:
	var lesson := int(area.get_meta("lesson", 1))
	if not GameState.is_lesson_unlocked(lesson):
		_toast_msg("Bài %d chưa mở. Hoàn thành bài trước đã." % lesson)
		return
	GameState.pending_lesson = lesson
	GameState.player_position = _player.position
	GameState.save_progress()
	get_tree().change_scene_to_file(DrillScene)


## Offering at the shrine turns merit into progress.
func _shrine() -> void:
	if GameState.punna_total() <= 0:
		_toast_msg("Chưa có phước để dâng.")
		return
	var given: int = GameState.punna_total()
	# Offering at a cetiya is dana (giving): the merit is spent, and the ledger of
	# merit MADE is untouched, which is what the journal reports.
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


## Open a study scene, remembering where the player was standing so they come
## back to the same spot. pending_lesson is cleared so the drill uses the lesson
## the player has actually reached.
func _go(scene_path: String) -> void:
	GameState.pending_lesson = 0
	GameState.player_position = _player.position
	GameState.save_progress()
	get_tree().change_scene_to_file(scene_path)


func _restore_position() -> void:
	if GameState.player_position != Vector2.ZERO:
		_player.position = GameState.player_position
	_player.position = _player.position.clamp(Vector2(-760, -380), Vector2(760, 380))
