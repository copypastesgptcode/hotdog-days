extends CanvasLayer
## The pause menu. Esc opens and closes it anywhere in the game.

signal restart_pressed
signal exit_pressed

const Settings := preload("res://scripts/settings.gd")
const Text := preload("res://scripts/pixel_text.gd")
const DING := preload("res://sounds/ding.wav")
const HOTDOG := preload("res://art/hotdog.png")
const SECRET := 7          # presses past the end of the music bar
const CREAM := Color("fbf1d9")
const MUSTARD := Color("e8b84e")
const PANEL := Rect2(160, 48, 320, 264)
const FIRST_ROW := 96.0
const ROW := 22.0
const BAR_X := 346.0      # volume bars: ten blocks of 10 pixels

var game: Node2D
var open := false
var row := 0
var pushes := 0           # past the end of the music bar: + full, - empty
var page := Node2D.new()
var preview := AudioStreamPlayer.new()


func _ready() -> void:
	layer = 20
	process_mode = PROCESS_MODE_ALWAYS
	page.draw.connect(_draw_page)
	page.visible = false
	preview.stream = DING
	preview.volume_db = -10.0
	add_child(page)
	add_child(preview)


func rows() -> Array:
	var list := ["RESUME", "RESTART", "FULL SCREEN", "MUSIC", "SOUND", "EXIT GAME"]
	if game.opening:
		list.erase("RESTART")
	return list


func show_menu(on: bool) -> void:
	open = on
	row = 0
	pushes = 0
	page.visible = on
	get_tree().paused = on
	page.queue_redraw()


func _exit_tree() -> void:
	if open:
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var key: int = event.physical_keycode
		if key == KEY_F11 or (key == KEY_ENTER and event.alt_pressed):
			if not event.echo:
				_flip_screen()
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE:
			if not event.echo:
				show_menu(not open)
			get_viewport().set_input_as_handled()
		elif open:
			_key(key, event.echo)
			get_viewport().set_input_as_handled()
	elif open and event is InputEventMouse:
		_mouse(page.make_input_local(event))
		get_viewport().set_input_as_handled()


func _key(key: int, echo: bool) -> void:
	var count := rows().size()
	if not echo:
		_secret(key)
	match key:
		KEY_UP, KEY_W:
			row = posmod(row - 1, count)
		KEY_DOWN, KEY_S:
			row = posmod(row + 1, count)
		KEY_LEFT, KEY_A:
			_nudge(-1)
		KEY_RIGHT, KEY_D:
			_nudge(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not echo:
				_choose()
	page.queue_redraw()


## Push the music past full 7 times and the jolly tune plays in rounds too.
## Push it past empty 7 times to put that away. Holding the key does not count.
func _secret(key: int) -> void:
	var way := int(key in [KEY_RIGHT, KEY_D]) - int(key in [KEY_LEFT, KEY_A])
	if way == 0 or rows()[row] != "MUSIC" or Settings.volume.Music != (10 if way > 0 else 0):
		pushes = 0
		return
	pushes = pushes + way if pushes * way > 0 else way
	if absi(pushes) == SECRET and Settings.tune_unlocked != (way > 0):
		Settings.tune_unlocked = way > 0
		Settings.save()
		game.update_tune()
		_secret_chime.call_deferred()


func _secret_chime() -> void:
	preview.bus = "Sound"
	preview.pitch_scale = 1.5 if Settings.tune_unlocked else 0.6
	preview.play()
	page.queue_redraw()


func _mouse(event: InputEventMouse) -> void:
	var at := int(floorf((event.position.y - FIRST_ROW + 4.0) / ROW))
	if at < 0 or at >= rows().size() or not PANEL.has_point(event.position):
		return
	if row != at:
		row = at
		page.queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var name: String = rows()[row]
		if name in ["MUSIC", "SOUND"]:
			if event.position.x > BAR_X - 12.0:
				_set_volume(name, ceili((event.position.x - BAR_X) / 10.0))
		else:
			_choose()


func _choose() -> void:
	match rows()[row]:
		"RESUME":
			show_menu(false)
		"RESTART":
			show_menu(false)
			restart_pressed.emit()
		"FULL SCREEN":
			_flip_screen()
		"EXIT GAME":
			exit_pressed.emit()


func _nudge(by: int) -> void:
	var name: String = rows()[row]
	if name == "FULL SCREEN":
		_flip_screen()
	elif name in ["MUSIC", "SOUND"]:
		_set_volume(name, Settings.volume[name.capitalize()] + by)


func _set_volume(name: String, level: int) -> void:
	var bus := name.capitalize()
	Settings.set_volume(bus, level)
	page.queue_redraw()
	# Something to judge it by, unless the tune is already playing
	var sound := game.get_node("Sound")
	if bus == "Sound" or not (sound.music.playing or sound.dirge.playing):
		preview.bus = bus
		preview.pitch_scale = 1.0
		preview.play()


func _flip_screen() -> void:
	Settings.set_full_screen(get_window(), not Settings.full_screen)
	page.queue_redraw()


func _draw_page() -> void:
	page.draw_rect(Rect2(0, 0, 640, 360), Color(0.07, 0.04, 0.08, 0.55))
	page.draw_rect(PANEL.grow(2), MUSTARD)
	page.draw_rect(PANEL, Color("2a1c25"))
	Text.draw(page, "PAUSED", Vector2(320, 60), 3, CREAM, 0.5)
	var list := rows()
	for i in list.size():
		var y := FIRST_ROW + i * ROW
		var picked := i == row
		var color := MUSTARD if picked else CREAM
		if picked:
			page.draw_rect(Rect2(PANEL.position.x + 8, y - 4, PANEL.size.x - 16, ROW - 1), Color(1.0, 0.85, 0.5, 0.12))
			page.draw_colored_polygon(PackedVector2Array([Vector2(174, y + 1), Vector2(182, y + 7), Vector2(174, y + 13)]), MUSTARD)
		Text.draw(page, list[i], Vector2(190, y), 2, color)
		if list[i] == "MUSIC" and Settings.tune_unlocked:
			page.draw_texture(HOTDOG, Vector2(266, y + 1))
		if list[i] == "FULL SCREEN":
			Text.draw(page, "ON" if Settings.full_screen else "OFF", Vector2(BAR_X, y), 2, color)
		elif list[i] in ["MUSIC", "SOUND"]:
			for k in 10:
				var on: bool = k < Settings.volume[list[i].capitalize()]
				page.draw_rect(Rect2(BAR_X + k * 10.0, y + 1, 8, 13), color if on else Color(CREAM, 0.18))
	page.draw_rect(Rect2(176, 234, 288, 1), Color(CREAM, 0.3))
	var y := 244.0
	for line in _controls():
		Text.draw(page, line[0], Vector2(190, y), 1, MUSTARD)
		Text.draw(page, line[1], Vector2(290, y), 1, CREAM)
		y += 15.0


## Only keys. Nothing here gives away what is coming, or how to survive it.
func _controls() -> Array:
	if game.opening:
		return [["ARROWS OR A D", "WALK"], ["SPACE", "SELL A HOTDOG"], ["F11", "FULL SCREEN"], ["ESC", "PAUSE"]]
	return [["ARROWS OR A D", "PUSH THE CART"], ["R", "RESTART"], ["F11", "FULL SCREEN"], ["ESC", "PAUSE"]]
