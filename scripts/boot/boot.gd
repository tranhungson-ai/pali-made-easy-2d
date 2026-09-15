extends Node

## Boot scene: verifies the checkout is wired correctly, then shows the menu.
##
## The self-test runs at startup so that content, font and input problems surface
## immediately and loudly - instead of later as a mysterious blank label or a
## character the player cannot type.  Each check prints one line, so
## `hera output` alone is enough to diagnose a broken checkout.

const FontAudit := preload("res://scripts/tests/font_audit.gd")
const InputSetup := preload("res://scripts/systems/input_setup.gd")
const Strings := preload("res://scripts/l10n/strings_vi.gd")

const NEXT_SCENE := "res://scenes/ui/MainMenu.tscn"

## Set false to skip the startup report.
const RUN_SELF_TEST := true


func _ready() -> void:
	_set_window_title()
	if RUN_SELF_TEST:
		run_self_test()
	# Deferred: changing the scene from _ready of the outgoing scene is not safe
	# while the tree is still being built.
	get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)


## The window title is set here rather than through application/config/name,
## because that setting also decides the user:// directory and must stay stable.
func _set_window_title() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_title("%s - %s" % [Strings.t(Strings.TITLE), Strings.t(Strings.SUBTITLE)])


func run_self_test() -> Dictionary:
	var report := {}
	print("=== Pali Made Easy :: startup self-test ===")

	# --- content ---------------------------------------------------------
	var ready_n: Array = ContentDB.ready_numbers
	print("[content] ready lessons: %d %s" % [ready_n.size(), str(ready_n)])
	print("[content] exercises: %d (authored %d)"
			% [ContentDB.count_exercises(), ContentDB.count_authored()])
	for e in ContentDB.load_errors:
		printerr("[content] LOAD ERROR: %s" % e)
	report["content_ok"] = ready_n.size() > 0 and ContentDB.load_errors.is_empty()

	# --- font (the whole game is unreadable if this fails) ---------------
	var fa: Dictionary = FontAudit.new().audit()
	print("[font] resolved '%s' - checked %d, missing '%s'"
			% [fa.get("resolved_font", "?"), fa.get("checked", 0), fa.get("missing", "")])
	report["font_ok"] = bool(fa.get("ok", false))

	# --- input -----------------------------------------------------------
	var problems: PackedStringArray = InputSetup.verify()
	for p in problems:
		printerr("[input] %s" % p)
	print("[input] actions verified: %d, problems: %d"
			% [InputSetup.ACTIONS.size(), problems.size()])
	report["input_ok"] = problems.is_empty()

	# --- save ------------------------------------------------------------
	print("[save] existing save: %s" % str(SaveSystem.has_save()))
	report["save_exists"] = SaveSystem.has_save()

	var ok := bool(report["content_ok"]) and bool(report["font_ok"]) and bool(report["input_ok"])
	report["ok"] = ok
	print("[selftest] %s" % ("OK" if ok else "PROBLEMS FOUND"))
	print("=== end self-test ===")
	return report