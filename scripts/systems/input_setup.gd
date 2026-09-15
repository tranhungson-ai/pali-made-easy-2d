extends RefCounted

## Registers the game's input actions at runtime.
##
## WHY IN CODE AND NOT IN project.godot
## ------------------------------------
## project.godot stores input actions as serialised `Object(InputEventKey, ...)`
## literals that are verbose, easy to corrupt by hand, and version-sensitive.  A
## typo there breaks the whole project's input with an unhelpful parse error.
## Registering idempotently here is readable, diffable, testable, and works even
## when the editor has not reloaded project.godot after an external edit.
##
## Actions are only added when missing, so the player can later rebind them in
## the editor without this code fighting the change.
##
## Call from `GameState._ready()` via `InputSetup.ensure_actions()`.

## action name -> [physical key codes]
const ACTIONS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
	"open_journal": [KEY_J, KEY_TAB],
	"pause": [KEY_ESCAPE],
	"submit_answer": [KEY_ENTER],
	"reveal_answer": [KEY_TAB],
}

## Deadzone used when the actions are created.
const DEADZONE := 0.2


static func ensure_actions() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		# Only populate actions that have no bindings yet, so a custom binding
		# made in the editor survives.
		if not InputMap.action_get_events(action).is_empty():
			continue
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


## True when every action this game needs exists and has a binding.
## Used by the boot self-test.
static func verify() -> PackedStringArray:
	var problems := PackedStringArray()
	for action in ACTIONS:
		if not InputMap.has_action(action):
			problems.append("missing action: %s" % action)
		elif InputMap.action_get_events(action).is_empty():
			problems.append("action has no bindings: %s" % action)
	return problems