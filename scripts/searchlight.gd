extends Node2D
## The machine's green light, shining from its eye. It flickers at one edge of
## the street, then jerks across to the other. It only finds you; the machine
## does the rest.

signal waking      # a sweep is about to start
signal spotted

const T := preload("res://scripts/tuning.gd")
const GREEN := Color("7dff5a")
const PALE := Color("dcffc4")

static var hint_shown := false

var rng := RandomNumberGenerator.new()
var clock := 0.0
var held := 0.0              # time left staring at someone
var stare := 0.0             # how far staring has pulled the light off its path
var sweeps: Array[Dictionary] = []
var current := -1
var cart: Node2D
var machine: Node2D


func _ready() -> void:
	rng.randomize()
	plan_sweeps()


func plan_sweeps() -> void:
	sweeps.clear()
	for plan in T.SWEEPS:
		var stops: Array[float] = [-10.0]
		while stops.back() < T.SCREEN_W + T.BEAM_HALF_W + 20.0:
			stops.append(stops.back() + rng.randf_range(T.SWEEP_STEP_MIN, T.SWEEP_STEP_MAX))
		sweeps.append({
			start = plan.start, quiet = plan.quiet, from_left = rng.randf() < 0.5, stops = stops, hit = false, paused = 0.0,
			end = plan.start + T.SWEEP_WARNING + (stops.size() - 1) * T.SWEEP_CELL,
		})


func active() -> bool:
	return current >= 0


func moving() -> bool:
	return active() and clock >= sweeps[current].start + T.SWEEP_WARNING


## Where the middle of the light touches the street.
func light_x() -> float:
	return path_x() + stare


func path_x() -> float:
	var sweep := sweeps[current]
	var t := maxf(0.0, clock - sweep.start - T.SWEEP_WARNING - sweep.paused) / T.SWEEP_CELL
	var i := mini(int(t), sweep.stops.size() - 2)
	var x := lerpf(sweep.stops[i], sweep.stops[i + 1], smoothstep(0.0, 1.0, minf((t - i) * T.SWEEP_CELL / T.SWEEP_JERK, 1.0)))
	return x if sweep.from_left else T.SCREEN_W - x


func _physics_process(delta: float) -> void:
	queue_redraw()
	clock += delta
	if held > 0.0:
		held -= delta
		sweeps[current].paused += delta
		stare = move_toward(stare, cart.position.x - path_x(), 260.0 * delta)
		return
	stare = move_toward(stare, 0.0, 260.0 * delta)
	var before := current
	current = -1
	for i in sweeps.size():
		if clock >= sweeps[i].start and clock < sweeps[i].end:
			current = i
	if current >= 0 and before < 0:
		waking.emit()
	if moving() and not sweeps[current].hit and not cart.is_hidden() \
			and absf(light_x() - cart.position.x) < T.BEAM_HALF_W + T.SEEN_HALF_W:
		sweeps[current].hit = true   # found once per sweep
		held = T.STRIKE_LAND + T.STARE_AFTER
		sweeps[current].end += held
		spotted.emit()


func show_hint() -> bool:
	return current == 0 and not hint_shown


func _exit_tree() -> void:
	if clock > sweeps_first_end():
		hint_shown = true


func sweeps_first_end() -> float:
	return sweeps[0].end if sweeps.size() > 0 else INF


func _draw() -> void:
	if not active():
		return
	if not moving() and int(clock * 14.0) % 3 == 0:
		return
	var x := roundf(light_x())
	var eye: Vector2 = machine.eye().round()
	var ground := T.GROUND_Y + 9.0
	var strength := 1.0 if held > 0.0 else (0.75 if moving() else 0.5)
	for band in [1.0, 0.72, 0.42]:
		var w: float = T.BEAM_HALF_W * band
		draw_colored_polygon(PackedVector2Array([
			eye + Vector2(-7 * band, 0), eye + Vector2(7 * band, 0), Vector2(x + w, ground), Vector2(x - w, ground),
		]), Color(GREEN, 0.15 * strength))
	draw_set_transform(Vector2(x, ground), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, T.BEAM_HALF_W, Color(GREEN, 0.5 * strength))
	draw_circle(Vector2.ZERO, T.BEAM_HALF_W * 0.6, Color(PALE, 0.5 * strength))
	draw_set_transform(Vector2.ZERO)
