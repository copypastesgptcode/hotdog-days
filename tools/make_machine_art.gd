extends "res://tools/pixel_art.gd"
## Draws the machine: a whale-like body in two parts that hinge like a lobster's,
## and jointed leg parts.
## Run: godot --headless --path . -s tools/make_machine_art.gd

const PLATE := [Color("9a8c86"), Color("665d68"), Color("3d3847")]
const DARK := [Color("5d5561"), Color("3c3644"), Color("25202d")]
const BONE := [Color("c9b094"), Color("96806f"), Color("5f5054")]
const RUST := Color("7c4f3a")
const MOSS := [Color("8b9478"), Color("5b6756"), Color("374240")]
const STAIN := [Color("b08a72"), Color("7d5647"), Color("4d3738")]
const FLESH := [Color("ab8e98"), Color("7d6272"), Color("503f51")]

## Where the body hinges, about two thirds of the way back from the nose.
const HINGE := -14.0
const TUCK := 11.0      # how far the rear slides under the front shell

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art")
	rng.seed = 7
	noise.seed = 4
	noise.frequency = 0.035
	save_strip([hull(false), hull(true)], "res://art/machine_body.png")
	save_strip([thigh()], "res://art/machine_thigh.png")
	save_strip([shin()], "res://art/machine_shin.png")
	save_strip([spike()], "res://art/machine_spike.png")
	save_strip([joint_flesh()], "res://art/machine_joint.png")
	quit()


## Dull green and rusty patches over the plating, in irregular drifts.
func patches(salt: float, amount: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var tone := PLATE.find(img.get_pixel(x, y))
			if tone < 0:
				continue
			var green := noise.get_noise_2d(x + salt, y * 1.3 + salt) + amount
			var brown := noise.get_noise_2d(x * 1.2 - salt, y * 1.2 + 300.0) + amount
			if green > 0.27 or (green > 0.22 and (x + y) % 2 == 0):
				put(x, y, MOSS[tone])
			elif brown > 0.42 or (brown > 0.37 and (x + y) % 2 == 0):
				put(x, y, STAIN[tone])


func hinge_x(y: float) -> float:
	return HINGE + 6.0 * cos((y + 4.0) / 24.0 * PI / 2.0)


## Faces right. The eye hangs below the head and is drawn by the game.
## front: head and shoulders. Otherwise the tail section behind the hinge.
func hull(front: bool) -> Image:
	rng.seed = 7
	begin(Vector2i(170, 92), Vector2(80, 46))
	# Hoses and machinery slung underneath
	limb(Vector2(-38, 12), Vector2(30, 14), 9, 10, DARK)
	for i in 7:
		var x := -40.0 + i * 11.0
		limb(Vector2(x, 14), Vector2(x + 5, 23 + (i * 5) % 7), 2.4, 1.6, DARK)
		line(Vector2(x + 5, 23 + (i * 5) % 7), Vector2(x + 13, 17), DARK[1])
	limb(Vector2(-6, 21), Vector2(4, 27), 1.6, 1.4, BONE)
	limb(Vector2(4, 27), Vector2(26, 19), 1.4, 1.6, BONE)
	# Tail spines
	for i in 4:
		limb(Vector2(-46, -6 + i * 5), Vector2(-72 + i * 4, -18 + i * 11), 3.2, 0.8, PLATE)
	# Shell: rear, shoulders, head
	limb(Vector2(-44, 0), Vector2(-18, -6), 13, 19, PLATE)
	limb(Vector2(-18, -7), Vector2(18, -7), 21, 21, PLATE)
	limb(Vector2(20, -4), Vector2(58, 5), 18, 10, PLATE)
	# Overlapping plate seams
	patches(0.0, 0.06)
	for seam in [-47, -36, -25]:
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
	# Keep only the half being drawn
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y) - origin
			var edge := hinge_x(p.y)
			if (front and p.x < edge) or (not front and p.x > edge + TUCK):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif front and p.x < edge + 2.0 and img.get_pixel(x, y).a > 0.0:
				put(x, y, BONE[0] if p.y < 0 else BONE[1])   # worn lip of the shell
	return finish()


