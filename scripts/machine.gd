extends Node2D
## The three-legged machine-creature. Behaves like a trained hunting animal: walks
## upright in jerks,
## crouches to take people from windows, and stabs at the cart when its light
## finds it. Position is the middle of its body.

signal struck(x: float)
signal hit_cart
signal foot_down(x: float)
signal grabbed(x: float)

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")
const BODY := preload("res://art/machine_body.png")   # rear, then front
const THIGH := preload("res://art/machine_thigh.png")
const SHIN := preload("res://art/machine_shin.png")
const SPIKE := preload("res://art/machine_spike.png")
const JOINT := preload("res://art/machine_joint.png")

const THIGH_LEN := 172.0
const SHIN_LEN := 172.0
const SPIKE_LEN := 60.0
const HIPS := [Vector2(-18, 12), Vector2(6, 8), Vector2(30, 12)]   # left, far, right
const HINGE := Vector2(-12, 0)   # where the tail section bends
const FOOT_Y := T.GROUND_Y + 5.0
const EYE_ON_HEAD := Vector2(34, 26)
const GREEN := Color("7dff5a")
const INK := Color("1b131d")

var rng := RandomNumberGenerator.new()
var cart: Node2D
var thrower: Node2D
var searchlight: Node2D
var clock := 0.0
var speed := 0.0
var face := 1.0          # way the head points, -1 to 1 while turning
var burst := 0.5         # time left in this burst of walking, negative while frozen
var twitch := Vector2.ZERO
var sag := 0.0           # dip as weight comes onto a foot
var feet: Array[Vector2] = []
var steps := [{}, {}, {}]
var strike_time := -1.0  # seconds since it saw you, or -1
var strike_leg := 0
var roused := false      # eye lit and watching you, during the opening
var leaving := false     # the round is over and it has better things to do
var excited := 0.0       # time left quivering after a bark
var strike_x := 0.0
var strike_from := Vector2.ZERO
var releases: Array[Dictionary] = []
var front := Node2D.new()   # the striking leg is drawn over the cart


func _ready() -> void:
	rng.randomize()
	position = Vector2(T.SCREEN_W / 2.0, T.BODY_STAND)
	for i in 3:
		feet.append(Vector2(position.x + _stance(i), FOOT_Y - (6.0 if i == 1 else 0.0)))
	front.z_index = 5
	front.draw.connect(func() -> void:
		if strike_time >= 0.0:
			_draw_leg(front, strike_leg, Color.WHITE))
	add_child(front)


## Standing square, as at the start of a round.
func plant_feet() -> void:
	for i in 3:
		raise_foot(i, 0.0)


func raise_foot(i: int, by: float) -> void:
	feet[i] = Vector2(T.SCREEN_W / 2.0 + [-T.STANCE_TALL, 12.0, T.STANCE_TALL][i], _rest_y(i) - by)


## 0 when upright, 1 when crouched right down.
func crouch() -> float:
	return clampf(inverse_lerp(T.BODY_STAND, T.BODY_CROUCH_LOW, position.y), 0.0, 1.0)


func _stance(i: int) -> float:
	var out := lerpf(T.STANCE_TALL, T.STANCE_LOW, crouch())
	return [-out, 12.0, out][i]


func eye() -> Vector2:
	return position + _body_base() * (_front() * EYE_ON_HEAD)


func strike() -> void:
	strike_time = 0.0
	strike_x = cart.position.x
	# Use an outer leg, whichever foot is closer.
	strike_leg = 0 if absf(feet[0].x - strike_x) < absf(feet[2].x - strike_x) else 2
	strike_from = feet[strike_leg]
	steps[strike_leg] = {}
	# Slam a stepping foot down first, so it always stands on something.
	for i in 3:
		if not steps[i].is_empty():
			feet[i] = Vector2(steps[i].to, _rest_y(i))
			steps[i] = {}
			break


## Called when someone leaves its grip, so the tentacle can recoil.
func let_go(plan: Dictionary) -> void:
	releases.append({at = plan.from, age = 0.0})


func _reaching() -> Dictionary:
	for plan in thrower.warnings:
		if plan.time - thrower.clock < T.THROW_WARNING:
			return plan
	return {}


func _physics_process(delta: float) -> void:
	clock += delta
	var goal := _goal()
	_walk(goal.x, delta)
	position.y = lerpf(position.y, goal.y, 1.0 - exp(-7.0 * delta))
	sag = move_toward(sag, 0.0, 14.0 * delta)
	excited = maxf(0.0, excited - delta)
	_move_feet(delta)
	if strike_time >= 0.0:
		_strike(delta)
	for plan in thrower.warnings:
		if plan.time - thrower.clock <= T.GRAB_AT and not plan.get("grabbed", false):
			plan.grabbed = true
			grabbed.emit(plan.window.x)
	for release in releases.duplicate():
		release.age += delta
		if release.age > 0.3:
			releases.erase(release)
	var look: float = goal.look - position.x
	if absf(look) > 20.0:
		face = move_toward(face, signf(look), 5.0 * delta)
	queue_redraw()
	front.queue_redraw()


