extends Node2D

## Scenery for one place in the world, drawn to match what the place is.
##
## A lecture hall gets a roof and a chalked board, the library gets columns and
## shelves, the stupa gets a stepped base, drum, anda, harmika, spire and finial,
## the forest gets distinct tree forms, the market gets a striped awning, the gate
## gets posts and a lintel, NPCs get adult human figures with distinct robes and postures,
## and the scenery obstacles become huts and groves.
##
## Drawn with primitives: vector shapes are what is available without external assets.
##
## Instantiated by world.gd as `PlaceArt.new()`, with `kind` set. Coordinates are
## local, with y increasing downward, so each structure is drawn upward from y = 0
## as if standing on the ground.

var kind: String = "npc"

## Tint color for monastic robes or attire.
var tint: Color = Color(0.85, 0.46, 0.12)

## Whether this figure is a lay follower (wears full tunic/clothes instead of bare-shoulder robe).
var is_lay: bool = false

## Explicit character identifier if set, or empty to auto-detect from posture, tint, and is_lay.
var character_id: String = ""

## Tree form selector for tree/forest scenery: "timber", "palm", "shrub", "bamboo".
var tree_form: String = "timber"

## Head radius for human figures (~14 px diameter).
const HEAD_RADIUS := 7.0

## Feature ink color for facial expressions.
const FEATURE_INK := Color(0.20, 0.16, 0.08)

## Distinct tree forms supported by PlaceArt.
const TREE_FORMS := ["timber", "palm", "shrub", "bamboo"]

## Distinct NPC posture kinds supported by PlaceArt.
const NPC_POSTURES := ["npc", "npc_anjali", "npc_bowl", "npc_sit"]

## Stupa dimensions at human scale (~190 px tall, ~120 px base).
const STUPA_HEIGHT := 190.0
const STUPA_BASE_WIDTH := 120.0

## For box-shaped scenery (huts, groves) the drawing fills this box, which is the
## same rectangle the world uses for collision.
var size_hint := Vector2(240.0, 190.0)

# --- palette ----------------------------------------------------------------
const WOOD := Color(0.46, 0.32, 0.20)
const WOOD_DARK := Color(0.30, 0.21, 0.13)
const ROOF := Color(0.56, 0.27, 0.22)
const SLATE := Color(0.30, 0.38, 0.52)
const WALL := Color(0.86, 0.81, 0.69)
const GOLD := Color(0.95, 0.84, 0.36)
const GOLD_DARK := Color(0.72, 0.60, 0.20)
const LEAF := Color(0.30, 0.54, 0.30)
const LEAF_DARK := Color(0.20, 0.41, 0.22)
const BAMBOO_GREEN := Color(0.38, 0.62, 0.28)
const BAMBOO_DARK := Color(0.24, 0.44, 0.18)
const CLOTH := Color(0.86, 0.42, 0.36)
const BOARD := Color(0.15, 0.23, 0.19)
const CHALK := Color(0.78, 0.88, 0.78)
const SHADOW := Color(0.0, 0.0, 0.0, 0.20)

# Monastic & human figure palette
const SKIN := Color(0.86, 0.70, 0.54)
const SKIN_SHADOW := Color(0.74, 0.58, 0.44)
const HAIR_DARK := Color(0.18, 0.16, 0.14)
const BOWL_COLOR := Color(0.20, 0.18, 0.16)
const BOWL_RIM_COLOR := Color(0.38, 0.34, 0.30)

# Stone & architectural palette
const STONE := Color(0.76, 0.72, 0.66)
const STONE_DARK := Color(0.56, 0.52, 0.46)
const STONE_LIGHT := Color(0.88, 0.84, 0.78)
const POT_TERRACOTTA := Color(0.72, 0.40, 0.22)
const BROOM_STRAW := Color(0.85, 0.75, 0.45)

## How far above the anchor the label should sit, so it clears the 80 px figure.
const LABEL_TOP := -92.0


## Identifies the active posture category for NPC figures.
func get_npc_posture() -> String:
	match kind:
		"npc_anjali": return "anjali"
		"npc_bowl": return "bowl"
		"npc_sit": return "sit"
		_: return "stand"


## Identifies the specific character among the six NPCs.
func get_character_id() -> String:
	if not character_id.is_empty():
		return character_id
	if is_lay or kind == "upasaka" or kind == "lay" or (tint.r > 0.9 and tint.g > 0.9 and tint.b > 0.9):
		return "upasaka"
	if kind == "npc_sit":
		return "bhikkhuni"
	if kind == "npc_anjali":
		return "samanera" if tint.g > 0.65 else "acariya"
	if kind == "npc_bowl":
		return "acariya_elder" if tint.r < 0.75 else "bhikkhu"
	return "npc"


var _measuring: bool = false
var _bounds: Rect2 = Rect2()

func _include_point(p: Vector2) -> void:
	if _bounds == Rect2():
		_bounds = Rect2(p, Vector2.ZERO)
	else:
		_bounds = _bounds.expand(p)

func _include_rect(r: Rect2) -> void:
	_include_point(r.position)
	_include_point(r.position + r.size)

func _draw_r(r: Rect2, c: Color, filled: bool = true, width: float = -1.0) -> void:
	_include_rect(r)
	if not _measuring:
		draw_rect(r, c, filled, width)

func _draw_poly(pts: PackedVector2Array, c: Color) -> void:
	for p in pts:
		_include_point(p)
	if not _measuring:
		draw_colored_polygon(pts, c)

func _draw_polyl(pts: PackedVector2Array, c: Color, width: float = -1.0) -> void:
	for p in pts:
		_include_point(p)
	if not _measuring:
		draw_polyline(pts, c, width)

func _draw_seg(from: Vector2, to: Vector2, c: Color, width: float = 1.0, antialiased: bool = false) -> void:
	_include_point(from)
	_include_point(to)
	if not _measuring:
		draw_line(from, to, c, width, antialiased)

func _draw_circ(center: Vector2, radius: float, c: Color) -> void:
	_include_rect(Rect2(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0))
	if not _measuring:
		draw_circle(center, radius, c)


## Measures the true drawn bounding box of this scenery piece.
func get_rect() -> Rect2:
	_measuring = true
	_bounds = Rect2()
	match kind:
		"shrine": _stupa()
		"gate": _gate()
		"memory": _forest()
		"hut": _hut()
		"grove": _grove()
		"vocab_recall": _library()
		"vocab_match": _market()
		"table": _hall()
		"timber", "palm", "shrub", "bamboo": _tree(Vector2.ZERO, 3.1, kind)
		"npc", "npc_anjali", "npc_bowl", "npc_sit": _person()
		_: _person()
	_measuring = false
	return _bounds


func _draw() -> void:
	# Box scenery fills its rectangle and needs no ground shadow.
	if not ["hut", "grove", "shrine", "vocab_recall", "vocab_match", "table", "gate"].has(kind):
		_shadow()
	match kind:
		"shrine": _stupa()
		"gate": _gate()
		"memory": _forest()
		"hut": _hut()
		"grove": _grove()
		"vocab_recall": _library()
		"vocab_match": _market()
		"table": _hall()
		"timber", "palm", "shrub", "bamboo": _tree(Vector2.ZERO, 3.1, kind)
		"npc", "npc_anjali", "npc_bowl", "npc_sit": _person()
		_: _person()


## Ground shadow under structures and figures.
func _shadow() -> void:
	var rx := 16.0
	var ry := 5.0
	if kind == "shrine":
		rx = 72.0
		ry = 12.0
	elif kind == "npc_sit":
		rx = 22.0
		ry = 7.0
	elif kind.begins_with("npc"):
		rx = 14.0
		ry = 4.5

	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, SHADOW)


# ------------------------------------------------------------- NPC Human Figure
## Draws an adult human figure (height ~80 px) with posture determined by `kind`
## and robe/outfit color specified by `tint`.
## Postures:
##   - "npc": standing, arms at sides
##   - "npc_anjali": standing, palms together in respectful greeting
##   - "npc_bowl": standing, holding alms bowl
##   - "npc_sit": seated cross-legged in meditation
func _person() -> void:
	if kind == "npc_sit":
		_person_sit()
	else:
		_person_stand()


