extends SceneTree
## A big hotdog on a sunny square. Run: godot --headless --path . -s tools/make_icon.gd


func _initialize() -> void:
	var dog := Image.load_from_file("res://art/hotdog.png")
	var icon := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var corner := (x in [0, 31]) and (y in [0, 31])
			if not corner:
				icon.set_pixel(x, y, Color("85b9d8") if y < 22 else Color("84985a"))
	dog.resize(30, 18, Image.INTERPOLATE_NEAREST)
	icon.blend_rect(dog, Rect2i(0, 0, 30, 18), Vector2i(1, 8))
	icon.resize(256, 256, Image.INTERPOLATE_NEAREST)
	icon.save_png("res://art/icon.png")
	quit()