## Where the body wants to be, and what the head is looking at.
func _goal() -> Dictionary:
	if leaving:
		return {x = 1100.0, y = T.BODY_STAND, look = 1100.0}
	if strike_time >= 0.0:
		var side := signf(position.x - strike_x) if position.x != strike_x else 1.0
		return {x = strike_x + side * 85.0, y = T.BODY_ATTACK, look = strike_x}
	var plan := _reaching()
	var light_on: bool = searchlight.active()
	var hunting: bool = light_on and searchlight.sweeps[searchlight.current].quiet
	if plan.is_empty() and thrower.warnings.size() > 0 and not hunting:
		plan = thrower.warnings[0]   # stroll towards the next window
	if not plan.is_empty():
		var side := 1.0 if plan.window.x < T.SCREEN_W / 2.0 else -1.0
		var low := T.BODY_CROUCH_LOW if plan.window.y > 160.0 else T.BODY_CROUCH_HIGH
		var near: bool = plan.time - thrower.clock < T.THROW_WARNING
		return {x = plan.window.x + side * 80.0, y = low if near else (T.BODY_SEARCH if light_on else T.BODY_STAND),
			look = searchlight.light_x() if light_on else plan.window.x}
	if light_on:
		var x: float = searchlight.light_x()
		return {x = T.SCREEN_W / 2.0 + (x - T.SCREEN_W / 2.0) * 0.6, y = T.BODY_SEARCH, look = x}
	return {x = position.x, y = T.BODY_STAND, look = position.x + face * 50.0}


func _walk(goal_x: float, delta: float) -> void:
	if not leaving:
		goal_x = clampf(goal_x, T.BODY_MIN_X, T.BODY_MAX_X)
	var charging := strike_time >= 0.0
	burst -= delta
	if burst < -0.12:
		burst = rng.randf_range(0.18, 0.6)
		twitch = Vector2(rng.randi_range(-2, 2), rng.randi_range(-1, 2))
	# It never outruns its own legs: the body waits for a foot that is far behind.
	var way := signf(goal_x - position.x)
	var lag := 0.0
	for i in 3:
		if not (charging and i == strike_leg):
			lag = maxf(lag, (position.x + _stance(i) - feet[i].x) * way)
	var top := T.CHARGE_SPEED if charging else T.WALK_SPEED
	var wish := clampf((goal_x - position.x) * 5.0, -top, top)
	if lag > 115.0 or (burst < 0.0 and not charging):
		wish = 0.0
	speed = move_toward(speed, wish, 1600.0 * delta)
	position.x += speed * delta


func _move_feet(delta: float) -> void:
	var busy := 1 if strike_time >= 0.0 else 0
	for i in 3:
		if steps[i].is_empty():
			continue
		busy += 1
		var step: Dictionary = steps[i]
		step.t += delta / T.STEP_TIME
		# Snatches the foot up, hangs, then plants it.
		var across := smoothstep(0.25, 0.9, step.t)
		feet[i] = Vector2(lerpf(step.from, step.to, across), _rest_y(i) - 38.0 * pow(sin(PI * minf(step.t, 1.0)), 0.6))
		if step.t >= 1.0:
			feet[i] = Vector2(step.to, _rest_y(i))
			steps[i] = {}
			sag = 3.0
			foot_down.emit(feet[i].x)
			busy -= 1
	while busy < 2:
		var worst := -1
		var worst_gap := T.STEP_TRIGGER
		for i in 3:
			if not steps[i].is_empty() or (strike_time >= 0.0 and i == strike_leg):
				continue
			var gap := absf(position.x + _stance(i) - feet[i].x)
			if gap > worst_gap:
				worst = i
				worst_gap = gap
		if worst < 0:
			return
		steps[worst] = {t = 0.0, from = feet[worst].x, to = position.x + _stance(worst) + speed * 0.22}
		busy += 1


func _rest_y(i: int) -> float:
	return FOOT_Y - (6.0 if i == 1 else 0.0)


