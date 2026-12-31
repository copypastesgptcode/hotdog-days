extends SceneTree
## Draws the vendor, the residents and the hotdog cart.
## Run: godot --headless --path . -s tools/make_player_art.gd

const FRAME := Vector2i(60, 60)
const FOOT := Vector2(26, 57)      # where the person stands inside a frame
const CART := Vector2i(92, 78)
const CART_FOOT := Vector2(46, 76)

const OUTLINE := Color("1b131d")
const RIM := Color("ffb469")
const BOOT := [Color("6e4a35"), Color("4c3228"), Color("35231f")]
const SKIN := [Color("f0c49a"), Color("d9a27a"), Color("a9745a")]
const TAN := [Color("c98f66"), Color("a66f4c"), Color("7a4e38")]
const MUSTARD := [Color("e8b84e"), Color("c8922f"), Color("946420")]
const CREAM := [Color("fbf1d9"), Color("e3d3b0"), Color("b3a083")]
const BLUE := [Color("7088a8"), Color("506788"), Color("384a68")]
const BROWN := [Color("5b4a4c"), Color("44363c"), Color("30262e")]
const LILAC := [Color("b7a9cf"), Color("9385b0"), Color("6b5f88")]
const SLATE := [Color("6d7a8c"), Color("505c70"), Color("384254")]
const HAIR := Color("3a2522")

# robe: the top hangs down like a coat. bare: skin shows below the elbow.
const VENDOR := {top = BLUE, legs = BROWN, shoes = BOOT, skin = SKIN, hair = HAIR, girth = 6.2, bare = true, robe = false, vendor = true}
const RESIDENTS := [
	{top = LILAC, legs = LILAC, shoes = SKIN, skin = SKIN, hair = Color("2a1c22"), girth = 4.8, bare = false, robe = false, vendor = false},
	{top = MUSTARD, legs = SKIN, shoes = CREAM, skin = SKIN, hair = Color("a9a09a"), girth = 5.4, bare = false, robe = true, vendor = false},
	{top = CREAM, legs = SLATE, shoes = TAN, skin = TAN, hair = Color("1d1519"), girth = 5.0, bare = true, robe = false, vendor = false},
]

var img: Image
var origin: Vector2
var look: Dictionary = VENDOR


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art")
	var frames: Array[Image] = []
	for i in 8:
		frames.append(person(run_pose(i / 8.0, true)))
	for i in 4:
		frames.append(person(idle_pose(i)))
	frames.append(person(brake_pose()))
	for i in 8:
		frames.append(person(run_pose(i / 8.0, false)))
	save_strip(frames, "res://art/player.png")
	for n in RESIDENTS.size():
		look = RESIDENTS[n]
		var strip: Array[Image] = []
		for i in 4:
			strip.append(person(flail_pose(i)))
		for i in 8:
			strip.append(person(run_pose(i / 8.0, false)))
		save_strip(strip, "res://art/resident_%d.png" % n)
	save_strip([cart()], "res://art/cart.png")
	var wheels: Array[Image] = []
	for i in 4:
		wheels.append(wheel(i))
	save_strip(wheels, "res://art/wheel.png")
	quit()


# --- Poses. x is forward, y is up-negative, both measured from the feet. ---

func run_pose(phase: float, pushing: bool) -> Dictionary:
	var a := phase * TAU
	var hip := Vector2(-3, -21.5 + 1.3 * cos(a * 2.0))
	var shoulder := hip + (Vector2(9, -13.5) if pushing else Vector2(4, -15))
	var pose := {
		hip = hip, shoulder = shoulder,
		head = shoulder + (Vector2(3.5, -6) if pushing else Vector2(2, -6.5)),
		near_foot = run_foot(a, hip.x), far_foot = run_foot(a + PI, hip.x),
		near_tilt = run_tilt(a), far_tilt = run_tilt(a + PI),
		flap = 3.0 + 1.6 * sin(a * 2.0), wave = a * 2.0,
	}
	if pushing:
		pose.near_hand = Vector2(17, -27)
		pose.far_hand = Vector2(17, -28)
	else:
		pose.near_hand = shoulder + Vector2(1.0 - 9.0 * cos(a), 11.0 - 3.0 * absf(cos(a)))
		pose.far_hand = shoulder + Vector2(1.0 + 9.0 * cos(a), 11.0 - 3.0 * absf(cos(a)))
	return pose


func run_foot(a: float, hip_x: float) -> Vector2:
	return Vector2(hip_x + 12.0 * cos(a), -3.0 - 8.0 * maxf(0.0, -sin(a)))


