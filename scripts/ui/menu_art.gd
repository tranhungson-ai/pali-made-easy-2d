extends Control

## Decorative front-page backdrop, after the notebooklm-debate design:
## parchment ground, two lotus blooms, and the five-colour Buddhist-flag spine.

const GROUND := Color("#F6E7D7")
const KIM := Color("#C08A2E")
const SON := Color("#B03A22")
const VO_TRUNG := Color("#FFF6E8")
const LINE := Color("#E2CBB2")

const FLAG_COLORS: Array[Color] = [
	Color("#1F4E8C"), Color("#D9A521"), Color("#B02440"),
	Color("#FFFFFF"), Color("#C25C1C"),
]

var _petal := PackedVector2Array()
var _frames_left := 120


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0
	_petal = _build_petal()


func _process(_delta: float) -> void:
	# The control lays out a frame or two after _ready; keep redrawing until
	# the rect is real so the art never renders with a stale size.
	if _frames_left > 0:
		_frames_left -= 1
		queue_redraw()


func _build_petal() -> PackedVector2Array:
	# The front page's petal path: origin -> tip (0,-168), control points
	# (±26,-52) / (±26,-118); sample both halves into a closed lens.
	var pts := PackedVector2Array()
	var steps := 14
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		pts.append(_cubic(Vector2.ZERO, Vector2(26, -52), Vector2(26, -118), Vector2(0, -168), t))
	for i in range(steps, -1, -1):
		var t := float(i) / float(steps)
		pts.append(_cubic(Vector2.ZERO, Vector2(-26, -52), Vector2(-26, -118), Vector2(0, -168), t))
	return pts


func _cubic(p0: Vector2, c1: Vector2, c2: Vector2, p1: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return p0 * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + p1 * t * t * t


func _draw() -> void:
	var r := get_rect()
	draw_rect(Rect2(Vector2.ZERO, r.size), GROUND)
	draw_rect(Rect2(Vector2(10, 10), r.size - Vector2(20, 20)), LINE, false, 1.5)

	var spine_x := r.size.x * 0.5
	var sy := r.size.y * 0.10
	for i in FLAG_COLORS.size():
		draw_rect(Rect2(spine_x - 5.0, sy + i * 36.0, 10.0, 26.0), FLAG_COLORS[i])

	_lotus(Vector2(r.size.x * 0.12, r.size.y * 0.62), 1.0)
	_lotus(Vector2(r.size.x * 0.88, r.size.y * 0.30), 0.8)


func _lotus(origin: Vector2, s: float) -> void:
	for rot in [-58.0, -30.0, 30.0, 58.0, 0.0]:
		draw_set_transform_matrix(Transform2D(deg_to_rad(rot), Vector2(s, s), 0.0, origin))
		draw_colored_polygon(_petal, VO_TRUNG)
		draw_polyline(_petal + PackedVector2Array([_petal[0]]), KIM, 1.6)
	# heart of the bloom, tighter petals in son red
	var t2 := Transform2D(0.0, Vector2(s * 0.56, s * 0.56), 0.0, origin)
	draw_set_transform_matrix(t2)
	for rot in [-32.0, 32.0, 0.0]:
		draw_set_transform_matrix(Transform2D(deg_to_rad(rot), Vector2(s * 0.56, s * 0.56), 0.0, origin))
		draw_colored_polygon(_petal, SON)
	draw_set_transform_matrix(Transform2D())
	# water arcs under the bloom
	for dy in [30.0, 58.0]:
		var pts := PackedVector2Array()
		for i in range(25):
			var t := float(i) / 24.0
			var x := -150.0 + 300.0 * t
			pts.append(origin + Vector2(x * s, dy * s + sin(t * PI) * -12.0 * s))
		draw_polyline(pts, Color(KIM, 0.55), 1.6)
