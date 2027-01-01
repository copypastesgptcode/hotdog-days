extends SceneTree
## Every sound should play when its moment comes, and only then.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_sound.gd

const T := preload("res://scripts/tuning.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var sound: Node = main.get_node("Sound")
	var thrower: Node = main.get_node("Thrower")
	var closest := INF
	var last_bark := -INF
	var barks_before := 0
	var counts := {spotted = 0, hits = 0}
	main.get_node("Searchlight").spotted.connect(func() -> void: counts.spotted += 1)
	main.get_node("Machine").hit_cart.connect(func() -> void: counts.hits += 1)
	var called := -1
	for i in 60 * 61:
		if i == 60 * 59:
			called = sound.played.get("call", 0)
		# Push back and forth between sweeps, stand still during them
		var push: bool = not main.get_node("Searchlight").active()
		Input.action_release("push_left")
		Input.action_release("push_right")
		if push:
			Input.action_press("push_right" if i / 90 % 2 == 0 else "push_left")
		await physics_frame
		if sound.played.get("bark", 0) > barks_before:
			barks_before += 1
			closest = minf(closest, i / 60.0 - last_bark)
			last_bark = i / 60.0
	var p: Dictionary = sound.played
	print("  ", p)
	check(called == 0, "nothing announces the searchlight")
	check(p.get("barks", 0) == counts.spotted and counts.spotted > 0, "barks each time it finds you")
	check(p.get("slam", 0) == counts.spotted, "leg slams each time")
	check(p.get("spill", 0) == counts.hits, "hotdogs clatter on each hit")
	check(p.get("splat", 0) == thrower.lost, "a splat for each person lost")
	check(p.get("bark", 0) > 3 and closest >= sound.BARK_REST - 0.3, "barks over the dead, never closer than %.1f s apart" % closest)
	check(p.get("bark_far", 0) >= p.get("bark", 0) - 1, "others answer from the skyline")
	check(p.get("caught", 0) == thrower.saved, "a catch for each person saved")
	check(p.get("snatch", 0) == thrower.thrown, "glass breaks for each person taken")
	check(p.get("footfall", 0) > 20 and p.get("step", 0) > 20, "footsteps, large and small")
	check(sound.wind.playing and sound.wheels.playing, "wind and wheels loop all round")
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
