extends "res://tools/pixel_art.gd"
## Draws the machine: a whale-like hull and jointed leg parts.
## Run: godot --headless --path . -s tools/make_machine_art.gd

const PLATE := [Color("9a8c86"), Color("665d68"), Color("3d3847")]
const DARK := [Color("5d5561"), Color("3c3644"), Color("25202d")]
const BONE := [Color("c9b094"), Color("96806f"), Color("5f5054")]
const RUST := Color("7c4f3a")

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art")
	rng.seed = 7
	save_strip([hull()], "res://art/machine_hull.png")
	save_strip([thigh()], "res://art/machine_thigh.png")
	save_strip([shin()], "res://art/machine_shin.png")
	quit()


## Faces right. The eye hangs below the head and is drawn by the game.
func hull() -> Image:
	begin(Vector2i(170, 92), Vector2(80, 46))
	# Hoses and machinery slung underneath
	limb(Vector2(-38, 12), Vector2(30, 14), 9, 10, DARK)
	for i in 7:
		var x := -40.0 + i * 11.0
		limb(Vector2(x, 14), Vector2(x + 5, 23 + (i * 5) % 7), 2.4, 1.6, DARK)
		line(Vector2(x + 5, 23 + (i * 5) % 7), Vector2(x + 13, 17), DARK[1])
	limb(Vector2(-34, 20), Vector2(4, 27), 1.6, 1.4, BONE)
	limb(Vector2(4, 27), Vector2(26, 19), 1.4, 1.6, BONE)
	# Tail spines
	for i in 4:
		limb(Vector2(-46, -6 + i * 5), Vector2(-72 + i * 4, -18 + i * 11), 3.2, 0.8, PLATE)
	# Shell: rear, shoulders, head
	limb(Vector2(-44, 0), Vector2(-18, -6), 13, 19, PLATE)
	limb(Vector2(-18, -7), Vector2(18, -7), 21, 21, PLATE)
	limb(Vector2(20, -4), Vector2(58, 5), 18, 10, PLATE)
	# Overlapping plate seams
	for seam in [-36, -20, -3, 14]:
		for y in range(-30, 14):
			var x := int(seam + 5.0 * cos((y + 6) / 20.0 * PI / 2.0))
			if inside(x, y):
				box(Vector2(x, y), Vector2(1, 1), DARK[2])
				if inside(x - 1, y):
					box(Vector2(x - 1, y), Vector2(1, 1), PLATE[0])
	# Mouth line and the slits below it, like a whale's throat
	for x in range(14, 68):
		var y := 3.0 + (x - 14) * 0.07
		if inside(x, int(y)):
			box(Vector2(x, y), Vector2(1, 2), DARK[2])
	for x in range(18, 60, 4):
		for y in range(6, 16):
			if inside(x, y):
				box(Vector2(x, y), Vector2(2, 1), BONE[1] if y < 9 else BONE[2])
	# Vents along the back, breathing holes
	for x in [-26, -12, 2]:
		box(Vector2(x, -30), Vector2(7, 5), DARK[1])
		box(Vector2(x + 1, -31), Vector2(5, 1), DARK[0])
		box(Vector2(x + 2, -29), Vector2(3, 3), DARK[2])
	for i in 3:
		box(Vector2(26 + i * 6, -14 + i * 2), Vector2(3, 2), DARK[2])
	# Wear: scratches, pits, rust
	for i in 130:
		var at := Vector2(rng.randi_range(-56, 66), rng.randi_range(-26, 12))
		if inside(int(at.x), int(at.y)):
			var tone: Color = [PLATE[2], PLATE[0], RUST, DARK[1]][rng.randi_range(0, 3)]
			box(at, Vector2(rng.randi_range(1, 3), 1), tone)
	# Collar the eye hangs from
	limb(Vector2(32, 16), Vector2(34, 21), 7, 6, DARK)
	box(Vector2(28, 14), Vector2(12, 2), BONE[1])
	return finish()


## Hangs straight down from the hip at the origin; 140 long.
func thigh() -> Image:
	begin(Vector2i(34, 164), Vector2(17, 12))
	limb(Vector2(0, 0), Vector2(0, 134), 6.5, 4.5, PLATE)
	limb(Vector2(1, 14), Vector2(1, 62), 8.5, 6.5, PLATE)
	box(Vector2(-7, 38), Vector2(16, 1), DARK[2])
	box(Vector2(-6, 39), Vector2(14, 1), PLATE[0])
	box(Vector2(-5, 62), Vector2(12, 3), DARK[1])
	# Piston and hose
	limb(Vector2(6, 66), Vector2(5, 122), 1.8, 1.8, BONE)
	line(Vector2(-7, 60), Vector2(-9, 92), DARK[0])
	line(Vector2(-9, 92), Vector2(-5, 126), DARK[0])
	for y in [74, 90, 106]:
		box(Vector2(-6, y), Vector2(13, 3), DARK[1])
		box(Vector2(-6, y), Vector2(13, 1), BONE[1])
	wear(40, 12, 130)
	limb(Vector2(0, 0), Vector2(0, 1), 9, 9, DARK)
	limb(Vector2(0, 0), Vector2(0, 1), 5, 5, BONE)
	limb(Vector2(0, 140), Vector2(0, 141), 8, 8, DARK)
	return finish()


## Hangs from the knee at the origin; the tip of the spike is 185 below.
func shin() -> Image:
	begin(Vector2i(40, 204), Vector2(20, 12))
	limb(Vector2(0, 0), Vector2(0, 132), 6.0, 3.4, PLATE)
	limb(Vector2(1, 8), Vector2(0, 46), 8.0, 5.0, PLATE)
	box(Vector2(-6, 47), Vector2(12, 3), DARK[1])
	box(Vector2(-6, 47), Vector2(12, 1), BONE[1])
	box(Vector2(4, 58), Vector2(4, 9), DARK[1])
	box(Vector2(5, 59), Vector2(2, 3), BONE[0])
	for y in [80, 100, 118]:
		box(Vector2(-4, y), Vector2(9, 2), DARK[2])
	wear(40, 8, 126)
	# Ankle with whiskers, then the spike
	for side in [-1, 1]:
		for i in 3:
			line(Vector2(3 * side, 136), Vector2((10 + i * 2) * side, 126 + i * 9), DARK[1])
	limb(Vector2(0, 142), Vector2(0, 184), 3.6, 0.7, BONE)
	limb(Vector2(0, 134), Vector2(0, 140), 6.6, 5.0, DARK)
	box(Vector2(-3, 135), Vector2(6, 2), BONE[1])
	limb(Vector2(0, 0), Vector2(0, 1), 8.5, 8.5, DARK)
	limb(Vector2(0, 0), Vector2(0, 1), 4.5, 4.5, BONE)
	box(Vector2(-1, 0), Vector2(2, 2), DARK[2])
	return finish()


func inside(x: int, y: int) -> bool:
	var p := Vector2i(x + int(origin.x), y + int(origin.y))
	return Rect2i(Vector2i.ZERO, img.get_size()).has_point(p) and img.get_pixelv(p).a > 0.0


func wear(count: int, from_y: int, to_y: int) -> void:
	for i in count:
		var at := Vector2(rng.randi_range(-7, 7), rng.randi_range(from_y, to_y))
		if inside(int(at.x), int(at.y)):
			box(at, Vector2(1, rng.randi_range(1, 4)), [PLATE[2], PLATE[0], RUST][rng.randi_range(0, 2)])
