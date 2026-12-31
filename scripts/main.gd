extends Node2D

const T := preload("res://scripts/tuning.gd")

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
	$Searchlight.waking.connect(func() -> void: $Sound.play("call", $Machine.position.x))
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


func _physics_process(delta: float) -> void:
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
		over_for += delta
		$HUD.show_result = over_for >= T.RESULT_DELAY


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart()


func restart() -> void:
	get_tree().reload_current_scene.call_deferred()


func saved() -> int:
	return $Thrower.saved


func lost() -> int:
	return $Thrower.lost


## Placeholder scenery until the real street is drawn.
func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("c9783c"))
	for alley in T.ALLEYS:
		var wide: float = alley.y - alley.x
		draw_rect(Rect2(alley.x, T.GROUND_Y - 190, wide, 190), Color("33232a"))
		draw_rect(Rect2(alley.x + 14, T.GROUND_Y - 170, wide - 28, 170), Color("231820"))
	for building in T.BUILDINGS:
		draw_rect(Rect2(building.x, T.GROUND_Y - T.STOREY * 3.0, building.y - building.x, T.STOREY * 3.0), Color("5e3f3a"))
		for storey in [1, 2]:
			draw_rect(Rect2(building.x, T.GROUND_Y - T.STOREY * storey, building.y - building.x, 2), Color("4b3231"))
	for window in $Thrower.windows():
		var frame := Rect2(window - T.WINDOW_SIZE / 2.0, T.WINDOW_SIZE)
		draw_rect(frame, Color("2c2029"))
		if window in lit_windows:
			draw_rect(frame.grow(-2), Color("ffe08a"))
		elif $Thrower.broken.has(window):
			draw_line(frame.position + Vector2(4, 4), frame.end - Vector2(6, 14), Color("8f7a70"), 1.0)
			draw_line(frame.position + Vector2(18, 3), frame.position + Vector2(8, 24), Color("8f7a70"), 1.0)
	draw_rect(Rect2(0, T.GROUND_Y, 640, 18), Color("6f5751"))
	draw_rect(Rect2(0, T.GROUND_Y + 18, 640, 10), Color("33262a"))
