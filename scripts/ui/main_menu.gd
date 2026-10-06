extends Control

## Title screen.  Also a live smoke test of the whole pipeline: the Pali sample
## line below only renders correctly if the theme font covers Latin Extended
## Additional, and the status line only shows real numbers if ContentDB parsed
## the curated lessons.

const Strings := preload("res://scripts/l10n/strings_vi.gd")
const MenuArt := preload("res://scripts/ui/menu_art.gd")

const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

## Opening invocation from the textbook's front matter (page 11).  It contains
## ā and , so it doubles as a visible glyph check.
const PALI_SAMPLE := "Namo tassa Bhagavato Arahato Sammāsambuddhassa"

const WORLD_SCENE := "res://scenes/world/World.tscn"

## Set while the player is inside the web Google sign-in flow; _process polls
## the page shell for the credential.
var _sign_in_requested := false
var _cached_email := ""
var _notice := ""


func _get_authenticated_email() -> String:
	var email := CloudSync.get_email()
	if not email.is_empty():
		return email

	if not _cached_email.is_empty():
		return _cached_email

	return ""


func _update_auth_ui() -> void:
	var vbox := $Margin/Center/VBox
	var login_button := vbox.get_node_or_null("Buttons/LoginButton") as Button
	var auth_notice := vbox.get_node_or_null("AuthNotice") as Label
	if auth_notice == null or login_button == null:
		return

	if CloudSync.is_authenticated():
		login_button.text = "Đã đăng nhập"
		DesignTokens.apply_button_style(login_button)
		var who := _get_authenticated_email()
		if not who.is_empty():
			auth_notice.text = "Đã đăng nhập: %s" % who
		else:
			auth_notice.text = "Đã đăng nhập"
		auth_notice.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))
	else:
		login_button.text = "Đăng nhập Google"
		# Make signed out noticeable with son emphasis token (WCAG AA compliant on parchment ground)
		var surface := DesignTokens.get_color("surface")
		var son := DesignTokens.get_color("son")
		login_button.add_theme_stylebox_override("normal", DesignTokens.button_box(surface, son))
		login_button.add_theme_color_override("font_color", son)
		login_button.add_theme_color_override("font_hover_color", son)
		login_button.add_theme_color_override("font_focus_color", son)

		# State the benefit: enables forgiving grading of free-form answers
		auth_notice.text = "Chưa đăng nhập — Đăng nhập để bật chấm điểm linh hoạt cho câu tự do."
		auth_notice.add_theme_color_override("font_color", son)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_responsive_margins()


func _update_responsive_margins() -> void:
	var margin := get_node_or_null("Margin") as MarginContainer
	if margin == null or not is_inside_tree():
		return
	var vp_w := size.x if size.x > 0 else get_viewport_rect().size.x
	var h_margin := DesignTokens.get_responsive_horizontal_margin(vp_w)
	var v_margin := roundi(h_margin * 48.0 / 64.0)
	var v_bar_w := 0
	var center := get_node_or_null("Margin/Center") as ScrollContainer
	if center != null:
		var v_bar := center.get_v_scroll_bar()
		if v_bar != null and v_bar.is_visible():
			v_bar_w = roundi(v_bar.size.x)
	margin.add_theme_constant_override("margin_left", h_margin + v_bar_w)
	margin.add_theme_constant_override("margin_right", h_margin)
	margin.add_theme_constant_override("margin_top", v_margin)
	margin.add_theme_constant_override("margin_bottom", v_margin)


