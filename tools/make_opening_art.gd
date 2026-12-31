extends "res://tools/make_street_art.gd"
## Draws the sunny neighbourhood the game pretends to be set in.
## Run: godot --headless --path . -s tools/make_opening_art.gd

const LONG := 1280
const DUSK := preload("res://scripts/tuning.gd").DUSK_TINT   # what sunset multiplies this picture by
const LEAF := [Color("a9b76a"), Color("84985a"), Color("64794c"), Color("4c6143")]
const BLUES := [Color("6fa9cf"), Color("85b9d8"), Color("9dc9de"), Color("b6d8e2"), Color("d0e5e2"), Color("e8eedd")]
const WHITE := [Color("fff8e6"), Color("e9dfca"), Color("c3b8a6")]
const TRUNK := [Color("a07c5c"), Color("7f5f49"), Color("5f463a")]


func _initialize() -> void:
	rng.seed = 8
	skies()
	hills()
	begin(Vector2i(LONG, H), Vector2.ZERO)
	# The town end is drawn in its evening colours, then lifted into daylight
	for x in [0, W]:
		origin = Vector2(x, 0)
		street()
	origin = Vector2.ZERO
	var blocks := [[0, 780, "BAKERY"], [1, 966, "BARBER"], [2, 1124, "TOYS"]]
	for b in blocks:
		building(b[0], b[1], b[1] + 150)
		box(Vector2(b[1] + 14, ROOF + 168), Vector2(122, 13), Color("2d2129"))
		letters(b[2], Vector2(b[1] + 75 - Text.width(b[2], 1) / 2, ROOF + 171), Color("c9ac8c"))
	var town := img
	var kinds := ["curtain", "plain", "blind"]
	for b in blocks.size():
		for k in 3:
			var pane := window(kinds[(b + k) % 3])
			town.blend_rect(pane, Rect2i(0, 0, 32, 48), Vector2i(blocks[b][1] + 25 + k * 50 - 16, 189))
	img = town
	origin = Vector2.ZERO
	for y in range(180, H):
		for x in LONG:
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Color(minf(1, c.r / DUSK.r), minf(1, c.g / DUSK.g), minf(1, c.b / DUSK.b)))
	park()
	cottage(352, 112, [Color("f3dcae"), Color("dfc290"), Color("b89a70")], Color("8d6a5a"))
	cottage(520, 104, [Color("c9dbe0"), Color("a9c1ca"), Color("829aa6")], Color("6b6a7c"))
	kiosk(668)
	hedge(464, 520)
	hedge(626, 664)
	tree(493, 286, 20)
	tree(948, 288, 17)
	for x in T.OPENING_LAMPS:
		lamp(int(x) + LONG)
	img.get_region(Rect2i(0, 180, LONG, 180)).save_png("res://art/day_street.png")
	quit()


func skies() -> void:
	for pair in [["day", BLUES], ["dusk", SKY]]:
		begin(Vector2i(320, 180), Vector2.ZERO)
		var colors: Array = pair[1]
		for y in 180:
			var v := minf(y / 150.0 * (colors.size() - 1), colors.size() - 1.001)
			for x in 320:
				var i := int(v)
				put(x, y, colors[i + 1] if (v - i) * 16.0 > DITHER[y % 4 * 4 + x % 4] else colors[i])
		img.save_png("res://art/sky_%s.png" % pair[0])
	# A few puffy clouds, drawn separately so they can drift
	begin(Vector2i(420, 60), Vector2.ZERO)
	for c in [[40, 34, 1.0], [190, 22, 0.7], [320, 38, 1.2]]:
		for part in [[-20, 2, 7], [-8, -3, 11], [8, -1, 9], [20, 3, 6]]:
			blob(c[0] + part[0] * c[2], c[1] + part[1] * c[2], part[2] * c[2], [WHITE[0], WHITE[0], Color("dfe6e4")])
		box(Vector2(c[0] - 30 * c[2], c[1] + 8 * c[2]), Vector2(60 * c[2], 12), Color(0, 0, 0, 0))
	img.save_png("res://art/clouds.png")