## Seated figure in meditation posture (Dhyāna Mudrā).
func _person_sit() -> void:
	var robe_color := tint
	var robe_shadow := tint.darkened(0.24)
	var robe_line := tint.darkened(0.40)
	var is_lay_person := is_lay or kind == "upasaka" or kind == "lay"

	var shoulder_y := -46.0
	var waist_y := -16.0
	var head_pos := Vector2(0.0, -58.0)

	# 1. Folded legs and lap (cross-legged meditation posture).
	# Outer lap contour showing distinct folded knees and draped antaravāsaka.
	var lap_poly := PackedVector2Array([
		Vector2(-7.5, waist_y),
		Vector2(-12.5, -12.5),
		Vector2(-18.5, -7.0),
		Vector2(-17.5, -2.0),
		Vector2(-14.5, 0.0),
		Vector2(14.5, 0.0),
		Vector2(17.5, -2.0),
		Vector2(18.5, -7.0),
		Vector2(12.5, -12.5),
		Vector2(7.0, waist_y),
	])
	draw_colored_polygon(lap_poly, robe_color)

	# Folds defining the left thigh contour from hip to left knee.
	draw_line(Vector2(-7.0, waist_y + 1.0), Vector2(-12.5, -11.5), robe_shadow, 1.8, true)
	draw_line(Vector2(-12.5, -11.5), Vector2(-16.5, -6.5), robe_shadow, 1.8, true)
	draw_line(Vector2(-16.5, -6.5), Vector2(-6.0, -2.5), robe_shadow, 1.6, true)

	# Folds defining the right thigh contour from hip to right knee.
	draw_line(Vector2(6.5, waist_y + 1.0), Vector2(12.5, -11.5), robe_shadow, 1.8, true)
	draw_line(Vector2(12.5, -11.5), Vector2(16.5, -6.5), robe_shadow, 1.8, true)
	draw_line(Vector2(16.5, -6.5), Vector2(6.0, -2.5), robe_shadow, 1.6, true)

	# Fabric drapes across the lap.
	draw_line(Vector2(-8.0, -11.0), Vector2(8.0, -11.0), robe_shadow, 1.5, true)
	draw_line(Vector2(-10.0, -6.0), Vector2(10.0, -6.0), robe_line, 1.6, true)
	draw_line(Vector2(-14.5, 0.0), Vector2(14.5, 0.0), robe_line, 1.8, true)

	# Bare foot resting on the calf (padmāsana / cross-legged indication).
	var foot_poly := PackedVector2Array([
		Vector2(-4.0, -2.2),
		Vector2(1.8, -2.2),
		Vector2(1.2, -4.8),
		Vector2(-3.2, -4.8),
	])
	draw_colored_polygon(foot_poly, SKIN)
	draw_line(Vector2(-3.2, -2.2), Vector2(1.2, -2.2), SKIN_SHADOW, 1.2, true)
	draw_circle(Vector2(-3.5, -3.2), 1.0, SKIN)

	# 2. Neck connecting chin (-52.5) down to shoulders (-46) with no gap.
	var neck_poly := PackedVector2Array([
		Vector2(-2.4, -53.5),
		Vector2(2.4, -53.5),
		Vector2(2.6, shoulder_y + 1.5),
		Vector2(-2.6, shoulder_y + 1.5),
	])
	draw_colored_polygon(neck_poly, SKIN)
	draw_line(Vector2(-2.2, -52.2), Vector2(2.2, -52.2), SKIN_SHADOW, 1.4, true)

	# 3. Torso & upper robe (uttarāsaṅga).
	if not is_lay_person:
		# Bare right chest and shoulder for monastic.
		var bare_chest := PackedVector2Array([
			Vector2(0.0, shoulder_y),
			Vector2(7.5, shoulder_y),
			Vector2(6.5, waist_y),
			Vector2(1.5, waist_y),
		])
		draw_colored_polygon(bare_chest, SKIN)

		# Upper robe over left shoulder and crossing chest.
		var upper_robe := PackedVector2Array([
			Vector2(-9.0, shoulder_y - 1.5),
			Vector2(1.5, shoulder_y - 1.0),
			Vector2(6.5, waist_y),
			Vector2(-7.5, waist_y),
		])
		draw_colored_polygon(upper_robe, robe_color)
		draw_line(Vector2(-8.5, shoulder_y + 2.0), Vector2(4.0, waist_y - 3.0), robe_shadow, 1.8, true)
		draw_line(Vector2(-6.0, shoulder_y + 7.0), Vector2(1.5, waist_y - 1.5), robe_shadow, 1.6, true)
		draw_line(Vector2(-2.6, shoulder_y - 1.5), Vector2(-0.5, shoulder_y + 1.0), robe_shadow, 1.6, true)
	else:
		# Lay follower: full tunic.
		var tunic := PackedVector2Array([
			Vector2(-8.5, shoulder_y),
			Vector2(8.5, shoulder_y),
			Vector2(6.5, waist_y),
			Vector2(-6.5, waist_y),
		])
		draw_colored_polygon(tunic, robe_color)
		draw_line(Vector2(-3.5, shoulder_y), Vector2(-2.0, waist_y), robe_shadow, 1.6, true)
		draw_line(Vector2(3.5, shoulder_y), Vector2(2.0, waist_y), robe_shadow, 1.6, true)

	# 4. Arms in Dhyāna Mudrā (meditation posture).
	# Left arm: robed upper arm angled outward to elbow, forearm resting to lap.
	draw_line(Vector2(-8.0, shoulder_y + 2.0), Vector2(-10.5, -30.0), robe_color, 3.2, true)
	draw_line(Vector2(-10.5, -30.0), Vector2(-3.5, waist_y - 0.5), robe_color, 2.8, true)

	# Right arm: bare skin for monastic, robed for lay. Cased so it separates from
	# the bare chest beneath it.
	var r_arm_col := robe_color if is_lay_person else SKIN
	var s_casing := robe_shadow if is_lay_person else SKIN_SHADOW
	var s_core := robe_line if is_lay_person else SKIN
	draw_circle(Vector2(7.5, shoulder_y + 2.0), 2.6, s_casing)
	draw_circle(Vector2(7.5, shoulder_y + 2.0), 2.2, r_arm_col)
	draw_line(Vector2(7.5, shoulder_y + 2.0), Vector2(10.0, -30.0), s_casing, 4.0, true)
	draw_line(Vector2(7.5, shoulder_y + 2.0), Vector2(10.0, -30.0), s_core, 2.0, true)
	draw_circle(Vector2(10.0, -30.0), 2.4, s_casing)
	draw_circle(Vector2(10.0, -30.0), 2.0, s_core)
	draw_line(Vector2(10.0, -30.0), Vector2(3.0, waist_y - 0.5), s_casing, 3.8, true)
	draw_line(Vector2(10.0, -30.0), Vector2(3.0, waist_y - 0.5), s_core, 2.0, true)

	# Hands folded in lap in Dhyāna Mudrā (palms upward, thumbs lightly touching).
	draw_circle(Vector2(-1.5, waist_y + 0.5), 2.5, SKIN)
	draw_circle(Vector2(1.5, waist_y), 2.5, SKIN)
	draw_line(Vector2(-2.5, waist_y), Vector2(2.5, waist_y), SKIN_SHADOW, 1.4, true)

	# 5. Head (~14 px diameter, center at -58).
	draw_circle(head_pos, HEAD_RADIUS, SKIN)
	if is_lay_person:
		# Short hair for lay follower.
		draw_circle(head_pos + Vector2(0.0, -2.4), 6.0, HAIR_DARK)
		draw_circle(head_pos + Vector2(0.0, 0.6), 5.6, SKIN)
	_draw_npc_face(head_pos, get_character_id())