func _ready() -> void:
	var center := get_node_or_null("Margin/Center") as ScrollContainer
	if center != null:
		var v_bar := center.get_v_scroll_bar()
		if v_bar != null:
			v_bar.visibility_changed.connect(_update_responsive_margins)
	_update_responsive_margins()

	var vbox := $Margin/Center/VBox
	vbox.get_node("Title").text = Strings.t(Strings.TITLE)
	vbox.get_node("Subtitle").text = Strings.t(Strings.SUBTITLE)
	vbox.get_node("PaliSample").text = PALI_SAMPLE
	vbox.get_node("Buttons/StartButton").text = Strings.t(Strings.START)
	vbox.get_node("Buttons/ContinueButton").text = Strings.t(Strings.CONTINUE)
	vbox.get_node("Buttons/JournalButton").text = "Nhật ký"
	vbox.get_node("Buttons/LeaderboardButton").text = "Bảng xếp hạng"
	vbox.get_node("Buttons/LoginButton").text = "Đăng nhập Google"
	vbox.get_node("Buttons/LlmStatusButton").text = "Trạng thái LLM"
	vbox.get_node("Buttons/QuitButton").text = Strings.t(Strings.QUIT)

	vbox.get_node("Buttons/StartButton").pressed.connect(_on_start)
	vbox.get_node("Buttons/ContinueButton").pressed.connect(_on_continue)
	vbox.get_node("Buttons/JournalButton").pressed.connect(_on_journal)
	vbox.get_node("Buttons/LeaderboardButton").pressed.connect(_on_leaderboard)
	vbox.get_node("Buttons/LoginButton").pressed.connect(_on_login)
	vbox.get_node("Buttons/LlmStatusButton").pressed.connect(_on_llm_status)
	vbox.get_node("Buttons/QuitButton").pressed.connect(_on_quit)

	var touch_btn := Button.new()
	touch_btn.name = "TouchUiButton"
	_update_touch_btn_text(touch_btn)
	touch_btn.pressed.connect(func():
		GameState.touch_ui = (GameState.touch_ui + 1) % 3
		GameState.save_progress()
		_update_touch_btn_text(touch_btn)
		var tc := get_node_or_null("/root/TouchControls")
		if tc != null and tc.has_method("update_visibility"):
			tc.update_visibility()
	)
	var buttons_box := vbox.get_node("Buttons")
	var quit_node := buttons_box.get_node_or_null("QuitButton")
	buttons_box.add_child(touch_btn)
	if quit_node != null:
		buttons_box.move_child(touch_btn, quit_node.get_index())

	CloudSync.leaderboard_loaded.connect(_on_leaderboard_loaded)
	CloudSync.leaderboard_failed.connect(_on_leaderboard_failed)
	CloudSync.sync_state_changed.connect(_on_sync_state_changed)


	_refresh()
	_apply_style()
	if OS.has_feature("web"):
		var code := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('code') || ''", true))
		if code != "":
			JavaScriptBridge.eval("history.replaceState({}, '', location.pathname)", true)
			$Margin/Center/VBox/Status.text = "Đang xác thực Google…"
			CloudSync.sign_in_with_auth_code(code)


func _apply_style() -> void:
	# backdrop: parchment ground with the drawn lotus/spine art behind the UI
	var art := Control.new()
	art.set_script(MenuArt)
	art.name = "MenuArt"
	add_child(art)
	move_child(art, 1)   # above the plain Background rect, below the content
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	($Background as ColorRect).color = DesignTokens.get_color("ground")

	var vbox := $Margin/Center/VBox
	var title := vbox.get_node("Title") as Label
	title.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_DISPLAY))
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", DesignTokens.get_color("ink"))

	var subtitle := vbox.get_node("Subtitle") as Label
	subtitle.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI, true))
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))

	var pali := vbox.get_node("PaliSample") as Label
	pali.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_PALI))
	pali.add_theme_font_size_override("font_size", 20)
	pali.add_theme_color_override("font_color", DesignTokens.get_color("ink"))

	var status := vbox.get_node("Status") as Label
	status.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_color_override("font_color", DesignTokens.get_color("ink_soft"))

	for node in vbox.get_node("Buttons").get_children():
		var b := node as Button
		DesignTokens.apply_button_style(b)
		DesignTokens.apply_min_touch_size(b)

	var auth_notice := vbox.get_node_or_null("AuthNotice") as Label
	if auth_notice == null:
		auth_notice = Label.new()
		auth_notice.name = "AuthNotice"
		auth_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		auth_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(auth_notice)
	auth_notice.add_theme_font_override("font", DesignTokens.get_font(DesignTokens.ROLE_UI))
	auth_notice.add_theme_font_size_override("font_size", 14)

	_update_auth_ui()


func _refresh() -> void:
	var vbox := $Margin/Center/VBox
	var has_save := GameState.has_usable_save()
	vbox.get_node("Buttons/ContinueButton").disabled = not has_save
	vbox.get_node("Buttons/StartButton").visible = not has_save
	var touch_btn := vbox.get_node_or_null("Buttons/TouchUiButton") as Button
	if touch_btn != null:
		_update_touch_btn_text(touch_btn)

	var parts: Array[String] = []
	parts.append("%d bài học sẵn sàng" % ContentDB.ready_numbers.size())
	parts.append("%d bài tập có đáp án" % ContentDB.count_authored())
	if GameState.punna_total() > 0:
		parts.append("%s: %d" % [Strings.t(Strings.PUNNA_LABEL), GameState.punna_total()])
	vbox.get_node("Status").text = _notice if not _notice.is_empty() else " · ".join(parts)
	_update_auth_ui()


func _on_start() -> void:
	_notice = ""
	if GameState.has_usable_save():
		return
	GameState.reset_progress()
	_enter_game()


