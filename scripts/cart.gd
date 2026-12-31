extends Node2D
## The hotdog cart and the person pushing it.

const T := preload("res://scripts/tuning.gd")
const PERSON := preload("res://art/player.png")
const CART := preload("res://art/cart.png")
const WHEEL := preload("res://art/wheel.png")

# Frames in player.png
const TOSS := 25
const LOOK_UP := 26
const PUSH := 0    # 8 frames
const IDLE := 8    # 4 frames
const BRAKE := 12  # 1 frame
const RUN := 13    # 8 frames, hands free
const FLAIL := 21  # 4 frames, drawn lying down after a knockdown

var can_push := true
var act := -1          # a frame to hold instead, during the opening
var min_x := T.CART_EDGE
var max_x := T.SCREEN_W - T.CART_EDGE
var top_speed := T.CART_MAX_SPEED
var down_for := 0.0     # seconds left on the ground
var velocity := 0.0
var facing := 1.0
var pusher_x := -T.PUSHER_OFFSET
var rolled := 0.0       # signed distance the cart has travelled
var steps := 0.0        # distance the person has covered on foot
var clock := 0.0
var collapse := 0.0     # awning folded down onto the counter, 0 to 1
var dip := 0.0          # how far the awning is pushed down by a catch


func _ready() -> void:
	position = Vector2(T.SCREEN_W / 2.0, T.GROUND_Y)


func _physics_process(delta: float) -> void:
	clock += delta
	dip = move_toward(dip, 0.0, 30.0 * delta)
	down_for = maxf(0.0, down_for - delta)
	collapse = move_toward(collapse, 1.0 if down_for > 0.3 else 0.0, delta * 5.0)
	# Slip into shadow when hidden, so it is obvious that you are safe.
	var shade := Color(0.42, 0.4, 0.52) if is_hidden() else Color.WHITE
	modulate = modulate.lerp(shade, minf(1.0, 12.0 * delta))
	var push := push_input()
	if push == 0.0:
		velocity = move_toward(velocity, 0.0, T.CART_BRAKE * delta)
	else:
		facing = signf(push)
		var rate := T.CART_TURN if velocity * push < 0.0 else T.CART_ACCEL
		velocity = move_toward(velocity, push * top_speed, rate * delta)

	var old_x := position.x
	position.x += velocity * delta
	var clamped := clampf(position.x, min_x, max_x)
	if clamped != position.x:
		position.x = clamped
		velocity = 0.0
	rolled += position.x - old_x

	var old_pusher := pusher_x
	if down_for == 0.0:
		pusher_x = move_toward(pusher_x, -facing * T.PUSHER_OFFSET, T.PUSHER_SWAP_SPEED * delta)
	steps += maxf(absf(position.x - old_x), absf(pusher_x - old_pusher) * 0.6)
	queue_redraw()


func push_input() -> float:
	return Input.get_axis("push_left", "push_right") if can_push and down_for == 0.0 else 0.0


func is_hidden() -> bool:
	for alley in T.ALLEYS:
		if absf(position.x - (alley.x + alley.y) / 2.0) <= T.HIDE_HALF_W:
			return true
	return false


func can_catch() -> bool:
	return down_for == 0.0


func knock_down() -> void:
	down_for = T.DOWN_TIME


func awning_hit() -> void:
	dip = 6.0


func swapping_sides() -> bool:
	return not is_equal_approx(pusher_x, -facing * T.PUSHER_OFFSET)


func person_frame() -> int:
	if act >= 0:
		return act
	var stride := posmod(int(steps / T.RUN_CYCLE_PX * 8.0), 8)
	if swapping_sides():
		return RUN + stride
	if absf(velocity) < 6.0 and down_for == 0.0:
		return IDLE + int(clock * 3.0) % 4
	if push_input() == 0.0 or down_for > 0.0:
		return BRAKE
	return PUSH + stride


func _draw() -> void:
	var rattle := -1.0 if absf(velocity) > 40.0 and posmod(rolled, 34.0) < 6.0 else 0.0
	# Knocked up on one wheel, then drops back down as he gets up
	var tilt := 0.0
	if down_for > 0.0:
		tilt = facing * 0.3 * minf(1.0, (T.DOWN_TIME - down_for) * 9.0) * smoothstep(0.0, 0.35, down_for)
	var pivot := Vector2(17.0 * facing, 0)
	draw_set_transform(pivot - pivot.rotated(tilt), tilt)
	# The awning is the top 20 rows, drawn separately so it can give under a catch.
	draw_texture_rect_region(CART, Rect2(-46, -56 + rattle, 92, 58), Rect2(0, 20, 92, 58))
	draw_texture_rect_region(CART, Rect2(-46, -76 + rattle + roundf(maxf(dip, collapse * 22.0)), 92, 20), Rect2(0, 0, 92, 20))
	var spoke := posmod(int(floorf(rolled / 1.8)), 4)
	for x in [-17, 17]:
		draw_texture_rect_region(WHEEL, Rect2(x - 11, -20, 22, 22), Rect2(spoke * 22, 0, 22, 22))

	draw_set_transform(Vector2.ZERO)
	if down_for > 0.35:
		# Flat on his back, thrown clear of the handle
		var slide := 10.0 * minf(1.0, (T.DOWN_TIME - down_for) * 5.0)
		var hop := roundf(14.0 * sin(PI * clampf((T.DOWN_TIME - down_for) * 4.0, 0.0, 1.0)))
		var twitch := FLAIL + int(clock * (12.0 if down_for > T.DOWN_TIME - 0.5 else 3.0)) % 4
		draw_set_transform(Vector2(roundf(pusher_x - facing * slide), -8 - hop), -facing * PI / 2.0, Vector2(facing, 1))
		draw_texture_rect_region(PERSON, Rect2(-26, -31, 60, 60), Rect2(twitch * 60, 0, 60, 60))
		draw_set_transform(Vector2.ZERO)
		return
	# While changing sides the person faces the way they are running.
	var look := -facing if swapping_sides() else facing
	draw_set_transform(Vector2(roundf(pusher_x), 0), 0.0, Vector2(look, 1))
	draw_texture_rect_region(PERSON, Rect2(-26, -57, 60, 60), Rect2(person_frame() * 60, 0, 60, 60))
	draw_set_transform(Vector2.ZERO)
