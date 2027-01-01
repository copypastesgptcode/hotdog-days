extends Node2D
## Timer, running score, and the result with its restart button.

signal restart_pressed
signal exit_pressed

const T := preload("res://scripts/tuning.gd")
const Text := preload("res://scripts/pixel_text.gd")
const CREAM := Color("fbf1d9")
const MUSTARD := Color("e8b84e")
const BUTTON := Rect2(316, 311, 108, 24)
const EXIT := Rect2(438, 311, 70, 24)

var game: Node2D
var show_result := false


func _process(_delta: float) -> void:
	queue_redraw()


func _input(event: InputEvent) -> void:
	if show_result and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if BUTTON.has_point(make_input_local(event).position):
			restart_pressed.emit()
		elif EXIT.has_point(make_input_local(event).position):
			exit_pressed.emit()


func _draw() -> void:
	if show_result:
		_draw_result()
		return
	var left := ceili(game.time_left)
	var urgent := left <= 10 and fmod(game.time_left, 1.0) > 0.75
	# Dark panels keep the numbers readable when the creature stands behind them
	var lost_width := Text.width("LOST %d" % game.lost(), 2)
	for panel in [Rect2(294, 5, 54, 34), Rect2(6, 7, Text.width("SAVED %d" % game.saved(), 2) + 14, 24), Rect2(620 - lost_width, 7, lost_width + 14, 24)]:
		draw_rect(panel, Color(0.1, 0.06, 0.1, 0.72))
	Text.draw(self, str(left), Vector2(320, 10), 4 if urgent else 3, MUSTARD if left <= 10 else CREAM, 0.5)
	if game.get_node("Searchlight").show_hint():
		for alley in T.ALLEYS:
			var x: float = (alley.x + alley.y) / 2.0
			var y := 236.0 + roundf(3.0 * sin(Time.get_ticks_msec() / 150.0))
			Text.draw(self, "HIDE", Vector2(x, y), 2, CREAM, 0.5)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 7, y + 19), Vector2(x + 7, y + 19), Vector2(x, y + 27)]), CREAM)
	Text.draw(self, "SAVED %d" % game.saved(), Vector2(12, 12), 2, CREAM)
	Text.draw(self, "LOST %d" % game.lost(), Vector2(628, 12), 2, CREAM, 1.0)


## A strip along the bottom, leaving the city in view.
func _draw_result() -> void:
	draw_rect(Rect2(118, 302, 404, 52), Color(0.1, 0.06, 0.1, 0.88))
	draw_rect(Rect2(118, 302, 404, 1), MUSTARD)
	Text.draw(self, "SAVED", Vector2(140, 311), 1, CREAM)
	Text.draw(self, "%d" % game.saved(), Vector2(140, 322), 3, CREAM)
	Text.draw(self, "LOST", Vector2(238, 311), 1, CREAM)
	Text.draw(self, "%d" % game.lost(), Vector2(238, 322), 3, CREAM)
	for button in [[BUTTON, "RESTART", "OR PRESS R"], [EXIT, "EXIT", "ESC MENU"]]:
		var box: Rect2 = button[0]
		var middle := box.position + Vector2(box.size.x / 2.0, 0)
		draw_rect(box.grow(2), Color("1b131d"))
		draw_rect(box, MUSTARD if box.has_point(get_local_mouse_position()) else Color("c8922f"))
		Text.draw(self, button[1], middle + Vector2(0, 5), 2, CREAM, 0.5)
		Text.draw(self, button[2], middle + Vector2(0, 28), 1, CREAM, 0.5)
