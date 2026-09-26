extends Control

var _edit: LineEdit
var _submitted := ""

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.08, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_edit = LineEdit.new()
	_edit.position = Vector2(340, 310)
	_edit.size = Vector2(600, 100)
	_edit.placeholder_text = "type here"
	_edit.add_theme_font_size_override("font_size", 40)
	add_child(_edit)
	_edit.text_changed.connect(func(_t: String): _push())
	_edit.text_submitted.connect(func(t: String): _submitted = t; _push())
	_push()

func _process(_delta: float) -> void:
	_push()

func _push() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__kb=" + JSON.stringify({
		"text": _edit.text,
		"focus": _edit.has_focus(),
		"caret": _edit.caret_column,
		"editable": _edit.editable,
		"vk": _edit.virtual_keyboard_enabled,
		"submitted": _submitted,
	}))
	JavaScriptBridge.eval("window.__imeEngineText=" + JSON.stringify(_edit.text) + ";")

