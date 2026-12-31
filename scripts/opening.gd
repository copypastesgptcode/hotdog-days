extends Node2D
## Hotdog Days: a sunny game about selling hotdogs. You stroll into town, the sun goes down,
## you make a sale, and then it stops being that game.

signal finished

const T := preload("res://scripts/tuning.gd")
const Text := preload("res://scripts/pixel_text.gd")
const STREET := preload("res://art/day_street.png")
const HILLS := preload("res://art/day_hills.png")
const SKY_DAY := preload("res://art/sky_day.png")
const SKY_DUSK := preload("res://art/sky_dusk.png")
const CLOUDS := preload("res://art/clouds.png")
const CUSTOMER := preload("res://art/customer.png")
const REGULAR := preload("res://art/regular.png")
const PASSERBY := preload("res://art/resident_2.png")
const HOTDOG := preload("res://art/hotdog.png")
const CREAM := Color("fbf1d9")
const MUSTARD := Color("e8b84e")
const INK := Color("1b131d")

const SPOT := T.SCREEN_W / 2.0       # where the cart stops, and where play starts
const CUSTOMER_X := SPOT + 50.0
const BODY_X := SPOT + 106.0
const TITLE := "HOTDOG DAYS"
const REACH := 50.0                  # how far from the cart a customer stands

enum Regular { COMING, WAITING, SERVED, LEAVING }

var cart: Node2D
var machine: Node2D
var herd: Node2D
var ash: Node2D
var street: Node2D
var sound: Node2D
var scenery: Node2D               # the street the game is played in

var clock := 0.0
var sunset := 0.0                 # 0 afternoon, 1 dusk. Never goes backwards
var scene_time := -1.0            # seconds since the cart reached its spot
var walked := 0.0
var idle := 0.0
var customer_x := CUSTOMER_X
var customer_frame := 0
var customer_way := -1.0
var regular := Regular.COMING
var regular_x := T.REGULAR_FROM
var regular_time := 0.0              # seconds since they were served
var takings := 0
var shake := 0.0
var legs_down := 0
var done := false
var camera := Camera2D.new()
var back := Node2D.new()
var people := Node2D.new()
var ui := CanvasLayer.new()
var words := Node2D.new()


func _ready() -> void:
	back.z_index = -1
	back.draw.connect(_draw_back)
	people.z_index = 1
	people.draw.connect(_draw_people)
	words.draw.connect(_draw_words)
	ui.add_child(words)
	for node in [back, people, camera, ui]:
		add_child(node)
	cart.position.x = T.WALK_START
	cart.min_x = T.WALK_START - 60.0
	cart.max_x = SPOT
	cart.top_speed = T.STROLL_SPEED
	machine.visible = false
	herd.visible = false
	sound.calm = 1.0
	sound.start_tune()
	_aim_camera(0.0)
	camera.make_current()


## Everything is left exactly as a normal round begins.
func finish() -> void:
	if done:
		return
	done = true
	cart.position.x = SPOT
	cart.velocity = 0.0
	cart.min_x = T.CART_EDGE
	cart.max_x = T.SCREEN_W - T.CART_EDGE
	cart.top_speed = T.CART_MAX_SPEED
	cart.can_push = true
	cart.act = -1
	cart.facing = 1.0
	cart.pusher_x = -T.PUSHER_OFFSET
	machine.visible = true
	machine.roused = false
	machine.plant_feet()
	herd.visible = true
	ash.modulate.a = 1.0
	scenery.self_modulate = Color.WHITE
	sound.calm = 0.0
	sound.stop_tune()
	camera.enabled = false
	finished.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finish()
	elif event.physical_keycode == KEY_SPACE and can_sell():
		if scene_time < 0.0:
			regular = Regular.SERVED
			regular_time = 0.0
		else:
			scene_time = T.SALE_TOSS - 0.25


## Somebody is standing there with their hand out.
func can_sell() -> bool:
	if absf(cart.velocity) > 1.0 or cart.swapping_sides():
		return false
	return regular == Regular.WAITING or scene_time == T.SALE_ASK


func _sold(x: float) -> void:
	takings += 2
	sound.play("ding", x)


