extends Control

## Title screen.  Also a live smoke test of the whole pipeline: the Pali sample
## line below only renders correctly if the theme font covers Latin Extended
## Additional, and the status line only shows real numbers if ContentDB parsed
## the curated lessons.

const Strings := preload("res://scripts/l10n/strings_vi.gd")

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
		lines.append("%d. %s — %d công đức, %d bài" % [
			i + 1,
			String(e.get("uid", "?")).substr(0, 8),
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
		# Google Identity Services lives in the page shell (head_include);
		# poll for the credential it leaves on window.__pali_token.
		_sign_in_requested = true
		JavaScriptBridge.eval("window.__pali_show_gis()", true)
		JavaScriptBridge.eval("google.accounts.id.prompt()", true)
		$Center/VBox/Status.text = "Chọn tài khoản Google trên khung đăng nhập…"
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