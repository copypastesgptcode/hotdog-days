extends "res://tools/pixel_art.gd"
## Draws the dusk sky, the street in front of it, and the windows, which change.
## Run: godot --headless --path . -s tools/make_street_art.gd

const T := preload("res://scripts/tuning.gd")
const Text := preload("res://scripts/pixel_text.gd")
const W := 640
const H := 360
const GROUND := 334
const ROOF := GROUND - 240
const DITHER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const SKY := [Color("7c4238"), Color("93503a"), Color("ab5f3a"), Color("c0703b"), Color("d28442"), Color("e29b50"), Color("eeb465")]
const FAR := Color("b0663d")
const NEAR := Color("8b4c39")

# Each building: [light, base, shadow, trim]
const WALLS := [
	[Color("6d4a42"), Color("5d3e3a"), Color("4b3132"), Color("7f5d50")],
	[Color("6c5650"), Color("5b4744"), Color("483737"), Color("80695d")],
	[Color("644850"), Color("543c45"), Color("422f39"), Color("77585c")],
]
const DARK := [Color("33262d"), Color("271c24"), Color("1c141b")]

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art")
	rng.seed = 21
	begin(Vector2i(W, H), Vector2.ZERO)
	sky()
	skyline(FAR, 14, 34, 58, 84)
	img.save_png("res://art/sky.png")
	# Everything from here on goes in front of the distant machines
	begin(Vector2i(W, H), Vector2.ZERO)
	skyline(NEAR, 18, 46, 72, 92)
	for alley in T.ALLEYS:
		alleyway(int(alley.x), int(alley.y))
	for i in 3:
		building(i, int(T.BUILDINGS[i].x), int(T.BUILDINGS[i].y))
	street()
	img.save_png("res://art/street.png")
	var frames: Array[Image] = []
	for kind in ["curtain", "blind", "plain", "lit", "broken"]:
		frames.append(window(kind))
	save_strip(frames, "res://art/windows.png")
	quit()


func sky() -> void:
	for y in H:
		# Brightest low down, behind the rooftops
		var level := clampf(y / 150.0, 0.0, 1.0) * (SKY.size() - 1)
		for x in W:
			var glow := maxf(0.0, 1.0 - Vector2((x - 442) / 1.6, y - 88).length() / 130.0) * 1.8
			var v := minf(level + glow, SKY.size() - 1.001)
			var i := int(v)
			put(x, y, SKY[i + 1] if (v - i) * 16.0 > DITHER[y % 4 * 4 + x % 4] else SKY[i])
	disc(442, 84, 21, Color("f7cb83"))
	disc(442, 84, 18, Color("fbdc9e"))
	# Long flat clouds and smoke
	for i in 16:
		var at := Vector2(rng.randi_range(-30, 620), rng.randi_range(8, 88))
		for k in rng.randi_range(2, 4):
			box(at + Vector2(rng.randi_range(-10, 24), k * 2), Vector2(rng.randi_range(24, 90), rng.randi_range(1, 2)), SKY[clampi(int(at.y / 25.0) - 1, 0, 6)])
	for column in [[88, 0.55], [566, -0.35]]:
		for y in range(0, 92):
			var spread := (92 - y) * 0.16 + 2.0
			var x: float = column[0] + (92 - y) * column[1] + 3.0 * sin(y * 0.19)
			for dx in range(int(-spread), int(spread) + 1):
				if DITHER[posmod(y, 4) * 4 + posmod(int(x) + dx, 4)] > 5 + absf(dx) / spread * 7.0:
					put(int(x) + dx, y, Color("6b3f3a"))


