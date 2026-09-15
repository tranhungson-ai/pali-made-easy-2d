extends Control

## Front-page backdrop, after the notebooklm-debate design, "trang nghiêm":
## terracotta ground, two SYMMETRIC subdued lotus blooms, and the Buddhist
## five-colour flag strip flush against the left edge.

const GROUND := Color("#E4C9A6")          ## đất nung
const KIM := Color("#C08A2E")
const SON := Color("#B03A22")
const VO_TRUNG := Color("#FFF6E8")
const LINE := Color("#E2CBB2")

const FLAG_COLORS: Array[Color] = [
	Color("#3D7BD9"), Color("#F5C518"), Color("#E0445C"),
	Color("#FFFFFF"), Color("#F08A3C"),
]

var _petal := PackedVector2Array()
var _frames_left := 120


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0
	_petal = _build_petal()


func _process(_delta: float) -> void:
	if _frames_left > 0:
		_frames_left -= 1
		queue_redraw()


func _build_petal() -> PackedVector2Array:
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

	# Dải cờ ngũ sắc — sát mép trái, trải từ trên xuống (trang nghiêm).
	var fh := r.size.y * 0.15
	for i in FLAG_COLORS.size():
		draw_rect(Rect2(0.0, r.size.y * 0.08 + i * fh, 12.0, fh), FLAG_COLORS[i])

	# Hoa sen đối xứng hai bên, hoạ tiết chìm (mờ, trang nhã).
	_lotus(Vector2(r.size.x * 0.115, r.size.y * 0.96), 0.9, 1.0)
	_lotus(Vector2(r.size.x * 0.885, r.size.y * 0.96), 0.9, -1.0)


func _lotus(origin: Vector2, s: float, flip: float) -> void:
	var veil := Color(VO_TRUNG, 0.0)
	var kim_soft := Color(KIM, 0.55)
	var son_soft := Color('#C98A4B', 0.75)
	for rot in [-58.0, -30.0, 30.0, 58.0, 0.0]:
		draw_set_transform_matrix(Transform2D(deg_to_rad(rot), Vector2(s * flip, s), 0.0, origin))
		draw_colored_polygon(_petal, veil)
		draw_polyline(_petal + PackedVector2Array([_petal[0]]), Color("#D9A94E"), 2.0)
	for rot in [-32.0, 32.0, 0.0]:
		draw_set_transform_matrix(Transform2D(deg_to_rad(rot), Vector2(s * 0.56 * flip, s * 0.56), 0.0, origin))
		draw_colored_polygon(_petal, son_soft)
	draw_set_transform_matrix(Transform2D())
	for dy in [30.0, 58.0]:
		var pts := PackedVector2Array()
		for i in range(25):
			var t := float(i) / 24.0
			pts.append(origin + Vector2(-150.0 * s * flip + 300.0 * s * t * flip,
					dy * s + sin(t * PI) * -12.0 * s))
		draw_polyline(pts, Color(KIM, 0.4), 1.4)