func _strike(delta: float) -> void:
	var before := strike_time
	strike_time += delta
	if strike_time < T.STRIKE_LOCK:
		strike_x = cart.position.x
	var raised := Vector2(strike_x, T.GROUND_Y - 120.0)
	if strike_time < T.STRIKE_FALL:
		var rise := smoothstep(0.0, T.STRIKE_LOCK * 0.8, strike_time)
		feet[strike_leg] = strike_from.lerp(raised, rise) + Vector2(rng.randf_range(-1, 1), 0)
	else:
		var fall := clampf((strike_time - T.STRIKE_FALL) / (T.STRIKE_LAND - T.STRIKE_FALL), 0.0, 1.0)
		feet[strike_leg] = raised.lerp(Vector2(strike_x, FOOT_Y), fall * fall)
	if before < T.STRIKE_LAND and strike_time >= T.STRIKE_LAND:
		sag = 6.0
		struck.emit(strike_x)
		if absf(cart.position.x - strike_x) < T.STRIKE_HALF_W and not cart.is_hidden():
			hit_cart.emit()
	if strike_time >= T.STRIKE_LAND + 0.35:
		strike_time = -1.0


func _draw() -> void:
	_draw_strike_mark()
	_draw_leg(self, 1, Color(0.62, 0.56, 0.62))
	for i in [0, 2]:
		if not (strike_time >= 0.0 and i == strike_leg):
			_draw_leg(self, i, Color.WHITE)
	var at := (twitch + Vector2(0, sag)).round()
	for plan in thrower.warnings:
		_draw_grab(plan, at)
	for release in releases:
		var home := Vector2(16 * face, 26)
		_draw_tentacle(at, (release.at - position).lerp(home, smoothstep(0.0, 0.3, release.age)))
	_draw_body()


func _body_base() -> Transform2D:
	var turn := signf(face) * maxf(0.35, absf(face))
	return Transform2D(0.0, Vector2(turn, 1), 0.0, (twitch + Vector2(0, sag)).round())


## Head and shoulders. Noses downward to work, bobs as it casts about for a
## scent, and quivers with excitement when it finds you.
func _front() -> Transform2D:
	var tilt := 0.24 * crouch() + 0.015 * sin(clock * 2.2)
	if searchlight.active():
		tilt += 0.05 * sin(clock * 7.0)
	if excited > 0.0 or (strike_time >= 0.0 and strike_time < T.STRIKE_LOCK):
		tilt += 0.07 * sin(clock * 48.0)
	return Transform2D(tilt, Vector2.ZERO)


## The tail section hangs from the hinge, tucks under when it crouches, and
## trails behind when it walks.
func _rear() -> Transform2D:
	var bend := -0.62 * crouch() + 0.05 * sin(clock * 2.2 - 1.0) + clampf(speed * signf(face) / 1500.0, -0.16, 0.16)
	return _front() * Transform2D(bend, HINGE)


func _draw_body() -> void:
	var base := _body_base()
	# Skin inside the hinge, seen only where the two shells part
	draw_set_transform_matrix(base * _front())
	draw_circle(HINGE + Vector2(-3, -3), 23.0, INK)
	draw_circle(HINGE + Vector2(-3, -3), 22.0, Color("7d6272"))
	for i in 4:
		draw_arc(HINGE + Vector2(3, -3), 14.0 + i * 4.0, PI * 0.75, PI * 1.45, 12, Color("503f51"), 1.0)
	draw_set_transform_matrix(base * _rear())
	draw_texture_rect_region(BODY, Rect2(Vector2(-80, -46) - HINGE, Vector2(170, 92)), Rect2(0, 0, 170, 92))
	draw_set_transform_matrix(base * _front())
	draw_texture_rect_region(BODY, Rect2(-80, -46, 170, 92), Rect2(170, 0, 170, 92))
	draw_set_transform(Vector2.ZERO)
	_draw_eye()


func _draw_eye() -> void:
	var middle := (eye() - position).round()
	var awake: bool = searchlight.active() or roused
	draw_circle(middle, 8.0, INK)
	draw_circle(middle, 6.5, GREEN if awake else Color("3f7a3a"))
	var aim := Vector2(0, 2)
	if awake:
		aim = (Vector2(cart.position.x if roused else searchlight.light_x(), T.GROUND_Y) - eye()).normalized() * 2.5
	draw_circle(middle + aim.round(), 3.5, Color("f0ffe0") if awake else Color("6fae5c"))


func _draw_grab(plan: Dictionary, at: Vector2) -> void:
	var left: float = plan.time - thrower.clock
	if left > T.THROW_WARNING:
		return
	var home := position + Vector2(16 * face, 26)
	var tip: Vector2
	if left > T.GRAB_AT:
		tip = home.lerp(plan.window, smoothstep(T.THROW_WARNING, T.GRAB_AT + 0.1, left))
	else:
		# Drags them out, then whips them up to where they are let go.
		var pull := 1.0 - left / T.GRAB_AT
		tip = plan.window.lerp(plan.from, pull * pull) + Vector2(0, 10.0 * sin(PI * pull))
	_draw_tentacle(at, tip - position)
	if left <= T.GRAB_AT:
		var frame := int(clock * 14.0) % 4
		draw_texture_rect_region(Victim.LOOKS[plan.look], Rect2((tip - position).round() + Vector2(-26, -26), Vector2(60, 60)), Rect2(frame * 60, 0, 60, 60))