func _physics_process(delta: float) -> void:
	if done:
		return
	clock += delta
	shake = maxf(0.0, shake - delta * 14.0)
	walked = maxf(walked, cart.position.x - T.WALK_START)
	idle = 0.0 if absf(cart.velocity) > 5.0 else idle + delta
	var before := sunset
	sunset = maxf(sunset, smoothstep(T.SUNSET_FROM, T.SUNSET_TO, cart.position.x))
	sound.calm = 1.0 - smoothstep(0.45, 1.0, sunset)
	ash.modulate.a = smoothstep(0.7, 1.0, sunset)
	scenery.self_modulate = Color.WHITE.lerp(Color(1.5, 1.4, 1.25), 1.0 - sunset)
	sound.sour_tune(sunset)
	_serve_regular(delta)
	if scene_time < 0.0:
		# Rolls to a stop on its mark by itself
		if cart.position.x >= SPOT - T.STROLL_SPEED * T.STROLL_SPEED / (2.0 * T.CART_BRAKE):
			cart.can_push = false
			if absf(cart.velocity) < 1.0:
				scene_time = 0.0
				cart.position.x = SPOT
				# The view is all brick from here, so the real sky can go up behind it
				herd.visible = true
	else:
		_play(delta)
	if done:
		return
	_aim_camera(delta)
	for node in [self, back, people, words]:
		node.queue_redraw()


## The first customer walks up, and stands in your way until you sell to them.
func _serve_regular(delta: float) -> void:
	match regular:
		Regular.COMING:
			if walked > 40.0:
				regular_x -= T.REGULAR_SPEED * delta
			if regular_x - cart.position.x < REACH + 16.0:
				cart.can_push = false
				cart.facing = 1.0
			if regular_x - cart.position.x <= REACH:
				regular_x = cart.position.x + REACH
				regular = Regular.WAITING
		Regular.WAITING:
			regular_x = cart.position.x + REACH
		Regular.SERVED:
			var was := regular_time
			regular_time += delta
			cart.act = cart.TOSS if regular_time < 0.6 else -1
			if was < 0.8 and regular_time >= 0.8:
				_sold(cart.position.x)
				cart.can_push = true
			if regular_time > 2.0:
				regular = Regular.LEAVING
		Regular.LEAVING:
			regular_time += delta
			regular_x -= T.REGULAR_SPEED * delta


func _play(delta: float) -> void:
	var was := scene_time
	if scene_time <= T.SALE_ASK:
		scene_time = minf(scene_time + delta, T.SALE_ASK)      # they can wait all day
	else:
		scene_time += delta
	var now := func(at: float) -> bool: return was < at and scene_time >= at
	cart.act = -1
	if scene_time > T.SALE_TOSS - 0.25 and scene_time < T.SALE_TOSS + 0.35:
		cart.act = cart.TOSS
	if now.call(T.SALE_CAUGHT):
		_sold(SPOT)
	if now.call(T.BODY_LANDS):
		street.splat(BODY_X)
		sound.play("splat", BODY_X)
		sound.stop_tune()
		sound.hush = 1.2
		shake = 3.0
	if scene_time > T.CALL_AT + 0.35:
		cart.act = cart.LOOK_UP
	if now.call(T.CALL_AT):
		sound.play("call", SPOT)

	# The customer
	if scene_time < T.SALE_ASK:
		customer_frame = 0
	elif scene_time < T.SALE_EAT:
		customer_frame = 1
	elif scene_time < T.BODY_LANDS:
		customer_frame = 2 + int((scene_time - T.SALE_EAT) * 3.5) % 2
	elif scene_time < T.LEGS_AT[0] + 0.25:
		customer_frame = 4 if scene_time > T.CALL_AT + 0.25 else 3
		if scene_time > T.BODY_LANDS + 0.35:
			customer_way = 1.0       # turns to look at it
	else:
		customer_way = 1.0
		customer_x += 165.0 * delta
		customer_frame = 5 + int(clock * 165.0 / T.RUN_CYCLE_PX * 8.0) % 8

	# Three legs come down out of nowhere, one after another
	for n in 3:
		var leg: int = [2, 0, 1][n]
		var fall := clampf((scene_time - T.LEGS_AT[n]) / 0.16, 0.0, 1.0)
		machine.raise_foot(leg, 330.0 * (1.0 - fall * fall))
		if n == 0 and fall > 0.0:
			machine.visible = true
		if now.call(T.LEGS_AT[n] + 0.16):
			legs_down += 1
			shake = 5.0
			street.dust(machine.feet[leg].x)
			sound.play("slam" if n == 0 else "footfall", machine.feet[leg].x)
	# Then the rest of it leans down to have a look at you
	var lean := smoothstep(T.PULL_BACK_TO - 1.3, T.PULL_BACK_TO + 0.2, scene_time)
	machine.position = Vector2(SPOT, lerpf(T.BODY_STAND, 62.0, lean))
	machine.roused = lean > 0.6
	machine.clock += delta
	machine.queue_redraw()
	if scene_time >= T.PLAY_AT:
		# The dropped hotdog stays where it fell
		street.hotdogs.append({pos = Vector2(CUSTOMER_X - 10.0, T.GROUND_Y + 3.0), vel = Vector2.ZERO, floor = T.GROUND_Y + 3.0, turn = 3.0, spin = 0.0, bounces = -1})
		finish()


