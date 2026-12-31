extends Node2D
## Timer, running score, and the result with its restart button.

signal restart_pressed

const T := preload("res://scripts/tuning.gd")
const Text := preload("res://scripts/pixel_text.gd")
const CREAM := Color("fbf1d9")
const MUSTARD := Color("e8b84e")
const BUTTON := Rect2(250, 212, 140, 30)

var game: Node2D
var show_result := false


func _process(_delta: float) -> void:
	queue_redraw()


func _input(event: InputEvent) -> void:
	if show_result and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if BUTTON.has_point(make_input_local(event).position):
			restart_pressed.emit()


func _draw() -> void:
	if show_result:
		_draw_result()
		return
	var left := ceili(game.time_left)
	var urgent := left <= 10 and fmod(game.time_left, 1.0) > 0.75
	Text.draw(self, str(left), Vector2(320, 10), 4 if urgent else 3, MUSTARD if left <= 10 else CREAM, 0.5)
	if game.get_node("Searchlight").show_hint():
		Text.draw(self, "HIDE IN AN ALLEY", Vector2(320, 343), 2, CREAM, 0.5)
	Text.draw(self, "SAVED %d" % game.saved(), Vector2(12, 12), 2, CREAM)
	Text.draw(self, "LOST %d" % game.lost(), Vector2(628, 12), 2, CREAM, 1.0)


func _draw_result() -> void:
	draw_rect(Rect2(0, 0, T.SCREEN_W, 360), Color(0.07, 0.04, 0.08, 0.6))
	Text.draw(self, "%d" % game.saved(), Vector2(240, 92), 8, CREAM, 0.5)
	Text.draw(self, "SAVED", Vector2(240, 160), 2, CREAM, 0.5)
	Text.draw(self, "%d" % game.lost(), Vector2(400, 92), 8, CREAM, 0.5)
	Text.draw(self, "LOST", Vector2(400, 160), 2, CREAM, 0.5)
	var hover := BUTTON.has_point(get_local_mouse_position())
	draw_rect(BUTTON.grow(2), Color("1b131d"))
	draw_rect(BUTTON, MUSTARD if hover else Color("c8922f"))
	Text.draw(self, "RESTART", Vector2(320, 220), 2, CREAM, 0.5)
	Text.draw(self, "OR PRESS R", Vector2(320, 252), 1, CREAM, 0.5)