func disc(cx: int, cy: int, r: int, color: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r and (y < 4 or (y + cy) % 4 != 0):   # haze bands cut the lower half
				put(cx + x, cy + y, color)


func skyline(color: Color, min_w: int, max_w: int, high: int, low: int) -> void:
	box(Vector2(0, low), Vector2(W, 200 - low), color)   # no gaps between buildings low down
	var x := -6
	while x < W:
		var w := rng.randi_range(min_w, max_w)
		var top := rng.randi_range(high, low)
		box(Vector2(x, top), Vector2(w, 200 - top), color)
		if rng.randf() < 0.35:
			box(Vector2(x + w / 2, top - rng.randi_range(5, 12)), Vector2(1, 12), color)
		elif rng.randf() < 0.3:
			box(Vector2(x + 3, top - 4), Vector2(w / 2, 4), color)
		for i in 5:      # a few holes and distant lights
			if rng.randf() < 0.4:
				box(Vector2(x + rng.randi_range(2, w - 3), top + rng.randi_range(4, 30)), Vector2(1, 2), color.lightened(0.18))
		x += w + rng.randi_range(-3, 5)


func alleyway(left: int, right: int) -> void:
	var w := right - left
	box(Vector2(left, 144), Vector2(w, GROUND - 144), DARK[0])
	# Walls close in on a dark far end
	for d in 4:
		var inset := 6 + d * 7
		box(Vector2(left + inset, 144 + 8 + d * 9), Vector2(w - inset * 2, GROUND - 152 - d * 9 - d * 4), DARK[0].lerp(DARK[2], (d + 1) / 4.0))
	for y in range(150, GROUND - 6, 6):      # brick courses fading inwards
		for side in [0, 1]:
			for k in 3:
				var x: int = left + 1 + rng.randi_range(0, 12) if side == 0 else right - 5 - rng.randi_range(0, 12)
				box(Vector2(x, y), Vector2(4, 1), DARK[0].lightened(0.06))
	# Pipe, bin bags and a leaning crate at the edges, clear of the hiding spot
	box(Vector2(left + 5, 150), Vector2(3, GROUND - 156), DARK[1])
	box(Vector2(left + 5, 150), Vector2(1, GROUND - 156), Color("4a383d"))
	for i in 3:
		limb(Vector2(right - 9 + i * 3, GROUND - 5 - (i % 2) * 5), Vector2(right - 7 + i * 3, GROUND - 5 - (i % 2) * 5), 5, 5, [Color("40323b"), DARK[1], DARK[2]])
	# Washing line across the gap
	for x in range(left, right):
		put(x, 170 + int(7.0 * sin(PI * float(x - left) / w)), DARK[2])
	for i in 4:
		var x := left + 14 + i * 18
		var y := 171 + int(7.0 * sin(PI * float(x - left) / w))
		box(Vector2(x, y), Vector2(9, rng.randi_range(9, 15)), [Color("6b5550"), Color("54474f"), Color("79655a"), Color("4f4048")][i])
	# Roofline of the wall at the back
	box(Vector2(left, 142), Vector2(w, 3), Color("4a383d"))


func building(i: int, left: int, right: int) -> void:
	var pal: Array = WALLS[i]
	var w := right - left
	box(Vector2(left, ROOF), Vector2(w, 240), pal[1])
	bricks(left, ROOF + 10, w, 146, pal)
	# Dusk light down one edge, shade down the other
	box(Vector2(left, ROOF), Vector2(2, 240), pal[0])
	box(Vector2(right - 4, ROOF), Vector2(4, 240), pal[2])
	# Cornice with brackets
	box(Vector2(left - 2, ROOF - 3), Vector2(w + 4, 3), Color("e09a5a"))
	box(Vector2(left - 2, ROOF), Vector2(w + 4, 5), pal[3])
	box(Vector2(left, ROOF + 5), Vector2(w, 2), pal[2])
	for x in range(left + 4, right - 4, 10):
		box(Vector2(x, ROOF + 5), Vector2(4, 5), pal[3])
	# Ledge under each row of windows
	for y in [ROOF + 80, ROOF + 160]:
		box(Vector2(left, y), Vector2(w, 3), pal[3])
		box(Vector2(left, y + 3), Vector2(w, 2), pal[2])
	rooftop(i, left, right)
	if i != 1:
		fire_escape(left + 88 if i == 0 else left + 38)
	shopfront(i, left, right, pal)
	for k in 7:      # damp and soot streaks
		var x := left + rng.randi_range(6, w - 8)
		var y: int = [ROOF + 10, ROOF + 85][k % 2]
		for d in rng.randi_range(12, 40):
			if (d + x) % 3:
				put(x, y + d, pal[2])


func bricks(left: int, top: int, w: int, h: int, pal: Array) -> void:
	for row in h / 4:
		for k in w / 14:
			var x := left + 3 + rng.randi_range(0, w - 10)
			x -= (x + row % 2 * 4) % 8
			box(Vector2(maxi(x, left), top + row * 4), Vector2(6, 2), pal[0] if rng.randf() < 0.35 else pal[2].lerp(pal[1], 0.45))


func rooftop(i: int, left: int, right: int) -> void:
	var ink := Color("4a2f33")
	var lit := Color("a8654a")
	match i:
		0:      # water tank on legs
			for x in [28, 50]:
				box(Vector2(left + x, ROOF - 17), Vector2(2, 14), ink)
			line(Vector2(left + 28, ROOF - 5), Vector2(left + 50, ROOF - 16), ink)
			box(Vector2(left + 25, ROOF - 37), Vector2(30, 21), ink)
			box(Vector2(left + 25, ROOF - 37), Vector2(3, 21), lit)
			poly([Vector2(left + 23, ROOF - 37), Vector2(left + 57, ROOF - 37), Vector2(left + 40, ROOF - 47)], ink)
			box(Vector2(left + 110, ROOF - 15), Vector2(12, 12), ink)
		1:      # chimneys and a hatch
			for x in [16, 122]:
				box(Vector2(left + x, ROOF - 20), Vector2(13, 17), ink)
				box(Vector2(left + x, ROOF - 20), Vector2(2, 17), lit)
				box(Vector2(left + x - 1, ROOF - 23), Vector2(15, 3), ink)
			box(Vector2(left + 62, ROOF - 14), Vector2(26, 11), ink)
		2:      # aerials
			for x in [30, 44, 112]:
				box(Vector2(left + x, ROOF - 30 + x % 9), Vector2(1, 28), ink)
				for k in 3:
					box(Vector2(left + x - 5 + k, ROOF - 27 + x % 9 + k * 4), Vector2(11 - k * 2, 1), ink)
			box(Vector2(left + 70, ROOF - 12), Vector2(20, 9), ink)
			box(Vector2(left + 70, ROOF - 12), Vector2(2, 9), lit)


## Thin ironwork between two columns of windows.
func fire_escape(x: int) -> void:
	var iron := Color("33262d")
	for y in [ROOF + 74, ROOF + 154]:
		box(Vector2(x, y), Vector2(24, 2), iron)
		box(Vector2(x, y - 13), Vector2(24, 1), iron)
		for k in 7:
			box(Vector2(x + k * 4, y - 13), Vector2(1, 13), iron)
	for k in 78:
		var step := Vector2(x + 3 + k * 0.22, ROOF + 76 + k)
		box(step, Vector2(1, 1), iron)
		box(step + Vector2(6, 0), Vector2(1, 1), iron)
		if k % 5 == 0:
			box(step, Vector2(7, 1), iron)


func shopfront(i: int, left: int, right: int, pal: Array) -> void:
	var w := right - left
	var top := ROOF + 165
	var y0 := GROUND - 50
	box(Vector2(left, top), Vector2(w, GROUND - top), pal[2])
	for x in range(left, right, 25):
		box(Vector2(x, top), Vector2(2, GROUND - top), pal[2].darkened(0.15))
	# Sign board
	var name: String = ["BOOKS", "PHARMACY", "HOTEL"][i]
	box(Vector2(left + 14, top + 3), Vector2(w - 28, 13), Color("2d2129"))
	box(Vector2(left + 14, top + 3), Vector2(w - 28, 1), pal[3])
	letters(name, Vector2(left + w / 2 - Text.width(name, 1) / 2, top + 6), Color("b3957a"))
	# Two shop windows and a door between
	for x in [left + 14, right - 60]:
		box(Vector2(x - 1, y0 - 1), Vector2(48, 38), pal[3])
		box(Vector2(x, y0), Vector2(46, 35), Color("2a2029"))
		for k in 9:      # faint reflections of the sky
			box(Vector2(x + 6 + k, y0 + 24 - k * 2), Vector2(9, 1), Color("4b3538"))
		box(Vector2(x + 22, y0), Vector2(1, 35), pal[2])
		for k in 6:      # shapes on the display shelf
			box(Vector2(x + 3 + k * 7, y0 + 35 - rng.randi_range(4, 9)), Vector2(5, 9), Color("3b2d35"))
		box(Vector2(x - 1, y0 + 35), Vector2(48, 2), pal[3])
	var door := left + w / 2 - 10
	box(Vector2(door - 2, y0 - 2), Vector2(24, GROUND - y0 + 2), pal[3])
	box(Vector2(door, y0), Vector2(20, GROUND - y0), Color("36272c"))
	box(Vector2(door + 3, y0 + 4), Vector2(14, 20), Color("241a21"))
	box(Vector2(door + 16, y0 + 28), Vector2(1, 3), Color("b3957a"))


func letters(text: String, at: Vector2, color: Color) -> void:
	for n in text.length():
		var rows: Array = Text.GLYPHS[text[n]]
		for y in 7:
			for x in 5:
				if rows[y] & (16 >> x):
					put(int(at.x) + n * 6 + x, int(at.y) + y, color)


func street() -> void:
	# Pavement slabs, kerb, a strip of road
	box(Vector2(0, GROUND), Vector2(W, 18), Color("715a54"))
	box(Vector2(0, GROUND), Vector2(W, 1), Color("96776a"))
	for x in range(0, W, 32):
		line(Vector2(x, GROUND + 1), Vector2(x - 7, GROUND + 14), Color("5f4a47"))
	box(Vector2(0, GROUND + 7), Vector2(W, 1), Color("67514c"))
	for i in 150:
		box(Vector2(rng.randi_range(0, W), GROUND + rng.randi_range(2, 13)), Vector2(rng.randi_range(1, 3), 1), Color("665049") if i % 2 else Color("7e665e"))
	box(Vector2(0, GROUND + 14), Vector2(W, 1), Color("8d7164"))
	box(Vector2(0, GROUND + 15), Vector2(W, 4), Color("4b3a3c"))
	box(Vector2(0, GROUND + 19), Vector2(W, 7), Color("2c2127"))
	for i in 60:
		box(Vector2(rng.randi_range(0, W), GROUND + rng.randi_range(19, 25)), Vector2(2, 1), Color("382b31"))
	for x in [118, 520]:
		box(Vector2(x, GROUND + 15), Vector2(16, 3), Color("1c141b"))   # drains


## 28 x 44, the glass in the middle 24 x 38.
func window(kind: String) -> Image:
	begin(Vector2i(32, 48), Vector2(4, 4))
	var trim := Color("86695c")
	box(Vector2(-2, -3), Vector2(28, 3), trim)
	box(Vector2(-1, 0), Vector2(26, 39), Color("453238"))
	box(Vector2(-3, 38), Vector2(30, 3), trim)
	box(Vector2(-3, 41), Vector2(30, 1), Color("3a2a2f"))
	var lit := kind == "lit"
	box(Vector2(0, 0), Vector2(24, 38), Color("ffdf8c") if lit else Color("271d26"))
	if lit:
		box(Vector2(0, 0), Vector2(24, 5), Color("fff0b8"))
		# Someone backing away from the glass
		limb(Vector2(13, 14), Vector2(13, 15), 4, 4, [Color("6b4632"), Color("6b4632"), Color("6b4632")])
		limb(Vector2(13, 23), Vector2(13, 37), 5, 6, [Color("6b4632"), Color("6b4632"), Color("6b4632")])
		limb(Vector2(9, 22), Vector2(4, 13), 1.7, 1.5, [Color("6b4632"), Color("6b4632"), Color("6b4632")])
		limb(Vector2(17, 22), Vector2(21, 13), 1.7, 1.5, [Color("6b4632"), Color("6b4632"), Color("6b4632")])
	elif kind != "broken":
		for k in 8:
			box(Vector2(3 + k, 16 - k * 2), Vector2(5, 1), Color("43303a"))
	match kind:
		"curtain":
			for k in 4:
				box(Vector2(k * 2, 0), Vector2(1, 34 - k * 5), Color("5a4650"))
				box(Vector2(23 - k * 2, 0), Vector2(1, 34 - k * 5), Color("5a4650"))
		"blind":
			for y in range(0, 17, 2):
				box(Vector2(0, y), Vector2(24, 1), Color("5b4a47"))
		"broken":
			box(Vector2(0, 0), Vector2(24, 38), Color("150f15"))
			for shard in [[0, 0, 8, 0, 0, 13], [24, 0, 24, 17, 15, 0], [0, 38, 0, 27, 9, 38], [24, 38, 24, 25, 13, 38]]:
				poly([Vector2(shard[0], shard[1]), Vector2(shard[2], shard[3]), Vector2(shard[4], shard[5])], Color("7d6d74"))
			for k in 3:   # a curtain dragged out over the sill
				box(Vector2(8 + k * 2, 30), Vector2(2, 13 - k * 2), Color("75606a") if k % 2 else Color("5a4650"))
	if kind != "broken":
		box(Vector2(0, 18), Vector2(24, 2), Color("6a5049"))
		box(Vector2(11, 0), Vector2(2, 38), Color("6a5049"))
	return img
