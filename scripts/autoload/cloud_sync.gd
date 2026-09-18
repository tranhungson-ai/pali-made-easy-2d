extends Node

## Cloud sync service for Pali Made Easy (save backup and sync).
##
## Autoload name: `CloudSync`.
##
## Local-first architecture: `SaveSystem` remains the single authority and writer
## of the local save. This autoload provides cloud sync against the backend API,
## authenticating with Google ID tokens, pushing save data, and safely pulling
## down remote saves with a hard data-loss protection gate.

const API_BASE := "http://127.0.0.1:8080"
const SCHEMA_VERSION := 1

signal signed_in(uid: String)
signal sync_state_changed(state: String)
signal sync_warning(message: String)
signal leaderboard_loaded(entries: Array)
signal leaderboard_failed(reason: String)

var _api_base: String = API_BASE
var _current_id_token: String = ""
var _current_uid: String = ""
var _current_email: String = ""
var _last_synced_at: String = ""
var _is_busy: bool = false


func _ready() -> void:
	var env_base := OS.get_environment("PALI_API_BASE").strip_edges()
	if not env_base.is_empty():
		_api_base = env_base.rstrip("/")
	elif OS.has_feature("web"):
		# Web builds cannot read environment variables; the live stack URL is
		# baked in. Desktop keeps the local backend unless PALI_API_BASE is set.
		_api_base = "https://pali-api-742310641350.asia-southeast1.run.app".rstrip("/")
	sync_state_changed.emit("offline")


## Returns current authentication status.
func is_authenticated() -> bool:
	return not _current_id_token.is_empty() and not _current_uid.is_empty()


## Returns the authenticated user's ID, or an empty string.
func get_uid() -> String:
	return _current_uid


## Returns the authenticated user's email, or an empty string.
func get_email() -> String:
	return _current_email


## Authenticates against backend using a Google ID token.
func sign_in_with_id_token(id_token: String) -> void:
	if id_token.strip_edges().is_empty():
		push_warning("CloudSync: empty id_token provided")
		sync_state_changed.emit("error")
		return

	_current_id_token = id_token
	sync_state_changed.emit("syncing")

	var http := HTTPRequest.new()
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				push_warning("CloudSync: authentication failed with code %d" % response_code)
				_current_id_token = ""
				_current_uid = ""
				_current_email = ""
				sync_state_changed.emit("error")
				return

			var response_text := body.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(response_text)
			if typeof(parsed) != TYPE_DICTIONARY:
				push_warning("CloudSync: authentication response was not valid JSON")
				sync_state_changed.emit("error")
				return

			var data: Dictionary = parsed
			var uid: String = String(data.get("uid", ""))
			if uid.is_empty():
				push_warning("CloudSync: missing uid in auth response")
				sync_state_changed.emit("error")
				return

			_current_uid = uid
			_current_email = String(data.get("email", "")).strip_edges()
			signed_in.emit(uid)
			sync_state_changed.emit("synced")
	)

	var headers := PackedStringArray([
		"Authorization: Bearer " + _current_id_token,
		"Accept: application/json"
	])
	var err := http.request(_api_base + "/auth/verify", headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		push_error("CloudSync: failed to initiate auth request: %s" % error_string(err))
		sync_state_changed.emit("error")


## Pushes local save data to backend. Data typically comes from GameState.to_dict().
func push_save(data: Dictionary) -> void:
	if not is_authenticated():
		push_warning("CloudSync: push_save called while not authenticated")
		sync_state_changed.emit("offline")
		return

	if data.is_empty():
		push_warning("CloudSync: push_save called with empty data")
		sync_state_changed.emit("error")
		return

	sync_state_changed.emit("syncing")

	var http := HTTPRequest.new()
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				push_warning("CloudSync: push_save failed with code %d" % response_code)
				sync_state_changed.emit("error")
				return

			var response_text := body.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(response_text)
			if typeof(parsed) == TYPE_DICTIONARY:
				var resp_dict: Dictionary = parsed
				var updated_at: String = String(resp_dict.get("updated_at", ""))
				if not updated_at.is_empty():
					_last_synced_at = updated_at

			sync_state_changed.emit("synced")
	)

	var payload_text := JSON.stringify(data)
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _current_id_token
	])

	var err := http.request(_api_base + "/save", headers, HTTPClient.METHOD_POST, payload_text)
	if err != OK:
		http.queue_free()
		push_error("CloudSync: failed to initiate push request: %s" % error_string(err))
		sync_state_changed.emit("error")


