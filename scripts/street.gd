extends Node2D
## Splats, which stay all round, and the shadows showing where people will land.

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")
const GRIT := [Color("a38b7c"), Color("85706a"), Color("453539")]
const REDS := [Color("a30f1c"), Color("d01a28"), Color("7a0a16")]

var stains: Array[Dictionary] = []   # rect, color
var drops: Array[Dictionary] = []    # pos, vel, floor, size, color
var splats := 0
var thrower: Node2D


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