func _aim_camera(_delta: float) -> void:
	var out := smoothstep(T.PULL_BACK_FROM, T.PULL_BACK_TO, scene_time)
	var zoom := lerpf(T.OPENING_ZOOM, 1.0, out)
	var half := Vector2(320, 180) / zoom
	var x := clampf(cart.position.x + 40.0, -1280.0 + half.x, SPOT)
	camera.zoom = Vector2(zoom, zoom)
	camera.position = Vector2(x if zoom < T.OPENING_ZOOM else roundf(x), 360.0 - half.y)
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, 0.0)).round() / zoom


func daylight_tint() -> Color:
	var gold := Color(1.0, 0.84, 0.64)
	if sunset < 0.5:
		return Color.WHITE.lerp(gold, sunset * 2.0)
	return gold.lerp(T.DUSK_TINT, sunset * 2.0 - 1.0)


func _view_left() -> float:
	return camera.position.x - 160.0


func _draw_back() -> void:
	if scene_time >= 0.0:
		return
	var at := Vector2(_view_left(), 180.0)
	back.draw_texture(SKY_DAY, at)
	back.draw_texture(SKY_DUSK, at, Color(1, 1, 1, smoothstep(0.1, 0.9, sunset)))
	# The sun slides down behind the rooftops
	var sun := at + Vector2(lerpf(214, 250, sunset), lerpf(26, 150, sunset)).round()
	var hot := Color("fffbe2").lerp(Color("ffc46b"), sunset)
	for ring in [[26.0, 0.12], [19.0, 0.2]]:
		back.draw_circle(sun, ring[0], Color(hot, ring[1]))
	back.draw_circle(sun, 12.0, hot)
	var drift := fposmod(clock * 3.0 + (at.x + 1280.0) * 0.12, 420.0)
	for k in 2:
		back.draw_texture(CLOUDS, at + Vector2(roundf(k * 420.0 - drift), 14), Color(1.0, lerpf(1.0, 0.68, sunset), lerpf(1.0, 0.5, sunset), lerpf(1.0, 0.45, sunset)))
	# Birds, all heading the other way
	var flock := smoothstep(-760.0, -180.0, cart.position.x)
	if flock > 0.0 and flock < 1.0:
		for i in 9:
			var p := at + Vector2(360.0 - flock * 480.0 + absf(i - 4) * 9.0, 40.0 + i * 5.0 + 2.0 * sin(clock * 3.0 + i)).round()
			var flap := 2 if sin(clock * 13.0 + i * 1.7) > 0.0 else -1
			for side in [-1, 1]:
				back.draw_line(p, p + Vector2(4 * side, -flap), INK.lerp(Color("5a5560"), 0.6), 1.0)
	back.draw_texture(HILLS, at - Vector2(roundf((at.x + 1280.0) * 0.36), 0), daylight_tint())


