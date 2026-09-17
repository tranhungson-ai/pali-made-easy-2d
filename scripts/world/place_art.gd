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


func _draw() -> void:
	# Box scenery fills its rectangle and needs no ground shadow.
	if kind != "hut" and kind != "grove":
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
		"timber", "palm", "shrub", "bamboo": _tree(Vector2.ZERO, 1.0, kind)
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

	# Right arm: bare skin for monastic, robed for lay.
	var r_arm_col := robe_color if is_lay_person else SKIN
	if not is_lay_person:
		draw_circle(Vector2(7.5, shoulder_y + 2.0), 2.2, SKIN)
	draw_line(Vector2(7.5, shoulder_y + 2.0), Vector2(10.0, -30.0), r_arm_col, 2.8, true)
	if not is_lay_person:
		draw_circle(Vector2(10.0, -30.0), 2.0, SKIN)
	draw_line(Vector2(10.0, -30.0), Vector2(3.0, waist_y - 0.5), r_arm_col, 2.6, true)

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
			# Left arm (robed).
			draw_line(Vector2(-7.5, shoulder_y + 2.0), Vector2(-2.5, -50.0), robe_color, 3.2, true)
			# Right arm.
			var r_arm_col := robe_color if is_lay_person else SKIN
			draw_line(Vector2(7.0, shoulder_y + 2.0), Vector2(2.5, -50.0), r_arm_col, 2.8, true)
			# Hands joined in Añjali Mudrā.
			draw_circle(Vector2(0.0, -51.0), 3.0, SKIN)
			draw_line(Vector2(0.0, -54.0), Vector2(0.0, -48.0), SKIN_SHADOW, 1.6, true)

		"npc_bowl":
			# Both hands holding an alms bowl in front of stomach.
			var bowl_center := Vector2(0.0, -42.0)
			# Arms reaching to bowl.
			draw_line(Vector2(-7.5, shoulder_y + 2.0), bowl_center + Vector2(-4.0, 2.0), robe_color, 3.2, true)
			var r_col := robe_color if is_lay_person else SKIN
			draw_line(Vector2(7.0, shoulder_y + 2.0), bowl_center + Vector2(4.0, 2.0), r_col, 2.8, true)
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
			# Left arm hanging (robed).
			draw_line(Vector2(-7.5, shoulder_y + 2.0), Vector2(-8.5, -42.0), robe_color, 3.2, true)
			draw_circle(Vector2(-8.5, -42.0), 2.2, SKIN)
			# Right arm hanging (bare for monastic).
			var r_arm_color := robe_color if is_lay_person else SKIN
			draw_line(Vector2(7.0, shoulder_y + 2.0), Vector2(8.0, -42.0), r_arm_color, 2.8, true)
			draw_circle(Vector2(8.0, -42.0), 2.2, SKIN)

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
	var terrace_w := STUPA_BASE_WIDTH + 20.0
	var platform1_w := STUPA_BASE_WIDTH - 4.0
	var lamp_offset := STUPA_BASE_WIDTH * 0.5 + 2.0

	# 1. Stone terrace (sân đá) at base (y = 0 to -6, terrace_w wide).
	draw_rect(Rect2(-terrace_w * 0.5, -6.0, terrace_w, 6.0), STONE, true)
	draw_rect(Rect2(-terrace_w * 0.5 - 1.0, -6.0, terrace_w + 2.0, 1.6), STONE_LIGHT, true)
	draw_line(Vector2(-terrace_w * 0.5, 0.0), Vector2(terrace_w * 0.5, 0.0), STONE_DARK, 1.6, true)
	var terrace_xs: Array[float] = [-50.0, -25.0, 0.0, 25.0, 50.0]
	for x: float in terrace_xs:
		draw_line(Vector2(x, -6.0), Vector2(x, 0.0), STONE_DARK, 1.0, true)

	# 2. Two lamp posts on the terrace.
	var lamp_xs: Array[float] = [-lamp_offset, lamp_offset]
	for lx: float in lamp_xs:
		# Post pillar (y = -6 up to -34).
		draw_rect(Rect2(lx - 1.8, -34.0, 3.6, 28.0), STONE_DARK, true)
		draw_rect(Rect2(lx - 3.5, -8.0, 7.0, 2.5), STONE, true)
		# Oil lamp basin & bowl.
		draw_rect(Rect2(lx - 4.5, -36.0, 9.0, 2.5), GOLD_DARK, true)
		draw_circle(Vector2(lx, -38.0), 3.0, GOLD)
		# Warm glow flame dot.
		draw_circle(Vector2(lx, -38.5), 1.6, Color(1.0, 0.95, 0.70))

	# 3. Three stepped platforms (Medhi) narrowing upward:
	# Platform 1: y = -6 to -18 (height 12, width platform1_w).
	draw_rect(Rect2(-platform1_w * 0.5, -18.0, platform1_w, 12.0), GOLD_DARK, true)
	draw_rect(Rect2(-platform1_w * 0.5 - 1.5, -19.5, platform1_w + 3.0, 2.5), GOLD, true)
	draw_line(Vector2(-platform1_w * 0.5, -12.0), Vector2(platform1_w * 0.5, -12.0), WOOD_DARK, 1.2, true)

	# Platform 2: y = -18 to -29 (height 11, width 102, x: -51 to 51).
	draw_rect(Rect2(-51.0, -29.0, 102.0, 11.0), GOLD_DARK, true)
	draw_rect(Rect2(-52.5, -30.5, 105.0, 2.5), GOLD, true)
	draw_line(Vector2(-51.0, -23.5), Vector2(51.0, -23.5), WOOD_DARK, 1.2, true)

	# Platform 3: y = -29 to -40 (height 11, width 88, x: -44 to 44).
	draw_rect(Rect2(-44.0, -40.0, 88.0, 11.0), GOLD_DARK, true)
	draw_rect(Rect2(-45.5, -41.5, 91.0, 2.5), GOLD, true)
	draw_line(Vector2(-44.0, -34.5), Vector2(44.0, -34.5), WOOD_DARK, 1.2, true)

	# 4. Intermediate drum: y = -40 to -54 (height 14, width 76, x: -38 to 38).
	draw_rect(Rect2(-38.0, -54.0, 76.0, 14.0), GOLD, true)
	draw_rect(Rect2(-39.0, -55.5, 78.0, 2.0), GOLD_DARK, true)
	# Drum decorative floral moulding line.
	draw_line(Vector2(-38.0, -47.0), Vector2(38.0, -47.0), GOLD_DARK, 1.8, true)
	var drum_xs: Array[float] = [-26.0, -13.0, 0.0, 13.0, 26.0]
	for dx: float in drum_xs:
		draw_circle(Vector2(dx, -47.0), 2.0, GOLD_DARK)

	# 5. Hemispherical aṇḍa (dome): radius 36 px, center (0, -54), crown at y = -90.
	var anda := PackedVector2Array()
	var anda_shadow := PackedVector2Array()
	for i in 25:
		var a := PI * float(i) / 24.0
		var pt := Vector2(-36.0 * cos(a), -54.0 - 36.0 * sin(a))
		anda.append(pt)
		if i <= 12:
			anda_shadow.append(pt)
	draw_colored_polygon(anda, GOLD)

	# 3D shading on the right side of the dome.
	anda_shadow.append(Vector2(0.0, -54.0))
	draw_colored_polygon(anda_shadow, Color(0.85, 0.72, 0.28, 0.40))
	draw_polyline(anda, GOLD_DARK, 1.6)

	# 6. Small square harmikā: y = -90 to -104 (height 14, width 22, x: -11 to 11).
	draw_rect(Rect2(-11.0, -104.0, 22.0, 14.0), GOLD_DARK, true)
	# Vedika railing pattern on harmikā.
	var harmika_xs: Array[float] = [-8.0, -4.0, 0.0, 4.0, 8.0]
	for hx: float in harmika_xs:
		draw_line(Vector2(hx, -103.0), Vector2(hx, -91.0), WOOD_DARK, 1.2, true)
	draw_line(Vector2(-11.0, -97.0), Vector2(11.0, -97.0), WOOD_DARK, 1.2, true)
	# Harmikā cornice / roof line (width 26, y = -104 to -106).
	draw_rect(Rect2(-13.0, -106.0, 26.0, 2.5), GOLD, true)

	# 7. Spire (chattrāvalī) with 7 umbrella rings:
	# Central spire shaft from y = -106 to -176.
	draw_line(Vector2(0.0, -106.0), Vector2(0.0, -176.0), GOLD_DARK, 3.2, true)

	# 7 parasol rings diminishing upward.
	var rings := [
		[-112.0, 16.0],
		[-121.0, 14.0],
		[-130.0, 12.0],
		[-139.0, 10.0],
		[-148.0, 8.2],
		[-157.0, 6.5],
		[-166.0, 5.0],
	]
	for r in rings:
		var ry: float = r[0]
		var rw: float = r[1]
		draw_rect(Rect2(-rw, ry - 1.2, rw * 2.0, 2.4), GOLD, true)
		draw_line(Vector2(-rw, ry), Vector2(rw, ry), GOLD_DARK, 1.0, true)

	# 8. Finial (kalasa / lotus bud) reaching exact -STUPA_HEIGHT px.
	var finial_base_y := -176.0
	var finial_tip_y := -STUPA_HEIGHT
	var finial := PackedVector2Array([
		Vector2(-3.5, finial_base_y),
		Vector2(3.5, finial_base_y),
		Vector2(2.5, finial_base_y - 8.0),
		Vector2(0.0, finial_tip_y),
		Vector2(-2.5, finial_base_y - 8.0),
	])
	draw_colored_polygon(finial, GOLD)
	draw_circle(Vector2(0.0, finial_tip_y + 1.5), 1.8, Color(1.0, 0.95, 0.65))


