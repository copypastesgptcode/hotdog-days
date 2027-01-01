extends SceneTree
## Hiding, being spotted, dodging the leg, and robot players with different habits.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_searchlight.gd -- <part>
## Parts: hiding, dodging, careful, bold, ignores, dodges, human (slow reactions, sloppy aim)

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")
const ROUNDS := 16
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func start(game_seed: int) -> Node:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.get_node("Searchlight").rng.seed = game_seed
	main.get_node("Searchlight").plan_sweeps()
	main.get_node("Thrower").rng.seed = game_seed
	return main


func steer(cart: Node2D, target: float) -> void:
	var gap := target - cart.position.x
	var stopping: float = cart.velocity * cart.velocity / (2.0 * T.CART_BRAKE)
	Input.action_release("push_left")
	Input.action_release("push_right")
	if absf(gap) > 6.0 and not (gap * cart.velocity > 0.0 and absf(gap) <= stopping):
		Input.action_press("push_right" if gap > 0.0 else "push_left")


## The closest alley that can be reached before the light gets there.
func safe_alley(cart: Node2D, light: Node2D) -> float:
	var sweep: Dictionary = light.sweeps[light.current]
	var way := 1.0 if sweep.from_left else -1.0
	var wait := maxf(0.0, sweep.start + T.SWEEP_WARNING - light.clock)
	var best := INF
	for alley in T.ALLEYS:
		var middle: float = (alley.x + alley.y) / 2.0
		var travel := absf(middle - cart.position.x) / T.CART_MAX_SPEED + 0.4
		var light_arrives: float = wait + ((middle - light.light_x()) * way - 62.0) / 150.0
		if light_arrives > travel and absf(middle - cart.position.x) < absf(best - cart.position.x):
			best = middle
	if best == INF:
		best = (T.ALLEYS[1].x + T.ALLEYS[1].y) / 2.0 if way > 0.0 else (T.ALLEYS[0].x + T.ALLEYS[0].y) / 2.0
	return best


## Leaves the light on, parks the cart, and reports whether it was spotted.
func parked(x: float) -> Array:
	var main := start(1)
	main.get_node("Thrower").next_warning = INF
	var cart: Node2D = main.get_node("Cart")
	cart.position.x = x
	var hits := [0]
	main.get_node("Searchlight").spotted.connect(func() -> void: hits[0] += 1)
	var down := 0
	for i in 60 * 21:   # long enough for both people to land, before the second sweep
		await physics_frame
		if cart.down_for > 0.0:
			down += 1
	var lost: int = main.get_node("Thrower").lost
	var dogs: int = main.get_node("Street").hotdogs.size()
	main.free()
	return [hits[0], down / 60.0, lost, dogs]


## Parks in the open, then reacts to being seen after a delay. True if the leg hit.
func dodge(react: float, push: String, x: float) -> bool:
	var main := start(1)
	main.get_node("Thrower").next_warning = INF
	main.get_node("Cart").position.x = x
	var machine: Node2D = main.get_node("Machine")
	var hit := [false]
	machine.hit_cart.connect(func() -> void: hit[0] = true)
	for i in 60 * 18:
		await physics_frame
		if machine.strike_time >= react:
			Input.action_press(push)
		else:
			Input.action_release(push)
	Input.action_release(push)
	main.free()
	return hit[0]


func play(habit: String) -> Dictionary:
	var total := {saved = 0, lost = 0, hits = 0, early_lost = 0, struck = 0}
	for n in ROUNDS:
		var main := start(n + 1)
		var thrower: Node2D = main.get_node("Thrower")
		var light: Node2D = main.get_node("Searchlight")
		var cart: Node2D = main.get_node("Cart")
		light.spotted.connect(func() -> void:
			total.hits += 1
			if habit == "careful":
				print("  spotted: round %d, %.1f s, light %.0f, cart %.0f" % [n + 1, light.clock, light.light_x(), cart.position.x]))
		main.get_node("Machine").hit_cart.connect(func() -> void: total.struck += 1)
		thrower.person_lost.connect(func(_x: float) -> void:
			if light.clock < T.SWEEPS[1].start:
				total.early_lost += 1
				print("  early loss: round %d, %.1f s, fell at %.0f, cart at %.0f" % [n + 1, light.clock, _x, cart.position.x]))
		var seen: Array[float] = []
		var aimed_at: Node2D = null
		var slip := 0.0
		seed(n)
		for i in 60 * 61:
			var next: Node2D = null
			for child in thrower.get_children():
				if child.state == Victim.State.FLYING and (next == null or child.time_left < next.time_left):
					next = child
			var target: float = next.land_x if next else cart.position.x
			if habit == "dodges" and main.get_node("Machine").strike_time >= 0.25:
				target = 600.0 if cart.position.x < 320.0 else 40.0
			elif habit != "ignores" and habit != "dodges" and light.active():
				var way := 1.0 if light.sweeps[light.current].from_left else -1.0
				var ahead: float = (cart.position.x - light.light_x()) * way
				var danger := ahead > -(T.BEAM_HALF_W + T.SEEN_HALF_W + 4.0)
				if habit == "bold":
					danger = danger and ahead < 170.0
				if danger:
					target = cart.position.x if cart.is_hidden() else safe_alley(cart, light)
				else:
					# The light has passed: follow it, but do not run into it.
					var limit: float = light.light_x() - way * 85.0
					target = minf(target, limit) if way > 0.0 else maxf(target, limit)
			if habit == "human":
				# Acts on what it saw a third of a second ago, and misjudges by a little
				if next and next != aimed_at:
					aimed_at = next
					slip = randf_range(-24.0, 24.0)
				seen.append(target + (slip if next and target == next.land_x else 0.0))
				target = seen[maxi(0, seen.size() - 20)]
			steer(cart, target)
			await physics_frame
		total.saved += thrower.saved
		total.lost += thrower.lost
		main.free()
	print("  %s: saved %.1f, lost %.1f, spotted %.1f, struck %.1f per round" % [habit, total.saved / float(ROUNDS), total.lost / float(ROUNDS), total.hits / float(ROUNDS), total.struck / float(ROUNDS)])
	return total


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	await process_frame
	var part: String = OS.get_cmdline_user_args()[0]
	match part:
		"hiding":
			for alley in T.ALLEYS:
				var middle: float = (alley.x + alley.y) / 2.0
				for off in [0.0, -T.HIDE_HALF_W + 1.0, T.HIDE_HALF_W - 1.0]:
					var safe: Array = await parked(middle + off)
					check(safe[0] == 0, "hidden at %.0f" % (middle + off))
			for x in [80.0, 320.0, 560.0]:
				var seen: Array = await parked(x)
				check(seen[0] == 1, "spotted once per sweep in the open at %.0f" % x)
				check(absf(seen[1] - T.DOWN_TIME) < 0.1, "on the ground for %.1f s" % seen[1])
				check(seen[2] == 2, "being hit costs two lives")
				check(seen[3] == 7, "hotdogs spill and stay on the street")
		"dodging":
			check(not await dodge(0.25, "push_right", 320.0), "a quarter-second reaction dodges the leg")
			check(not await dodge(0.25, "push_left", 320.0), "dodging works both ways")
			check(await dodge(0.42, "push_right", 320.0), "reacting a little late does not")
			check(await dodge(9.0, "push_right", 320.0), "standing still does not")
		"careful":
			var careful := await play(part)
			check(careful.hits == 0, "there is always time to hide")
			check(careful.early_lost == 0, "everyone can be saved before the second sweep")
			check(careful.lost > 0, "hiding costs lives late in the round")
		_:
			await play(part)
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