func hills() -> void:
	begin(Vector2i(860, 180), Vector2.ZERO)
	for x in 860:
		var a := 96 + int(14 * sin(x * 0.011) + 6 * sin(x * 0.031))
		box(Vector2(x, a), Vector2(1, 180 - a), Color("a9c3bb"))
		var b := 118 + int(9 * sin(x * 0.017 + 2.0) + 4 * sin(x * 0.05))
		box(Vector2(x, b), Vector2(1, 180 - b), Color("93ae96"))
	# Rooftops gathering towards the city
	var x := 300
	while x < 860:
		var tall := int(lerpf(6, 44, (x - 300) / 560.0)) + rng.randi_range(0, 10)
		var w := rng.randi_range(12, 26)
		box(Vector2(x, 122 - tall), Vector2(w, 60 + tall), Color("8fa3a4") if x % 2 else Color("9aadab"))
		x += w + rng.randi_range(0, 10)
	img.save_png("res://art/day_hills.png")


func blob(cx: float, cy: float, r: float, pal: Array) -> void:
	for y in range(int(-r) - 1, int(r) + 2):
		for x in range(int(-r) - 1, int(r) + 2):
			var d := Vector2(x, y)
			if d.length() <= r:
				var lit := d.dot(Vector2(-0.5, -0.85)) / r
				put(int(cx) + x, int(cy) + y, pal[0] if lit > 0.35 else (pal[1] if lit > -0.4 else pal[2]))


func tree(x: int, y: int, r: int) -> void:
	box(Vector2(x - 3, y), Vector2(6, GROUND - y), TRUNK[1])
	box(Vector2(x - 3, y), Vector2(2, GROUND - y), TRUNK[0])
	box(Vector2(x + 2, y), Vector2(1, GROUND - y), TRUNK[2])
	for p in [[0, -6, 1.0], [-0.8, 4, 0.7], [0.8, 4, 0.7], [-0.4, -16, 0.7], [0.45, -14, 0.65]]:
		blob(x + p[0] * r, y + p[1], r * p[2], [LEAF[1], LEAF[2], LEAF[3]])
	for i in 46:      # sunlit leaves
		var a := rng.randf_range(-PI, 0.2)
		var d := rng.randf_range(0.2, 1.0) * r
		box(Vector2(x + cos(a) * d * 1.1, y - 6 + sin(a) * d), Vector2(rng.randi_range(2, 4), 1), LEAF[rng.randi_range(0, 1)])


func hedge(left: int, right: int) -> void:
	for x in range(left, right):
		var top := 312 + int(1.5 * sin(x * 0.7)) + (x % 5) / 3
		box(Vector2(x, top), Vector2(1, GROUND - top), LEAF[2])
		box(Vector2(x, top), Vector2(1, 3), LEAF[1] if x % 3 else LEAF[0])
		if x % 4 == 0:
			box(Vector2(x, top + rng.randi_range(5, 16)), Vector2(3, 1), LEAF[3])


func park() -> void:
	for x in 350:
		var top := 312 + int(4 * sin(x * 0.02))
		box(Vector2(x, top), Vector2(1, GROUND - top), LEAF[1])
		box(Vector2(x, top), Vector2(1, 2), LEAF[0])
		if x % 7 == 0:
			box(Vector2(x, top + rng.randi_range(4, 16)), Vector2(2, 1), LEAF[2])
	tree(58, 280, 25)
	tree(300, 284, 21)
	# Bench
	for y in [309, 313]:
		box(Vector2(212, y), Vector2(36, 3), TRUNK[0])
	box(Vector2(210, 319), Vector2(40, 3), TRUNK[0])
	for x in [214, 243]:
		box(Vector2(x, 307), Vector2(2, 27), TRUNK[2])
	for i in 26:
		var x := rng.randi_range(4, 344)
		box(Vector2(x, rng.randi_range(320, 331)), Vector2(2, 2), [WHITE[0], Color("f2cf6b"), Color("c5b3dc")][i % 3])
	# Picket fence with a gap by the bench
	for x in range(84, 196, 7):
		picket(x)
	for x in range(262, 346, 7):
		picket(x)
	for run in [[82, 114], [260, 88]]:
		for y in [320, 328]:
			box(Vector2(run[0], y), Vector2(run[1], 2), WHITE[1])


