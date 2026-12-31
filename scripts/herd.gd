extends Node2D
## The sky, and other machines wandering about in the distance. They are not
## hunting anyone, so they amble.

const SKY := preload("res://art/sky.png")
const GREEN := Color("7dff5a")
const FEET_Y := 104.0      # hidden behind the rooftops

# start x, speed in pixels a second (negative walks left), size, height, colour
const WALKERS := [
	[70.0, 3.2, 0.62, 58.0, Color("935339")],
	[545.0, -2.6, 0.7, 64.0, Color("8f5038")],
	[250.0, -4.6, 1.0, 82.0, Color("683634")],
	[455.0, 5.4, 1.12, 88.0, Color("633334")],
]

var clock := 0.0
var flare := [0.0, 0.0, 0.0, 0.0]   # light brightens as each one barks


func _process(delta: float) -> void:
	clock += delta
	for i in flare.size():
		flare[i] = maxf(0.0, flare[i] - delta * 1.6)
	queue_redraw()


func _draw() -> void:
	draw_texture(SKY, Vector2.ZERO)
	draw_rect(Rect2(0, -600, 640, 600), Color("7c4238"))      # more sky, for when the view climbs
	for i in WALKERS.size():
		_walker(i, WALKERS[i])


func answer(i: int) -> void:
	flare[i] = 1.0


func _gone(i: int) -> float:
	return absf(WALKERS[i][1]) * (clock + 0.9 * sin(clock * 0.8 + i * 2.0))


func walker_x(i: int) -> float:
	return fposmod(WALKERS[i][0] + signf(WALKERS[i][1]) * _gone(i), 760.0) - 60.0


func _walker(i: int, w: Array) -> void:
	var way := signf(w[1])
	var size: float = w[2]
	# Ambles in slow surges
	var gone := _gone(i)
	var x := walker_x(i)
	var stride := 26.0 * size
	var body := Vector2(x, FEET_Y - w[3] + 1.5 * sin(gone / stride * TAU * 1.5))
	for leg in 3:
		var out: float = [-1.0, 0.3, 1.0][leg]
		var f := fposmod(gone / stride + leg / 3.0, 1.0)
		var reach := lerpf(0.5, -0.5, f / 0.75) if f < 0.75 else lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, (f - 0.75) / 0.25))
		var lift := 0.0 if f < 0.75 else 12.0 * size * sin(PI * (f - 0.75) / 0.25)
		var foot := Vector2(x + out * 17.0 * size + way * reach * stride, FEET_Y - lift)
		var hip := body + Vector2(out * 6.0 * size, 3.0 * size)
		var knee := hip.lerp(foot, 0.45) + Vector2(out * 10.0 * size, -6.0 * size)
		draw_line(hip.round(), knee.round(), w[4], 4.0 if size > 0.9 else 2.0)
		draw_line(knee.round(), foot.round(), w[4], 3.0 if size > 0.9 else 2.0)
	# Same outline as the one in the street: long snout, humped back, tail spines
	var shape := PackedVector2Array()
	for p in [Vector2(17, 2), Vector2(8, -4), Vector2(2, -7), Vector2(-8, -6), Vector2(-13, -2), Vector2(-12, 3), Vector2(-4, 5), Vector2(8, 5), Vector2(16, 4)]:
		shape.append((body + Vector2(p.x * way, p.y) * size).round())
	draw_colored_polygon(shape, w[4])
	for k in 2:
		draw_line(body + Vector2(-11 * way, -1 + k * 2) * size, body + Vector2(-19 * way, -5 + k * 5) * size, w[4], 1.0)
	# A light, idly swinging, sometimes off
	var eye := (body + Vector2(9 * way, 7) * size).round()
	var glow := clampf(sin(clock * 0.35 + i * 1.7) * 3.0 + 1.6, 0.0, 1.0)
	glow = maxf(glow, flare[i] * 2.0)
	if glow > 0.0:
		var aim := eye.x + way * 10.0 + 24.0 * size * sin(clock * 0.5 + i * 2.3)
		draw_colored_polygon(PackedVector2Array([eye, Vector2(aim + 9.0 * size, FEET_Y), Vector2(aim - 9.0 * size, FEET_Y)]), Color(GREEN, 0.2 * glow))
	draw_rect(Rect2(eye - Vector2(1, 1), Vector2(3, 3) if size > 0.9 else Vector2(2, 2)), GREEN.lerp(w[4], maxf(0.0, 0.65 - 0.65 * glow)))