## Standing figure (height ~80 px) with posture variants.
func _person_stand() -> void:
	var robe_color := tint
	var robe_shadow := tint.darkened(0.24)
	var robe_line := tint.darkened(0.40)
	var is_lay_person := is_lay or kind == "upasaka" or kind == "lay"

	var shoulder_y := -62.0
	var hip_y := -34.0
	var knee_y := -17.0
	var head_pos := Vector2(0.0, -73.0)

	# 1. Legs: showing skin below robe hem (~y = -22).
	# Left leg.
	draw_line(Vector2(-3.5, hip_y), Vector2(-3.5, knee_y), SKIN_SHADOW, 2.8, true)
	draw_line(Vector2(-3.5, knee_y), Vector2(-4.0, 0.0), SKIN, 3.0, true)
	draw_line(Vector2(-4.0, 0.0), Vector2(-6.0, 0.0), SKIN, 2.6, true)
	# Right leg.
	draw_line(Vector2(3.5, hip_y), Vector2(3.5, knee_y), SKIN_SHADOW, 2.8, true)
	draw_line(Vector2(3.5, knee_y), Vector2(4.0, 0.0), SKIN, 3.0, true)
	draw_line(Vector2(4.0, 0.0), Vector2(6.0, 0.0), SKIN, 2.6, true)

	# 2. Lower robe (antaravāsaka): wrapping from hips (-34) to above knees (-21).
	var lower_robe := PackedVector2Array([
		Vector2(-6.5, hip_y),
		Vector2(6.5, hip_y),
		Vector2(7.5, -21.0),
		Vector2(-7.5, -21.0),
	])
	draw_colored_polygon(lower_robe, robe_color)
	draw_line(Vector2(-2.5, hip_y + 1.0), Vector2(-3.0, -22.0), robe_shadow, 1.6, true)
	draw_line(Vector2(2.5, hip_y + 1.0), Vector2(2.5, -22.0), robe_shadow, 1.6, true)
	draw_line(Vector2(-7.5, -21.0), Vector2(7.5, -21.0), robe_line, 1.8, true)

	# 3. Neck segment bridging chin (-67) to shoulders (-62) with no gap.
	var neck_poly := PackedVector2Array([
		Vector2(-2.6, -67.5),
		Vector2(2.6, -67.5),
		Vector2(2.8, shoulder_y + 1.5),
		Vector2(-2.8, shoulder_y + 1.5),
	])
	draw_colored_polygon(neck_poly, SKIN)
	draw_line(Vector2(-2.4, -66.5), Vector2(2.4, -66.5), SKIN_SHADOW, 1.4, true)

	# 4. Torso & upper robe (uttarāsaṅga).
	if not is_lay_person:
		# Bare right chest and shoulder for monastic.
		var chest_bare := PackedVector2Array([
			Vector2(0.0, shoulder_y),
			Vector2(6.5, shoulder_y),
			Vector2(6.0, hip_y),
			Vector2(1.0, hip_y),
		])
		draw_colored_polygon(chest_bare, SKIN)

		# Upper robe over left shoulder and crossing chest.
		var upper_robe := PackedVector2Array([
			Vector2(-9.0, shoulder_y - 1.5),
			Vector2(1.5, shoulder_y - 1.0),
			Vector2(6.5, hip_y),
			Vector2(-7.0, hip_y),
		])
		draw_colored_polygon(upper_robe, robe_color)
		draw_line(Vector2(-8.0, shoulder_y + 2.0), Vector2(4.0, hip_y - 4.0), robe_shadow, 1.8, true)
		draw_line(Vector2(-5.0, shoulder_y + 7.0), Vector2(1.5, hip_y - 2.0), robe_shadow, 1.8, true)
		draw_line(Vector2(-2.6, shoulder_y - 1.5), Vector2(-0.5, shoulder_y + 1.0), robe_shadow, 1.6, true)
	else:
		# Lay follower: full shirt/tunic.
		var tunic := PackedVector2Array([
			Vector2(-8.0, shoulder_y),
			Vector2(8.0, shoulder_y),
			Vector2(6.5, hip_y),
			Vector2(-6.5, hip_y),
		])
		draw_colored_polygon(tunic, robe_color)
		draw_line(Vector2(-3.0, shoulder_y), Vector2(-2.0, hip_y), robe_shadow, 1.6, true)
		draw_line(Vector2(3.0, shoulder_y), Vector2(2.0, hip_y), robe_shadow, 1.6, true)

	# 5. Arms according to posture.
	match kind:
		"npc_anjali":
			# Palms pressed together in front of the chest.
			# Left arm (robed) angles inward, clear of the robe edge, so it needs no casing.
			draw_line(Vector2(-7.5, shoulder_y + 2.0), Vector2(-2.5, -50.0), robe_color, 3.2, true)
			# Right arm: for a monastic this is SKIN over the SKIN chest, so it needs
			# a casing to separate.
			var a_r_from := Vector2(7.0, shoulder_y + 2.0)
			var a_r_to := Vector2(2.5, -50.0)
			var r_arm_col := robe_color if is_lay_person else SKIN
			var a_casing := robe_shadow if is_lay_person else SKIN_SHADOW
			var a_core := robe_line if is_lay_person else SKIN
			draw_line(a_r_from, a_r_to, a_casing, 4.0, true)
			draw_line(a_r_from, a_r_to, a_core, 2.0, true)
			# Hands joined in Añjali Mudrā.
			draw_circle(Vector2(0.0, -51.0), 3.0, SKIN)
			draw_line(Vector2(0.0, -54.0), Vector2(0.0, -48.0), SKIN_SHADOW, 1.6, true)

		"npc_bowl":
			# Both hands holding an alms bowl in front of stomach.
			var bowl_center := Vector2(0.0, -42.0)
			# Arms reaching to bowl, cased so they read against the robe behind them.
			var b_l_from := Vector2(-7.5, shoulder_y + 2.0)
			var b_l_to := bowl_center + Vector2(-4.0, 2.0)
			draw_line(b_l_from, b_l_to, robe_shadow, 4.4, true)
			draw_line(b_l_from, b_l_to, robe_line, 2.0, true)

			var b_r_from := Vector2(7.0, shoulder_y + 2.0)
			var b_r_to := bowl_center + Vector2(4.0, 2.0)
			var r_col := robe_color if is_lay_person else SKIN
			var r_col_casing := robe_shadow if is_lay_person else SKIN_SHADOW
			var r_col_core := robe_line if is_lay_person else SKIN
			draw_line(b_r_from, b_r_to, r_col_casing, 4.0, true)
			draw_line(b_r_from, b_r_to, r_col_core, 2.0, true)
			# Hands.
			draw_circle(bowl_center + Vector2(-3.5, 2.0), 2.2, SKIN)
			draw_circle(bowl_center + Vector2(3.5, 2.0), 2.2, SKIN)
			# Alms bowl (patta).
			var bowl_poly := PackedVector2Array()
			for i in 12:
				var a := PI * float(i) / 11.0
				bowl_poly.append(bowl_center + Vector2(cos(a) * 5.8, sin(a) * 5.2))
			draw_colored_polygon(bowl_poly, BOWL_COLOR)
			draw_line(bowl_center + Vector2(-5.8, 0.0), bowl_center + Vector2(5.8, 0.0), BOWL_RIM_COLOR, 1.8, true)

		_: # "npc" or default: standing, arms at sides
			# Arms are stroked with a darker casing under a lighter core. A flat
			# robe_color (or SKIN-on-SKIN) stroke is invisible here: the arm lies
			# entirely inside the upper/lower robe polygons painted just above, so
			# same-colour-on-same-colour disappears. Same tint.darkened() convention
			# the robe folds already use.
			var l_arm_from := Vector2(-7.5, shoulder_y + 2.0)
			var l_arm_to := Vector2(-8.5, -42.0)
			draw_line(l_arm_from, l_arm_to, robe_shadow, 4.4, true)
			draw_line(l_arm_from, l_arm_to, robe_line, 2.0, true)
			draw_circle(l_arm_to, 2.2, SKIN)

			# Right arm hanging (bare for monastic).
			var r_arm_from := Vector2(7.0, shoulder_y + 2.0)
			var r_arm_to := Vector2(8.0, -42.0)
			var r_arm_color := robe_color if is_lay_person else SKIN
			var r_arm_casing := robe_shadow if is_lay_person else SKIN_SHADOW
			var r_arm_core := robe_line if is_lay_person else SKIN
			draw_line(r_arm_from, r_arm_to, r_arm_casing, 4.0, true)
			draw_line(r_arm_from, r_arm_to, r_arm_core, 2.0, true)
			draw_circle(r_arm_to, 2.2, SKIN)

	# 6. Head (~14 px diameter, center at -73).
	draw_circle(head_pos, HEAD_RADIUS, SKIN)
	if is_lay_person:
		# Hair for lay person.
		draw_circle(head_pos + Vector2(0.0, -2.4), 6.0, HAIR_DARK)
		draw_circle(head_pos + Vector2(0.0, 0.6), 5.6, SKIN)
	_draw_npc_face(head_pos, get_character_id())


