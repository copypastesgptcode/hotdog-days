extends SceneTree
## Run: godot --path . -s tests/screenshot.gd -- <output.png> <frames to wait>


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	root.add_child(load("res://main.tscn").instantiate())
	for i in int(args[1]):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
