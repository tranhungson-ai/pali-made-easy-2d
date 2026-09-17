extends CharacterBody2D

## Top-down player actor, drawn at human proportion (80 px tall) wearing Buddhist robes (cà sa).
##
## Builds its own collision shape, camera and interaction sensor in _ready, so the
## whole actor lives in one file and world.gd only has to place it.
##
## The figure is drawn with _draw() using adult anatomical proportions:
## total height 80 px, head diameter ~14 px, shoulders at y = -62, hips at -34,
## neck connecting head to torso without gap, with a shaved head and cà sa
## (antaravāsaka lower robe and uttarāsaṅga upper robe leaving the right shoulder bare,
## with robe folds and an alms bowl). Vector limbs articulate procedurally with an active walk cycle.

const SPEED := 190.0
const RADIUS := 14.0
const INTERACT_RADIUS := 64.0

# --- look & colors ----------------------------------------------------------
const SKIN := Color(0.86, 0.70, 0.54)
const SKIN_SHADOW := Color(0.74, 0.58, 0.44)
const ROBE := Color(0.85, 0.46, 0.12)
const ROBE_SHADOW := Color(0.66, 0.32, 0.08)
const ROBE_LINE := Color(0.52, 0.24, 0.06)
const BOWL := Color(0.20, 0.18, 0.16)
const BOWL_RIM := Color(0.38, 0.34, 0.30)
const FEATURE_INK := Color(0.20, 0.16, 0.08)
const SHADOW := Color(0.0, 0.0, 0.0, 0.22)
const LINE_WIDTH := 2.6

# --- skeleton proportions (measured upward from feet y = 0) -----------------
const HEAD_RADIUS := 7.0
const HEAD_Y := -73.0
const SHOULDER_Y := -62.0
const HIP_Y := -34.0
const UPPER_LEG := 17.0
const LOWER_LEG := 17.0

# --- animation --------------------------------------------------------------
const STEP_HZ := 2.4
const LEG_SWING := 0.52
const ARM_SWING := 0.42
const STANCE_LEG := 0.12
const STANCE_ARM := 0.18
const BOB := 2.4
const SWING_RESPONSE := 12.0

var _sensor: Area2D

## Continuous phase of the walk cycle; only advances while moving.
var _phase := 0.0
## 0 = standing still, 1 = full stride. Blended so the legs settle smoothly.
var _swing := 0.0


func _ready() -> void:
	var body_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	body_shape.shape = circle
	add_child(body_shape)

	var cam := Camera2D.new()
	cam.zoom = Vector2(1.3, 1.3)
	add_child(cam)
	cam.make_current()

	# Interaction sensor: a separate, larger Area2D so the player can stand next
	# to an object rather than exactly on it.
	_sensor = Area2D.new()
	var sensor_shape := CollisionShape2D.new()
	var sensor_circle := CircleShape2D.new()
	sensor_circle.radius = INTERACT_RADIUS
	sensor_shape.shape = sensor_circle
	_sensor.add_child(sensor_shape)
	add_child(_sensor)


func _physics_process(delta: float) -> void:
	velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * SPEED
	move_and_slide()

	var speed_ratio := velocity.length() / SPEED
	var moving := speed_ratio > 0.05

	_swing = lerpf(_swing, 1.0 if moving else 0.0, minf(1.0, delta * SWING_RESPONSE))
	if moving:
		_phase += delta * TAU * STEP_HZ * clampf(speed_ratio, 0.25, 1.0)
	queue_redraw()


func _draw() -> void:
	# Ground shadow ellipse under feet.
	var shadow := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		shadow.append(Vector2(cos(a) * 14.0, sin(a) * 4.5))
	draw_colored_polygon(shadow, SHADOW)

	var stride := sin(_phase) * _swing
	var lift := absf(sin(_phase)) * BOB * _swing
	var hip := Vector2(0.0, HIP_Y - lift)
	var shoulder := Vector2(0.0, SHOULDER_Y - lift)
	var head := Vector2(0.0, HEAD_Y - lift)

	# 1. Legs swinging out of phase: legs below the robe show skin.
	_draw_leg(hip, STANCE_LEG + stride * LEG_SWING)
	_draw_leg(hip, -STANCE_LEG - stride * LEG_SWING)

	# 2. Antaravāsaka (lower robe) wrapping from hips to above the knees.
	_draw_lower_robe(hip, stride)

	# 3. Bare right shoulder and bare right arm (monastic rule: right shoulder bare).
	var right_shoulder := shoulder + Vector2(6.5, 1.0)
	var right_arm_angle := STANCE_ARM - stride * ARM_SWING
	_draw_bare_arm(right_shoulder, right_arm_angle)

	# 4. Neck bridging head to torso with no gap.
	_draw_neck(head, shoulder)

	# 5. Torso with chest and uttarāsaṅga (upper robe covering left shoulder, crossing chest).
	_draw_torso_and_robe(hip, shoulder)

	# 6. Covered left arm and alms bowl (patta).
	var left_shoulder := shoulder + Vector2(-7.0, 1.0)
	_draw_left_arm_and_bowl(left_shoulder, hip, stride)

	# 7. Shaved head with distinctive facial features (eyes, nose, mouth).
	draw_circle(head, HEAD_RADIUS, SKIN)
	_draw_player_face(head)