func run_tilt(a: float) -> float:
	return 0.9 * maxf(0.0, -sin(a)) * (1.0 if cos(a) < 0.3 else 0.2)


func idle_pose(i: int) -> Dictionary:
	var breath: float = [0.0, 0.5, 1.0, 0.5][i]
	var shoulder := Vector2(3, -38.0 + breath)
	return {
		hip = Vector2(-1, -22.5), shoulder = shoulder, head = shoulder + Vector2(1, -6),
		near_foot = Vector2(3, -3), far_foot = Vector2(-5, -3), near_tilt = 0.0, far_tilt = 0.0,
		near_hand = Vector2(17, -27), far_hand = Vector2(17, -28),
		flap = 0.5, wave = i * PI / 2.0,
	}


func brake_pose() -> Dictionary:
	return {
		hip = Vector2(-4, -19), shoulder = Vector2(0, -34), head = Vector2(1, -40),
		near_foot = Vector2(8, -3), far_foot = Vector2(1, -3), near_tilt = -0.35, far_tilt = -0.2,
		near_hand = Vector2(17, -27), far_hand = Vector2(17, -28),
		flap = -1.5, wave = 1.0,
	}


func flail_pose(i: int) -> Dictionary:
	var a := i * PI / 2.0
	var hip := Vector2(0, -23)
	var shoulder := Vector2(1, -37)
	return {
		hip = hip, shoulder = shoulder, head = shoulder + Vector2(1.5, -6),
		near_hand = shoulder + Vector2(-9.0 + 5.0 * cos(a), -9.0 + 5.0 * sin(a)),
		far_hand = shoulder + Vector2(11.0 - 3.0 * cos(a), -7.0 - 5.0 * sin(a)),
		near_foot = hip + Vector2(6.0 + 5.0 * sin(a), 15), far_foot = hip + Vector2(-7.0 - 4.0 * sin(a), 14),
		near_tilt = 0.5, far_tilt = 0.7, flap = 2.0 + 2.0 * sin(a), wave = a,
	}


func person(p: Dictionary) -> Image:
	begin(FRAME, FOOT)
	var hip: Vector2 = p.hip
	var sh: Vector2 = p.shoulder
	var head: Vector2 = p.head
	var top: Array = look.top
	var girth: float = look.girth
	arm(sh + Vector2(1, 1), p.far_hand, true)
	leg(hip + Vector2(1, 0), p.far_foot, p.far_tilt, true)
	leg(hip, p.near_foot, p.near_tilt, false)
	if look.robe:
		var hem := hip + Vector2(0, 9)
		poly([hip + Vector2(-5, -3), hip + Vector2(5, -3), hem + Vector2(5, -1), hem + Vector2(-5.0 - p.flap, 0)], top[1])
		poly([hip + Vector2(2, -3), hip + Vector2(5, -3), hem + Vector2(5, -1), hem + Vector2(1, 0)], top[2])
	limb(sh + Vector2(0, 2.0), hip + Vector2(0, -2), girth, girth, top)
	if look.robe:
		line(hip + Vector2(-5, -3), hip + Vector2(5, -3), CREAM[1])
	if look.vendor:
		# Apron over the belly, hanging to the knee, tied behind
		var w := girth
		poly([sh + Vector2(1, 0), sh + Vector2(w - 1.0, 1), hip + Vector2(w + 0.5, -4), hip + Vector2(w + 0.5, 1), hip + Vector2(w + 1.0 - p.flap * 0.3, 10), hip + Vector2(-0.5, 9), hip + Vector2(-1, -4)], CREAM[1])
		poly([sh + Vector2(1, 0), sh + Vector2(3, 0), hip + Vector2(1.5, -4), hip + Vector2(1.5, 9), hip + Vector2(-0.5, 9), hip + Vector2(-1, -4)], CREAM[0])
		line(hip + Vector2(-w, -4), hip + Vector2(w - 1.0, -4), CREAM[2])
		line(hip + Vector2(-w - 1.0, -3), hip + Vector2(-w - 2.0 - p.flap * 0.6, 1), CREAM[1])
		box(hip + Vector2(1, 1), Vector2(4, 1), CREAM[2])
	# Head
	limb(head + Vector2(0, 2), sh, 2.4, 2.4, look.skin)
	limb(head, head + Vector2(0.5, 0.8), 4.4, 4.2, look.skin)
	box(head + Vector2(4, 0), Vector2(2, 2), look.skin[1])
	box(head + Vector2(2, -1), Vector2(1, 2), OUTLINE)
	box(head + Vector2(-5, -2), Vector2(3, 5), look.hair)
	if look.vendor:
		box(head + Vector2(1, 2), Vector2(5, 2), look.hair)
		box(head + Vector2(0, 3), Vector2(1, 1), look.hair)
		# Paper hat: tall at the back, brown band
		poly([head + Vector2(-5.5, -2.5), head + Vector2(5.5, -2.5), head + Vector2(4.5, -7), head + Vector2(-4, -8.5)], CREAM[0])
		poly([head + Vector2(1.5, -2.5), head + Vector2(5.5, -2.5), head + Vector2(4.5, -7), head + Vector2(2, -7.2)], CREAM[1])
		line(head + Vector2(-5, -4), head + Vector2(5, -4), Color("8b5a3a"))
		box(sh + Vector2(2, -2), Vector2(4, 2), Color("693f2c"))
	else:
		limb(head + Vector2(-1.5, -2.6), head + Vector2(1.6, -3.0), 3.4, 2.4, [look.hair.lightened(0.15), look.hair, look.hair.darkened(0.2)])
	arm(sh, p.near_hand, false)
	return finish()


