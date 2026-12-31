extends Node2D
## Someone thrown from a window. Position is the middle of their body.

signal saved(x: float)
signal lost(x: float)

const T := preload("res://scripts/tuning.gd")
const LOOKS := [
	preload("res://art/resident_0.png"),
	preload("res://art/resident_1.png"),
	preload("res://art/resident_2.png"),
]
const HALF_BODY := 26.0

enum State { FLYING, MISSED, BOUNCING, ESCAPING }

var state := State.FLYING
var velocity := Vector2.ZERO
var land_x := 0.0
var time_left := 0.0      # until they reach awning height
var flight_time := 1.0
var spin := 0.0
var look := 0
var clock := 0.0
var way_out := 1.0
var cart: Node2D


## Seconds from leaving the window to reaching awning height.
static func time_in_air(from_y: float, peak_y: float) -> float:
	var up := sqrt(2.0 * (from_y - peak_y) / T.THROW_GRAVITY)
	var down := sqrt(2.0 * (T.GROUND_Y - T.AWNING_HEIGHT - peak_y) / T.THROW_GRAVITY)
	return up + down


func launch(from: Vector2, peak_y: float, to_x: float) -> void:
	position = from
	land_x = to_x
	flight_time = time_in_air(from.y, peak_y)
	time_left = flight_time
	velocity = Vector2((to_x - from.x) / flight_time, -sqrt(2.0 * T.THROW_GRAVITY * (from.y - peak_y)))


func _physics_process(delta: float) -> void:
	clock += delta
	match state:
		State.FLYING, State.MISSED:
			_fall(T.THROW_GRAVITY, delta)
			time_left -= delta
			rotation += spin * delta
			var awning_y := T.GROUND_Y - T.AWNING_HEIGHT
			if state == State.FLYING and velocity.y > 0.0 and position.y >= awning_y:
				if position.y > awning_y + T.CATCH_DEPTH:
					state = State.MISSED
					velocity.x = 0.0   # drop straight down onto the shadow
				elif cart.can_catch() and absf(position.x - cart.position.x) <= T.AWNING_HALF_W + T.CATCH_MARGIN:
					_bounce()
			if position.y >= T.GROUND_Y - 8.0:
				lost.emit(position.x)
				queue_free()
		State.BOUNCING:
			_fall(T.BOUNCE_GRAVITY, delta)
			rotation = move_toward(rotation, 0.0, 9.0 * delta)
			if position.y >= T.GROUND_Y - HALF_BODY:
				position.y = T.GROUND_Y - HALF_BODY
				rotation = 0.0
				state = State.ESCAPING
		State.ESCAPING:
			position.x += way_out * T.ESCAPE_SPEED * delta
			if position.x < -40.0 or position.x > T.SCREEN_W + 40.0:
				queue_free()
	queue_redraw()


func _fall(gravity: float, delta: float) -> void:
	position += velocity * delta + Vector2(0, 0.5 * gravity * delta * delta)
	velocity.y += gravity * delta


func _bounce() -> void:
	state = State.BOUNCING
	rotation = wrapf(rotation, -PI, PI)
	way_out = -1.0 if position.x < T.SCREEN_W / 2.0 else 1.0
	velocity = Vector2(way_out * T.BOUNCE_SIDE, -T.BOUNCE_UP)
	cart.awning_hit()
	saved.emit(position.x)


func _draw() -> void:
	var frame := int(clock * 9.0) % 4
	if state == State.ESCAPING:
		frame = 4 + int(clock * T.ESCAPE_SPEED / T.RUN_CYCLE_PX * 8.0) % 8
	var side := way_out if state == State.ESCAPING else (1.0 if velocity.x >= 0.0 else -1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(side, 1))
	draw_texture_rect_region(LOOKS[look], Rect2(-26, HALF_BODY - 57, 60, 60), Rect2(frame * 60, 0, 60, 60))
	draw_set_transform(Vector2.ZERO)