# ------------------------------------------------------------- House / Hut
## A traditional monastery / vihara dwelling rebuilt to fill size_hint (default 240 x 190 px).
## Architectural elements:
##   - Raised floor on stone foundation
##   - Front steps leading up to porch
##   - Two windows with vertical wooden bars
##   - Framed doorway with depth
##   - Four porch posts supporting the lower roof
##   - Two-layer roof with fascia line
##   - Water jar (pot) and broom resting beside the wall
## Fills `size_hint` collision box (centered at 0, 0).
func _hut() -> void:
	var w := size_hint.x
	var h := size_hint.y
	var ground_y := h * 0.5
	var floor_y := ground_y - h * 0.12 # raised floor
	var wall_top_y := -h * 0.15
	var roof_lower_y := -h * 0.18
	var roof_peak_y := -h * 0.50

	# 1. Foundation plinth (stone base) below raised floor.
	draw_rect(Rect2(-w * 0.46, floor_y, w * 0.92, ground_y - floor_y), STONE_DARK, true)
	draw_rect(Rect2(-w * 0.47, floor_y, w * 0.94, 3.5), STONE, true)

	# 2. Main walls: from raised floor up to roof eaves.
	draw_rect(Rect2(-w * 0.44, wall_top_y, w * 0.88, floor_y - wall_top_y), WALL, true)

	# 3. Framed doorway in center.
	var door_w := w * 0.14
	var door_h := h * 0.38
	var door_top := floor_y - door_h
	# Outer door frame.
	draw_rect(Rect2(-door_w * 0.5 - 2.5, door_top - 3.0, door_w + 5.0, door_h + 3.0), WOOD_DARK, true)
	# Door interior opening.
	draw_rect(Rect2(-door_w * 0.5, door_top, door_w, door_h), Color(0.16, 0.12, 0.08), true)
	# Wooden door panel (partially ajar).
	draw_rect(Rect2(-door_w * 0.45, door_top + 2.0, door_w * 0.38, door_h - 2.0), WOOD, true)

	# 4. Two windows with vertical bars.
	var win_w := w * 0.13
	var win_h := h * 0.20
	var win_y := floor_y - h * 0.32
	var win_xs: Array[float] = [-w * 0.28, w * 0.28]
	for wx: float in win_xs:
		# Window frame.
		draw_rect(Rect2(wx - win_w * 0.5 - 2.0, win_y - 2.0, win_w + 4.0, win_h + 4.0), WOOD_DARK, true)
		# Window opening.
		draw_rect(Rect2(wx - win_w * 0.5, win_y, win_w, win_h), Color(0.20, 0.16, 0.12), true)
		# 3 vertical wooden bars.
		for bi in 3:
			var bx: float = wx - win_w * 0.30 + float(bi) * (win_w * 0.30)
			draw_line(Vector2(bx, win_y), Vector2(bx, win_y + win_h), WOOD, 2.0, true)

	# 5. Front steps (bậc tam cấp) leading to the doorway.
	var step_w := w * 0.22
	var step_count := 3
	var step_h := (ground_y - floor_y) / float(step_count)
	for si in step_count:
		var sy := floor_y + float(si) * step_h
		var cur_w := step_w + float(si) * 6.0
		draw_rect(Rect2(-cur_w * 0.5, sy, cur_w, step_h + 0.5), STONE, true)
		draw_line(Vector2(-cur_w * 0.5, sy), Vector2(cur_w * 0.5, sy), STONE_LIGHT, 1.4, true)

	# 6. Four porch posts supporting the porch eaves.
	var post_xs: Array[float] = [-w * 0.41, -w * 0.15, w * 0.15, w * 0.41]
	for px: float in post_xs:
		draw_rect(Rect2(px - 2.5, roof_lower_y, 5.0, floor_y - roof_lower_y), WOOD, true)
		# Post base block.
		draw_rect(Rect2(px - 4.0, floor_y - 3.5, 8.0, 3.5), STONE_DARK, true)
		# Post capital / bracket.
		draw_rect(Rect2(px - 5.0, roof_lower_y, 10.0, 3.5), WOOD_DARK, true)

	# 7. Two-layer roof with fascia line:
	# Lower porch roof layer (mái hiên).
	var lower_roof := PackedVector2Array([
		Vector2(-w * 0.52, roof_lower_y + 4.0),
		Vector2(w * 0.52, roof_lower_y + 4.0),
		Vector2(w * 0.44, roof_lower_y - 12.0),
		Vector2(-w * 0.44, roof_lower_y - 12.0),
	])
	draw_colored_polygon(lower_roof, ROOF)
	# Fascia line on lower roof.
	draw_line(Vector2(-w * 0.52, roof_lower_y + 4.0), Vector2(w * 0.52, roof_lower_y + 4.0), WOOD_DARK, 3.0, true)

	# Upper main roof layer (mái chính hai mái dốc).
	var upper_roof := PackedVector2Array([
		Vector2(-w * 0.50, roof_lower_y - 8.0),
		Vector2(w * 0.50, roof_lower_y - 8.0),
		Vector2(0.0, roof_peak_y),
	])
	draw_colored_polygon(upper_roof, ROOF)
	# Ridge line & fascia eaves.
	draw_line(Vector2(-w * 0.50, roof_lower_y - 8.0), Vector2(0.0, roof_peak_y), ROOF.darkened(0.25), 2.2, true)
	draw_line(Vector2(w * 0.50, roof_lower_y - 8.0), Vector2(0.0, roof_peak_y), ROOF.lightened(0.15), 2.2, true)
	draw_line(Vector2(-w * 0.50, roof_lower_y - 8.0), Vector2(w * 0.50, roof_lower_y - 8.0), WOOD_DARK, 2.5, true)

	# 8. Water jar (terracotta pot) beside wall on right side.
	var pot_x := w * 0.44 + 8.0
	var pot_y := ground_y - 1.0
	var pot_poly := PackedVector2Array([
		Vector2(pot_x - 4.5, pot_y),
		Vector2(pot_x + 4.5, pot_y),
		Vector2(pot_x + 7.5, pot_y - 8.0),
		Vector2(pot_x + 4.0, pot_y - 15.0),
		Vector2(pot_x - 4.0, pot_y - 15.0),
		Vector2(pot_x - 7.5, pot_y - 8.0),
	])
	draw_colored_polygon(pot_poly, POT_TERRACOTTA)
	draw_rect(Rect2(pot_x - 5.0, pot_y - 17.0, 10.0, 2.5), POT_TERRACOTTA.darkened(0.2), true)

	# 9. Broom leaning against wall beside the jar.
	var broom_base := Vector2(pot_x + 12.0, pot_y)
	var broom_top := Vector2(w * 0.43, floor_y - 14.0)
	# Broom handle (bamboo pole).
	draw_line(broom_base, broom_top, BAMBOO_DARK, 2.0, true)
	# Broom straw head (chổi rơm).
	var broom_head := PackedVector2Array([
		broom_base + Vector2(-3.5, 0.0),
		broom_base + Vector2(3.5, 0.0),
		broom_base + Vector2(1.5, -9.0),
		broom_base + Vector2(-1.5, -9.0),
	])
	draw_colored_polygon(broom_head, BROOM_STRAW)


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
	draw_colored_polygon(trunk, WOOD_DARK)
	draw_line(base + Vector2(-1.0 * s, -18.0 * s), base + Vector2(-5.0 * s, -26.0 * s), WOOD, 2.0 * s, true)
	draw_line(base + Vector2(1.0 * s, -18.0 * s), base + Vector2(5.0 * s, -25.0 * s), WOOD, 2.0 * s, true)

	# Layered foliage canopy.
	draw_circle(base + Vector2(0.0, -32.0 * s), 15.0 * s, LEAF_DARK)
	draw_circle(base + Vector2(-8.0 * s, -28.0 * s), 11.0 * s, LEAF_DARK)
	draw_circle(base + Vector2(8.0 * s, -28.0 * s), 11.0 * s, LEAF_DARK)
	draw_circle(base + Vector2(-4.0 * s, -36.0 * s), 12.0 * s, LEAF)
	draw_circle(base + Vector2(5.0 * s, -35.0 * s), 11.5 * s, LEAF)
	draw_circle(base + Vector2(0.0, -42.0 * s), 9.0 * s, LEAF.lightened(0.12))


