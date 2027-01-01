extends Node
## What runs when the game is launched. The opening plays once; restarting
## goes straight into a round.

const Settings := preload("res://scripts/settings.gd")

static var seen := false


func _ready() -> void:
	Settings.prepare()
	if not seen and Settings.full_screen:
		Settings.apply_screen(get_window())
	var main: Node = load("res://main.tscn").instantiate()
	main.with_opening = not seen
	seen = true
	add_child(main)