func _draw() -> void:
	draw_texture(STREET, Vector2(-1280, 180), daylight_tint())
	# Street lamps come on as the light goes
	for i in T.OPENING_LAMPS.size():
		if sunset > 0.3 + i * 0.05:
			var x: float = T.OPENING_LAMPS[i]
			draw_circle(Vector2(x, 245), 17.0, Color(1.0, 0.85, 0.5, 0.14))
			draw_circle(Vector2(x, 245), 9.0, Color(1.0, 0.85, 0.5, 0.25))
			draw_rect(Rect2(x - 4, 240, 9, 11), Color("fff0b8"))


func _person(sheet: Texture2D, x: float, frame: int, way: float) -> void:
	people.draw_set_transform(Vector2(roundf(x), T.GROUND_Y), 0.0, Vector2(way, 1))
	people.draw_texture_rect_region(sheet, Rect2(-26, -57, 60, 60), Rect2(frame * 60, 0, 60, 60))
	people.draw_set_transform(Vector2.ZERO)


func _hotdog(at: Vector2, turn: float) -> void:
	people.draw_set_transform(at.round(), turn, Vector2(0.7, 0.7))
	people.draw_texture(HOTDOG, Vector2(-10, -6))
	people.draw_set_transform(Vector2.ZERO)


func _draw_people() -> void:
	_draw_regular()
	_person(CUSTOMER, customer_x, customer_frame, customer_way)
	var s := scene_time
	var hand := Vector2(customer_x + customer_way * 18.0, T.GROUND_Y - 35.0)
	if s > T.SALE_TOSS - 0.25 and s < T.SALE_CAUGHT:
		_toss(s - T.SALE_TOSS + 0.25, hand)
	elif s >= T.SALE_CAUGHT and s < T.SALE_EAT:
		_hotdog(hand, 0.0)
	elif s >= T.SALE_EAT and s < T.BODY_LANDS + 0.35:
		_hotdog(Vector2(customer_x + customer_way * 11.0, T.GROUND_Y - (42.0 if customer_frame == 2 else 38.0)), 0.0)
	elif s >= T.BODY_LANDS + 0.35:
		# Dropped
		var fell := minf((s - T.BODY_LANDS - 0.35) / 0.35, 1.0)
		_hotdog(Vector2(CUSTOMER_X - 10.0, T.GROUND_Y - 38.0 * (1.0 - fell * fell) + 3.0), fell * 3.0)
	if s >= T.BODY_FALLS and s < T.BODY_LANDS:
		var t := (s - T.BODY_FALLS) / (T.BODY_LANDS - T.BODY_FALLS)
		people.draw_set_transform(Vector2(BODY_X, lerpf(130.0, T.GROUND_Y - 8.0, t)), 2.4 + t * 1.5)
		people.draw_texture_rect_region(PASSERBY, Rect2(-26, -31, 60, 60), Rect2(int(clock * 14.0) % 4 * 60, 0, 60, 60))
		people.draw_set_transform(Vector2.ZERO)
	_plus(s - T.SALE_CAUGHT)


func _draw_regular() -> void:
	var frame := 1
	var way := -1.0
	match regular:
		Regular.COMING:
			frame = 13 + int(absf(regular_x) / 44.0 * 8.0) % 8 if walked > 40.0 else 0
		Regular.SERVED:
			frame = 1 if regular_time < 1.2 else 2 + int(regular_time * 3.5) % 2
		Regular.LEAVING:
			frame = 13 + int(absf(regular_x) / 44.0 * 8.0) % 8
			if regular_x < _view_left() - 40.0:
				return
	_person(REGULAR, regular_x, frame, way)
	if regular == Regular.SERVED:
		var hand := Vector2(regular_x - 18.0, T.GROUND_Y - 35.0)
		if regular_time < 0.8:
			_toss(regular_time, hand)
		elif regular_time < 1.2:
			_hotdog(hand, 0.0)
		else:
			_hotdog(Vector2(regular_x - 11.0, T.GROUND_Y - (42.0 if frame == 2 else 38.0)), 0.0)
	if regular >= Regular.SERVED:
		_plus(regular_time - 0.8)


