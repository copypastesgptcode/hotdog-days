extends Node2D
## The whole city, seen from the air. Everything is placed on the same ground
## as the picture made by tools/make_city_art.py, then drawn between its layers.
## Ground points are (across, away) with heights above that.

const T := preload("res://scripts/tuning.gd")
const LAYERS := [preload("res://art/city_0.png"), preload("res://art/city_1.png"), preload("res://art/city_2.png"), preload("res://art/city_3.png")]
const CUTS := [950.0, 620.0, 440.0, 0.0]
const LENS := 500.0
const HORIZON := 88.0
const EYE_H := 190.0
const TURN := deg_to_rad(33.0)
const BLOCK := Vector2(150, 104)
const HOME_BLOCK := Vector2i(2, 4)       # the street you were just in
const RAIL_H := 26.0

const GREEN := Color("7dff5a")
const PALE := Color("dcffc4")
const INK := Color("21151f")
const HAZE := Color("b5693f")
const SMOKE := [Color("2a1c25"), Color("3a2730"), Color("4d343a")]
const FIRE := [Color("fff0b0"), Color("ffc24f"), Color("f28a2c")]

# Where on the picture each one starts, how tall it is there in pixels, which way
# it walks along the streets, how fast, and whether it burns things or searches.
const TRIPODS := [
	[Vector2(338, 262), 74, 0, 5.0, false], [Vector2(120, 262), 70, 1, -4.0, false], [Vector2(560, 268), 78, 0, -5.0, false],
	[Vector2(214, 206), 50, 0, 5.0, true], [Vector2(452, 214), 54, 1, 4.0, false], [Vector2(60, 196), 44, 0, 6.0, false],
	[Vector2(318, 176), 38, 1, -5.0, false], [Vector2(384, 168), 34, 0, -6.0, true], [Vector2(136, 160), 30, 1, 6.0, false],
	[Vector2(236, 150), 26, 0, 6.0, false], [Vector2(28, 142), 24, 0, 6.0, false], [Vector2(170, 132), 20, 1, 6.0, false],
]
# Others, far bigger than anything you have seen
const GIANTS := [[Vector2(548, 176), 142, -7.0], [Vector2(262, 140), 118, 6.0], [Vector2(82, 118), 74, 6.0], [Vector2(412, 108), 48, -6.0]]
const FIRES := [
	[Vector2(92, 246), 9.0], [Vector2(250, 226), 8.0], [Vector2(516, 244), 9.0], [Vector2(404, 196), 6.5], [Vector2(166, 184), 6.0],
	[Vector2(290, 158), 5.0], [Vector2(356, 142), 5.0], [Vector2(208, 124), 4.0], [Vector2(40, 164), 4.5], [Vector2(620, 236), 7.5], [Vector2(568, 141), 5.0],
	[Vector2(176, 296), 11.0], [Vector2(494, 304), 12.0],
]
const PODS := [Vector2(150, 170), Vector2(430, 190), Vector2(300, 140), Vector2(60, 220), Vector2(500, 230), Vector2(226, 180)]

var clock := 0.0
var zoom := 3.0
var spots: Array[Dictionary] = []


func _ready() -> void:
	for t in TRIPODS:
		var at := _snap(_ground_at(t[0]))
		spots.append({at = at, tall = t[1] * at.y / LENS, way = _along(t[2]), speed = t[3], burns = t[4], big = false})
	for g in GIANTS:
		var at := _ground_at(g[0])
		spots.append({at = at, tall = g[1] * at.y / LENS, way = Vector2.RIGHT, speed = g[2], burns = true, big = true})


func _physics_process(delta: float) -> void:
	clock += delta
	queue_redraw()


# --- The lens ---------------------------------------------------------------

func see(at: Vector2, height := 0.0) -> Vector2:
	return Vector2(320.0 + LENS * at.x / at.y, HORIZON + LENS * (EYE_H - height) / at.y)


func _ground_at(pixel: Vector2) -> Vector2:
	var away := LENS * EYE_H / (pixel.y - HORIZON)
	return Vector2((pixel.x - 320.0) * away / LENS, away)


func _world(grid: Vector2) -> Vector2:
	return grid.rotated(TURN)