func picket(x: int) -> void:
	box(Vector2(x, 316), Vector2(4, 18), WHITE[0])
	box(Vector2(x + 1, 314), Vector2(2, 2), WHITE[0])
	box(Vector2(x + 3, 316), Vector2(1, 18), WHITE[2])


func cottage(left: int, w: int, wall: Array, roof: Color) -> void:
	var top := 262
	box(Vector2(left, top), Vector2(w, GROUND - top), wall[0])
	for y in range(top + 6, GROUND, 6):
		box(Vector2(left, y), Vector2(w, 1), wall[1])
	box(Vector2(left + w - 4, top), Vector2(4, GROUND - top), wall[1])
	box(Vector2(left + w - 26, top - 44), Vector2(10, 24), Color("a98270"))
	for y in 36:      # pitched roof
		var inset := int((35 - y) * 0.8)
		box(Vector2(left - 6 + inset, top - 36 + y), Vector2(w + 12 - inset * 2, 1), roof.lightened(0.12) if y % 5 else roof.darkened(0.12))
	box(Vector2(left - 6, top), Vector2(w + 12, 2), WHITE[1])
	box(Vector2(left, top + 2), Vector2(w, 3), wall[2])
	for x in [left + 12, left + w - 34]:
		box(Vector2(x - 2, top + 14), Vector2(26, 28), WHITE[0])
		box(Vector2(x, top + 16), Vector2(22, 24), Color("7fa3b5"))
		for k in 6:
			box(Vector2(x + 4 + k, top + 32 - k * 2), Vector2(6, 1), Color("b9d3da"))
		box(Vector2(x + 10, top + 16), Vector2(2, 24), WHITE[0])
		box(Vector2(x, top + 27), Vector2(22, 2), WHITE[0])
		box(Vector2(x - 3, top + 42), Vector2(28, 5), TRUNK[1])
		for k in 8:
			box(Vector2(x - 2 + k * 3 + k % 2, top + 39 + k % 2), Vector2(2, 3), [Color("f2cf6b"), WHITE[0], Color("c5b3dc"), LEAF[1]][k % 4])
	var door := left + w / 2 - 9
	box(Vector2(door - 2, top + 20), Vector2(22, GROUND - top - 20), WHITE[0])
	box(Vector2(door, top + 22), Vector2(18, GROUND - top - 22), roof)
	box(Vector2(door + 14, top + 48), Vector2(2, 2), Color("f2cf6b"))


## A little ice cream stand with a striped awning.
func kiosk(left: int) -> void:
	var w := 92
	var top := 268
	box(Vector2(left, top), Vector2(w, GROUND - top), Color("f6e6d3"))
	box(Vector2(left, top + 44), Vector2(w, GROUND - top - 44), Color("9cc3c4"))
	box(Vector2(left + 8, top + 14), Vector2(w - 16, 28), Color("6d6670"))
	box(Vector2(left + 5, top + 42), Vector2(w - 10, 4), WHITE[0])
	box(Vector2(left - 3, top - 15), Vector2(w + 6, 13), WHITE[0])
	letters("ICE CREAM", Vector2(left + w / 2 - Text.width("ICE CREAM", 1) / 2, top - 12), Color("6b6a7c"))
	for i in 12:
		box(Vector2(left - 4 + i * 100 / 12, top - 1), Vector2(9, 11 + i % 2), Color("9cc3c4") if i % 2 else WHITE[0])
	for i in 3:
		box(Vector2(left + 20 + i * 22, top + 32), Vector2(4, 10), Color("d9a867"))
		blob(left + 22 + i * 22, top + 29, 4, [WHITE[0], [Color("f1d7c4"), Color("cfe0c8"), Color("e8c982")][i], WHITE[2]])


func lamp(x: int) -> void:
	box(Vector2(x - 1, 252), Vector2(3, GROUND - 252), Color("5d6068"))
	box(Vector2(x - 1, 252), Vector2(1, GROUND - 252), Color("83868c"))
	box(Vector2(x - 3, GROUND - 6), Vector2(7, 6), Color("5d6068"))
	box(Vector2(x - 4, 240), Vector2(9, 11), Color("e6e2cf"))
	box(Vector2(x - 5, 238), Vector2(11, 2), Color("5d6068"))
	box(Vector2(x - 4, 251), Vector2(9, 1), Color("5d6068"))
