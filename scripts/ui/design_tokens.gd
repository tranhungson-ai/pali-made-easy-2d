class_name DesignTokens
extends RefCounted

## Design System v2 (parchment) — single token source for light and dark modes.
## Reference: docs/decisions/0001-design-system-v2.md
## Baseline: notebooklm-debate parchment design.

# -----------------------------------------------------------------------------
# Typography Roles
# -----------------------------------------------------------------------------
const ROLE_PALI := "pali"
const ROLE_UI := "ui"
const ROLE_DISPLAY := "display"

# Font asset paths
const PATH_LITERATA_ITALIC := "res://resources/fonts/literata-italic.ttf"
const PATH_LITERATA_SEMIBOLD := "res://resources/fonts/literata-semibold.ttf"
const PATH_BVP_REGULAR := "res://resources/fonts/be-vietnam-pro-regular.ttf"
const PATH_BVP_SEMIBOLD := "res://resources/fonts/be-vietnam-pro-semibold.ttf"
const PATH_PALI_FALLBACK := "res://resources/theme/pali_font.tres"

# Cached fonts (initialized on first access)
static var _font_pali: FontVariation = null
static var _font_pali_bold: FontVariation = null
static var _font_ui: Font = null
static var _font_ui_bold: Font = null
static var _font_display: FontVariation = null

# -----------------------------------------------------------------------------
# Token Palettes
# -----------------------------------------------------------------------------
# Light palette: ground #F6E7D7, Buddhist flag colors, lacquer accents, status colors.
const LIGHT_PALETTE: Dictionary = {
	"ground": Color("#F6E7D7"),
	"surface": Color("#FDF7F0"),
	"surface_2": Color("#EDDCC8"),
	"ink": Color("#2A1C12"),
	"ink_soft": Color("#6E5039"),
	"ink_faint": Color("#97745C"),
	"line": Color("#E2CBB2"),
	"line_strong": Color("#CBA987"),
	"nila": Color("#1F4E8C"),
	"pita": Color("#D9A521"),
	"lohita": Color("#B02440"),
	"odata": Color("#FFFFFF"),
	"manjittha": Color("#C25C1C"),
	"kim": Color("#C08A2E"),
	"son": Color("#B03A22"),
	"vo_trung": Color("#FFF6E8"),
	"ok": Color("#2A6B45"),
	"bad": Color("#96201F"),
	"lotus_heart": Color("#C98A4B"),
	"lotus_petal": Color("#D9A94E"),
}

# Dark palette: full dark scheme matching 0001-design-system-v2.md.
const DARK_PALETTE: Dictionary = {
	"ground": Color("#1A110C"),
	"surface": Color("#241811"),
	"surface_2": Color("#2E2017"),
	"ink": Color("#F5E7D8"),
	"ink_soft": Color("#BFA28B"),
	"ink_faint": Color("#907563"),
	"line": Color("#3D2A1E"),
	"line_strong": Color("#543A28"),
	"nila": Color("#6FA3E8"),
	"pita": Color("#EFC44E"),
	"lohita": Color("#E4667C"),
	"odata": Color("#F5E7D8"),
	"manjittha": Color("#F0954A"),
	"kim": Color("#DCB45C"),
	"son": Color("#E0704F"),
	"vo_trung": Color("#F3E9D8"),
	"ok": Color("#6FC79A"),
	"bad": Color("#E58585"),
	"lotus_heart": Color("#D48A4E"),
	"lotus_petal": Color("#E5B85C"),
}

# Ordered Buddhist flag strip keys: nila (blue), pita (yellow), lohita (red), odata (white), manjittha (orange)
const FLAG_TOKEN_KEYS: Array[String] = [
	"nila",
	"pita",
	"lohita",
	"odata",
	"manjittha",
]


# -----------------------------------------------------------------------------
# Mode & Palette Lookup
# -----------------------------------------------------------------------------