## 2. Palm tree: slender tall curved trunk with ringed segments and radiant fronds.
func _tree_palm(base: Vector2, s: float) -> void:
	# Curved trunk (y = 0 up to -46*s).
	var crown := base + Vector2(4.0 * s, -46.0 * s)
	var mid := base + Vector2(-2.0 * s, -24.0 * s)

	# Trunk segments.
	draw_line(base, mid, WOOD_DARK, 3.8 * s, true)
	draw_line(mid, crown, WOOD_DARK, 3.0 * s, true)
	# Ringed palm rings.
	for i in 6:
		var t := float(i + 1) / 7.0
		var r_pos := base.lerp(crown, t)
		draw_line(r_pos + Vector2(-2.2 * s, 0.0), r_pos + Vector2(2.2 * s, 0.0), WOOD, 1.4 * s, true)

	# Palm fronds radiating from crown.
	var frond_angles: Array[float] = [-2.4, -1.8, -1.2, -0.6, 0.0, 0.6, 1.2, 1.8]
	for fa: float in frond_angles:
		var frond_tip := crown + Vector2(cos(fa) * 22.0 * s, sin(fa) * 14.0 * s + 6.0 * s)
		draw_line(crown, frond_tip, LEAF_DARK, 2.2 * s, true)
		# Leaflets along the frond.
		draw_circle(frond_tip, 2.2 * s, LEAF)

	# Fruit cluster (toddy palm / coconuts).
	draw_circle(crown + Vector2(-1.5 * s, 2.5 * s), 2.2 * s, GOLD_DARK)
	draw_circle(crown + Vector2(1.5 * s, 2.5 * s), 2.2 * s, GOLD_DARK)