## Draws distinctive facial features (eyes, nose, mouth) for each of the six NPCs.
func _draw_npc_face(head: Vector2, char_id: String) -> void:
	match char_id:
		"acariya":
			# 1. Acariya (Lesson 1 teacher): dignified, serene, intellectual.
			# Eyes: refined serene eyes with defined brows.
			draw_line(head + Vector2(-3.4, -2.8), head + Vector2(-1.2, -3.0), FEATURE_INK, 1.0, true)
			draw_line(head + Vector2(1.2, -3.0), head + Vector2(3.4, -2.8), FEATURE_INK, 1.0, true)
			draw_line(head + Vector2(-3.0, -1.6), head + Vector2(-1.2, -1.4), FEATURE_INK, 1.3, true)
			draw_line(head + Vector2(1.2, -1.4), head + Vector2(3.0, -1.6), FEATURE_INK, 1.3, true)
			# Nose: elegant straight bridge with distinct tip.
			draw_line(head + Vector2(0.0, -0.6), head + Vector2(0.0, 1.4), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(-0.8, 1.4), head + Vector2(0.8, 1.4), FEATURE_INK, 1.0, true)
			# Mouth: warm, compassionate gentle smile.
			draw_line(head + Vector2(-2.0, 3.2), head + Vector2(0.0, 3.8), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(0.0, 3.8), head + Vector2(2.0, 3.2), FEATURE_INK, 1.2, true)

		"bhikkhu":
			# 2. Bhikkhu (Lesson 2 alms-monk): contemplative, mindful, eyes cast down at bowl.
			# Eyes: downcast contemplative slits with down-turned pupils.
			draw_line(head + Vector2(-3.0, -1.8), head + Vector2(-1.2, -1.0), FEATURE_INK, 1.4, true)
			draw_line(head + Vector2(1.2, -1.0), head + Vector2(3.0, -1.8), FEATURE_INK, 1.4, true)
			draw_circle(head + Vector2(-1.8, -0.8), 0.7, FEATURE_INK)
			draw_circle(head + Vector2(1.8, -0.8), 0.7, FEATURE_INK)
			# Nose: angular L-shaped bridge.
			draw_line(head + Vector2(-0.3, -0.5), head + Vector2(-0.3, 1.5), FEATURE_INK, 1.1, true)
			draw_line(head + Vector2(-0.3, 1.5), head + Vector2(0.9, 1.5), FEATURE_INK, 1.1, true)
			# Mouth: solemn restrained straight line.
			draw_line(head + Vector2(-1.4, 3.4), head + Vector2(1.4, 3.4), FEATURE_INK, 1.3, true)

		"upasaka":
			# 3. Upasaka (Lesson 3 lay devotee): cheerful, open, expressive layman.
			# Eyes: large bright expressive eyes with white catchlight.
			draw_circle(head + Vector2(-2.4, -1.4), 1.3, FEATURE_INK)
			draw_circle(head + Vector2(2.4, -1.4), 1.3, FEATURE_INK)
			draw_circle(head + Vector2(-2.1, -1.7), 0.5, Color.WHITE)
			draw_circle(head + Vector2(2.7, -1.7), 0.5, Color.WHITE)
			# Nose: friendly rounded button nose.
			draw_line(head + Vector2(0.0, -0.2), head + Vector2(0.0, 1.2), FEATURE_INK, 1.1, true)
			draw_circle(head + Vector2(0.0, 1.4), 0.9, FEATURE_INK)
			# Mouth: broad cheerful beaming smile with dimple accents.
			draw_line(head + Vector2(-2.5, 2.7), head + Vector2(0.0, 4.3), FEATURE_INK, 1.4, true)
			draw_line(head + Vector2(0.0, 4.3), head + Vector2(2.5, 2.7), FEATURE_INK, 1.4, true)
			draw_line(head + Vector2(-2.7, 2.2), head + Vector2(-2.3, 3.0), FEATURE_INK, 1.0, true)
			draw_line(head + Vector2(2.7, 2.2), head + Vector2(2.3, 3.0), FEATURE_INK, 1.0, true)

		"acariya_elder":
			# 4. Ācariya elder (Cloze station): venerable elder monk with white brows and age lines.
			# Brows & forehead: silvery white arched brows and forehead wrinkle.
			draw_line(head + Vector2(-3.4, -3.2), head + Vector2(-1.2, -2.8), Color(0.90, 0.90, 0.88), 1.5, true)
			draw_line(head + Vector2(1.2, -2.8), head + Vector2(3.4, -3.2), Color(0.90, 0.90, 0.88), 1.5, true)
			draw_line(head + Vector2(-2.4, -4.6), head + Vector2(2.4, -4.6), Color(0.65, 0.50, 0.38), 0.9, true)
			# Eyes: kindly squinting eyes with crow's feet wrinkles.
			draw_line(head + Vector2(-3.0, -1.4), head + Vector2(-1.2, -1.4), FEATURE_INK, 1.3, true)
			draw_line(head + Vector2(1.2, -1.4), head + Vector2(3.0, -1.4), FEATURE_INK, 1.3, true)
			draw_line(head + Vector2(-3.0, -1.4), head + Vector2(-3.8, -2.0), FEATURE_INK, 0.9, true)
			draw_line(head + Vector2(3.0, -1.4), head + Vector2(3.8, -2.0), FEATURE_INK, 0.9, true)
			# Nose: prominent broad elder nose with flared nostrils.
			draw_line(head + Vector2(0.0, -0.8), head + Vector2(0.0, 1.5), FEATURE_INK, 1.4, true)
			draw_line(head + Vector2(-1.4, 1.5), head + Vector2(1.4, 1.5), FEATURE_INK, 1.3, true)
			# Mouth: benevolent elder smile with mustache crease lines.
			draw_line(head + Vector2(-1.8, 3.4), head + Vector2(1.8, 3.4), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(-2.0, 3.1), head + Vector2(-2.6, 4.4), FEATURE_INK, 1.0, true)
			draw_line(head + Vector2(2.0, 3.1), head + Vector2(2.6, 4.4), FEATURE_INK, 1.0, true)

		"bhikkhuni":
			# 5. Bhikkhunī (Word order station, seated): meditative, deeply peaceful, eyes gently closed.
			# Eyes: downward-curved meditating crescent arcs.
			draw_line(head + Vector2(-3.2, -1.6), head + Vector2(-2.2, -1.0), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(-2.2, -1.0), head + Vector2(-1.2, -1.6), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(1.2, -1.6), head + Vector2(2.2, -1.0), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(2.2, -1.0), head + Vector2(3.2, -1.6), FEATURE_INK, 1.2, true)
			# Nose: slender, delicate bridge.
			draw_line(head + Vector2(0.0, -0.4), head + Vector2(0.0, 1.2), FEATURE_INK, 0.9, true)
			# Mouth: small, serene, graceful quiet smile.
			draw_line(head + Vector2(-1.4, 3.2), head + Vector2(0.0, 3.7), FEATURE_INK, 1.1, true)
			draw_line(head + Vector2(0.0, 3.7), head + Vector2(1.4, 3.2), FEATURE_INK, 1.1, true)

		"samanera":
			# 6. Sāmaṇera (Form choice station): young novice, cheerful, wide-eyed, joyful open smile.
			# Eyes: wide round innocent eyes with prominent highlights.
			draw_circle(head + Vector2(-2.3, -1.6), 1.4, FEATURE_INK)
			draw_circle(head + Vector2(2.3, -1.6), 1.4, FEATURE_INK)
			draw_circle(head + Vector2(-2.0, -1.9), 0.6, Color.WHITE)
			draw_circle(head + Vector2(2.6, -1.9), 0.6, Color.WHITE)
			# Nose: cute upturned button dot.
			draw_circle(head + Vector2(0.0, 0.9), 0.8, FEATURE_INK)
			# Mouth: open cheerful youthful smile.
			var mouth_poly := PackedVector2Array([
				head + Vector2(-1.8, 2.8),
				head + Vector2(1.8, 2.8),
				head + Vector2(1.2, 4.2),
				head + Vector2(-1.2, 4.2),
			])
			draw_colored_polygon(mouth_poly, Color(0.40, 0.18, 0.16))
			draw_line(head + Vector2(-1.9, 2.8), head + Vector2(1.9, 2.8), FEATURE_INK, 1.1, true)

		_: # Generic fallback
			draw_circle(head + Vector2(-2.4, -1.5), 1.0, FEATURE_INK)
			draw_circle(head + Vector2(2.4, -1.5), 1.0, FEATURE_INK)
			draw_line(head + Vector2(0.0, -0.4), head + Vector2(0.0, 1.4), FEATURE_INK, 1.2, true)
			draw_line(head + Vector2(-1.8, 3.4), head + Vector2(1.8, 3.4), FEATURE_INK, 1.2, true)