func _draw_tentacle(at: Vector2, tip: Vector2) -> void:
	var start := at + Vector2(16 * face, 16)
	var bow := Vector2(0, 46.0 + 8.0 * sin(clock * 5.0))
	var links := 26
	for layer in 2:
		for i in links + 1:
			var t := float(i) / links
			var p := start.lerp(tip, t) + bow * 4.0 * t * (1.0 - t) * 0.6 + Vector2(sin(clock * 7.0 + t * 9.0), 0) * 3.0 * t * (1.0 - t)
			var r := lerpf(5.0, 2.0, t)
			if layer == 0:
				draw_circle(p.round(), r + 1.0, Color("1b131d"))
			else:
				draw_circle(p.round(), r, Color("665d68") if i % 3 else Color("9a8c86"))
	# Crab pincers
	var out := (tip - start).normalized()
	for side in [-1.0, 1.0]:
		var mid := tip + out.rotated(0.9 * side) * 8.0
		var end := mid + out.rotated(-0.5 * side) * 8.0
		draw_polyline(PackedVector2Array([tip, mid, end]), INK, 6.0)
		draw_polyline(PackedVector2Array([tip, mid, end]), Color("c9b094"), 3.0)


func _draw_strike_mark() -> void:
	if strike_time < 0.0 or strike_time > T.STRIKE_LAND:
		return
	var close := strike_time / T.STRIKE_LAND
	draw_set_transform(Vector2(strike_x, T.GROUND_Y + 8.0) - position, 0.0, Vector2(1, 0.22))
	draw_circle(Vector2.ZERO, T.STRIKE_HALF_W * close, Color(0.06, 0.03, 0.06, 0.75))
	draw_arc(Vector2.ZERO, T.STRIKE_HALF_W, 0.0, TAU, 32, Color("e8b84e"), 3.0 if strike_time >= T.STRIKE_LOCK else 1.5)
	draw_set_transform(Vector2.ZERO)


## The tip hangs almost straight down when planted, and curls in when lifted.
func _ankle(i: int) -> Vector2:
	var out: float = [-1.0, -signf(face), 1.0][i]
	var lift := clampf((_rest_y(i) - feet[i].y) / 38.0, 0.0, 1.0)
	if strike_time >= 0.0 and i == strike_leg:
		lift = 0.0
	return feet[i] - Vector2(0, SPIKE_LEN).rotated(out * lerpf(0.12, 0.75, lift))


## How far a leg is being asked to reach, against its full length.
func stretch(i: int) -> float:
	return _hip(i).distance_to(_ankle(i)) / (THIGH_LEN + SHIN_LEN)


func _hip(i: int) -> Vector2:
	return position + twitch + Vector2(HIPS[i].x, HIPS[i].y + sag)


func _draw_leg(on: Node2D, i: int, tint: Color) -> void:
	var hip := _hip(i)
	var ankle := _ankle(i)
	var foot := feet[i]
	var long := maxf(1.0, stretch(i) * 1.001)
	var a := THIGH_LEN * long
	var b := SHIN_LEN * long
	var d := maxf(hip.distance_to(ankle), 1.0)
	var dir := (ankle - hip).normalized()
	var k := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, a * a - k * k))
	var out: float = [-1.0, -signf(face), 1.0][i]
	var knee := hip + dir * k + Vector2(dir.y, -dir.x) * h * out
	hip -= position
	knee -= position
	ankle -= position
	foot -= position
	# Soft joints first, then the hard parts overlapping them like armour
	for at in [hip, knee]:
		on.draw_set_transform(at.round(), (ankle - hip).angle())
		on.draw_texture(JOINT, Vector2(-13, -13), tint)
	on.draw_set_transform(ankle.round(), 0.0, Vector2(0.7, 0.7))
	on.draw_texture(JOINT, Vector2(-13, -13), tint)
	on.draw_set_transform(ankle.round(), (foot - ankle).angle() - PI / 2.0, Vector2(1, 1))
	on.draw_texture(SPIKE, Vector2(-20, -10), tint)
	on.draw_set_transform(knee.round(), (ankle - knee).angle() - PI / 2.0, Vector2(1, long))
	on.draw_texture(SHIN, Vector2(-20, -12), tint)
	on.draw_set_transform(hip.round(), (knee - hip).angle() - PI / 2.0, Vector2(1, long))
	on.draw_texture(THIGH, Vector2(-22, -12), tint)
	on.draw_set_transform(Vector2.ZERO)