## Returns true if OS dark mode is active. Safe for headless mode (returns false).
static func is_dark_mode() -> bool:
	if DisplayServer.has_method("is_dark_mode"):
		return DisplayServer.is_dark_mode()
	return false


## Resolves boolean dark mode from an optional variant argument.
static func _resolve_dark(is_dark: Variant = null) -> bool:
	if is_dark != null:
		return bool(is_dark)
	return is_dark_mode()


## Returns the active palette dictionary (LIGHT_PALETTE or DARK_PALETTE).
static func get_palette(is_dark: Variant = null) -> Dictionary:
	return DARK_PALETTE if _resolve_dark(is_dark) else LIGHT_PALETTE


## Normalizes token key (supports snake_case and kebab-case).
static func _normalize_key(key: String) -> String:
	return key.strip_edges().to_lower().replace("-", "_")


## Returns Color for the given token name and mode.
## Falls back to Color.WHITE if key not found.
static func get_color(token_name: String, is_dark: Variant = null) -> Color:
	var palette := get_palette(is_dark)
	var key := _normalize_key(token_name)
	if palette.has(key):
		return palette[key]
	push_warning("DesignTokens: unknown token '%s'" % token_name)
	return Color.WHITE


## Alias for get_color.
static func get_token(token_name: String, is_dark: Variant = null) -> Color:
	return get_color(token_name, is_dark)


## Returns the Buddhist 5-color flag strip for the active mode.
static func get_flag_colors(is_dark: Variant = null) -> Array[Color]:
	var palette := get_palette(is_dark)
	var flag: Array[Color] = [
		palette["nila"],
		palette["pita"],
		palette["lohita"],
		palette["odata"],
		palette["manjittha"],
	]
	return flag


# -----------------------------------------------------------------------------
# Typography Lookup
# -----------------------------------------------------------------------------

static func _init_fonts() -> void:
	if _font_pali != null:
		return

	var pali_fallback: Font = load(PATH_PALI_FALLBACK)
	var lit_italic: Font = load(PATH_LITERATA_ITALIC)
	var lit_semibold: Font = load(PATH_LITERATA_SEMIBOLD)

	# Pali role: Literata with Segoe UI fallback (covers 51 Pali chars including ‟)
	_font_pali = FontVariation.new()
	_font_pali.base_font = lit_italic
	if pali_fallback != null:
		var fb: Array[Font] = [pali_fallback]
		_font_pali.fallbacks = fb

	_font_pali_bold = FontVariation.new()
	_font_pali_bold.base_font = lit_semibold
	if pali_fallback != null:
		var fb: Array[Font] = [pali_fallback]
		_font_pali_bold.fallbacks = fb

	# UI role: Be Vietnam Pro (Vietnamese / UI text)
	_font_ui = load(PATH_BVP_REGULAR)
	_font_ui_bold = load(PATH_BVP_SEMIBOLD)

	# Display role: Literata SemiBold (titles / headers)
	_font_display = FontVariation.new()
	_font_display.base_font = lit_semibold
	if pali_fallback != null:
		var fb: Array[Font] = [pali_fallback]
		_font_display.fallbacks = fb


## Returns the Font for a given typography role.
## Roles: ROLE_PALI ("pali"), ROLE_UI ("ui"), ROLE_DISPLAY ("display").
static func get_font(role: String, bold: bool = false) -> Font:
	_init_fonts()
	var r := _normalize_key(role)
	match r:
		ROLE_PALI, "pali_italic":
			return _font_pali_bold if bold else _font_pali
		"pali_bold":
			return _font_pali_bold
		ROLE_UI:
			return _font_ui_bold if bold else _font_ui
		"ui_bold":
			return _font_ui_bold
		ROLE_DISPLAY, "display_bold":
			return _font_display
		_:
			push_warning("DesignTokens: unknown font role '%s', falling back to ui" % role)
			return _font_ui


## Alias for get_font.
static func get_font_by_role(role: String, bold: bool = false) -> Font:
	return get_font(role, bold)


