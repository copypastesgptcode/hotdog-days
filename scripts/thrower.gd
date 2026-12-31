extends Node2D
## Decides who the machine takes, when, and where they will land. The people it
## throws are its children.

signal person_saved(x: float)
signal person_lost(x: float)

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")

var rng := RandomNumberGenerator.new()
var clock := 0.0
var next_warning := T.FIRST_THROW
var last_landing_time := 0.0
var last_landing_x := T.SCREEN_W / 2.0
var warnings: Array[Dictionary] = []   # people the machine is reaching for or holding
var thrown := 0
var saved := 0
var lost := 0
var cart: Node2D
var searchlight: Node2D
var machine: Node2D
var last_window := Vector2(T.SCREEN_W / 2.0, 200)
var broken := {}                       # windows that have been emptied, by position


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


## People come faster as the round goes on.
static func landing_gap(at: float) -> float:
	return lerpf(T.GAP_START, T.GAP_END, clampf(at / T.ROUND_TIME, 0.0, 1.0))


## Someone is swung out of the window, towards the middle of the street, then let go.
static func release_point(window: Vector2) -> Vector2:
	var side := 1.0 if window.x < T.SCREEN_W / 2.0 else -1.0
	return window + T.RELEASE_OFFSET * Vector2(side, 1.0)


## A random window near enough for the machine to get to in time.
func _pick_window(from_list: Array, near_x: float) -> Vector2:
	var near := from_list.filter(func(w: Vector2) -> bool: return absf(w.x - near_x) <= T.WINDOW_RANGE and w != last_window)
	if near.is_empty():
		near = from_list
	return near[rng.randi_range(0, near.size() - 1)]


func _add_warning(time: float, window: Vector2, peak: float, x: float) -> void:
	warnings.append({
		time = time, window = window, from = release_point(window), peak = peak, x = x,
		look = rng.randi_range(0, Victim.LOOKS.size() - 1),
	})


func _plan_throw() -> void:
	var window := _pick_window(windows(), last_window.x)
	var from := release_point(window)
	var peak := rng.randf_range(T.PEAK_HIGHEST, minf(T.PEAK_LOWEST, from.y - 14.0))
	var air := Victim.time_in_air(from.y, peak)
	# High throws leave earlier, so landings stay evenly spaced.
	var landing := maxf(last_landing_time + landing_gap(last_landing_time), clock + T.THROW_WARNING + air)
	# Nobody lands during a quiet sweep, while you are busy hiding.
	var after_hiding := false
	for sweep in searchlight.sweeps:
		if sweep.quiet and landing > sweep.start - 0.2 and landing < sweep.end + 1.6:
			landing = sweep.end + 1.6
			after_hiding = true
			# The machine ends the sweep at the far side, so take someone from there.
			# Same row of windows, so the time in the air does not change.
			var row := windows().filter(func(w: Vector2) -> bool: return w.y == window.y)
			window = _pick_window(row, T.BODY_MAX_X if sweep.from_left else T.BODY_MIN_X)
	if landing > T.LAST_LANDING:
		next_warning = INF
		return
	var slack := lerpf(T.SLACK_START, T.SLACK_END, landing / T.ROUND_TIME)
	# You can only react once they are in the air, so a quick throw must land closer.
	var time_to_move := minf(landing - last_landing_time, air)
	var reach := maxf(0.0, time_to_move - slack) * T.CART_MAX_SPEED * lerpf(T.REACH_START, T.REACH_END, landing / T.ROUND_TIME)
	if after_hiding:
		# You could be in either alley, so land somewhere reachable from both.
		last_landing_x = T.SCREEN_W / 2.0
		var alley_offset: float = (T.ALLEYS[1].x + T.ALLEYS[1].y) / 2.0 - last_landing_x
		reach = maxf(0.0, (air - slack) * T.CART_MAX_SPEED * lerpf(T.REACH_START, T.REACH_END, landing / T.ROUND_TIME) - alley_offset)
	var x := rng.randf_range(maxf(T.LAND_MIN, last_landing_x - reach), minf(T.LAND_MAX, last_landing_x + reach))
	last_window = window
	_add_warning(landing - air, window, peak, x)
	last_landing_time = landing
	last_landing_x = x
	next_warning = maxf(clock + 0.05, landing + landing_gap(landing) - 4.8)


## Attacking you holds the machine up, so people it has not reached for yet wait.
func hold_up() -> void:
	if not searchlight.sweeps[searchlight.current].quiet:
		return
	for warning in warnings:
		if warning.time - clock > T.THROW_WARNING:
			warning.time += searchlight.held
			last_landing_time += searchlight.held
			next_warning += searchlight.held


## It has knocked you down: it flings two people out of reach before you are up.
func punish() -> void:
	var spots := windows().filter(func(w: Vector2) -> bool: return w.y < T.GROUND_Y - 2.0 * T.STOREY)
	var side := -1.0 if cart.position.x > T.SCREEN_W / 2.0 else 1.0
	for i in 2:
		var window := _pick_window(spots, machine.position.x)
		last_window = window
		var x := clampf(cart.position.x + side * rng.randf_range(130.0, 230.0), T.LAND_MIN, T.LAND_MAX)
		_add_warning(clock + 0.12 + i * 0.6, window, T.PEAK_LOWEST, x)


func _throw(plan: Dictionary) -> void:
	var victim := Victim.new()
	victim.cart = cart
	victim.look = plan.look
	victim.spin = rng.randf_range(1.2, 3.2) * (1.0 if rng.randf() < 0.5 else -1.0)
	victim.launch(plan.from, plan.peak, plan.x)
	victim.saved.connect(func(x: float) -> void:
		saved += 1
		person_saved.emit(x))
	victim.lost.connect(func(x: float) -> void:
		lost += 1
		person_lost.emit(x))
	add_child(victim)
	thrown += 1
	if plan.has("window"):
		broken[plan.window] = true
		machine.let_go(plan)
