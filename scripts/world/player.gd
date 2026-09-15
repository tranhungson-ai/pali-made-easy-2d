extends CharacterBody2D

## Top-down player actor, drawn as a stickman with a walk cycle.
##
## Builds its own collision shape, camera and interaction sensor in _ready, so the
## whole actor lives in one file and world.gd only has to place it.
##
## The figure is drawn with _draw() rather than assembled from sprites: the
## textbook ships no art assets, and a vector stickman can articulate its limbs
## procedurally. That is what makes the walk readable - the legs swing out of
## phase with each other, the arms counter-swing, and the body bobs on each step.

const SPEED := 190.0
const RADIUS := 8.0
const INTERACT_RADIUS := 40.0

# --- look -------------------------------------------------------------------
const INK := Color(0.96, 0.86, 0.50)
const SHADOW := Color(0.0, 0.0, 0.0, 0.22)
const LINE_WIDTH := 2.4
const HEAD_RADIUS := 5.5

## Skeleton proportions in pixels, measured upward from the feet.
const HIP_Y := -14.0
const SHOULDER_Y := -27.0
const HEAD_Y := -34.0
const UPPER_LEG := 8.0
const LOWER_LEG := 8.0
const ARM_LENGTH := 12.0

# --- animation --------------------------------------------------------------
## Steps per second at full speed.
const STEP_HZ := 2.4
## Maximum leg swing away from straight down, in radians.
const LEG_SWING := 0.62
const ARM_SWING := 0.48
## A relaxed stance, so the figure reads as a person even standing still:
## with the limbs at zero swing they would otherwise collapse onto the torso.
const STANCE_LEG := 0.17
const STANCE_ARM := 0.22
## How far the body rises and falls with each step.
const BOB := 2.0
## How fast the swing ramps up when starting / settles when stopping.
const SWING_RESPONSE := 12.0

var _sensor: Area2D

## Continuous phase of the walk cycle; only advances while moving.
var _phase := 0.0
## 0 = standing still, 1 = full stride. Blended so the legs settle instead of
## snapping straight the instant the player stops.
var _swing := 0.0


func _ready() -> void:
	var body_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	body_shape.shape = circle
	add_child(body_shape)

	var cam := Camera2D.new()
	cam.zoom = Vector2(1.7, 1.7)
	add_child(cam)
	cam.make_current()

	# Interaction sensor: a separate, larger Area2D so the player can stand next
	# to a thing rather than exactly on it.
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

	# Swing ramps toward full stride while moving and back to zero when not, so
	# stopping looks like coming to rest rather than a snap to attention.
	_swing = lerpf(_swing, 1.0 if moving else 0.0, minf(1.0, delta * SWING_RESPONSE))
	if moving:
		# Step frequency follows actual speed, so walking slowly steps slowly.
		_phase += delta * TAU * STEP_HZ * clampf(speed_ratio, 0.25, 1.0)
	queue_redraw()


func _draw() -> void:
	# A soft shadow under the feet keeps the figure from floating.
	var shadow := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		shadow.append(Vector2(cos(a) * 6.0, sin(a) * 2.6))
	draw_colored_polygon(shadow, SHADOW)

	var stride := sin(_phase) * _swing
	var lift := absf(sin(_phase)) * BOB * _swing
	var hip := Vector2(0.0, HIP_Y - lift)
	var shoulder := Vector2(0.0, SHOULDER_Y - lift)
	var head := Vector2(0.0, HEAD_Y - lift)

	# Arms counter-swing against the legs, which is what makes a walk read as a
	# walk rather than a hop.
	_arm(shoulder, STANCE_ARM - stride * ARM_SWING)
	_arm(shoulder, -STANCE_ARM + stride * ARM_SWING)

	# Legs swing in opposite phase: one forward while the other trails.
	_leg(hip, STANCE_LEG + stride * LEG_SWING)
	_leg(hip, -STANCE_LEG - stride * LEG_SWING)

	# Torso and head.
	draw_line(hip, shoulder, INK, LINE_WIDTH, true)
	draw_circle(head, HEAD_RADIUS, INK)
	# A darker dot, so the figure has an identifiable front.
	draw_circle(head + Vector2(0.0, -1.2), HEAD_RADIUS * 0.42, Color(0.20, 0.16, 0.08))


## One arm: a single segment hanging from the shoulder, leaning with the swing.
func _arm(origin: Vector2, angle: float) -> void:
	var hand := origin + Vector2(sin(angle) * ARM_LENGTH, cos(angle) * ARM_LENGTH * 0.55 + 4.0)
	draw_line(origin, hand, INK, LINE_WIDTH, true)


## One leg, as two segments so the knee bends on the forward part of the stride.
func _leg(hip: Vector2, angle: float) -> void:
	var knee := hip + Vector2(sin(angle), cos(angle)) * UPPER_LEG
	# The knee bends most while the leg comes forward; a straight column would
	# look like a pendulum rather than a step.
	var bend := maxf(0.0, sin(angle)) * 0.9
	var foot := knee + Vector2(sin(angle - bend), cos(angle - bend)) * LOWER_LEG
	draw_line(hip, knee, INK, LINE_WIDTH, true)
	draw_line(knee, foot, INK, LINE_WIDTH, true)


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
