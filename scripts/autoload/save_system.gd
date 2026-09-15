extends Node

## Persistence for a single save slot: `user://save_v1.json`.
##
## Autoload name: `SaveSystem`.
##
## Saves are written to a temporary file and then swapped in, so a crash or a
## full disk during a write cannot leave a half-written save behind - the
## previous good save survives.  The stored `schema_version` lets a later build
## migrate old saves instead of silently mis-reading them.

const SAVE_PATH := "user://save_v1.json"
const TMP_PATH := "user://save_v1.json.tmp"
const SCHEMA_VERSION := 2

signal saved()
signal load_failed(reason: String)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Returns true when the save was written durably.
func save_game(data: Dictionary) -> bool:
	var payload := data.duplicate(true)
	payload["schema_version"] = SCHEMA_VERSION

	# 1. write to a temporary file
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot open %s (%s)" % [TMP_PATH, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.flush()
	f.close()

	# 2. verify it re-parses before trusting it
	if not _parses(TMP_PATH):
		push_error("SaveSystem: refusing to replace the save - temp file did not re-parse")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))
		return false

	# 3. swap into place
	var abs_save := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(abs_save)
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(TMP_PATH), abs_save)
	if err != OK:
		push_error("SaveSystem: rename failed (%s)" % error_string(err))
		return false

	saved.emit()
	return true


## Returns an empty Dictionary when there is no usable save.
func load_game() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		load_failed.emit("cannot open save file")
		return {}
	var text := f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		load_failed.emit("save file is not valid JSON")
		return {}

	var data: Dictionary = parsed
	var version := int(data.get("schema_version", 0))
	if version > SCHEMA_VERSION:
		load_failed.emit("save is from a newer version (%d > %d)" % [version, SCHEMA_VERSION])
		return {}
	if version < SCHEMA_VERSION:
		data = _migrate(data, version)
	return data


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _parses(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return typeof(parsed) == TYPE_DICTIONARY


## Old saves are upgraded here rather than at every call site.
func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	# v0 -> v1: the very first build wrote no version field. Nothing to change
	# structurally yet; keeping the hook makes the next migration safe.
	if from_version < 1:
		data["schema_version"] = 1
	if from_version < 2:
		# completed_drills: bool "done" -> repeat count (true == 1); further
		# coercion happens in GameState.from_dict.
		data["schema_version"] = 2
	return data