## Held up for a quarter of a second, then over the counter and into the hand.
func _toss(time: float, hand: Vector2) -> void:
	var from := Vector2(cart.position.x - T.PUSHER_OFFSET + 17.0, T.GROUND_Y - 49.0)
	var t := clampf((time - 0.25) / 0.55, 0.0, 1.0)
	_hotdog(from.lerp(hand, t) - Vector2(0, 116.0 * t * (1.0 - t)), t * TAU)


func _plus(age: float) -> void:
	if age >= 0.0 and age < 1.3:
		Text.draw(people, "+$2", Vector2(cart.position.x, T.GROUND_Y - 98.0 - 16.0 * age), 2, MUSTARD, 0.5)


func _draw_words() -> void:
	# Takings, as if they were going to matter
	if scene_time < T.BODY_LANDS:
		words.draw_set_transform(Vector2(24, 22), 0.0, Vector2(1.5, 1.5))
		words.draw_texture(HOTDOG, Vector2(-10, -6))
		words.draw_set_transform(Vector2.ZERO)
		Text.draw(words, "$%d" % takings, Vector2(46, 15), 2, CREAM)
	var fade := smoothstep(0.4, 1.0, clock)
	_draw_title()
	if can_sell():
		_draw_space(Vector2(320, 84))
	elif cart.can_push and scene_time < 0.0 and fade > 0.0 and (walked < 60.0 or idle > 3.0):
		_draw_keys(Vector2(320, 84))
	if scene_time < T.PULL_BACK_FROM:
		Text.draw(words, "ESC TO SKIP", Vector2(628, 345), 1, Color(CREAM, 0.8), 1.0)


## Big bouncy letters, which hop off the top once you set out.
func _draw_title() -> void:
	var away := maxf(0.0, walked - 25.0) * 1.6
	if away > 90.0:
		return
	var left := 320.0 - Text.width(TITLE, 5) / 2.0
	for i in TITLE.length():
		var drop := 1.0 - pow(1.0 - clampf(clock * 2.0 - i * 0.09, 0.0, 1.0), 3.0)
		var at := Vector2(left + i * 30.0, 24.0 - 80.0 * (1.0 - drop) - away + roundf(2.5 * sin(clock * 5.0 - i * 0.6)))
		for side in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3), Vector2(3, 5)]:
			Text.draw(words, TITLE[i], at + side, 5, INK)
		Text.draw(words, TITLE[i], at, 5, MUSTARD if i % 2 == 0 else CREAM)


func _draw_space(at: Vector2) -> void:
	var down := 2.0 if fmod(clock, 0.8) > 0.5 else 0.0
	words.draw_rect(Rect2(at.x - 56, at.y - 2 + down, 112, 32 - down), INK)
	words.draw_rect(Rect2(at.x - 54, at.y + 22, 108, 6), Color("946420"))
	words.draw_rect(Rect2(at.x - 54, at.y + down, 108, 24), MUSTARD)
	Text.draw(words, "SPACE", at + Vector2(0, 5 + down), 2, CREAM, 0.5)
	Text.draw(words, "SELL A HOTDOG", at + Vector2(0, 40), 2, CREAM, 0.5)


func _draw_keys(at: Vector2) -> void:
	var push := fmod(clock, 1.0) > 0.6
	for side in [-1, 1]:
		var down := 2.0 if side == 1 and push else 0.0
		var key := Rect2(at.x + side * 20.0 - 16.0, at.y + down, 32, 30)
		words.draw_rect(Rect2(key.position.x - 2, at.y - 2 + down, 36, 38 - down), INK)
		words.draw_rect(Rect2(key.position.x, at.y + 28, 32, 6), Color("b3a083"))
		words.draw_rect(key, MUSTARD if side == 1 else CREAM)
		var c := key.get_center()
		words.draw_colored_polygon(PackedVector2Array([c + Vector2(8 * side, 0), c + Vector2(-1 * side, -8), c + Vector2(-1 * side, 8)]), INK)
		words.draw_rect(Rect2(c.x - 8 if side == 1 else c.x, c.y - 2, 8, 4), INK)
	Text.draw(words, "WALK", at + Vector2(0, 44), 2, CREAM, 0.5)
