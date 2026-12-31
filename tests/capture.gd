extends SceneTree
## Saves a frame every so often from one round, for checking by eye.
## Run: godot --path . -s tests/capture.gd -- <folder> <first frame> <gap> <count> [cart x]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("Thrower").rng.seed = 5
	main.get_node("Searchlight").rng.seed = 5
	main.get_node("Searchlight").plan_sweeps()
	if a.size() > 4:
		main.get_node("Cart").position.x = float(a[4])
	var first := int(a[1])
	var gap := int(a[2])
	var shots: Array[Image] = []
	for i in first + gap * int(a[3]):
		await process_frame
		if i >= first and (i - first) % gap == 0:
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
	var sheet := Image.create_empty(1280, 360 * ceili(shots.size() / 2.0), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	sheet.save_png(a[0])
	quit()
