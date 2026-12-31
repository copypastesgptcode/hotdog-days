extends SceneTree
## Lays a sprite strip out on dusk orange, enlarged, for checking by eye.
## Run: godot --headless --path . -s tests/preview_sheet.gd -- <strip> <frame width> <per row> <zoom> <output.png>


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var strip := Image.load_from_file(a[0])
	var w := int(a[1])
	var per_row := int(a[2])
	var zoom := int(a[3])
	var h := strip.get_height()
	var count := strip.get_width() / w
	var out := Image.create_empty(w * per_row, h * ceili(float(count) / per_row), false, Image.FORMAT_RGBA8)
	out.fill(Color("c9783c"))
	for i in count:
		out.blend_rect(strip, Rect2i(i * w, 0, w, h), Vector2i(i % per_row * w, i / per_row * h))
	out.resize(out.get_width() * zoom, out.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	out.save_png(a[4])
	quit()