## Hangs straight down from the hip at the origin; 172 long.
func thigh() -> Image:
	begin(Vector2i(34, 196), Vector2(17, 12))
	limb(Vector2(0, 4), Vector2(0, 164), 6.5, 5.0, PLATE)
	limb(Vector2(1, 14), Vector2(1, 76), 8.5, 6.5, PLATE)
	patches(90.0, 0.05)
	box(Vector2(-7, 44), Vector2(16, 1), DARK[2])
	box(Vector2(-6, 45), Vector2(14, 1), PLATE[0])
	box(Vector2(-5, 76), Vector2(12, 3), DARK[1])
	limb(Vector2(6, 80), Vector2(5, 148), 1.8, 1.8, BONE)
	line(Vector2(-7, 72), Vector2(-9, 110), DARK[0])
	line(Vector2(-9, 110), Vector2(-5, 150), DARK[0])
	for y in [92, 112, 132]:
		box(Vector2(-6, y), Vector2(13, 3), DARK[1])
		box(Vector2(-6, y), Vector2(13, 1), BONE[1])
	wear(46, 12, 158)
	limb(Vector2(0, 163), Vector2(0, 166), 6.5, 7.5, DARK)   # cuff over the knee
	return finish()


## Hangs from the knee at the origin; the ankle is 172 below.
func shin() -> Image:
	begin(Vector2i(40, 194), Vector2(20, 12))
	limb(Vector2(0, 5), Vector2(0, 164), 6.0, 3.6, PLATE)
	limb(Vector2(1, 9), Vector2(0, 58), 8.0, 5.0, PLATE)
	patches(210.0, 0.05)
	box(Vector2(-6, 59), Vector2(12, 3), DARK[1])
	box(Vector2(-6, 59), Vector2(12, 1), BONE[1])
	box(Vector2(4, 72), Vector2(4, 9), DARK[1])
	box(Vector2(5, 73), Vector2(2, 3), BONE[0])
	for y in [100, 122, 144]:
		box(Vector2(-4, y), Vector2(9, 2), DARK[2])
	wear(46, 10, 156)
	limb(Vector2(0, 163), Vector2(0, 166), 5.0, 5.6, DARK)
	return finish()


## Hangs from the ankle at the origin; the point is 60 below.
func spike() -> Image:
	begin(Vector2i(40, 78), Vector2(20, 10))
	for side in [-1, 1]:
		for i in 3:
			line(Vector2(3 * side, 8), Vector2((10 + i * 2) * side, -1 + i * 9), DARK[1])
	limb(Vector2(0, 14), Vector2(0, 59), 3.8, 0.7, BONE)
	limb(Vector2(0, 5), Vector2(0, 12), 6.4, 5.0, DARK)
	box(Vector2(-3, 7), Vector2(6, 2), BONE[1])
	return finish()


## Soft wrinkled skin that shows between the hard parts.
func joint_flesh() -> Image:
	begin(Vector2i(26, 26), Vector2(13, 13))
	limb(Vector2(0, 0), Vector2(0, 1), 9.5, 9.5, FLESH)
	for i in 3:
		line(Vector2(-7, -4 + i * 4), Vector2(7, -3 + i * 4), FLESH[2])
	return finish()


func inside(x: int, y: int) -> bool:
	var p := Vector2i(x + int(origin.x), y + int(origin.y))
	return Rect2i(Vector2i.ZERO, img.get_size()).has_point(p) and img.get_pixelv(p).a > 0.0


func wear(count: int, from_y: int, to_y: int) -> void:
	for i in count:
		var at := Vector2(rng.randi_range(-7, 7), rng.randi_range(from_y, to_y))
		if inside(int(at.x), int(at.y)):
			box(at, Vector2(1, rng.randi_range(1, 4)), [PLATE[2], PLATE[0], RUST][rng.randi_range(0, 2)])
