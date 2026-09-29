extends Node

## UiScale — Single authority for UI scaling across screen sizes (ADR 0005).
##
## Computes and sets get_tree().root.content_scale_factor based on viewport and device,
## gating on mobile touch or portrait aspect ratio, with a desktop fallback of 1.0.
## Publishes window.__uiMetrics on web for Playwright and QA validation.

const BASE_W: float = 1280.0
const TARGET_PX: float = 18.0
const BASE_FONT_PX: float = 16.0
const CAP: float = 3.6

var current_scale_factor: float = 1.0


func _ready() -> void:
	update_scale()
	get_tree().root.size_changed.connect(_on_size_changed)


func _on_size_changed() -> void:
	update_scale()


func update_scale() -> void:
	var dpr: float = 1.0
	var css_w: float = BASE_W
	var css_h: float = 720.0
	var is_touch: bool = DisplayServer.is_touchscreen_available()

	if OS.has_feature("web"):
		var js_dpr = JavaScriptBridge.eval("window.devicePixelRatio")
		if js_dpr != null and float(js_dpr) > 0.0:
			dpr = float(js_dpr)

		var js_w = JavaScriptBridge.eval("window.innerWidth")
		var js_h = JavaScriptBridge.eval("window.innerHeight")
		if js_w != null and float(js_w) > 0.0:
			css_w = float(js_w)
		if js_h != null and float(js_h) > 0.0:
			css_h = float(js_h)

		var js_touch = JavaScriptBridge.eval("Boolean(('ontouchstart' in window) || (navigator.maxTouchPoints > 0))")
		if js_touch != null and bool(js_touch):
			is_touch = true
	else:
		var win_size := DisplayServer.window_get_size()
		if win_size.x > 0 and win_size.y > 0:
			css_w = float(win_size.x)
			css_h = float(win_size.y)
		else:
			var root_size := get_tree().root.size
			css_w = float(root_size.x) if root_size.x > 0 else BASE_W
			css_h = float(root_size.y) if root_size.y > 0 else 720.0

	var gate: bool = is_touch or (css_h > css_w)
	var factor: float = 1.0
	if gate and css_w < BASE_W:
		factor = clampf((BASE_W * TARGET_PX) / (css_w * BASE_FONT_PX), 1.0, CAP)
	else:
		factor = 1.0

	current_scale_factor = factor
	get_tree().root.content_scale_factor = factor

	var css_per_logic: float = factor * (css_w / BASE_W)
	var font_css_px: float = BASE_FONT_PX * css_per_logic
	var touch_css_px: float = 48.0 * css_per_logic

	if OS.has_feature("web"):
		var vp_size := get_tree().root.get_visible_rect().size
		var metrics: Dictionary = {
			"content_scale_factor": factor,
			"viewport": {
				"w": vp_size.x,
				"h": vp_size.y,
			},
			"window": {
				"w": css_w * dpr,
				"h": css_h * dpr,
			},
			"devicePixelRatio": dpr,
			"base_font_px": BASE_FONT_PX,
			"target_px": TARGET_PX,
			"font_css_px": font_css_px,
			"touch_css_px": touch_css_px,
		}
		var json_str := JSON.stringify(metrics)
		JavaScriptBridge.eval("window.__uiMetrics = " + json_str + ";")