## 3. Shrub: dense multi-stemmed low rounded bush.
func _tree_shrub(base: Vector2, s: float) -> void:
	# Low branches.
	var branch_xs: Array[float] = [-6.0, -2.0, 3.0, 6.0]
	for bx: float in branch_xs:
		draw_line(base, base + Vector2(bx * s, -8.0 * s), WOOD_DARK, 1.8 * s, true)

	# Mounded foliage clusters.
	draw_circle(base + Vector2(-10.0 * s, -9.0 * s), 8.5 * s, LEAF_DARK)
	draw_circle(base + Vector2(10.0 * s, -9.0 * s), 8.5 * s, LEAF_DARK)
	draw_circle(base + Vector2(0.0, -11.0 * s), 10.5 * s, LEAF_DARK)
	draw_circle(base + Vector2(-5.0 * s, -14.0 * s), 8.0 * s, LEAF)
	draw_circle(base + Vector2(5.0 * s, -14.0 * s), 8.0 * s, LEAF)
	draw_circle(base + Vector2(0.0, -17.0 * s), 6.5 * s, LEAF.lightened(0.10))


## 4. Bamboo clump: cluster of jointed vertical culms with slender lanceolate leaves.
func _tree_bamboo(base: Vector2, s: float) -> void:
	var culms := [-6.0, -2.0, 2.5, 6.5]
	var heights := [34.0, 42.0, 40.0, 32.0]

	for ci in culms.size():
		var cx: float = culms[ci] * s
		var ch: float = heights[ci] * s
		var culm_top := base + Vector2(cx, -ch)
		# Jointed bamboo culm.
		draw_line(base + Vector2(cx * 0.4, 0.0), culm_top, BAMBOO_GREEN, 2.2 * s, true)
		# Nodes / joints every 8 px.
		var node_count := int(ch / (8.0 * s))
		for ni in node_count:
			var ny := base.y - float(ni + 1) * 8.0 * s
			draw_line(Vector2(cx - 1.8 * s, ny), Vector2(cx + 1.8 * s, ny), BAMBOO_DARK, 1.4 * s, true)

		# Feathery foliage tufts.
		for fi in 3:
			var fy := culm_top.y + float(fi) * 9.0 * s
			var dir := -1.0 if ci % 2 == 0 else 1.0
			draw_line(Vector2(cx, fy), Vector2(cx + dir * 8.0 * s, fy - 4.0 * s), LEAF, 1.4 * s, true)
			draw_line(Vector2(cx, fy), Vector2(cx - dir * 6.0 * s, fy - 3.0 * s), LEAF_DARK, 1.2 * s, true)


