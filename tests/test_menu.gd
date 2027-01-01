extends SceneTree
## Opens the pause menu in the opening, a round and the ending, and tries every
## option. Uses its own settings file, so yours are left alone.
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_menu.gd

const T := preload("res://scripts/tuning.gd")
const Settings := preload("res://scripts/settings.gd")
var failures := 0
var exits := 0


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


func game() -> Node:
	return current_scene.get_child(0)


## Moves to a named row with the keyboard.
func go_to(name: String) -> void:
	for i in 8:
		if game().menu.rows()[game().menu.row] == name:
			return
		press(KEY_DOWN)
	check(false, "found " + name)


func catch_exit() -> void:
	game().menu.exit_pressed.disconnect(game().leave)
	game().get_node("HUD").exit_pressed.disconnect(game().leave)
	game().menu.exit_pressed.connect(func() -> void: exits += 1)
	game().get_node("HUD").exit_pressed.connect(func() -> void: exits += 1)


func _initialize() -> void:
	Settings.path = "user://test_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	change_scene_to_file("res://start.tscn")
	await frames(30)
	# In the opening
	press(KEY_ESCAPE)
	await frames(2)
	var clock: float = game().opening.clock
	check(paused and game().menu.page.visible, "esc pauses the opening")
	check(not "RESTART" in game().menu.rows() and not str(game().menu._controls()).contains("PEOPLE"), "the menu does not spoil the surprise")
	press(KEY_SPACE)      # chooses Resume, and must not reach the game
	press(KEY_ESCAPE)
	await frames(60)
	check(paused and game().opening.clock - clock < 0.1, "nothing moves while paused")
	press(KEY_ENTER)
	await frames(10)
	check(not paused and game().opening != null and game().opening.clock > clock, "resume carries on without skipping")
	game().opening.finish()
	await frames(60)
	check(not str(game().menu._controls()).contains("PEOPLE") and not str(game().menu._controls()).contains("LIGHT"), "no spoilers in a round either")
	# In a round
	press(KEY_ESCAPE)
	await frames(2)
	var left: float = game().time_left
	await frames(120)
	check(paused and game().time_left == left, "the timer stops while paused")
	go_to("SOUND")
	for i in 14:
		press(KEY_LEFT)
	check(Settings.volume.Sound == 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Sound")), "sound can be turned right off")
	for i in 5:
		press(KEY_RIGHT)
	check(Settings.volume.Sound == 5 and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sound")), "and back up")
	click(Vector2(game().menu.BAR_X + 25, game().menu.FIRST_ROW + 3 * game().menu.ROW + 6))
	check(Settings.volume.Music == 3 and Settings.volume.Sound == 5, "clicking the music bar sets only the music")
	# The secret soundtrack
	var music: AudioStreamPlayer = game().get_node("Sound").music
	go_to("MUSIC")
	for i in 7:
		press(KEY_RIGHT)
	check(Settings.volume.Music == 10 and not Settings.tune_unlocked, "reaching full does not count as pushing past it")
	for i in 6:
		press(KEY_RIGHT)
	press(KEY_UP)
	press(KEY_DOWN)
	press(KEY_RIGHT)
	check(not Settings.tune_unlocked and not music.playing, "six pushes, or an interruption, is not enough")
	for i in 6:
		press(KEY_RIGHT)
	await frames(2)
	check(Settings.tune_unlocked and music.playing, "seven pushes past full starts the tune in a round")
	for i in 16:
		press(KEY_LEFT)
	check(Settings.volume.Music == 0 and Settings.tune_unlocked, "six past empty keeps it")
	press(KEY_LEFT)
	await frames(2)
	check(not Settings.tune_unlocked and not music.playing, "seven past empty puts it away")
	for i in 17:
		press(KEY_RIGHT)
	check(Settings.tune_unlocked, "and it can be unlocked again")
	for i in 7:
		press(KEY_LEFT)
	go_to("FULL SCREEN")
	press(KEY_ENTER)
	check(Settings.full_screen, "full screen switches on")
	Settings.ready = false
	Settings.tune_unlocked = false
	Settings.full_screen = false
	Settings.volume = {Music = 10, Sound = 10}
	Settings.prepare()
	check(Settings.tune_unlocked and Settings.full_screen and Settings.volume.Music == 3 and Settings.volume.Sound == 5, "settings are remembered")
	press(KEY_F11)
	check(not Settings.full_screen, "F11 works inside the menu too")
	go_to("RESTART")
	press(KEY_ENTER)
	await frames(3)
	check(not paused and game().time_left > T.ROUND_TIME - 0.5 and game().opening == null, "restart begins a fresh round")
	check(game().get_node("Sound").music.playing, "the tune carries on after a restart")
	catch_exit()
	press(KEY_ESCAPE)
	go_to("EXIT GAME")
	press(KEY_ENTER)
	check(exits == 1, "exit from the menu")
	press(KEY_ESCAPE)
	await frames(2)
	check(not paused, "esc closes the menu")
	# In the ending, and on the score
	game().time_left = 0.05
	await frames(60 * 6)
	check(not game().get_node("Sound").music.playing, "the ending has no tune")
	press(KEY_ESCAPE)
	await frames(2)
	var over: float = game().over_for
	await frames(60)
	check(paused and game().over_for == over, "the ending pauses")
	press(KEY_ESCAPE)
	await frames(int(60 * T.RESULT_DELAY))
	check(game().get_node("HUD").show_result, "the score follows the ending")
	var sad: AudioStreamPlayer = game().get_node("Sound").dirge
	check(sad.playing and sad.bus == "Music" and not game().get_node("Sound").music.playing, "only the sad version plays over the city")
	click(game().get_node("HUD").EXIT.get_center())
	check(exits == 2, "exit button on the score screen")
	press(KEY_ESCAPE)
	await frames(2)
	check(paused, "the menu opens over the score")
	click(game().get_node("HUD").EXIT.get_center())
	check(exits == 2, "buttons behind the menu cannot be clicked")
	press(KEY_ESCAPE)
	# Unlocked, and launched again: the opening still fades to quiet by itself
	load("res://scripts/start.gd").seen = false
	change_scene_to_file("res://start.tscn")
	await frames(5)
	var again: Node = game().get_node("Sound")
	check(game().opening != null and again.music.playing, "the opening has its tune")
	again.fade_tune(1.0)
	check(not again.music.playing, "which still goes quiet at dusk")
	game().opening.finish()
	await frames(5)
	check(again.music.playing and again.music.volume_db == -13.0, "and the secret tune starts with the round")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