# ------------------------------------------------------------- Stupa (Cetiya)
## A grand, dignified cetiya/stupa built at human proportion: ~190 px tall, ~120 px base.
## Architectural elements:
##   - Stone terrace at base with two lamp posts
##   - Three stepped platforms (medhi) narrowing upward with mouldings
##   - Intermediate cylindrical drum
##   - Large hemispherical aṇḍa (dome)
##   - Small square harmikā with railing
##   - Spire (chattrāvalī) carrying 7 parasol rings
##   - Finial (kalasa / lotus bud) reaching y = -STUPA_HEIGHT px
func _stupa() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var top_y := -h * 0.5
	var terrace_w := w
	var lamp_offset := w * 0.44

	# 1. Stone terrace at base (y = ground_y - 6 to ground_y, width w).
	_draw_r(Rect2(-terrace_w * 0.5, ground_y - 6.0, terrace_w, 6.0), STONE, true)
	_draw_r(Rect2(-terrace_w * 0.5, ground_y - 6.0, terrace_w, 1.6), STONE_LIGHT, true)
	_draw_seg(Vector2(-terrace_w * 0.5, ground_y), Vector2(terrace_w * 0.5, ground_y), STONE_DARK, 1.6, true)
	for x: float in [-w * 0.35, -w * 0.18, 0.0, w * 0.18, w * 0.35]:
		_draw_seg(Vector2(x, ground_y - 6.0), Vector2(x, ground_y), STONE_DARK, 1.0, true)

	# 2. Two lamp posts on the terrace.
	for lx: float in [-lamp_offset, lamp_offset]:
		_draw_r(Rect2(lx - 2.0, ground_y - 34.0, 4.0, 28.0), STONE_DARK, true)
		_draw_r(Rect2(lx - 4.0, ground_y - 8.0, 8.0, 2.5), STONE, true)
		_draw_r(Rect2(lx - 5.0, ground_y - 36.0, 10.0, 2.5), GOLD_DARK, true)
		_draw_circ(Vector2(lx, ground_y - 38.0), 3.0, GOLD)
		_draw_circ(Vector2(lx, ground_y - 38.5), 1.6, Color(1.0, 0.95, 0.70))

	# 3. Three stepped platforms (Medhi) narrowing upward.
	var p1_w := w * 0.76
	var p1_y := ground_y - 18.0
	_draw_r(Rect2(-p1_w * 0.5, p1_y, p1_w, 12.0), GOLD_DARK, true)
	_draw_r(Rect2(-p1_w * 0.5 - 1.5, p1_y - 1.5, p1_w + 3.0, 2.5), GOLD, true)
	_draw_seg(Vector2(-p1_w * 0.5, p1_y + 6.0), Vector2(p1_w * 0.5, p1_y + 6.0), WOOD_DARK, 1.2, true)

	var p2_w := w * 0.62
	var p2_y := ground_y - 29.0
	_draw_r(Rect2(-p2_w * 0.5, p2_y, p2_w, 11.0), GOLD_DARK, true)
	_draw_r(Rect2(-p2_w * 0.5 - 1.5, p2_y - 1.5, p2_w + 3.0, 2.5), GOLD, true)
	_draw_seg(Vector2(-p2_w * 0.5, p2_y + 5.5), Vector2(p2_w * 0.5, p2_y + 5.5), WOOD_DARK, 1.2, true)

	var p3_w := w * 0.50
	var p3_y := ground_y - 40.0
	_draw_r(Rect2(-p3_w * 0.5, p3_y, p3_w, 11.0), GOLD_DARK, true)
	_draw_r(Rect2(-p3_w * 0.5 - 1.5, p3_y - 1.5, p3_w + 3.0, 2.5), GOLD, true)
	_draw_seg(Vector2(-p3_w * 0.5, p3_y + 5.5), Vector2(p3_w * 0.5, p3_y + 5.5), WOOD_DARK, 1.2, true)

	# 4. Intermediate drum.
	var drum_w := w * 0.40
	var drum_y := ground_y - 54.0
	_draw_r(Rect2(-drum_w * 0.5, drum_y, drum_w, 14.0), GOLD, true)
	_draw_r(Rect2(-drum_w * 0.5 - 1.0, drum_y - 1.5, drum_w + 2.0, 2.0), GOLD_DARK, true)
	_draw_seg(Vector2(-drum_w * 0.5, drum_y + 7.0), Vector2(drum_w * 0.5, drum_y + 7.0), GOLD_DARK, 1.8, true)
	for dx: float in [-drum_w * 0.35, -drum_w * 0.17, 0.0, drum_w * 0.17, drum_w * 0.35]:
		_draw_circ(Vector2(dx, drum_y + 7.0), 2.0, GOLD_DARK)

	# 5. Hemispherical anda (dome).
	var anda_r := w * 0.20
	var anda := PackedVector2Array()
	var anda_shadow := PackedVector2Array()
	for i in 25:
		var a := PI * float(i) / 24.0
		var pt := Vector2(-anda_r * cos(a), drum_y - anda_r * sin(a))
		anda.append(pt)
		if i <= 12:
			anda_shadow.append(pt)
	_draw_poly(anda, GOLD)
	anda_shadow.append(Vector2(0.0, drum_y))
	_draw_poly(anda_shadow, Color(0.85, 0.72, 0.28, 0.40))
	_draw_polyl(anda, GOLD_DARK, 1.6)

	# 6. Small square harmika.
	var harmika_base := drum_y - anda_r
	var harmika_w := w * 0.13
	var harmika_h := 14.0
	var harmika_y := harmika_base - harmika_h
	_draw_r(Rect2(-harmika_w * 0.5, harmika_y, harmika_w, harmika_h), GOLD_DARK, true)
	for hx: float in [-harmika_w * 0.35, -harmika_w * 0.12, harmika_w * 0.12, harmika_w * 0.35]:
		_draw_seg(Vector2(hx, harmika_y + 1.0), Vector2(hx, harmika_y + harmika_h - 1.0), WOOD_DARK, 1.2, true)
	_draw_seg(Vector2(-harmika_w * 0.5, harmika_y + harmika_h * 0.5), Vector2(harmika_w * 0.5, harmika_y + harmika_h * 0.5), WOOD_DARK, 1.2, true)
	_draw_r(Rect2(-harmika_w * 0.5 - 2.0, harmika_y - 2.5, harmika_w + 4.0, 2.5), GOLD, true)

	# 7. Spire (chattravali) with 7 umbrella rings.
	var spire_base := harmika_y - 2.5
	var finial_tip_y := top_y
	var finial_base_y := top_y + 14.0
	_draw_seg(Vector2(0.0, spire_base), Vector2(0.0, finial_base_y), GOLD_DARK, 3.2, true)

	var ring_span := spire_base - finial_base_y
	for i in 7:
		var t := float(i + 1) / 8.0
		var ry := spire_base - t * ring_span
		var rw := (w * 0.09) * (1.0 - float(i) * 0.10)
		_draw_r(Rect2(-rw, ry - 1.2, rw * 2.0, 2.4), GOLD, true)
		_draw_seg(Vector2(-rw, ry), Vector2(rw, ry), GOLD_DARK, 1.0, true)

	# 8. Finial reaching exact top_y = -h * 0.5.
	var finial := PackedVector2Array([
		Vector2(-4.0, finial_base_y),
		Vector2(4.0, finial_base_y),
		Vector2(3.0, finial_base_y - 8.0),
		Vector2(0.0, finial_tip_y),
		Vector2(-3.0, finial_base_y - 8.0),
	])
	_draw_poly(finial, GOLD)
	_draw_circ(Vector2(0.0, finial_tip_y + 1.5), 1.8, Color(1.0, 0.95, 0.65))