func leg(hip: Vector2, ankle: Vector2, tilt: float, far: bool) -> void:
	var cloth: Array = darker(look.legs) if far else look.legs
	var shoe: Array = darker(look.shoes) if far else look.shoes
	var knee := joint(hip, ankle, 10.8, 10.8, 1.0)
	limb(hip, knee, 3.4, 2.7, cloth)
	limb(knee, ankle, 2.6, 2.0, cloth)
	limb(ankle + Vector2(0, -1.0), ankle + Vector2(4.6, 1.2).rotated(tilt), 2.1, 1.7, shoe)


func arm(sh: Vector2, hand: Vector2, far: bool) -> void:
	var cloth: Array = darker(look.top) if far else look.top
	var skin: Array = darker(look.skin) if far else look.skin
	var elbow := joint(sh, hand, 9.0, 9.0, -1.0)
	limb(sh, elbow, 2.8, 2.5, cloth)
	limb(elbow, hand, 2.1, 1.7, skin if look.bare else cloth)
	limb(hand, hand + Vector2(0.6, 0), 1.7, 1.6, skin)


# --- Cart ---

func cart() -> Image:
	begin(CART, CART_FOOT)
	var metal := [Color("d8c7a4"), Color("b39f80"), Color("7f6c5b")]
	var wood := [Color("8c5f41"), Color("6a4532"), Color("472e27")]
	var cream := [Color("f6e9cb"), Color("dcc8a0")]
	var brown := [Color("8b5a3a"), Color("693f2c")]
	# Handles at both ends, posts
	for side in [-1, 1]:
		line(Vector2(27 * side, -27), Vector2(32 * side, -27), wood[0])
		line(Vector2(27 * side, -26), Vector2(32 * side, -26), wood[2])
	for x in [-25, 22]:
		box(Vector2(x, -62), Vector2(3, 27), wood[1])
		box(Vector2(x, -62), Vector2(1, 27), wood[0])
	# Things on the counter: mustard, a tray of buns, a steamer
	box(Vector2(-18, -42), Vector2(4, 7), MUSTARD[0])
	box(Vector2(-15, -42), Vector2(1, 7), MUSTARD[1])
	box(Vector2(-17, -45), Vector2(2, 3), MUSTARD[1])
	for x in [-10, -3, 4]:
		limb(Vector2(x, -38), Vector2(x + 3, -38), 2.4, 2.4, [Color("e9b877"), Color("cc9152"), Color("9b6538")])
	box(Vector2(11, -44), Vector2(9, 9), metal[1])
	box(Vector2(11, -44), Vector2(3, 9), metal[0])
	box(Vector2(10, -45), Vector2(11, 2), metal[2])
	# Body
	box(Vector2(-27, -33), Vector2(54, 22), metal[1])
	box(Vector2(-27, -33), Vector2(54, 3), metal[2])
	box(Vector2(-27, -15), Vector2(54, 4), metal[2])
	box(Vector2(-26, -29), Vector2(1, 13), metal[0])
	for x in [-25, 23]:
		for y in [-28, -18]:
			box(Vector2(x, y), Vector2(1, 1), metal[2])
	box(Vector2(-29, -36), Vector2(58, 3), wood[0])
	box(Vector2(-29, -34), Vector2(58, 1), wood[2])
	# Hotdog sign
	box(Vector2(-16, -29), Vector2(32, 13), wood[2])
	box(Vector2(-15, -28), Vector2(30, 11), cream[1])
	limb(Vector2(-8, -21), Vector2(8, -21), 3.0, 3.0, [Color("e9b877"), Color("cc9152"), Color("9b6538")])
	limb(Vector2(-10, -23), Vector2(10, -23), 2.0, 2.0, [Color("a8623c"), Color("85462c"), Color("5f3022")])
	for i in 9:
		box(Vector2(-9 + i * 2, -24 + (i % 2)), Vector2(2, 1), MUSTARD[0])
	# Awning: narrow roof, wide striped front, scalloped edge
	poly([Vector2(-30, -70), Vector2(30, -70), Vector2(36, -62), Vector2(-36, -62)], cream[0])
	for i in 9:
		var pal := cream if i % 2 == 0 else brown
		var top := -30.0 + i * 60.0 / 9.0
		var bottom := -36.0 + i * 8.0
		poly([Vector2(top, -70), Vector2(top + 60.0 / 9.0, -70), Vector2(bottom + 8, -62), Vector2(bottom, -62)], pal[0])
		box(Vector2(bottom, -62), Vector2(8, 3), pal[1])
		box(Vector2(bottom + 1, -59), Vector2(6, 1), pal[1])
		box(Vector2(bottom + 2, -58), Vector2(4, 1), pal[1])
	return finish()


