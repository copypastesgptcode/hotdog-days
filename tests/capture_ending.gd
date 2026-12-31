extends SceneTree
## Contact sheet of the ending. Run: godot --disable-vsync --fixed-fps 60 --path . -s tests/capture_ending.gd -- <out.png> <seconds after time runs out> ...


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 200:
		await process_frame
	main.get_node("Thrower").process_mode = Node.PROCESS_MODE_DISABLED
	main.time_left = 0.0
	var times: Array = Array(a.slice(1)).map(func(s: String) -> int: return int(float(s) * 60.0))
	var shots: Array[Image] = []
	for i in times.max() + 1:
		await process_frame
		if i in times:
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
	var sheet := Image.create_empty(1280, 360 * ceili(shots.size() / 2.0), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	sheet.save_png(a[0])
	quit()
