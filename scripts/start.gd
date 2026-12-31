extends Node
## What runs when the game is launched. The opening plays once; restarting
## goes straight into a round.

static var seen := false


func _ready() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.with_opening = not seen
	seen = true
	add_child(main)
