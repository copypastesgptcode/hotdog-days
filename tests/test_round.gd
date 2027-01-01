extends SceneTree
## Plays whole rounds: timer, final score, and both ways to restart.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_round.gd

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


func click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		root.push_input(event, true)


func is_fresh() -> bool:
	return current_scene.time_left > T.ROUND_TIME - 1.0 and current_scene.saved() + current_scene.lost() == 0 \
		and current_scene.get_node("Street").stains.is_empty() and not current_scene.get_node("HUD").show_result


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	change_scene_to_file("res://main.tscn")
	await frames(3)
	await frames(60 * 30)
	check(not load("res://scripts/settings.gd").tune_unlocked and not current_scene.get_node("Sound").music.playing, "a new player has no music in rounds")
	check(absf(current_scene.time_left - 30.0) < 0.2, "timer reads 30 after 30 seconds")
	await frames(60 * 30 + 5)
	var thrower: Node2D = current_scene.get_node("Thrower")
	var total: int = thrower.saved + thrower.lost
	check(current_scene.time_left == 0.0, "time runs out at 60 seconds")
	check(total == thrower.thrown and total > 15, "everyone thrown has landed and been counted (%d)" % total)
	check(not current_scene.get_node("HUD").show_result, "short pause before the score")
	Input.action_press("push_right")
	var x: float = current_scene.get_node("Cart").position.x
	await frames(int(60 * (T.RESULT_DELAY - 1.5)))
	var played: Dictionary = current_scene.get_node("Sound").played
	check(played.get("call", 0) == 1 and played.get("call_far", 0) == T.END_ANSWERS.size(), "it calls, and others answer across the city")
	check(current_scene.ending.city.visible and root.get_camera_2d() == null, "the view has opened out onto the city")
	check(not current_scene.get_node("HUD").show_result, "the score waits for the ending")
	await frames(120)
	Input.action_release("push_right")
	check(current_scene.get_node("Cart").position.x == x, "cart cannot move after time is up")
	check(current_scene.get_node("HUD").show_result, "score is shown")
	await frames(300)
	check(thrower.saved + thrower.lost == total, "score does not change afterwards")
	check(current_scene.get_node("Sound").dirge.playing, "the sad tune plays over the city")
	click(Vector2(20, 20))
	await frames(3)
	check(not is_fresh(), "clicking elsewhere does nothing")
	click(current_scene.get_node("HUD").BUTTON.get_center())
	await frames(3)
	check(is_fresh(), "restart button starts a clean round")
	check(not current_scene.get_node("Sound").dirge.playing, "and the sad tune stops")
	await frames(60 * 12)
	press(KEY_R)
	await frames(3)
	check(is_fresh(), "R restarts in the middle of a round")
	for i in 5:
		press(KEY_R)
		await frames(2)
	await frames(60 * 8)
	check(current_scene.get_node("Thrower").thrown > 0, "game still runs after quick repeated restarts")
	await frames(int(60 * current_scene.time_left) + 40)
	check(current_scene.time_left == 0.0 and not current_scene.get_node("HUD").show_result, "second round reaches its ending")
	press(KEY_ENTER)
	press(KEY_SPACE)
	await frames(2)
	check(not current_scene.get_node("HUD").show_result, "nothing skips the ending")
	await frames(int(60 * T.RESULT_DELAY))
	check(current_scene.get_node("HUD").show_result, "the score follows it")
	press(KEY_R)
	await frames(3)
	check(is_fresh() and not current_scene.get_node("Machine").leaving and current_scene.ending == null and current_scene.get_node("HUD").visible, "a clean round follows the ending")
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
