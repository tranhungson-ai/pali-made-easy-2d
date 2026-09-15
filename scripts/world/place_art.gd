extends Node2D

## Scenery for one place in the world, drawn to match what the place is.
##
## A lecture hall gets a roof and a chalked board, the library gets columns and
## shelves, the stupa gets a dome and a spire, the forest gets trees, the market
## gets a striped awning, the gate gets posts and a lintel, a person gets a figure,
## and the scenery obstacles become huts and groves. The point is that the player
## can tell what a place is from the world itself, without reading its label.
##
## Drawn with primitives, for the same reason as the player: the textbook ships no
## art assets, so vector shapes are what is available.
##
## Instantiated by world.gd as `PlaceArt.new()`, with `kind` set. Coordinates are
## local, with y increasing downward, so each structure is drawn upward from y = 0
## as if standing on the ground.

var kind: String = "npc"

## For box-shaped scenery (huts, groves) the drawing fills this box, which is the
## same rectangle the world uses for collision.
var size_hint := Vector2(80.0, 80.0)

# --- palette ----------------------------------------------------------------
const WOOD := Color(0.46, 0.32, 0.20)
const WOOD_DARK := Color(0.30, 0.21, 0.13)
const ROOF := Color(0.56, 0.27, 0.22)
## A second roof colour, so the library is not mistaken for the lecture hall.
const SLATE := Color(0.30, 0.38, 0.52)
const WALL := Color(0.86, 0.81, 0.69)
const GOLD := Color(0.95, 0.84, 0.36)
const GOLD_DARK := Color(0.72, 0.60, 0.20)
const LEAF := Color(0.30, 0.54, 0.30)
const LEAF_DARK := Color(0.20, 0.41, 0.22)
const CLOTH := Color(0.86, 0.42, 0.36)
const PERSON := Color(0.55, 0.75, 0.95)
const BOARD := Color(0.15, 0.23, 0.19)
const CHALK := Color(0.78, 0.88, 0.78)
const SHADOW := Color(0.0, 0.0, 0.0, 0.20)

## How far above the anchor the label should sit, so it clears the structure.
const LABEL_TOP := -52.0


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
		_: _person()


## A soft ground shadow, so the structure sits on the ground instead of floating.
## Deliberately flat and dark: this is grounding, not a marker.
func _shadow() -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(Vector2(cos(a) * 16.0, sin(a) * 4.0))
	draw_colored_polygon(pts, SHADOW)


## A standing person, like the player but in a different colour.
func _person() -> void:
	draw_circle(Vector2(0.0, -30.0), 5.0, PERSON)
	draw_line(Vector2(0.0, -25.0), Vector2(0.0, -12.0), PERSON, 2.2, true)
	draw_line(Vector2(0.0, -22.0), Vector2(-6.0, -15.0), PERSON, 2.0, true)
	draw_line(Vector2(0.0, -22.0), Vector2(6.0, -15.0), PERSON, 2.0, true)
	draw_line(Vector2(0.0, -12.0), Vector2(-5.0, 0.0), PERSON, 2.2, true)
	draw_line(Vector2(0.0, -12.0), Vector2(5.0, 0.0), PERSON, 2.2, true)


## A cetiya / stupa: stepped base, dome, and a spire with a finial.
func _stupa() -> void:
	draw_rect(Rect2(-13.0, -5.0, 26.0, 5.0), WOOD_DARK, true)
	draw_rect(Rect2(-10.0, -9.0, 20.0, 4.0), GOLD_DARK, true)

	var dome := PackedVector2Array()
	for i in 15:
		var a := PI * float(i) / 14.0
		dome.append(Vector2(-9.5 * cos(a), -9.0 - 9.0 * sin(a)))
	draw_colored_polygon(dome, GOLD)

	draw_line(Vector2(0.0, -18.0), Vector2(0.0, -32.0), GOLD, 2.6, true)
	draw_circle(Vector2(0.0, -34.0), 2.6, GOLD)
	draw_line(Vector2(-4.0, -24.0), Vector2(4.0, -24.0), GOLD_DARK, 1.6, true)
	draw_line(Vector2(-3.0, -28.0), Vector2(3.0, -28.0), GOLD_DARK, 1.6, true)


## A gate: two posts carrying a lintel under a small pitched roof.
func _gate() -> void:
	draw_rect(Rect2(-17.0, -27.0, 4.0, 27.0), WOOD, true)
	draw_rect(Rect2(13.0, -27.0, 4.0, 27.0), WOOD, true)
	draw_rect(Rect2(-21.0, -33.0, 42.0, 6.0), WOOD_DARK, true)
	var roof := PackedVector2Array([
		Vector2(-25.0, -33.0), Vector2(25.0, -33.0), Vector2(0.0, -43.0)])
	draw_colored_polygon(roof, ROOF)
	draw_line(Vector2(-15.0, -18.0), Vector2(15.0, -18.0), WOOD, 1.8, true)


## A small grove marker: three trees of slightly different sizes.
func _forest() -> void:
	_tree(Vector2(-11.0, 0.0), 0.82)
	_tree(Vector2(11.0, 1.0), 0.78)
	_tree(Vector2(0.0, -2.0), 1.0)


func _tree(base: Vector2, s: float) -> void:
	draw_rect(Rect2(base.x - 1.6 * s, base.y - 12.0 * s, 3.2 * s, 12.0 * s),
			WOOD_DARK, true)
	var lower := PackedVector2Array([
		base + Vector2(-8.5 * s, -10.0 * s),
		base + Vector2(8.5 * s, -10.0 * s),
		base + Vector2(0.0, -24.0 * s)])
	draw_colored_polygon(lower, LEAF)
	var upper := PackedVector2Array([
		base + Vector2(-6.5 * s, -17.0 * s),
		base + Vector2(6.5 * s, -17.0 * s),
		base + Vector2(0.0, -31.0 * s)])
	draw_colored_polygon(upper, LEAF_DARK)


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


## A hut: walls filling the collision box, a door, and a thatch roof overhanging
## the top. Used for the scenery obstacles dotted around the region.
func _hut() -> void:
	var w := size_hint.x
	var h := size_hint.y
	draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), WALL, true)
	draw_rect(Rect2(-w * 0.12, h * 0.5 - h * 0.40, w * 0.24, h * 0.40), WOOD_DARK, true)
	var roof := PackedVector2Array([
		Vector2(-w * 0.62, -h * 0.5), Vector2(w * 0.62, -h * 0.5),
		Vector2(0.0, -h * 0.5 - h * 0.5)])
	draw_colored_polygon(roof, ROOF)


## A stand of trees filling the collision box, for the scenery groves.
func _grove() -> void:
	var w := size_hint.x
	var h := size_hint.y
	_tree(Vector2(-w * 0.30, h * 0.5), 0.05 * h + 0.45)
	_tree(Vector2(w * 0.28, h * 0.5), 0.045 * h + 0.40)
	_tree(Vector2(0.0, h * 0.5 - 2.0), 0.06 * h + 0.55)