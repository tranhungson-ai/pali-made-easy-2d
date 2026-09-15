extends RefCounted

# Shared log reader for the `output` and `diagnostics` tools.
#
# WHY THIS EXISTS
# Both tools did FileAccess.open(log_path, READ) and treated a null handle as
# "missing or unreadable". While a game is running that open fails even though the
# file exists: the game holds its log open for writing, and Godot's READ open asks
# Windows for a share mode that conflicts with the writer. file_exists() still
# returns true, which is why the failure looked like a missing file.
#
# The fallback reads the same bytes through the OS, whose default sharing does
# coexist with the running writer, so `hera output` works DURING a run instead of
# only after the game stops.
#
# Safety is unchanged: when both paths fail, ok is false and the caller reports
# available: false. This never invents an empty log.

static func read_log(log_path: String, absolute_log_path: String) -> Dictionary:
    var direct := _read_via_file_access(log_path, absolute_log_path)
    if bool(direct["ok"]):
        return direct
    return _read_via_os(absolute_log_path)

static func _read_via_file_access(log_path: String, absolute_log_path: String) -> Dictionary:
    var file: FileAccess = FileAccess.open(log_path, FileAccess.READ)
    if file == null:
        file = FileAccess.open(absolute_log_path, FileAccess.READ)
    if file == null:
        return {"ok": false, "text": "", "via": "none"}
    var length := file.get_length()
    var bytes := file.get_buffer(length)
    var err := file.get_error()
    file.close()
    if bytes.size() == length and err in [OK, ERR_FILE_EOF]:
        return {"ok": true, "text": bytes.get_string_from_utf8(), "via": "FileAccess"}
    return {"ok": false, "text": "", "via": "none"}

static func _read_via_os(absolute_log_path: String) -> Dictionary:
    if not FileAccess.file_exists(absolute_log_path):
        return {"ok": false, "text": "", "via": "none"}
    var native_path := absolute_log_path.replace("/", "\\")
    var output: Array = []
    var exit_code := OS.execute("cmd.exe", PackedStringArray(["/c", "type", native_path]), output, true, false)
    if exit_code != OK or output.is_empty():
        return {"ok": false, "text": "", "via": "none"}
    return {"ok": true, "text": String(output[0]).replace("\r\n", "\n"), "via": "os"}