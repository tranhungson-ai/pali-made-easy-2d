extends Control

## Title screen.  Also a live smoke test of the whole pipeline: the Pali sample
## line below only renders correctly if the theme font covers Latin Extended
## Additional, and the status line only shows real numbers if ContentDB parsed
## the curated lessons.

const Strings := preload("res://scripts/l10n/strings_vi.gd")
const MenuArt := preload("res://scripts/ui/menu_art.gd")

const FONT_TITLE := preload("res://resources/fonts/literata-semibold.ttf")
const FONT_SANS := preload("res://resources/fonts/be-vietnam-pro-semibold.ttf")
const FONT_BODY := preload("res://resources/fonts/be-vietnam-pro-regular.ttf")
const FONT_PALI := preload("res://resources/fonts/literata-italic.ttf")

## Front-page palette, after the notebooklm-debate parchment design.
const INK := Color("#2A1C12")
const INK_SOFT := Color("#6E5039")
const INK_FAINT := Color("#97745C")
const GROUND := Color("#E4C9A6")   ## đất nung
const SURFACE := Color("#FDF7F0")
const SURFACE_2 := Color("#EDDCC8")
const LINE_STRONG := Color("#CBA987")
const KIM := Color("#C08A2E")   ## vàng lá — focus/hover viền, họa tiết sen

## Opening invocation from the textbook's front matter (page 11).  It contains
## ā and , so it doubles as a visible glyph check.
const PALI_SAMPLE := "Namo tassa Bhagavato Arahato Sammāsambuddhassa"

const WORLD_SCENE := "res://scenes/world/World.tscn"

## Set while the player is inside the web Google sign-in flow; _process polls
## the page shell for the credential.
var _sign_in_requested := false


func _ready() -> void:
	var vbox := $Center/VBox
	vbox.get_node("Title").text = Strings.t(Strings.TITLE)
	vbox.get_node("Subtitle").text = Strings.t(Strings.SUBTITLE)
	vbox.get_node("PaliSample").text = PALI_SAMPLE
	vbox.get_node("Buttons/StartButton").text = Strings.t(Strings.START)
	vbox.get_node("Buttons/ContinueButton").text = Strings.t(Strings.CONTINUE)
	vbox.get_node("Buttons/JournalButton").text = "Nhật ký"
	vbox.get_node("Buttons/LeaderboardButton").text = "Bảng xếp hạng"
	vbox.get_node("Buttons/LoginButton").text = "Đăng nhập Google"
	vbox.get_node("Buttons/QuitButton").text = Strings.t(Strings.QUIT)

	vbox.get_node("Buttons/StartButton").pressed.connect(_on_start)
	vbox.get_node("Buttons/ContinueButton").pressed.connect(_on_continue)
	vbox.get_node("Buttons/JournalButton").pressed.connect(_on_journal)
	vbox.get_node("Buttons/LeaderboardButton").pressed.connect(_on_leaderboard)
	vbox.get_node("Buttons/LoginButton").pressed.connect(_on_login)
	vbox.get_node("Buttons/QuitButton").pressed.connect(_on_quit)

	CloudSync.leaderboard_loaded.connect(_on_leaderboard_loaded)
	CloudSync.leaderboard_failed.connect(_on_leaderboard_failed)
	CloudSync.sync_state_changed.connect(_on_sync_state_changed)

	_refresh()
	_apply_style()
	if OS.has_feature("web"):
		var code := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('code') || ''", true))
		if code != "":
			JavaScriptBridge.eval("history.replaceState({}, '', location.pathname)", true)
			$Center/VBox/Status.text = "Đang xác thực Google…"
			CloudSync.sign_in_with_auth_code(code)