## Neck segment joining the chin (y ~ -67) down to the shoulders (y ~ -62) with no gap.
func _draw_neck(head: Vector2, shoulder: Vector2) -> void:
	var chin_y := head.y + HEAD_RADIUS - 1.0 # overlaps slightly into head
	var base_y := shoulder.y + 1.5           # overlaps slightly into torso
	var neck_poly := PackedVector2Array([
		Vector2(-2.6, chin_y),
		Vector2(2.6, chin_y),
		Vector2(2.8, base_y),
		Vector2(-2.8, base_y),
	])
	draw_colored_polygon(neck_poly, SKIN)
	# Soft shadow under chin.
	draw_line(Vector2(-2.4, chin_y + 1.2), Vector2(2.4, chin_y + 1.2), SKIN_SHADOW, 1.4, true)
	# Collar contour where uttarāsaṅga wraps near neck base.
	draw_line(Vector2(-2.6, base_y - 2.0), Vector2(-0.5, base_y), ROBE_SHADOW, 1.8, true)


## Distinct facial features for the player: alert eyes, refined nose, and disciplined mouth.
func _draw_player_face(head: Vector2) -> void:
	# 1. Eyes: two steady, focused open round eyes.
	draw_circle(head + Vector2(-2.4, -1.5), 1.0, FEATURE_INK)
	draw_circle(head + Vector2(2.4, -1.5), 1.0, FEATURE_INK)
	# Subtle serene brow definition.
	draw_line(head + Vector2(-3.2, -2.8), head + Vector2(-1.6, -2.8), FEATURE_INK, 0.9, true)
	draw_line(head + Vector2(1.6, -2.8), head + Vector2(3.2, -2.8), FEATURE_INK, 0.9, true)

	# 2. Nose: clean vertical bridge.
	draw_line(head + Vector2(0.0, -0.4), head + Vector2(0.0, 1.4), FEATURE_INK, 1.2, true)

	# 3. Mouth: calm, disciplined horizontal line.
	draw_line(head + Vector2(-1.8, 3.4), head + Vector2(1.8, 3.4), FEATURE_INK, 1.2, true)


## Legs drawn in two segments: the lower part below robe hem is visible skin.
func _draw_leg(hip: Vector2, angle: float) -> void:
	var knee := hip + Vector2(sin(angle), cos(angle)) * UPPER_LEG
	var bend := maxf(0.0, sin(angle)) * 0.8
	var foot := knee + Vector2(sin(angle - bend), cos(angle - bend)) * LOWER_LEG
	# Upper leg under robe (for continuity).
	draw_line(hip, knee, SKIN_SHADOW, LINE_WIDTH, true)
	# Lower leg and foot below robe showing skin.
	draw_line(knee, foot, SKIN, LINE_WIDTH + 0.4, true)
	# Small foot base.
	draw_line(foot, foot + Vector2(sin(angle) * 2.0, 0.0), SKIN, LINE_WIDTH, true)


## Antaravāsaka (lower robe) from hips (-34) to above knees (-22).
func _draw_lower_robe(hip: Vector2, stride: float) -> void:
	var hem_y := hip.y + 13.0 # ~ y = -21 to -22
	var sway := stride * 2.0
	var robe_poly := PackedVector2Array([
		hip + Vector2(-6.0, 0.0),
		hip + Vector2(6.0, 0.0),
		Vector2(7.5 + sway, hem_y),
		Vector2(-7.5 + sway, hem_y),
	])
	draw_colored_polygon(robe_poly, ROBE)

	# Robe fold lines.
	draw_line(hip + Vector2(-2.0, 1.0), Vector2(-3.0 + sway, hem_y - 1.0), ROBE_SHADOW, 1.6, true)
	draw_line(hip + Vector2(2.0, 1.0), Vector2(2.5 + sway, hem_y - 1.0), ROBE_SHADOW, 1.6, true)
	draw_line(Vector2(-7.5 + sway, hem_y), Vector2(7.5 + sway, hem_y), ROBE_LINE, 1.8, true)