func _along(axis: int) -> Vector2:
	return Vector2.RIGHT.rotated(TURN) if axis == 0 else Vector2.DOWN.rotated(TURN)


## The nearest crossroads.
func _snap(at: Vector2) -> Vector2:
	return _world((at.rotated(-TURN) / BLOCK).round() * BLOCK)


func _hazed(color: Color, away: float, most := 0.8) -> Color:
	return color.lerp(HAZE, pow(clampf((away - 420.0) / 1300.0, 0.0, 1.0), 0.85) * most)


## Corners of your block, at roof height.
func home() -> PackedVector2Array:
	var shape := PackedVector2Array()
	var from := Vector2(HOME_BLOCK) * BLOCK
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		shape.append(see(_world(from + c * BLOCK), 6.0))
	return shape


func home_middle() -> Vector2:
	return see(_world((Vector2(HOME_BLOCK) + Vector2(0.5, 0.5)) * BLOCK), 14.0)


# --- Drawing ----------------------------------------------------------------

## Where the picture sits for the present zoom, never showing past its edges.
func frame() -> Transform2D:
	var focus := home_middle()
	var out := inverse_lerp(3.0, 1.0, zoom)
	var at := Vector2(320, 180).lerp(focus, out) - focus * zoom
	at = at.clamp(Vector2(640, 360) * (1.0 - zoom), Vector2.ZERO)
	return Transform2D(0.0, Vector2(zoom, zoom), 0.0, at)


func _draw() -> void:
	draw_set_transform_matrix(frame())
	var things := []       # how far away, what draws it
	for spot in spots:
		things.append([spot.at.y, _tripod.bind(spot)])
	for i in FIRES.size():
		things.append([_ground_at(FIRES[i][0]).y, _fire.bind(FIRES[i][0], FIRES[i][1], i)])
	for i in PODS.size():
		things.append([_ground_at(PODS[i]).y, _pod.bind(PODS[i], i)])
	for i in 7:
		var u := fposmod(-clock * 62.0, 1900.0) - 500.0 + i * 25.0
		things.append([_world(Vector2(u, 5.0 * BLOCK.y)).y, _carriage.bind(u)])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var next := 0
	for n in LAYERS.size():
		draw_texture(LAYERS[n], Vector2.ZERO)
		while next < things.size() and things[next][0] >= CUTS[n]:
			things[next][1].call()
			next += 1
	for i in 3:
		_helicopter(i)


func _carriage(u: float) -> void:
	var a := _world(Vector2(u, 5.0 * BLOCK.y - 2.0))
	var b := _world(Vector2(u + 23.0, 5.0 * BLOCK.y - 2.0))
	var over_water := a.y > 690.0 and a.x > 200.0 - (a.y - 700.0) * 0.12
	if minf(a.y, b.y) < 250.0 or maxf(a.y, b.y) > 1250.0 or over_water:
		return
	draw_colored_polygon(PackedVector2Array([see(a, RAIL_H), see(b, RAIL_H), see(b, RAIL_H + 8.0), see(a, RAIL_H + 8.0)]), _hazed(Color("8a7468"), a.y))
	draw_line(see(a, RAIL_H + 8.0), see(b, RAIL_H + 8.0), _hazed(Color("e6b283"), a.y), 1.0)
	for k in 5:
		var p := see(a.lerp(b, (k + 0.6) / 5.4), RAIL_H + 6.0).round()
		draw_rect(Rect2(p, Vector2(2, 2) if a.y < 650.0 else Vector2(1, 1)), Color("ffe3a0"))


func _fire(at: Vector2, size: float, i: int) -> void:
	# Smoke first, thick and leaning with the wind
	var puffs := 46
	for k in puffs:
		var t := 1.0 - fposmod((k - clock * 1.6) / puffs, 1.0)
		var stray := Vector2(sin(k * 12.9 + i), cos(k * 7.3 + i)) * size * (0.35 + 1.1 * t)
		var p := at + Vector2(-size * 5.0 * t * t, -size * 11.5 * t) + stray
		var tone: Color = SMOKE[(k * 5 + i) % 3]
		draw_circle(p.round(), roundf(size * (0.4 + 0.75 * t)), Color(tone, 0.8 * (1.0 - t * t)))
	draw_circle(at, size * 2.6, Color(1.0, 0.6, 0.2, 0.12))
	draw_circle(at, size * 1.5, Color(1.0, 0.6, 0.2, 0.18))
	_blaze(at, size, i)