## A grove marker: combines multiple tree forms in a stand.
func _forest() -> void:
	_tree(Vector2(-14.0, 0.0), 0.85, "timber")
	_tree(Vector2(14.0, 2.0), 0.80, "bamboo")
	_tree(Vector2(0.0, -3.0), 0.95, "palm")


## Scenery grove filling the collision box with a natural stand.
func _grove() -> void:
	var w := size_hint.x
	var h := size_hint.y
	_tree(Vector2(-w * 0.30, h * 0.48), 0.05 * h + 0.45, "timber")
	_tree(Vector2(w * 0.28, h * 0.48), 0.045 * h + 0.40, "bamboo")
	_tree(Vector2(0.0, h * 0.46), 0.06 * h + 0.50, "palm")


# ------------------------------------------------------------- Existing Architecture
## A gate: two posts carrying a lintel under a small pitched roof.
func _gate() -> void:
	draw_rect(Rect2(-17.0, -27.0, 4.0, 27.0), WOOD, true)
	draw_rect(Rect2(13.0, -27.0, 4.0, 27.0), WOOD, true)
	draw_rect(Rect2(-21.0, -33.0, 42.0, 6.0), WOOD_DARK, true)
	var roof := PackedVector2Array([
		Vector2(-25.0, -33.0), Vector2(25.0, -33.0), Vector2(0.0, -43.0)])
	draw_colored_polygon(roof, ROOF)
	draw_line(Vector2(-15.0, -18.0), Vector2(15.0, -18.0), WOOD, 1.8, true)