# -----------------------------------------------------------------------------
# UI / Control Styling Helpers
# -----------------------------------------------------------------------------

## Builds a flat StyleBox with standard parchment styling.
static func button_box(bg: Color, border: Color, corner_radius: int = 12, border_width: float = 1.5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


## Returns a themed Button StyleBox for a given state (normal, hover, pressed, focus, disabled).
static func get_button_stylebox(state: String, is_dark: Variant = null) -> StyleBoxFlat:
	var surface := get_color("surface", is_dark)
	var surface_2 := get_color("surface_2", is_dark)
	var line_strong := get_color("line_strong", is_dark)
	var kim := get_color("kim", is_dark)

	match state.to_lower():
		"normal":
			return button_box(surface, line_strong)
		"hover":
			return button_box(surface, kim)
		"pressed":
			return button_box(surface_2, line_strong)
		"focus":
			return button_box(surface, kim)
		"disabled":
			return button_box(Color(surface, 0.55), line_strong)
		_:
			return button_box(surface, line_strong)


## Applies complete parchment button styling (font, font colors, and styleboxes) to a Button.
static func apply_button_style(button: Button, is_dark: Variant = null) -> void:
	var ink := get_color("ink", is_dark)
	var ink_faint := get_color("ink_faint", is_dark)

	button.add_theme_font_override("font", get_font(ROLE_UI, true))
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_color_override("font_focus_color", ink)
	button.add_theme_color_override("font_disabled_color", ink_faint)

	button.add_theme_stylebox_override("normal", get_button_stylebox("normal", is_dark))
	button.add_theme_stylebox_override("hover", get_button_stylebox("hover", is_dark))
	button.add_theme_stylebox_override("pressed", get_button_stylebox("pressed", is_dark))
	button.add_theme_stylebox_override("focus", get_button_stylebox("focus", is_dark))
	button.add_theme_stylebox_override("disabled", get_button_stylebox("disabled", is_dark))


# -----------------------------------------------------------------------------
# Touch Target Tokens & Helpers (ADR 0004)
# -----------------------------------------------------------------------------
const MIN_TOUCH_SIZE := Vector2(48, 48)


## Ensures a Button honours the minimum touch target size (48x48) for mobile play.
static func apply_min_touch_size(button: Button) -> void:
	button.custom_minimum_size = Vector2(
		maxf(button.custom_minimum_size.x, MIN_TOUCH_SIZE.x),
		maxf(button.custom_minimum_size.y, MIN_TOUCH_SIZE.y)
	)


## Applies label styling (font, size, color) to a Label node.
static func apply_label_style(
	label: Label,
	role: String = ROLE_UI,
	color_token: String = "ink",
	size: int = 16,
	bold: bool = false,
	is_dark: Variant = null
) -> void:
	label.add_theme_font_override("font", get_font(role, bold))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", get_color(color_token, is_dark))


# -----------------------------------------------------------------------------
# Responsive Layout Tokens (ADR 0005)
# -----------------------------------------------------------------------------

## Returns horizontal margin scaled to viewport width, clamped to [12, 64] logic px.
## Returns ~58 at 1280 logic px width and <= 20 at 366 logic px width.
static func get_responsive_horizontal_margin(viewport_width: float = -1.0) -> int:
	var w := viewport_width
	if w <= 0.0:
		var main_loop := Engine.get_main_loop()
		if main_loop is SceneTree and (main_loop as SceneTree).root:
			w = (main_loop as SceneTree).root.get_visible_rect().size.x
		else:
			w = 1280.0
	var margin := 18.0 + (w - 366.0) * (58.0 - 18.0) / (1280.0 - 366.0)
	return roundi(clampf(margin, 12.0, 64.0))


## Alias for get_responsive_horizontal_margin.
static func responsive_horizontal_margin(viewport_width: float = -1.0) -> int:
	return get_responsive_horizontal_margin(viewport_width)