## More of them arriving: a streak from the clouds, a flash, then a rising cloud.
func _pod(at: Vector2, i: int) -> void:
	var t := fposmod(clock + i * 1.9, 7.5)
	var from := at + Vector2(130, -at.y - 40.0)
	if t < 0.75:
		var head := from.lerp(at, t / 0.75)
		var tail := from.lerp(at, maxf(0.0, t / 0.75 - 0.22))
		draw_line(tail, head, Color(1.0, 0.75, 0.4, 0.5), 3.0)
		draw_line(tail.lerp(head, 0.5), head, Color("fff0c8"), 2.0)
	elif t < 3.2:
		var age := (t - 0.75) / 2.45
		if age < 0.07:
			draw_circle(at, 12.0, Color("fff0c8"))
			return
		for k in 9:
			var a := PI + PI * k / 8.0
			draw_circle((at + Vector2(cos(a) * 15.0, sin(a) * 9.0) * sqrt(age)).round(), roundf(5.0 * (1.0 - age * 0.5)), Color(SMOKE[k % 3], 1.0 - age))


func _helicopter(i: int) -> void:
	var p := Vector2(470.0 + i * 52.0 + 22.0 * sin(clock * 0.35 + i * 2.0), 34.0 + i * 13.0 + 4.0 * sin(clock * 0.8 + i)).round()
	draw_rect(Rect2(p, Vector2(8, 4)), INK)
	draw_rect(Rect2(p + Vector2(8, 1), Vector2(8, 1)), INK)
	draw_rect(Rect2(p + Vector2(15, -1), Vector2(1, 3)), INK)
	var blade := 9.0 if int(clock * 24.0) % 2 else 4.0
	draw_rect(Rect2(p + Vector2(4.0 - blade, -2), Vector2(blade * 2.0, 1)), INK)
	# Tracer fire at the giant in the harbour, which does not seem to notice
	if fmod(clock + i * 0.9, 2.4) < 0.9:
		var giant := see(spots[TRIPODS.size()].at, spots[TRIPODS.size()].tall)
		for k in 4:
			var t := fposmod(clock * 3.0 + k * 0.25, 1.0)
			var a := p.lerp(giant, t)
			draw_line(a, a + (giant - p).normalized() * 5.0, Color("ffe3a0"), 1.0)


func _tripod(spot: Dictionary) -> void:
	var i := spots.find(spot)
	var walk: float = absf(spot.speed) * (clock + 0.6 * sin(clock * 1.1 + i))
	var way: Vector2 = spot.way * signf(spot.speed)
	var tall: float = spot.tall
	var at: Vector2 = spot.at + way * walk
	var px := LENS / at.y                       # pixels per unit here
	var size := tall * px
	var dark := _hazed(Color("382a35"), at.y, 0.62)
	var mid := _hazed(Color("5d4d58"), at.y, 0.62)
	var rim := _hazed(Color("e59a5c"), at.y, 0.5)
	var body := see(at, tall) + Vector2(0, size * 0.012 * sin(clock * 3.0 + i))
	var side := signf(way.x)
	var stride := tall * 0.34
	var wide := maxf(1.0, roundf(size / 28.0))
	for leg in 3:
		var angle := TAU * (leg / 3.0) + 0.5
		var phase := fposmod(walk / stride + leg / 3.0, 1.0)
		var reach := lerpf(0.5, -0.5, phase / 0.75) if phase < 0.75 else lerpf(-0.5, 0.5, smoothstep(0.75, 1.0, phase))
		var lift := 0.0 if phase < 0.75 else tall * 0.12 * sin(PI * (phase - 0.75) / 0.25)
		var stand := at + Vector2(cos(angle), sin(angle) * 0.8) * tall * 0.33 + way * reach * stride
		var foot := see(stand, lift)
		var hip := body + Vector2(cos(angle) * size * 0.08, size * 0.03)
		var knee := hip.lerp(foot, 0.42) + Vector2(cos(angle) * size * 0.13, -size * 0.1)
		draw_line(hip, knee, dark, wide + 1.0)
		draw_line(knee, foot, dark, wide)
		if size > 40.0:
			draw_line(knee + Vector2(wide * 0.5, 0), foot, rim if cos(angle) > 0.0 else mid, 1.0)
			draw_circle(knee, wide * 0.9, mid)
	# Same outline as the one in your street
	var k := size / (60.0 if not spot.big else 78.0)
	var shape := PackedVector2Array()
	for p in [Vector2(17, 2), Vector2(8, -4), Vector2(2, -7), Vector2(-8, -6), Vector2(-13, -2), Vector2(-12, 3), Vector2(-4, 5), Vector2(8, 5), Vector2(16, 4)]:
		shape.append(body + Vector2(p.x * side, p.y) * k)
	draw_colored_polygon(shape, dark)
	draw_polyline(shape.slice(0, 5), rim, 1.0)
	if size > 30.0:
		draw_line(body + Vector2(-3 * side, -6) * k, body + Vector2(-5 * side, 4) * k, mid, 1.0)
	for n in 2:
		draw_line(body + Vector2(-11 * side, -1 + n * 2) * k, body + Vector2(-20 * side, -5 + n * 5) * k, dark, 1.0)
	_light(spot, i, at, body + Vector2(8 * side, 6) * k, size)