func _apply_style() -> void:
	# backdrop: parchment ground with the drawn lotus/spine art behind the UI
	var art := Control.new()
	art.set_script(MenuArt)
	art.name = "MenuArt"
	add_child(art)
	move_child(art, 1)   # above the plain Background rect, below the content
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	($Background as ColorRect).color = GROUND

	var vbox := $Center/VBox
	var title := vbox.get_node("Title") as Label
	title.add_theme_font_override("font", FONT_TITLE)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", INK)

	var subtitle := vbox.get_node("Subtitle") as Label
	subtitle.add_theme_font_override("font", FONT_SANS)
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", INK_SOFT)

	var pali := vbox.get_node("PaliSample") as Label
	pali.add_theme_font_override("font", FONT_PALI)
	pali.add_theme_font_size_override("font_size", 20)
	pali.add_theme_color_override("font_color", INK)

	var status := vbox.get_node("Status") as Label
	status.add_theme_font_override("font", FONT_BODY)
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", INK_FAINT)

	for node in vbox.get_node("Buttons").get_children():
		var b := node as Button
		b.add_theme_font_override("font", FONT_SANS)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK)
		b.add_theme_color_override("font_pressed_color", INK)
		b.add_theme_color_override("font_disabled_color", INK_FAINT)
		b.add_theme_stylebox_override("normal", _button_box(SURFACE, LINE_STRONG))
		b.add_theme_stylebox_override("hover", _button_box(SURFACE, KIM))
		b.add_theme_stylebox_override("pressed", _button_box(SURFACE_2, LINE_STRONG))
		b.add_theme_stylebox_override("focus", _button_box(SURFACE, KIM))
		b.add_theme_stylebox_override("disabled", _button_box(Color(SURFACE, 0.55), LINE_STRONG))


func _button_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1.5)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _refresh() -> void:
	var vbox := $Center/VBox
	vbox.get_node("Buttons/ContinueButton").disabled = not SaveSystem.has_save()

	var parts: Array[String] = []
	parts.append("%d bài học sẵn sàng" % ContentDB.ready_numbers.size())
	parts.append("%d bài tập có đáp án" % ContentDB.count_authored())
	if GameState.punna_total() > 0:
		parts.append("%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()])
	vbox.get_node("Status").text = " · ".join(parts)


func _on_start() -> void:
	GameState.reset_progress()
	_enter_game()


func _on_continue() -> void:
	if not GameState.load_progress():
		printerr("[menu] Continue pressed but the save could not be loaded")
		return
	_enter_game()


func _on_journal() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Journal.tscn")


func _on_quit() -> void:
	get_tree().quit()


func _on_leaderboard() -> void:
	$Center/VBox/Status.text = "Đang tải bảng xếp hạng…"

	# CloudSync fetches in the background; results land in
	# _on_leaderboard_loaded / _on_leaderboard_failed.
	CloudSync.fetch_leaderboard(5)


func _on_leaderboard_loaded(entries: Array) -> void:
	if entries.is_empty():
		$Center/VBox/Status.text = "Bảng xếp hạng: chưa có ai đồng bộ"
		return
	var lines: Array[String] = []
	for i in mini(entries.size(), 5):
		var e: Dictionary = entries[i]
		var who := String(e.get("email", ""))
		if who.is_empty():
			who = String(e.get("uid", "?")).substr(0, 8)
		lines.append("%d. %s — %d công đức, %d bài" % [
			i + 1,
			who,
			int(e.get("punna_total", 0)),
			int(e.get("lessons_completed", 0)),
		])
	$Center/VBox/Status.text = "\n".join(lines)


func _on_leaderboard_failed(reason: String) -> void:
	$Center/VBox/Status.text = "Bảng xếp hạng: chưa tải được (%s)" % reason


func _on_login() -> void:
	if CloudSync.is_authenticated():
		$Center/VBox/Status.text = "Đã đăng nhập: %s" % CloudSync.get_uid().substr(0, 8)
		return
	if OS.has_feature("web"):
		# Top-level OAuth redirect: no iframe, no FedCM, no popup dependency.
		$Center/VBox/Status.text = "Đang mở trang đăng nhập Google…"
		JavaScriptBridge.eval("window.__pali_start_oauth()", true)
		return
	$Center/VBox/Status.text = "Đăng nhập Google: cần cấu hình OAuth trên bản web — xem deploy/README.md"


func _process(_delta: float) -> void:
	if not _sign_in_requested:
		return
	var token: String = str(JavaScriptBridge.eval("window.__pali_token || ''", true))
	if token != "":
		_sign_in_requested = false
		JavaScriptBridge.eval("window.__pali_token = ''; window.__pali_hide_gis()", true)
		CloudSync.sign_in_with_id_token(token)


func _on_sync_state_changed(state: String) -> void:
	var login_button := $Center/VBox/Buttons/LoginButton as Button
	if CloudSync.is_authenticated():
		login_button.text = "Đã đăng nhập"
	elif state == "error" or state == "offline":
		login_button.text = "Đăng nhập Google"


func _enter_game() -> void:
	if ResourceLoader.exists(WORLD_SCENE):
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		# The world is built in a later phase; say so rather than doing nothing.
		print("[menu] world scene not built yet: %s" % WORLD_SCENE)
		_refresh()