func wheel(step: int) -> Image:
	begin(Vector2i(22, 22), Vector2(11, 11))
	for y in range(-10, 10):
		for x in range(-10, 10):
			var d := Vector2(x + 0.5, y + 0.5).length()
			if d <= 9.0 and d > 6.4:
				box(Vector2(x, y), Vector2(1, 1), Color("4a3a3c") if d < 7.4 else Color("2c2129"))
	for i in 4:
		var dir := Vector2.RIGHT.rotated((i + step / 4.0) * PI / 4.0)
		line(-dir * 7.0, dir * 7.0, Color("b98b57"))
	box(Vector2(-2, -2), Vector2(4, 4), Color("7f6c5b"))
	return finish(false)


# --- Drawing helpers ---

func begin(size: Vector2i, at: Vector2) -> void:
	img = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	origin = at


func put(x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, color)


func box(at: Vector2, size: Vector2, color: Color) -> void:
	var p := (at + origin).round()
	for y in int(size.y):
		for x in int(size.x):
			put(int(p.x) + x, int(p.y) + y, color)


func line(a: Vector2, b: Vector2, color: Color) -> void:
	var steps := int(ceilf(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in steps + 1:
		var p := (origin + a.lerp(b, float(i) / maxi(steps, 1))).floor()
		put(int(p.x), int(p.y), color)


func poly(points: Array, color: Color) -> void:
	var shape := PackedVector2Array()
	for p in points:
		shape.append(p + origin)
	for y in img.get_height():
		for x in img.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), shape):
				put(x, y, color)


## A rounded, tapering tube lit from the upper back. pal is [light, base, shadow].
func limb(a: Vector2, b: Vector2, r1: float, r2: float, pal: Array) -> void:
	a += origin
	b += origin
	var along := b - a
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(along) / maxf(along.length_squared(), 0.001), 0.0, 1.0)
			var off := p - (a + along * t)
			var r := lerpf(r1, r2, t)
			if off.length() <= r:
				var lit := (off / r).dot(Vector2(-0.7, -0.7))
				put(x, y, pal[0] if lit > 0.4 else (pal[2] if lit < -0.4 else pal[1]))


func joint(a: Vector2, b: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := clampf(a.distance_to(b), 0.1, l1 + l2 - 0.01)
	var dir := (b - a).normalized()
	var k := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, l1 * l1 - k * k))
	return a + dir * k + Vector2(dir.y, -dir.x) * h * bend


func darker(pal: Array) -> Array:
	return pal.map(func(c: Color) -> Color: return c.darkened(0.32))


## Adds dusk light on the upper back edges and a dark outline.
func finish(rim := true) -> Image:
	var src := img.duplicate() as Image
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < src.get_width() and y < src.get_height() and src.get_pixel(x, y).a > 0.0
	for y in src.get_height():
		for x in src.get_width():
			if solid.call(x, y):
				if rim and (not solid.call(x, y - 1) or not solid.call(x - 1, y)):
					put(x, y, src.get_pixel(x, y).lerp(RIM, 0.38))
			elif solid.call(x - 1, y) or solid.call(x + 1, y) or solid.call(x, y - 1) or solid.call(x, y + 1):
				put(x, y, OUTLINE)
	return img


func save_strip(frames: Array, path: String) -> void:
	var size: Vector2i = frames[0].get_size()
	var sheet := Image.create_empty(size.x * frames.size(), size.y, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, size), Vector2i(i * size.x, 0))
	sheet.save_png(path)
	print(path, " ", sheet.get_size())