## A library: walls under a slate roof, with columns and shelves of books.
func _library() -> void:
	draw_rect(Rect2(-19.0, -30.0, 38.0, 30.0), WALL, true)
	var roof := PackedVector2Array([
		Vector2(-24.0, -30.0), Vector2(24.0, -30.0), Vector2(0.0, -43.0)])
	draw_colored_polygon(roof, SLATE)
	for x in [-14.0, -7.0, 0.0, 7.0, 14.0]:
		draw_line(Vector2(x, -27.0), Vector2(x, -8.0), WOOD_DARK, 1.6, true)
	var spines := [CLOTH, GOLD_DARK, LEAF_DARK, WOOD_DARK, Color(0.35, 0.45, 0.70)]
	var i := 0
	for x in [-10.5, -3.5, 3.5, 10.5]:
		draw_rect(Rect2(x - 2.0, -16.0, 4.0, 8.0), spines[i % spines.size()], true)
		i += 1
	draw_rect(Rect2(-3.0, -7.0, 6.0, 7.0), WOOD_DARK, true)


## A market stall: two posts, a striped awning, a table with goods on it.
func _market() -> void:
	draw_line(Vector2(-15.0, -26.0), Vector2(-15.0, 0.0), WOOD, 2.4, true)
	draw_line(Vector2(15.0, -26.0), Vector2(15.0, 0.0), WOOD, 2.4, true)
	for i in 4:
		var x0 := -18.0 + float(i) * 9.0
		var col := CLOTH if i % 2 == 0 else WALL
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, -32.0), Vector2(x0 + 9.0, -32.0),
			Vector2(x0 + 9.0, -25.0), Vector2(x0, -25.0)]), col)
	draw_rect(Rect2(-15.0, -17.0, 30.0, 4.0), WOOD, true)
	draw_line(Vector2(-12.0, -13.0), Vector2(-12.0, 0.0), WOOD_DARK, 1.8, true)
	draw_line(Vector2(12.0, -13.0), Vector2(12.0, 0.0), WOOD_DARK, 1.8, true)
	draw_circle(Vector2(-7.0, -20.0), 2.8, GOLD)
	draw_circle(Vector2(0.0, -20.0), 2.8, LEAF)
	draw_circle(Vector2(7.0, -20.0), 2.8, CLOTH)


## A lecture hall: a raised hall whose whole front is the teaching board, chalked
## with the kind of grid the lesson's paradigm tables use.
func _hall() -> void:
	draw_rect(Rect2(-23.0, -5.0, 46.0, 5.0), WOOD_DARK, true)
	draw_rect(Rect2(-20.0, -30.0, 40.0, 25.0), WALL, true)
	var roof := PackedVector2Array([
		Vector2(-25.0, -30.0), Vector2(25.0, -30.0), Vector2(0.0, -43.0)])
	draw_colored_polygon(roof, ROOF)

	draw_rect(Rect2(-14.0, -27.0, 28.0, 18.0), BOARD, true)
	for i in 4:
		var y := -25.0 + float(i) * 4.5
		draw_line(Vector2(-12.0, y), Vector2(12.0, y), CHALK, 1.0, true)
	for i in 4:
		var x := -7.0 + float(i) * 4.7
		draw_line(Vector2(x, -26.0), Vector2(x, -10.0), CHALK, 1.0, true)
	draw_line(Vector2(-11.0, -26.5), Vector2(4.0, -26.5), CHALK, 2.0, true)