extends SceneTree
## Checks landings, catches and splats, then has a simple robot player try to
## catch everyone using only the movement keys.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_throws.gd

const T := preload("res://scripts/tuning.gd")
const Victim := preload("res://scripts/victim.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func steer(cart: Node2D, target: float) -> void:
	var gap := target - cart.position.x
	var stopping: float = cart.velocity * cart.velocity / (2.0 * T.CART_BRAKE)
	Input.action_release("push_left")
	Input.action_release("push_right")
	if absf(gap) > 6.0 and not (gap * cart.velocity > 0.0 and absf(gap) <= stopping):
		Input.action_press("push_right" if gap > 0.0 else "push_left")


func one_throw(offset: float) -> Array:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.get_node("Searchlight").sweeps.clear()
	await physics_frame
	var thrower: Node2D = main.get_node("Thrower")
	thrower.next_warning = INF
	main.get_node("Cart").position.x = 300.0 + offset
	var impact := [0.0]
	thrower.person_lost.connect(func(x: float) -> void: impact[0] = x)
	thrower._throw({from = Vector2(120, 200), peak = 40.0, x = 300.0, look = 0})
	for i in 300:
		await physics_frame
	var result := [thrower.saved, thrower.lost, main.get_node("Street").splats, main.get_node("Street").stains, impact[0]]
	main.free()
	return result


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	await process_frame
	var hit: Array = await one_throw(0.0)
	check(hit[0] == 1 and hit[1] == 0 and hit[2] == 0, "cart underneath: saved, no splat")
	var edge: Array = await one_throw(T.AWNING_HALF_W + T.CATCH_MARGIN - 2.0)
	check(edge[0] == 1, "edge of the awning still catches")
	var miss: Array = await one_throw(T.AWNING_HALF_W + T.CATCH_MARGIN + 8.0)
	check(miss[0] == 0 and miss[1] == 1 and miss[2] == 1, "just beyond the awning: lost, one splat")
	check(absf(miss[4] - 300.0) < 6.0, "splat is where the shadow was (%.0f, aimed at 300)" % miss[4])
	check(miss[3].size() > 20, "splat stays on the street")

	var thrown := 0
	var saved := 0
	var early_lost := [0]
	for game_seed in 12:
		var main: Node = load("res://main.tscn").instantiate()
		root.add_child(main)
		main.get_node("Searchlight").sweeps.clear()
		await physics_frame
		var thrower: Node2D = main.get_node("Thrower")
		var cart: Node2D = main.get_node("Cart")
		thrower.rng.seed = game_seed + 1
		thrower.person_lost.connect(func(_x: float) -> void:
			if thrower.clock < 30.0:
				early_lost[0] += 1)
		thrower.person_lost.connect(func(x: float) -> void:
			print("  missed: seed %d, %.1f s, fell at %.0f, cart at %.0f moving %.0f" % [game_seed + 1, thrower.clock, x, cart.position.x, cart.velocity]))
		thrower.child_entered_tree.connect(func(v: Node) -> void:
			if OS.get_cmdline_user_args().has("log"):
				print("  throw: seed %d, %.1f s, to %.0f in %.2f s, cart at %.0f moving %.0f" % [game_seed + 1, thrower.clock, v.land_x, v.flight_time, cart.position.x, cart.velocity]))
		for i in 60 * 61:
			var next: Node2D = null
			for child in thrower.get_children():
				if child.state == Victim.State.FLYING and (next == null or child.time_left < next.time_left):
					next = child
			# With nobody in the air, stay put rather than holding the last key.
			steer(cart, next.land_x if next else cart.position.x)
			await physics_frame
		thrown += thrower.saved + thrower.lost
		saved += thrower.saved
		main.free()
	check(early_lost[0] == 0, "with no light, everyone can be saved in the first half (%d lost)" % early_lost[0])
	check(thrown > 200 and saved > thrown * 0.88 and saved < thrown, "robot player caught %d of %d in twelve 60-second runs" % [saved, thrown])
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