func _light(spot: Dictionary, i: int, at: Vector2, lamp: Vector2, size: float) -> void:
	if spot.burns:
		# A burst of light that leaves a building alight
		var beat := fposmod(clock * 0.5 + i * 0.31, 1.0)
		var reach: Vector2 = Vector2(cos(i * 2.4 + floorf(clock * 0.5 + i * 0.31)) * 0.5, 0.0) * spot.tall
		var hit := see(at + reach + Vector2(0, -spot.tall * 0.25), 24.0)
		if beat < 0.45:
			var w := maxf(1.0, size / 36.0)
			draw_line(lamp, hit, Color(GREEN, 0.35), w * 3.0)
			draw_line(lamp, hit, GREEN, w)
			draw_circle(hit, w * 3.0, Color("fff0b0"))
		_blaze(hit, maxf(2.0, size / 16.0), i)
	else:
		var aim := see(at + Vector2(0.55 * sin(clock * 0.7 + i * 1.9), -0.35) * spot.tall)
		var w := size * 0.13
		draw_colored_polygon(PackedVector2Array([lamp, aim + Vector2(w, 0), aim - Vector2(w, 0)]), Color(GREEN, 0.3))
		draw_colored_polygon(PackedVector2Array([lamp, aim + Vector2(w * 0.5, 0), aim - Vector2(w * 0.5, 0)]), Color(GREEN, 0.2))
	draw_circle(lamp, maxf(1.0, size / 34.0), GREEN)
	if size > 40.0:
		draw_circle(lamp, 1.0, PALE)


## Flames: broad and pale at the foot, breaking up into orange.
func _blaze(at: Vector2, size: float, i: int) -> void:
	for tone in [2, 1, 0]:
		var tall: float = size * [0.7, 1.2, 1.9][tone]
		var wide: float = size * [0.7, 1.15, 1.5][tone]
		for k in 6:
			var t := (k + 0.5) / 6.0 - 0.5
			var h := tall * (1.0 - absf(t) * 1.2) * (0.7 + 0.3 * sin(clock * (9.0 + k) + k * 2.1 + i))
			var w := maxf(1.0, ceilf(wide * 2.0 / 6.0))
			draw_rect(Rect2((at + Vector2(t * wide * 2.0 - w / 2.0, -h)).round(), Vector2(w, maxf(1.0, roundf(h)))), FIRE[tone])
	for k in 3:      # sparks
		var up := fposmod(clock * 0.9 + k * 0.33 + i * 0.2, 1.0)
		draw_rect(Rect2((at + Vector2(sin(k * 5.0 + up * 5.0) * size, -size * (1.0 + 2.5 * up))).round(), Vector2(1, 1)), FIRE[1])