# ------------------------------------------------------------- House / Hut
## A traditional monastery / vihara dwelling rebuilt to fill size_hint (default 240 x 190 px).
## Fills `size_hint` collision box (centered at 0, 0).
func _hut() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var floor_y := ground_y - h * 0.12 # raised floor
	var wall_top_y := -h * 0.15
	var roof_lower_y := -h * 0.18
	var roof_peak_y := -h * 0.50

	# 1. Foundation plinth below raised floor.
	_draw_r(Rect2(-w * 0.46, floor_y, w * 0.92, ground_y - floor_y), STONE_DARK, true)
	_draw_r(Rect2(-w * 0.47, floor_y, w * 0.94, 3.5), STONE, true)
	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), STONE_DARK, 1.0, true)

	# 2. Main walls: from raised floor up to roof eaves.
	_draw_r(Rect2(-w * 0.44, wall_top_y, w * 0.88, floor_y - wall_top_y), WALL, true)

	# 3. Framed doorway in center.
	var door_w := w * 0.14
	var door_h := h * 0.38
	var door_top := floor_y - door_h
	_draw_r(Rect2(-door_w * 0.5 - 2.5, door_top - 3.0, door_w + 5.0, door_h + 3.0), WOOD_DARK, true)
	_draw_r(Rect2(-door_w * 0.5, door_top, door_w, door_h), Color(0.16, 0.12, 0.08), true)
	_draw_r(Rect2(-door_w * 0.45, door_top + 2.0, door_w * 0.38, door_h - 2.0), WOOD, true)

	# 4. Two windows with vertical bars.
	var win_w := w * 0.13
	var win_h := h * 0.20
	var win_y := floor_y - h * 0.32
	var win_xs: Array[float] = [-w * 0.28, w * 0.28]
	for wx: float in win_xs:
		_draw_r(Rect2(wx - win_w * 0.5 - 2.0, win_y - 2.0, win_w + 4.0, win_h + 4.0), WOOD_DARK, true)
		_draw_r(Rect2(wx - win_w * 0.5, win_y, win_w, win_h), Color(0.20, 0.16, 0.12), true)
		for bi in 3:
			var bx: float = wx - win_w * 0.30 + float(bi) * (win_w * 0.30)
			_draw_seg(Vector2(bx, win_y), Vector2(bx, win_y + win_h), WOOD, 2.0, true)

	# 5. Front steps leading to the doorway.
	var step_w := w * 0.22
	var step_count := 3
	var step_h := (ground_y - floor_y) / float(step_count)
	for si in step_count:
		var sy := floor_y + float(si) * step_h
		var cur_w := step_w + float(si) * 6.0
		_draw_r(Rect2(-cur_w * 0.5, sy, cur_w, step_h + 0.5), STONE, true)
		_draw_seg(Vector2(-cur_w * 0.5, sy), Vector2(cur_w * 0.5, sy), STONE_LIGHT, 1.4, true)

	# 6. Four porch posts supporting the porch eaves.
	var post_xs: Array[float] = [-w * 0.41, -w * 0.15, w * 0.15, w * 0.41]
	for px: float in post_xs:
		_draw_r(Rect2(px - 2.5, roof_lower_y, 5.0, floor_y - roof_lower_y), WOOD, true)
		_draw_r(Rect2(px - 4.0, floor_y - 3.5, 8.0, 3.5), STONE_DARK, true)
		_draw_r(Rect2(px - 5.0, roof_lower_y, 10.0, 3.5), WOOD_DARK, true)

	# 7. Two-layer roof with fascia line:
	var lower_roof := PackedVector2Array([
		Vector2(-w * 0.50, roof_lower_y + 4.0),
		Vector2(w * 0.50, roof_lower_y + 4.0),
		Vector2(w * 0.44, roof_lower_y - 12.0),
		Vector2(-w * 0.44, roof_lower_y - 12.0),
	])
	_draw_poly(lower_roof, ROOF)
	_draw_seg(Vector2(-w * 0.50, roof_lower_y + 4.0), Vector2(w * 0.50, roof_lower_y + 4.0), WOOD_DARK, 3.0, true)

	var upper_roof := PackedVector2Array([
		Vector2(-w * 0.48, roof_lower_y - 8.0),
		Vector2(w * 0.48, roof_lower_y - 8.0),
		Vector2(0.0, roof_peak_y),
	])
	_draw_poly(upper_roof, ROOF)
	_draw_seg(Vector2(-w * 0.48, roof_lower_y - 8.0), Vector2(0.0, roof_peak_y), ROOF.darkened(0.25), 2.2, true)
	_draw_seg(Vector2(w * 0.48, roof_lower_y - 8.0), Vector2(0.0, roof_peak_y), ROOF.lightened(0.15), 2.2, true)
	_draw_seg(Vector2(-w * 0.48, roof_lower_y - 8.0), Vector2(w * 0.48, roof_lower_y - 8.0), WOOD_DARK, 2.5, true)

	# 8. Water jar beside wall on right side.
	var pot_x := w * 0.38
	var pot_y := ground_y - 1.0
	var pot_poly := PackedVector2Array([
		Vector2(pot_x - 4.5, pot_y),
		Vector2(pot_x + 4.5, pot_y),
		Vector2(pot_x + 7.5, pot_y - 8.0),
		Vector2(pot_x + 4.0, pot_y - 15.0),
		Vector2(pot_x - 4.0, pot_y - 15.0),
		Vector2(pot_x - 7.5, pot_y - 8.0),
	])
	_draw_poly(pot_poly, POT_TERRACOTTA)
	_draw_r(Rect2(pot_x - 5.0, pot_y - 17.0, 10.0, 2.5), POT_TERRACOTTA.darkened(0.2), true)

	# 9. Broom leaning against wall beside the jar.
	var broom_base := Vector2(pot_x + 12.0, pot_y)
	var broom_top := Vector2(w * 0.37, floor_y - 14.0)
	_draw_seg(broom_base, broom_top, BAMBOO_DARK, 2.0, true)
	var broom_head := PackedVector2Array([
		broom_base + Vector2(-3.5, 0.0),
		broom_base + Vector2(3.5, 0.0),
		broom_base + Vector2(1.5, -9.0),
		broom_base + Vector2(-1.5, -9.0),
	])
	_draw_poly(broom_head, BROOM_STRAW)


# ------------------------------------------------------------- Trees (4 forms)
## Tree drawing dispatcher supporting four distinct forms:
##   - "timber": Large canopy timber tree
##   - "palm": Tall slender Asian palm / toddy palm with fronds
##   - "shrub": Dense leafy spreading bush
##   - "bamboo": Clump of jointed green bamboo culms with feathery foliage
func _tree(base: Vector2, s: float, form: String = "") -> void:
	var selected_form := form if form != "" else tree_form
	match selected_form:
		"palm": _tree_palm(base, s)
		"shrub": _tree_shrub(base, s)
		"bamboo": _tree_bamboo(base, s)
		_: _tree_timber(base, s)


