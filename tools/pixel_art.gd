extends SceneTree
## Shared drawing helpers for the scripts that make the game's sprites.

const OUTLINE := Color("1b131d")
const RIM := Color("ffb469")

var img: Image
var origin: Vector2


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
