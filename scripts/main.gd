extends Node2D

const T := preload("res://scripts/tuning.gd")

var time_left := T.ROUND_TIME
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
	$Street.thrower = $Thrower
	$Thrower.person_lost.connect($Street.splat)
	$HUD.game = self
	$HUD.restart_pressed.connect(restart)


func _physics_process(delta: float) -> void:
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
	for building in T.BUILDINGS:
		draw_rect(Rect2(building.x, T.GROUND_Y - T.STOREY * 3.0, building.y - building.x, T.STOREY * 3.0), Color("5e3f3a"))
		for storey in [1, 2]:
			draw_rect(Rect2(building.x, T.GROUND_Y - T.STOREY * storey, building.y - building.x, 2), Color("4b3231"))
	for window in $Thrower.windows():
		draw_rect(Rect2(window - T.WINDOW_SIZE / 2.0, T.WINDOW_SIZE), Color("2c2029"))
	draw_rect(Rect2(0, T.GROUND_Y, 640, 18), Color("6f5751"))
	draw_rect(Rect2(0, T.GROUND_Y + 18, 640, 20), Color("33262a"))
