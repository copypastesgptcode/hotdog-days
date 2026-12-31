extends Node2D

const T := preload("res://scripts/tuning.gd")


func _enter_tree() -> void:
	_bind("push_left", [KEY_A, KEY_LEFT])
	_bind("push_right", [KEY_D, KEY_RIGHT])


func _bind(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("c9783c"))
	draw_rect(Rect2(0, T.GROUND_Y, 640, 38), Color("33262a"))
	draw_rect(Rect2(0, T.GROUND_Y, 640, 3), Color("54403f"))
	for x in range(0, 640, 40):
		draw_rect(Rect2(x, T.GROUND_Y + 18, 18, 2), Color("6b5248"))
