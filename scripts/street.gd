extends Node2D
## Splats, which stay all round, and the shadows showing where people will land.

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")
const GRIT := [Color("a38b7c"), Color("85706a"), Color("453539")]
const MUSTARD := [Color("e8b84e"), Color("f2cf6b"), Color("c8922f")]
const HOTDOG := preload("res://art/hotdog.png")
const REDS := [Color("a30f1c"), Color("d01a28"), Color("7a0a16")]

var stains: Array[Dictionary] = []   # rect, color
var drops: Array[Dictionary] = []    # pos, vel, floor, size, color
var hotdogs: Array[Dictionary] = []
var splats := 0
var front := Node2D.new()   # hotdogs are drawn over the cart
var thrower: Node2D


func _ready() -> void:
	front.z_index = 4
	front.draw.connect(_draw_hotdogs)
	add_child(front)


## The cart is hit: hotdogs tumble out and the mustard bursts.
func spill(x: float) -> void:
	for i in 7:
		hotdogs.append({
			pos = Vector2(x + randf_range(-16, 16), T.GROUND_Y - 40.0), vel = Vector2(randfn(0.0, 80.0), randf_range(-230, -110)),
			floor = T.GROUND_Y + randf_range(0, 13), turn = randf_range(0, TAU), spin = randf_range(-14, 14), bounces = 2,
		})
	for i in 34:
		drops.append({
			pos = Vector2(x - 16, T.GROUND_Y - 42.0), vel = Vector2(randfn(-15.0, 60.0), randf_range(-210, -60)),
			floor = T.GROUND_Y + randf_range(1, 15), size = randi_range(1, 3), color = MUSTARD.pick_random(),
		})
	var pool := x + randf_range(-26, 10)
	for i in 9:
		var width := roundf(randf_range(5, 14))
		stains.append({rect = Rect2(roundf(pool + randfn(0.0, 6.0) - width / 2.0), T.GROUND_Y + randi_range(4, 11), width, randi_range(1, 2)), color = MUSTARD.pick_random()})


func _roll(delta: float) -> void:
	for dog in hotdogs:
		if dog.bounces < 0:
			continue
		dog.vel.y += 560.0 * delta
		dog.pos += dog.vel * delta
		dog.turn += dog.spin * delta
		if dog.pos.y >= dog.floor and dog.vel.y > 0.0:
			dog.pos.y = dog.floor
			dog.vel = Vector2(dog.vel.x * 0.5, dog.vel.y * -0.4)
			dog.spin *= 0.5
			dog.bounces -= 1
			if dog.bounces < 0:
				dog.turn = roundf(dog.turn / PI) * PI + randf_range(-0.3, 0.3)   # comes to rest lying flat


func _draw_hotdogs() -> void:
	for dog in hotdogs:
		front.draw_set_transform(dog.pos.round(), dog.turn)
		front.draw_texture(HOTDOG, Vector2(-10, -8))
	front.draw_set_transform(Vector2.ZERO)


func splat(x: float) -> void:
	splats += 1
	x = roundf(x)
	for i in 16:
		var spread := randfn(0.0, 11.0)
		var width := roundf(randf_range(5, 17) * (1.0 - minf(absf(spread) / 40.0, 0.7)))
		_stain(Rect2(x + roundf(spread) - floorf(width / 2.0), T.GROUND_Y + randi_range(1, 11), width, randi_range(1, 3)))
	for i in 26:
		drops.append({
			pos = Vector2(x, T.GROUND_Y - 4.0), vel = Vector2(randfn(0.0, 75.0), randf_range(-190, -40)),
			floor = T.GROUND_Y + randf_range(1, 15), size = randi_range(1, 3), color = REDS.pick_random(),
		})


## Grit thrown up where a leg comes down.
func dust(x: float) -> void:
	for i in 30:
		drops.append({
			pos = Vector2(x + randf_range(-10, 10), T.GROUND_Y), vel = Vector2(randfn(0.0, 95.0), randf_range(-170, -30)),
			floor = T.GROUND_Y + randf_range(1, 15), size = randi_range(1, 3), color = GRIT.pick_random(),
		})
	stains.append({rect = Rect2(x - 5, T.GROUND_Y + 3, 10, 3), color = GRIT[2]})
	stains.append({rect = Rect2(x - 9, T.GROUND_Y + 4, 18, 1), color = GRIT[2]})


func _stain(rect: Rect2) -> void:
	stains.append({rect = rect, color = REDS.pick_random()})


func _physics_process(delta: float) -> void:
	_roll(delta)
	front.queue_redraw()
	for drop in drops.duplicate():
		drop.vel.y += 520.0 * delta
		drop.pos += drop.vel * delta
		if drop.pos.y >= drop.floor:
			stains.append({rect = Rect2(drop.pos.round(), Vector2(drop.size + 1, 1)), color = drop.color})
			drops.erase(drop)
	queue_redraw()


func _draw() -> void:
	for stain in stains:
		draw_rect(stain.rect, stain.color)
	for child in thrower.get_children():
		if child.state == Victim.State.FLYING or child.state == Victim.State.MISSED:
			_shadow(child)
	for drop in drops:
		draw_rect(Rect2(drop.pos.round(), Vector2(drop.size, drop.size)), drop.color)


## A dark patch that grows, inside a pale ring that closes as they come down.
func _shadow(victim: Node2D) -> void:
	var nearness := clampf(1.0 - victim.time_left / victim.flight_time, 0.0, 1.0)
	var at := Vector2(roundf(victim.land_x), T.GROUND_Y + 8.0)
	draw_set_transform(at, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, lerpf(8.0, 24.0, nearness), Color(0.06, 0.03, 0.06, lerpf(0.5, 0.9, nearness)))
	draw_arc(Vector2.ZERO, lerpf(44.0, 24.0, nearness), 0.0, TAU, 32, Color(1.0, 0.93, 0.76, lerpf(0.35, 1.0, nearness)), 2.0)
	draw_set_transform(Vector2.ZERO)
