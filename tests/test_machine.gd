extends SceneTree
## Watches the machine through whole rounds: legs, feet, eye and grabs.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_machine.gd

const T := preload("res://scripts/tuning.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	await process_frame
	var worst_stretch := 0.0
	var airborne := 0
	var travelled := 0.0
	var eye_low := INF
	var eye_high := -INF
	var eye_left := INF
	var eye_right := -INF
	var furthest_grab := 0.0
	var far_grabs := 0
	var grabs := 0
	for n in 6:
		var main: Node = load("res://main.tscn").instantiate()
		root.add_child(main)
		main.get_node("Thrower").rng.seed = n + 1
		main.get_node("Machine").rng.seed = n + 1
		main.get_node("Searchlight").rng.seed = n + 1
		main.get_node("Searchlight").plan_sweeps()
		var machine: Node2D = main.get_node("Machine")
		var thrower: Node2D = main.get_node("Thrower")
		var before := machine.position.x
		for i in 60 * 60:
			await physics_frame
			travelled += absf(machine.position.x - before)
			before = machine.position.x
			var up := 0
			for leg in 3:
				worst_stretch = maxf(worst_stretch, machine.stretch(leg))
				if machine.feet[leg].y < T.GROUND_Y - 8.0:
					up += 1
			if up == 3:
				airborne += 1
			var eye: Vector2 = machine.eye()
			if main.get_node("Searchlight").moving():   # only has to be in view while the light is on
				eye_low = minf(eye_low, eye.y)
			eye_high = maxf(eye_high, eye.y)
			eye_left = minf(eye_left, eye.x)
			eye_right = maxf(eye_right, eye.x)
			for plan in thrower.warnings:
				if absf(plan.time - thrower.clock - T.GRAB_AT) < 0.009:
					grabs += 1
					if machine.position.distance_to(plan.window) > 220.0:
						far_grabs += 1
					furthest_grab = maxf(furthest_grab, machine.position.distance_to(plan.window))
		main.free()
	check(worst_stretch < 1.12, "legs never stretch far beyond their length (%.2f)" % worst_stretch)
	check(airborne == 0, "always has a foot on the ground (%d frames without)" % airborne)
	check(travelled / 6.0 > 1500.0, "keeps moving (%.0f px a round)" % (travelled / 6.0))
	check(eye_low > 0.0 and eye_high < 225.0, "eye is in view while searching (%.0f to %.0f from the top)" % [eye_low, eye_high])
	check(eye_left < 180.0 and eye_right > 460.0, "eye roams from %.0f to %.0f across" % [eye_left, eye_right])
	check(grabs > 60 and far_grabs * 20 < grabs, "%d grabs, %d of them a long reach (longest %.0f px)" % [grabs, far_grabs, furthest_grab])
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