## Pulls cloud save, enforces the safety gate, and applies newer data via SaveSystem.
func pull_save() -> void:
	if not is_authenticated():
		push_warning("CloudSync: pull_save called while not authenticated")
		sync_state_changed.emit("offline")
		return

	sync_state_changed.emit("syncing")

	var http := HTTPRequest.new()
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS:
				push_warning("CloudSync: pull_save network request failed")
				sync_state_changed.emit("error")
				return

			if response_code == 404:
				# No remote save exists yet - treat as synced with clean baseline
				sync_state_changed.emit("synced")
				return

			if response_code != 200:
				push_warning("CloudSync: pull_save failed with code %d" % response_code)
				sync_state_changed.emit("error")
				return

			var response_text := body.get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(response_text)

			# HARD SAFETY GATE:
			# Remote payload MUST be a Dictionary with schema_version == 1 AND non-empty punna key.
			if not _passes_safety_gate(parsed):
				var warning_msg := "CloudSync: remote save payload rejected by safety gate (invalid schema or missing punna)"
				push_warning(warning_msg)
				sync_warning.emit(warning_msg)
				sync_state_changed.emit("error")
				return

			var remote_save: Dictionary = parsed
			var remote_updated_at: String = String(remote_save.get("updated_at", ""))

			# Conflict check: only apply if remote is newer than last known sync
			if not _last_synced_at.is_empty() and not remote_updated_at.is_empty():
				if remote_updated_at < _last_synced_at:
					push_warning("CloudSync: remote save is older than last synced state - conflict detected")
					sync_state_changed.emit("conflict")
					return

			# Apply remote save durably through SaveSystem
			var success: bool = SaveSystem.save_game(remote_save)
			if success:
				if not remote_updated_at.is_empty():
					_last_synced_at = remote_updated_at
				sync_state_changed.emit("synced")
			else:
				push_error("CloudSync: SaveSystem failed to write remote save")
				sync_state_changed.emit("error")
	)

	var headers := PackedStringArray([
		"Authorization: Bearer " + _current_id_token,
		"Accept: application/json"
	])

	var err := http.request(_api_base + "/save", headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		push_error("CloudSync: failed to initiate pull request: %s" % error_string(err))
		sync_state_changed.emit("error")


## Safety gate validating remote save payload before passing to SaveSystem.
func _passes_safety_gate(payload: Variant) -> bool:
	if typeof(payload) != TYPE_DICTIONARY:
		return false

	var dict: Dictionary = payload

	# Schema version check: must be exactly schema_version == 1
	var version := int(dict.get("schema_version", 0))
	if version != SCHEMA_VERSION:
		return false

	# Non-empty punna key check
	if not dict.has("punna"):
		return false

	var punna_val: Variant = dict.get("punna")
	if punna_val == null:
		return false

	if typeof(punna_val) == TYPE_DICTIONARY:
		var punna_dict: Dictionary = punna_val
		if punna_dict.is_empty():
			return false
	elif typeof(punna_val) == TYPE_STRING:
		if (punna_val as String).strip_edges().is_empty():
			return false
	return true


## Current backend base URL, for callers that need to show where they sync to.
func api_base() -> String:
	return _api_base


## Fetches the public leaderboard (read does not require auth).  Emits
## `leaderboard_loaded` with the backend's entry array (uid, punna_total,
## lessons_completed, updated_at) or `leaderboard_failed` with a reason.
func fetch_leaderboard(top: int = 20) -> void:
	var http := HTTPRequest.new()
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				leaderboard_failed.emit("backend trả mã %d" % response_code)
				return

			var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
			if typeof(parsed) != TYPE_DICTIONARY:
				leaderboard_failed.emit("payload không phải JSON object")
				return

			var entries: Variant = (parsed as Dictionary).get("leaderboard", [])
			if typeof(entries) != TYPE_ARRAY:
				leaderboard_failed.emit("thiếu trường leaderboard")
				return

			leaderboard_loaded.emit(entries)
	)

	var headers := PackedStringArray(["Accept: application/json"])
	var err := http.request(_api_base + "/leaderboard?top=%d" % top, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		leaderboard_failed.emit("không gửi được yêu cầu: %s" % error_string(err))


## OAuth authorization-code sign-in (web redirect flow): sends the code from
## the Google redirect back to the backend, which swaps it for an id_token.
func sign_in_with_auth_code(code: String) -> void:
	sync_state_changed.emit("syncing")
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(
		func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				push_warning("CloudSync: auth code exchange failed (%d)" % response_code)
				_current_id_token = ""
				_current_uid = ""
				_current_email = ""
				sync_state_changed.emit("error")
				return
			var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
			if typeof(parsed) != TYPE_DICTIONARY:
				_current_id_token = ""
				_current_uid = ""
				_current_email = ""
				sync_state_changed.emit("error")
				return
			var data: Dictionary = parsed
			_current_id_token = String(data.get("id_token", ""))
			_current_uid = String(data.get("uid", ""))
			_current_email = String(data.get("email", "")).strip_edges()
			if _current_uid.is_empty() or _current_id_token.is_empty():
				_current_email = ""
				sync_state_changed.emit("error")
				return
			signed_in.emit(_current_uid)
			sync_state_changed.emit("synced")
	)
	var payload := JSON.stringify({"code": code})
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var err := http.request(_api_base + "/auth/code", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		sync_state_changed.emit("error")
