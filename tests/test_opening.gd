extends SceneTree
## Walks through the opening, tries to skip it, and restarts, checking that a normal
## round always follows. Run: godot --headless --fixed-fps 60 --path . -s tests/test_opening.gd

const T := preload("res://scripts/tuning.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func game() -> Node:
	return current_scene.get_child(0)


func launch() -> void:
	load("res://scripts/start.gd").seen = false
	change_scene_to_file("res://start.tscn")
	await frames(3)


## A round that has just begun, with nothing left over from the opening.
func ready_to_play() -> bool:
	var main := game()
	var cart := main.get_node("Cart")
	var machine := main.get_node("Machine")
	return main.opening == null and main.time_left > T.ROUND_TIME - 0.5 and main.get_node("HUD").visible \
		and cart.position.x == 320.0 and cart.can_push and cart.act == -1 and cart.top_speed == T.CART_MAX_SPEED \
		and machine.visible and not machine.roused and main.get_node("Herd").visible and main.get_node("Sound").calm == 0.0 \
		and machine.can_process() and main.get_node("Thrower").can_process() and main.get_node("Searchlight").can_process() \
		and root.get_camera_2d() == null and main.get_node("Thrower").thrown == 0


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	await launch()
	var main := game()
	check(main.opening != null, "launching shows the opening")
	await frames(60 * 15)
	check(main.opening != null and main.opening.sunset == 0.0 and main.time_left == T.ROUND_TIME, "it stays sunny, and the clock waits, until you walk")
	Input.action_press("push_right")
	var last := 0.0
	var dims := true
	var fades := true
	var halfway := false
	var loud := 0.0
	var walk := 0.0
	var opening: Node = main.opening
	var sound: Node = main.get_node("Sound")
	check(sound.music.playing, "the tune is playing")
	while not opening.can_sell() and walk < 20.0:
		await physics_frame
		walk += 1.0 / 60.0
	check(opening.scene_time < 0.0 and opening.sunset < 0.1, "the first customer stops you in the sunshine, after %.1f seconds" % walk)
	var held: float = main.get_node("Cart").position.x
	await frames(120)
	check(main.get_node("Cart").position.x == held and opening.takings == 0, "they wait until you sell to them")
	press(KEY_SPACE)
	press(KEY_SPACE)
	await frames(70)
	check(opening.takings == 2 and main.get_node("Cart").position.x > held, "space sells one hotdog, and you can walk on")
	while opening.scene_time < 0.0 and walk < 60.0:
		await physics_frame
		walk += 1.0 / 60.0
		dims = dims and opening.sunset >= last
		fades = fades and sound.music.volume_db <= loud and sound.music.pitch_scale == 1.0
		loud = sound.music.volume_db
		if opening.sunset > 0.4 and opening.sunset < 0.6:
			halfway = halfway or (sound.music.playing and loud < -15.0 and loud > -23.0)
		last = opening.sunset
	check(dims and last == 1.0, "the sun goes down as you walk")
	check(fades and halfway and not sound.music.playing, "the tune fades with the sun, never slows, and is gone by dusk")
	check(walk > 8.0 and walk < 20.0, "the walk takes %.1f seconds" % walk)
	Input.action_release("push_right")
	await frames(300)
	check(main.opening != null and opening.can_sell() and opening.takings == 2, "the second customer waits too")
	press(KEY_SPACE)
	var length := 0.0
	while main.opening != null and length < 30.0:
		await physics_frame
		length += 1.0 / 60.0
		if length < 2.0:
			last = opening.takings
	var played: Dictionary = main.get_node("Sound").played
	check(played.get("splat", 0) == 1 and played.get("call", 0) == 1 and played.get("ding", 0) == 2 and last == 4.0, "second sale, splat, then the call")
	check(not sound.music.playing, "the tune has stopped")
	check(main.get_node("Street").splats == 1 and main.lost() == 0, "the first splat stays, and is not counted against you")
	check(ready_to_play(), "a normal round follows (%.1f seconds after the walk)" % length)
	await frames(120)
	check(main.get_node("Thrower").thrown > 0, "the machine gets to work")
	press(KEY_R)
	await frames(3)
	check(ready_to_play(), "restarting goes straight to a round")
	# No key gets you out of it early
	for at in [0.0, 5.0, 14.5, 19.0]:
		await launch()
		Input.action_press("push_right")
		for i in int(at * 60.0):
			await physics_frame
			if game().opening.can_sell():
				press(KEY_SPACE)
		Input.action_release("push_right")
		var before: Node = game().opening
		for key in [KEY_ENTER, KEY_KP_ENTER, KEY_R, KEY_BACKSPACE, KEY_TAB]:
			press(key)
		await frames(3)
		check(before != null and is_instance_valid(before) and game().opening == before, "nothing skips the opening after %.1f seconds" % at)
	await launch()
	Input.action_press("push_left")
	await frames(120)
	Input.action_release("push_left")
	check(game().get_node("Cart").position.x >= T.WALK_START - 60.0, "cannot walk off the left end")
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