func _on_continue() -> void:
	if not GameState.load_progress():
		printerr("[menu] Continue pressed but the save could not be loaded")
		_notice = Strings.t(Strings.ERR_SAVE_LOAD_FAILED)
		_refresh()
		return
	_notice = ""
	_enter_game()


func _on_journal() -> void:
	_notice = ""
	get_tree().change_scene_to_file("res://scenes/ui/Journal.tscn")


func _on_quit() -> void:
	_notice = ""
	get_tree().quit()


func _on_leaderboard() -> void:
	_notice = ""
	$Margin/Center/VBox/Status.text = "Đang tải bảng xếp hạng…"

	# CloudSync fetches in the background; results land in
	# _on_leaderboard_loaded / _on_leaderboard_failed.
	CloudSync.fetch_leaderboard(5)


func _on_leaderboard_loaded(entries: Array) -> void:
	_notice = ""
	if entries.is_empty():
		$Margin/Center/VBox/Status.text = "Bảng xếp hạng: chưa có ai đồng bộ"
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
	$Margin/Center/VBox/Status.text = "\n".join(lines)

	var my_uid := CloudSync.get_uid()
	if not my_uid.is_empty():
		for entry in entries:
			if typeof(entry) == TYPE_DICTIONARY and String(entry.get("uid", "")) == my_uid:
				var em := String(entry.get("email", "")).strip_edges()
				if not em.is_empty():
					_cached_email = em
					_update_auth_ui()
					break


func _on_leaderboard_failed(reason: String) -> void:
	_notice = ""
	$Margin/Center/VBox/Status.text = "Bảng xếp hạng: chưa tải được (%s)" % reason


func _on_login() -> void:
	_notice = ""
	if CloudSync.is_authenticated():
		var who := _get_authenticated_email()
		$Margin/Center/VBox/Status.text = "Đã đăng nhập: %s" % who
		_update_auth_ui()
		return
	if OS.has_feature("web"):
		# Top-level OAuth redirect: no iframe, no FedCM, no popup dependency.
		$Margin/Center/VBox/Status.text = "Đang mở trang đăng nhập Google…"
		JavaScriptBridge.eval("window.__pali_start_oauth()", true)
		return
	$Margin/Center/VBox/Status.text = "Đăng nhập Google: cần cấu hình OAuth trên bản web — xem deploy/README.md"


func _on_llm_status() -> void:
	_notice = ""
	$Margin/Center/VBox/Status.text = "Đang kiểm tra LLM…"

	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS:
				$Margin/Center/VBox/Status.text = "Không kết nối được máy chủ"
				return
			if response_code != 200:
				$Margin/Center/VBox/Status.text = "Máy chủ trả %d" % response_code
				return
			var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
			if typeof(parsed) != TYPE_DICTIONARY:
				$Margin/Center/VBox/Status.text = "Không kết nối được máy chủ"
				return
			var data: Dictionary = parsed
			if bool(data.get("ok", false)):
				var model := String(data.get("model", ""))
				var ms := int(data.get("ms", 0))
				$Margin/Center/VBox/Status.text = "LLM hoạt động · %s · %d ms" % [model, ms]
			else:
				var reason := String(data.get("reason", ""))
				if reason == "no_key":
					$Margin/Center/VBox/Status.text = "LLM lỗi · không có API key"
				else:
					$Margin/Center/VBox/Status.text = "LLM lỗi · %s" % reason
	)

	var err := http.request(CloudSync.api_base() + "/llm-status", PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		$Margin/Center/VBox/Status.text = "Không kết nối được máy chủ"


func _process(_delta: float) -> void:
	if not _sign_in_requested:
		return
	var token: String = str(JavaScriptBridge.eval("window.__pali_token || ''", true))
	if token != "":
		_sign_in_requested = false
		JavaScriptBridge.eval("window.__pali_token = ''; window.__pali_hide_gis()", true)
		CloudSync.sign_in_with_id_token(token)


func _on_sync_state_changed(_state: String) -> void:
	_update_auth_ui()
	_refresh()


func _enter_game() -> void:
	if ResourceLoader.exists(WORLD_SCENE):
		get_tree().change_scene_to_file(WORLD_SCENE)
	else:
		# The world is built in a later phase; say so rather than doing nothing.
		print("[menu] world scene not built yet: %s" % WORLD_SCENE)
		_refresh()


func _update_touch_btn_text(btn: Button) -> void:
	match GameState.touch_ui:
		1:
			btn.text = "Cảm ứng: Bật"
		2:
			btn.text = "Cảm ứng: Tắt"
		_:
			btn.text = "Cảm ứng: Tự động"