## 1. Large timber tree: thick textured trunk, layered rounded canopy.
func _tree_timber(base: Vector2, s: float) -> void:
	# Trunk with root flare.
	var trunk := PackedVector2Array([
		base + Vector2(-3.5 * s, 0.0),
		base + Vector2(3.5 * s, 0.0),
		base + Vector2(2.2 * s, -18.0 * s),
		base + Vector2(-2.2 * s, -18.0 * s),
	])
	_draw_poly(trunk, WOOD_DARK)
	_draw_seg(base + Vector2(-1.0 * s, -18.0 * s), base + Vector2(-5.0 * s, -26.0 * s), WOOD, 2.0 * s, true)
	_draw_seg(base + Vector2(1.0 * s, -18.0 * s), base + Vector2(5.0 * s, -25.0 * s), WOOD, 2.0 * s, true)

	# Layered foliage canopy.
	_draw_circ(base + Vector2(0.0, -32.0 * s), 15.0 * s, LEAF_DARK)
	_draw_circ(base + Vector2(-8.0 * s, -28.0 * s), 11.0 * s, LEAF_DARK)
	_draw_circ(base + Vector2(8.0 * s, -28.0 * s), 11.0 * s, LEAF_DARK)
	_draw_circ(base + Vector2(-4.0 * s, -36.0 * s), 12.0 * s, LEAF)
	_draw_circ(base + Vector2(5.0 * s, -35.0 * s), 11.5 * s, LEAF)
	_draw_circ(base + Vector2(0.0, -42.0 * s), 9.0 * s, LEAF.lightened(0.12))


## 2. Palm tree: slender tall curved trunk with ringed segments and radiant fronds.
func _tree_palm(base: Vector2, s: float) -> void:
	# Curved trunk (y = 0 up to -46*s).
	var crown := base + Vector2(4.0 * s, -46.0 * s)
	var mid := base + Vector2(-2.0 * s, -24.0 * s)

	# Trunk segments.
	_draw_seg(base, mid, WOOD_DARK, 3.8 * s, true)
	_draw_seg(mid, crown, WOOD_DARK, 3.0 * s, true)
	# Ringed palm rings.
	for i in 6:
		var t := float(i + 1) / 7.0
		var r_pos := base.lerp(crown, t)
		_draw_seg(r_pos + Vector2(-2.2 * s, 0.0), r_pos + Vector2(2.2 * s, 0.0), WOOD, 1.4 * s, true)

	# Palm fronds radiating from crown.
	var frond_angles: Array[float] = [-2.4, -1.8, -1.2, -0.6, 0.0, 0.6, 1.2, 1.8]
	for fa: float in frond_angles:
		var frond_tip := crown + Vector2(cos(fa) * 22.0 * s, sin(fa) * 14.0 * s + 6.0 * s)
		_draw_seg(crown, frond_tip, LEAF_DARK, 2.2 * s, true)
		# Leaflets along the frond.
		_draw_circ(frond_tip, 2.2 * s, LEAF)

	# Fruit cluster (toddy palm / coconuts).
	_draw_circ(crown + Vector2(-1.5 * s, 2.5 * s), 2.2 * s, GOLD_DARK)
	_draw_circ(crown + Vector2(1.5 * s, 2.5 * s), 2.2 * s, GOLD_DARK)


## 3. Shrub: dense multi-stemmed low rounded bush.
func _tree_shrub(base: Vector2, s: float) -> void:
	# Low branches.
	var branch_xs: Array[float] = [-6.0, -2.0, 3.0, 6.0]
	for bx: float in branch_xs:
		_draw_seg(base, base + Vector2(bx * s, -8.0 * s), WOOD_DARK, 1.8 * s, true)

	# Mounded foliage clusters.
	_draw_circ(base + Vector2(-10.0 * s, -9.0 * s), 8.5 * s, LEAF_DARK)
	_draw_circ(base + Vector2(10.0 * s, -9.0 * s), 8.5 * s, LEAF_DARK)
	_draw_circ(base + Vector2(0.0, -11.0 * s), 10.5 * s, LEAF_DARK)
	_draw_circ(base + Vector2(-5.0 * s, -14.0 * s), 8.0 * s, LEAF)
	_draw_circ(base + Vector2(5.0 * s, -14.0 * s), 8.0 * s, LEAF)
	_draw_circ(base + Vector2(0.0, -17.0 * s), 6.5 * s, LEAF.lightened(0.10))


## 4. Bamboo clump: cluster of jointed vertical culms with slender lanceolate leaves.
func _tree_bamboo(base: Vector2, s: float) -> void:
	var culms := [-6.0, -2.0, 2.5, 6.5]
	var heights := [34.0, 42.0, 40.0, 32.0]

	for ci in culms.size():
		var cx: float = culms[ci] * s
		var ch: float = heights[ci] * s
		var culm_top := base + Vector2(cx, -ch)
		# Jointed bamboo culm.
		_draw_seg(base + Vector2(cx * 0.4, 0.0), culm_top, BAMBOO_GREEN, 2.2 * s, true)
		# Nodes / joints every 8 px.
		var node_count := int(ch / (8.0 * s))
		for ni in node_count:
			var ny := base.y - float(ni + 1) * 8.0 * s
			_draw_seg(Vector2(cx - 1.8 * s, ny), Vector2(cx + 1.8 * s, ny), BAMBOO_DARK, 1.4 * s, true)

		# Feathery foliage tufts.
		for fi in 3:
			var fy := culm_top.y + float(fi) * 9.0 * s
			var dir := -1.0 if ci % 2 == 0 else 1.0
			_draw_seg(Vector2(cx, fy), Vector2(cx + dir * 8.0 * s, fy - 4.0 * s), LEAF, 1.4 * s, true)
			_draw_seg(Vector2(cx, fy), Vector2(cx - dir * 6.0 * s, fy - 3.0 * s), LEAF_DARK, 1.2 * s, true)


## A grove marker: combines multiple tree forms in a stand.
func _forest() -> void:
	_tree(Vector2(-14.0, 0.0), 0.85 * 3.1, "timber")
	_tree(Vector2(14.0, 2.0), 0.80 * 3.1, "bamboo")
	_tree(Vector2(0.0, -3.0), 0.95 * 3.1, "palm")


## Scenery grove filling the collision box with a natural stand.
func _grove() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5

	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), LEAF_DARK, 1.0, true)

	var s_palm: float = h / 55.85
	_tree_palm(Vector2(0.0, ground_y), s_palm)

	var s_timber: float = (w / 240.0) * 3.0
	var tx: float = -w * 0.5 + 19.0 * s_timber
	_tree_timber(Vector2(tx, ground_y), s_timber)

	var s_bamboo: float = (w / 240.0) * 3.2
	var bx: float = w * 0.5 - 14.5 * s_bamboo
	_tree_bamboo(Vector2(bx, ground_y), s_bamboo)


# ------------------------------------------------------------- Existing Architecture
## A gate: two posts carrying a lintel under a small pitched roof.
func _gate() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var top_y := -h * 0.5

	# Posts
	var post_w := w * 0.10
	var wall_top := top_y + h * 0.28
	_draw_r(Rect2(-w * 0.38, wall_top, post_w, ground_y - wall_top), WOOD, true)
	_draw_r(Rect2(w * 0.28, wall_top, post_w, ground_y - wall_top), WOOD, true)

	# Stone bases
	var base_h := 8.0 * (h / 190.0)
	_draw_r(Rect2(-w * 0.40, ground_y - base_h, post_w + w * 0.04, base_h), STONE_DARK, true)
	_draw_r(Rect2(w * 0.26, ground_y - base_h, post_w + w * 0.04, base_h), STONE_DARK, true)
	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), STONE_DARK, 1.0, true)

	# Lintel
	_draw_r(Rect2(-w * 0.44, wall_top - h * 0.06, w * 0.88, h * 0.08), WOOD_DARK, true)
	_draw_seg(Vector2(-w * 0.34, wall_top + h * 0.20), Vector2(w * 0.34, wall_top + h * 0.20), WOOD, 2.5, true)

	# Roof
	var roof := PackedVector2Array([
		Vector2(-w * 0.50, wall_top - h * 0.04),
		Vector2(w * 0.50, wall_top - h * 0.04),
		Vector2(0.0, top_y),
	])
	_draw_poly(roof, ROOF)
	_draw_seg(Vector2(-w * 0.50, wall_top - h * 0.04), Vector2(w * 0.50, wall_top - h * 0.04), WOOD_DARK, 3.0, true)


