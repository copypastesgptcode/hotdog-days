extends Node2D
## Decides who is thrown, when, and where they will land. The people it throws
## are its children. Stands in for the machine until that is built.

signal person_saved
signal person_lost(x: float)

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")

var rng := RandomNumberGenerator.new()
var clock := 0.0
var next_warning := T.FIRST_THROW
var last_landing_time := 0.0
var last_landing_x := T.SCREEN_W / 2.0
var warnings: Array[Dictionary] = []   # windows about to have someone pulled out
var thrown := 0
var saved := 0
var lost := 0
var cart: Node2D


func _ready() -> void:
	rng.randomize()


static func windows() -> Array[Vector2]:
	var list: Array[Vector2] = []
	for building in T.BUILDINGS:
		for column in 3:
			for storey in [1, 2]:
				list.append(Vector2(building.x + 25.0 + column * 50.0, T.GROUND_Y - storey * T.STOREY - 42.0))
	return list


func _physics_process(delta: float) -> void:
	clock += delta
	if clock >= next_warning:
		_plan_throw()
	for warning in warnings.duplicate():
		if clock >= warning.time:
			warnings.erase(warning)
			_throw(warning)
	queue_redraw()


func _plan_throw() -> void:
	var spots := windows()
	var from := spots[rng.randi_range(0, spots.size() - 1)]
	var peak := rng.randf_range(T.PEAK_HIGHEST, minf(T.PEAK_LOWEST, from.y - 20.0))
	var air := Victim.time_in_air(from.y, peak)
	# High throws leave earlier, so landings stay evenly spaced.
	var landing := maxf(last_landing_time + T.LANDING_GAP, clock + T.THROW_WARNING + air)
	if landing > T.LAST_LANDING:
		next_warning = INF
		return
	# You can only react once they are in the air, so a quick throw must land closer.
	var time_to_move := minf(landing - last_landing_time, air)
	var reach := maxf(0.0, time_to_move - T.REACH_SLACK) * T.CART_MAX_SPEED * T.REACH_SHARE
	var x := rng.randf_range(maxf(T.LAND_MIN, last_landing_x - reach), minf(T.LAND_MAX, last_landing_x + reach))
	warnings.append({time = landing - air, from = from, peak = peak, x = x})
	last_landing_time = landing
	last_landing_x = x
	next_warning = maxf(clock + 0.05, landing + T.LANDING_GAP - 4.2)


func _throw(plan: Dictionary) -> void:
	var victim := Victim.new()
	victim.cart = cart
	victim.look = rng.randi_range(0, Victim.LOOKS.size() - 1)
	victim.spin = rng.randf_range(1.2, 3.2) * (1.0 if rng.randf() < 0.5 else -1.0)
	victim.launch(plan.from, plan.peak, plan.x)
	victim.saved.connect(func() -> void:
		saved += 1
		person_saved.emit())
	victim.lost.connect(func(x: float) -> void:
		lost += 1
		person_lost.emit(x))
	add_child(victim)
	thrown += 1


func _draw() -> void:
	for warning in warnings:
		if warning.time - clock <= T.THROW_WARNING and int(clock * 12.0) % 2 == 0:
			draw_rect(Rect2(warning.from - T.WINDOW_SIZE / 2.0, T.WINDOW_SIZE), Color("fff3c4"))