## Bare right arm and shoulder showing skin.
func _draw_bare_arm(origin: Vector2, angle: float) -> void:
	var elbow := origin + Vector2(sin(angle) * 11.0, cos(angle) * 11.0)
	var hand := elbow + Vector2(sin(angle * 0.8) * 12.0, cos(angle * 0.8) * 12.0)
	draw_circle(origin, 2.5, SKIN)
	draw_line(origin, elbow, SKIN, LINE_WIDTH, true)
	draw_line(elbow, hand, SKIN, LINE_WIDTH - 0.2, true)
	draw_circle(hand, 2.0, SKIN)


## Upper body and uttarāsaṅga robe draped over the left shoulder across the chest.
func _draw_torso_and_robe(hip: Vector2, shoulder: Vector2) -> void:
	var left_s := shoulder + Vector2(-7.5, 0.0)
	var right_s := shoulder + Vector2(6.5, 0.0)
	var left_h := hip + Vector2(-6.0, 0.0)
	var right_h := hip + Vector2(6.0, 0.0)

	# Bare right chest area.
	var chest_poly := PackedVector2Array([
		Vector2(0.0, shoulder.y),
		right_s,
		right_h,
		Vector2(1.0, hip.y),
	])
	draw_colored_polygon(chest_poly, SKIN)

	# Uttarāsaṅga (upper robe) draped over left shoulder and across chest.
	var robe_poly := PackedVector2Array([
		left_s + Vector2(-1.5, -2.0),
		Vector2(1.5, shoulder.y - 1.0),
		right_h + Vector2(0.5, 0.0),
		left_h + Vector2(-1.0, 0.0),
	])
	draw_colored_polygon(robe_poly, ROBE)

	# Upper robe fold lines across chest.
	draw_line(left_s + Vector2(1.0, 2.0), hip + Vector2(4.0, -4.0), ROBE_SHADOW, 1.8, true)
	draw_line(left_s + Vector2(3.0, 6.0), hip + Vector2(1.0, -2.0), ROBE_SHADOW, 1.8, true)
	draw_line(left_s + Vector2(-1.0, 0.0), left_h + Vector2(-1.0, 0.0), ROBE_LINE, 2.0, true)


## Covered left arm and alms bowl (patta).
func _draw_left_arm_and_bowl(shoulder: Vector2, hip: Vector2, stride: float) -> void:
	var bowl_pos := Vector2(-2.0, hip.y - 6.0 + stride * 0.8)
	var elbow := shoulder + Vector2(-3.5, 12.0)
	var hand := bowl_pos + Vector2(-2.5, 2.0)

	# Robe fabric covering upper left arm.
	draw_line(shoulder, elbow, ROBE, LINE_WIDTH + 1.2, true)
	draw_line(elbow, hand, ROBE, LINE_WIDTH + 0.6, true)

	# Hand supporting the bowl (showing skin).
	draw_circle(hand, 2.2, SKIN)

	# Alms bowl (patta) with rim highlight.
	var bowl_poly := PackedVector2Array()
	for i in 12:
		var a := PI * float(i) / 11.0
		bowl_poly.append(bowl_pos + Vector2(cos(a) * 5.2, sin(a) * 4.8))
	draw_colored_polygon(bowl_poly, BOWL)
	draw_line(bowl_pos + Vector2(-5.2, 0.0), bowl_pos + Vector2(5.2, 0.0), BOWL_RIM, 1.8, true)


## Interactables in range, nearest first.
## Identified by their "kind" metadata rather than by a script, so the world does
## not have to attach a script to every marker at runtime.
func nearby() -> Array:
	var found := []
	for a in _sensor.get_overlapping_areas():
		if a.has_meta("kind"):
			found.append(a)
	found.sort_custom(func(x, y):
		return global_position.distance_squared_to(x.global_position) \
				< global_position.distance_squared_to(y.global_position))
	return found
