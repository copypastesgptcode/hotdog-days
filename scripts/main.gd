extends Node2D

const T := preload("res://scripts/tuning.gd")
const STREET := preload("res://art/street.png")
const Opening := preload("res://scripts/opening.gd")
const Ending := preload("res://scripts/ending.gd")
const Menu := preload("res://scripts/menu.gd")
const Settings := preload("res://scripts/settings.gd")
const WINDOWS := preload("res://art/windows.png")

var with_opening := false
var opening: Node2D
var ending: Node2D
var menu := Menu.new()
var time_left := T.ROUND_TIME
var lit_windows := []
var broken_drawn := 0
var over_for := 0.0    # seconds since time ran out


func _enter_tree() -> void:
	_bind("push_left", [KEY_A, KEY_LEFT])
	_bind("push_right", [KEY_D, KEY_RIGHT])
	_bind("restart", [KEY_R])


func _bind(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


func _ready() -> void:
	$Thrower.cart = $Cart
	$Thrower.searchlight = $Searchlight
	$Searchlight.cart = $Cart
	$Thrower.machine = $Machine
	$Searchlight.machine = $Machine
	$Machine.cart = $Cart
	$Machine.thrower = $Thrower
	$Machine.searchlight = $Searchlight
	$Searchlight.spotted.connect($Machine.strike)
	$Searchlight.spotted.connect($Thrower.hold_up)
	$Machine.struck.connect($Street.dust)
	$Machine.hit_cart.connect($Cart.knock_down)
	$Machine.hit_cart.connect(func() -> void: $Street.spill($Cart.position.x))
	$Machine.hit_cart.connect($Thrower.punish)
	$Street.thrower = $Thrower
	$Thrower.person_lost.connect($Street.splat)
	$Sound.cart = $Cart
	$Sound.machine = $Machine
	$Sound.herd = $Herd
	$Searchlight.spotted.connect(func() -> void:
		$Sound.play("barks", $Machine.position.x)
		$Sound.play("rear_up", $Machine.position.x))
	$Machine.foot_down.connect(func(x: float) -> void: $Sound.play("footfall", x))
	$Machine.grabbed.connect(func(x: float) -> void: $Sound.play("snatch", x))
	$Machine.struck.connect(func(x: float) -> void: $Sound.play("slam", x))
	$Machine.hit_cart.connect(func() -> void: $Sound.play("spill", $Cart.position.x))
	$Thrower.person_saved.connect(func(x: float) -> void: $Sound.play("caught", x))
	$Thrower.person_lost.connect($Sound.died)
	$HUD.game = self
	$HUD.restart_pressed.connect(restart)
	$HUD.exit_pressed.connect(leave)
	menu.game = self
	menu.restart_pressed.connect(restart)
	menu.exit_pressed.connect(leave)
	add_child(menu)
	if with_opening:
		_start_opening()
	else:
		update_tune()


## The secret soundtrack. Only in a round: the opening and ending keep their own sound.
func update_tune() -> void:
	if opening or time_left <= 0.0:
		return
	if not Settings.tune_unlocked:
		$Sound.stop_tune()
	elif not $Sound.music.playing:
		$Sound.start_tune()


## The game waits, hidden and still, until the opening hands over.
func _start_opening() -> void:
	opening = Opening.new()
	opening.scenery = self
	for part in ["Cart", "Machine", "Herd", "Ash", "Street", "Sound"]:
		opening.set(part.to_lower(), get_node(part))
	_hold(true)
	opening.finished.connect(func() -> void:
		opening = null
		_hold(false)
		update_tune())
	add_child(opening)
	move_child(opening, 0)


func _hold(on: bool) -> void:
	for part in [$Machine, $Thrower, $Searchlight]:
		part.process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT
	$HUD.visible = not on


func _physics_process(delta: float) -> void:
	if opening:
		return
	# The light comes on in the window it is reaching for.
	var lit := []
	for warning in $Thrower.warnings:
		if warning.time - $Thrower.clock < T.THROW_WARNING:
			lit.append(warning.window)
	if lit != lit_windows or $Thrower.broken.size() != broken_drawn:
		lit_windows = lit
		broken_drawn = $Thrower.broken.size()
		queue_redraw()
	if time_left > 0.0:
		time_left = maxf(0.0, time_left - delta)
		$Cart.can_push = time_left > 0.0
	else:
		if over_for == 0.0:
			_start_ending()
		over_for += delta
		if over_for >= T.RESULT_DELAY:
			$HUD.show_result = true
			$HUD.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	# Not in the opening, where it would be a way to skip it
	if event.is_action_pressed("restart") and not opening:
		restart()


func _start_ending() -> void:
	$Searchlight.current = -1
	$Searchlight.process_mode = PROCESS_MODE_DISABLED
	ending = Ending.new()
	for part in ["Cart", "Machine", "Sound"]:
		ending.set(part.to_lower(), get_node(part))
	add_child(ending)
	$Sound.wind_down_tune()
	$HUD.visible = false


func leave() -> void:
	get_tree().quit()


func restart() -> void:
	get_tree().reload_current_scene.call_deferred()


func saved() -> int:
	return $Thrower.saved


func lost() -> int:
	return $Thrower.lost


func _draw() -> void:
	draw_texture(STREET, Vector2.ZERO)
	var windows: Array[Vector2] = $Thrower.windows()
	for i in windows.size():
		var kind := i * 5 % 3   # curtain, blind or plain
		if windows[i] in lit_windows:
			kind = 3
		elif $Thrower.broken.has(windows[i]):
			kind = 4
		draw_texture_rect_region(WINDOWS, Rect2(windows[i] - T.WINDOW_SIZE / 2.0 - Vector2(4, 4), Vector2(32, 48)), Rect2(kind * 32, 0, 32, 48))
