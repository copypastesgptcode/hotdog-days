extends SceneTree
## Contact sheet of the opening. Run: godot --disable-vsync --fixed-fps 60 --path . -s tests/capture_opening.gd -- <out.png> <second> <second> ...


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	change_scene_to_file("res://start.tscn")
	await process_frame
	await process_frame
	var times: Array = Array(a.slice(1)).map(func(s: String) -> int: return int(float(s) * 60.0))
	var shots: Array[Image] = []
	for i in times.max() + 1:
		if i == 90:
			Input.action_press("push_right")
		if current_scene.get_child(0).opening and current_scene.get_child(0).opening.can_sell() and i % 50 == 49:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_SPACE
			key.pressed = true
			Input.parse_input_event(key)
		await process_frame
		if i in times:
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
	var sheet := Image.create_empty(1280, 360 * ceili(shots.size() / 2.0), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	sheet.save_png(a[0])
	quit()
