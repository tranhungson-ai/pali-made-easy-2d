extends RefCounted

## Puññaṃ (phước / merit) - the game's reward currency.
##
## Instantiated and owned by `GameState` (not an autoload of its own).  Use the
## preloaded script rather than a `class_name` so that resolution never depends
## on the editor's global class cache:
##
##   const Punna := preload("res://scripts/systems/punna.gd")
##
## DESIGN RULE: merit is never taken away.
## Getting an answer wrong costs nothing.  Buddhist merit is only ever
## accumulated by wholesome action, and - more practically - punishing mistakes
## in a *learning* game makes players avoid hard material, which is exactly the
## material they most need to practise.  A wrong answer instead feeds the
## spaced-repetition queue so the item comes back sooner.
##
## Merit is recorded per source, following the classic three grounds of merit
## (puññakiriya-vatthu) that the textbook's own vocabulary points at:
##   dāna    (giving)      - helping an NPC, giving an item
##   sīla    (virtue)      - choosing the wholesome action in a dialogue
##   bhāvanā (cultivation) - study and practice: drills, memory work

const SOURCE_DANA := "dana"
const SOURCE_SILA := "sila"
const SOURCE_BHAVANA := "bhavana"

const SOURCES := [SOURCE_DANA, SOURCE_SILA, SOURCE_BHAVANA]

# --- reward tuning (single place to balance the game) ---
const BASE_REWARD := 10          ## for completing a drill at all
const ACCURACY_BONUS := 10       ## scaled by accuracy: 0.0 -> 0, 1.0 -> 10
const FIRST_TIME_BONUS := 5      ## first ever completion of that drill
const STREAK_STEP := 2           ## per consecutive correct answer
const STREAK_CAP := 5            ## streak bonus stops growing here

var total: int = 0
var by_source: Dictionary = {}


func _init() -> void:
	for s in SOURCES:
		by_source[s] = 0


## Merit for finishing one drill. `accuracy` is 0.0-1.0.
## `times_done` counts how many times this drill has been completed
## including this run (1 = first).  A repeat awards 20% less than the
## previous run, so merit decays as 0.8^(times-1); lesson completion
## counts never increase on repeats (the lesson set is idempotent).
func compute_reward(accuracy: float, first_time: bool = false, streak: int = 0, times_done: int = 1) -> int:
	var acc := clampf(accuracy, 0.0, 1.0)
	var amount := BASE_REWARD
	amount += int(round(ACCURACY_BONUS * acc))
	if first_time:
		amount += FIRST_TIME_BONUS
	amount += mini(streak, STREAK_CAP) * STREAK_STEP
	if times_done > 1:
		amount = int(round(amount * pow(0.8, float(times_done - 1))))
	return maxi(amount, 0)


## Add merit. Returns the amount actually added (always >= 0).
func award(amount: int, source: String) -> int:
	if amount <= 0:
		return 0
	if not by_source.has(source):
		push_warning("Punna: unknown source %r, recording under %s" % [source, SOURCE_BHAVANA])
		source = SOURCE_BHAVANA
	total += amount
	by_source[source] = int(by_source[source]) + amount
	return amount


func can_afford(amount: int) -> bool:
	return amount >= 0 and total >= amount


## Dedicating merit (dâng phước lên bảo tháp, unlocking a gate, buying a
## hint) records it as spent but NEVER lowers `total`: the total is the
## lifetime merit the leaderboard counts and it only ever grows.
## The spendable balance is `total - spent`.
var spent := 0


## Dedicates merit. Returns false when the remaining balance is too small.
func spend(amount: int) -> bool:
	if amount < 0 or total - spent < amount:
		return false
	spent += amount
	# Neither `total` nor the per-source ledger changes: the ledger records
	# the merit that was *made*, and the leaderboard counts the lifetime sum.
	return true


func spent_total() -> int:
	return spent


func available() -> int:
	return total - spent


func titre() -> String:
	## A title that grows with accumulated merit - pure flavour, no mechanics.
	if total >= 1000:
		return "Bậc trưởng lão"
	if total >= 500:
		return "Bậc hành giả"
	if total >= 200:
		return "Người tu tập"
	if total >= 50:
		return "Người mới bắt đầu"
	return "Lữ khách"


func to_dict() -> Dictionary:
	return {"total": total, "spent": spent, "by_source": by_source.duplicate()}


func from_dict(data: Dictionary) -> void:
	total = int(data.get("total", 0))
	spent = int(data.get("spent", 0))
	var src: Dictionary = data.get("by_source", {})
	for s in SOURCES:
		by_source[s] = int(src.get(s, 0))