## A library: walls under a slate roof, with columns and shelves of books.
func _library() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var top_y := -h * 0.5

	# Base foundation
	var base_h := 12.0 * (h / 190.0)
	var trim_h := 3.0 * (h / 190.0)
	_draw_r(Rect2(-w * 0.48, ground_y - base_h, w * 0.96, base_h), STONE_DARK, true)
	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), STONE_DARK, 1.0, true)
	_draw_r(Rect2(-w * 0.49, ground_y - base_h, w * 0.98, trim_h), STONE, true)

	# Main wall
	var wall_top := top_y + h * 0.35
	_draw_r(Rect2(-w * 0.44, wall_top, w * 0.88, ground_y - base_h - wall_top), WALL, true)

	# Slate roof
	var roof := PackedVector2Array([
		Vector2(-w * 0.50, wall_top),
		Vector2(w * 0.50, wall_top),
		Vector2(0.0, top_y),
	])
	_draw_poly(roof, SLATE)
	_draw_seg(Vector2(-w * 0.50, wall_top), Vector2(w * 0.50, wall_top), WOOD_DARK, 3.0, true)
	_draw_seg(Vector2(-w * 0.50, wall_top), Vector2(0.0, top_y), SLATE.darkened(0.2), 2.2, true)
	_draw_seg(Vector2(w * 0.50, wall_top), Vector2(0.0, top_y), SLATE.lightened(0.2), 2.2, true)

	# Columns dividing book alcoves
	var col_xs: Array[float] = [-w * 0.35, -w * 0.18, 0.0, w * 0.18, w * 0.35]
	for cx: float in col_xs:
		_draw_seg(Vector2(cx, wall_top + 6.0), Vector2(cx, ground_y - 14.0), WOOD_DARK, 3.0, true)

	# Books on shelves
	var spines := [CLOTH, GOLD_DARK, LEAF_DARK, WOOD_DARK, Color(0.35, 0.45, 0.70)]
	var spine_idx := 0
	var shelf_ys: Array[float] = [wall_top + h * 0.16, wall_top + h * 0.32]
	var book_w := 7.0 * (w / 240.0)
	var book_h := 12.0 * (h / 190.0)
	for sy: float in shelf_ys:
		_draw_seg(Vector2(-w * 0.40, sy), Vector2(w * 0.40, sy), WOOD, 2.0, true)
		for bi in 14:
			var bx: float = -w * 0.38 + float(bi) * (w * 0.76 / 13.0)
			if absf(bx) < w * 0.07 and sy == shelf_ys[1]:
				continue # leave door space
			_draw_r(Rect2(bx - book_w * 0.5, sy - book_h, book_w, book_h), spines[spine_idx % spines.size()], true)
			spine_idx += 1

	# Center doorway
	_draw_r(Rect2(-w * 0.08, ground_y - base_h - h * 0.22, w * 0.16, h * 0.22), WOOD_DARK, true)
	_draw_r(Rect2(-w * 0.06, ground_y - base_h - h * 0.20, w * 0.12, h * 0.20), Color(0.16, 0.12, 0.08), true)


## A market stall: two posts, a striped awning, a table with goods on it.
func _market() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var top_y := -h * 0.5

	# Posts
	_draw_seg(Vector2(-w * 0.44, top_y + h * 0.26), Vector2(-w * 0.44, ground_y), WOOD, 4.0, true)
	_draw_seg(Vector2(w * 0.44, top_y + h * 0.26), Vector2(w * 0.44, ground_y), WOOD, 4.0, true)
	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), WOOD_DARK, 1.0, true)

	# Awning stripes (6 stripes)
	var aw_count := 6
	var aw_step := w / float(aw_count)
	for i in aw_count:
		var x0 := -w * 0.50 + float(i) * aw_step
		var col := CLOTH if i % 2 == 0 else WALL
		var awning_pts := PackedVector2Array([
			Vector2(x0, top_y),
			Vector2(x0 + aw_step, top_y),
			Vector2(x0 + aw_step, top_y + h * 0.30),
			Vector2(x0, top_y + h * 0.30),
		])
		_draw_poly(awning_pts, col)
		_draw_seg(Vector2(x0, top_y + h * 0.30), Vector2(x0 + aw_step * 0.5, top_y + h * 0.34), col.darkened(0.18), 2.2, true)
		_draw_seg(Vector2(x0 + aw_step * 0.5, top_y + h * 0.34), Vector2(x0 + aw_step, top_y + h * 0.30), col.darkened(0.18), 2.2, true)

	# Counter table
	var table_y := ground_y - h * 0.32
	var table_h := 14.0 * (h / 190.0)
	var table_trim := 3.5 * (h / 190.0)
	_draw_r(Rect2(-w * 0.44, table_y, w * 0.88, table_h), WOOD, true)
	_draw_r(Rect2(-w * 0.45, table_y, w * 0.90, table_trim), WOOD.lightened(0.15), true)
	for tx: float in [-w * 0.35, 0.0, w * 0.35]:
		_draw_seg(Vector2(tx, table_y + table_h), Vector2(tx, ground_y), WOOD_DARK, 3.5, true)

	# Goods on the table
	var goods_colors := [GOLD, LEAF, CLOTH, BAMBOO_GREEN, POT_TERRACOTTA, Color(0.35, 0.55, 0.75)]
	for gi in 6:
		var gx := -w * 0.35 + float(gi) * (w * 0.70 / 5.0)
		_draw_circ(Vector2(gx, table_y - 9.0), 9.0, goods_colors[gi % goods_colors.size()])
		_draw_circ(Vector2(gx, table_y - 12.0), 4.5, goods_colors[gi % goods_colors.size()].lightened(0.2))


## A lecture hall: a raised hall whose whole front is the teaching board, chalked
## with the kind of grid the lesson's paradigm tables use.
func _hall() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var top_y := -h * 0.5

	# Platform plinth
	var plinth_h := 14.0 * (h / 190.0)
	var plinth_trim := 3.0 * (h / 190.0)
	_draw_r(Rect2(-w * 0.48, ground_y - plinth_h, w * 0.96, plinth_h), WOOD_DARK, true)
	_draw_seg(Vector2(-w * 0.50, ground_y), Vector2(w * 0.50, ground_y), WOOD_DARK, 1.0, true)
	_draw_r(Rect2(-w * 0.49, ground_y - plinth_h, w * 0.98, plinth_trim), WOOD, true)

	# Main wall
	var wall_top := top_y + h * 0.32
	_draw_r(Rect2(-w * 0.44, wall_top, w * 0.88, ground_y - plinth_h - wall_top), WALL, true)

	# Pitched roof
	var roof := PackedVector2Array([
		Vector2(-w * 0.50, wall_top),
		Vector2(w * 0.50, wall_top),
		Vector2(0.0, top_y),
	])
	_draw_poly(roof, ROOF)
	_draw_seg(Vector2(-w * 0.50, wall_top), Vector2(w * 0.50, wall_top), WOOD_DARK, 3.0, true)
	_draw_seg(Vector2(-w * 0.50, wall_top), Vector2(0.0, top_y), ROOF.darkened(0.25), 2.2, true)
	_draw_seg(Vector2(w * 0.50, wall_top), Vector2(0.0, top_y), ROOF.lightened(0.15), 2.2, true)

	# Teaching board with chalk grid
	var board_w := w * 0.72
	var board_h := h * 0.42
	var board_y := wall_top + h * 0.06
	_draw_r(Rect2(-board_w * 0.5 - 2.5, board_y - 2.5, board_w + 5.0, board_h + 5.0), WOOD_DARK, true)
	_draw_r(Rect2(-board_w * 0.5, board_y, board_w, board_h), BOARD, true)

	# Chalk grid lines
	for row in 5:
		var ly := board_y + float(row + 1) * (board_h / 6.0)
		_draw_seg(Vector2(-board_w * 0.46, ly), Vector2(board_w * 0.46, ly), CHALK, 1.2, true)
	for col in 4:
		var lx := -board_w * 0.5 + float(col + 1) * (board_w / 5.0)
		_draw_seg(Vector2(lx, board_y + 4.0), Vector2(lx, board_y + board_h - 4.0), CHALK, 1.2, true)
	_draw_seg(Vector2(-board_w * 0.44, board_y + 6.0), Vector2(board_w * 0.20, board_y + 6.0), CHALK, 2.2, true)