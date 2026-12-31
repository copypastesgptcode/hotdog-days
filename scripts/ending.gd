extends Node2D
## Time is up. The machine calls, loses interest in you and walks off. The view
## climbs through the smoke, and your street turns out to be one of hundreds.

const T := preload("res://scripts/tuning.gd")
const Text := preload("res://scripts/pixel_text.gd")
const City := preload("res://scripts/city.gd")
const CREAM := Color("fbf1d9")
const MUSTARD := Color("e8b84e")
const SMOKE := [Color("21151d"), Color("2a1c25"), Color("36252d")]
# Other streets, having the same evening
const ELSEWHERE := [[Vector2(108, 236), 41, "HARROW ST"], [Vector2(548, 226), 67, "DOCK ROAD"], [Vector2(232, 158), 212, "MIDTOWN"], [Vector2(52, 128), 390, "THE STADIUM"]]

var cart: Node2D
var machine: Node2D
var sound: Node2D
var clock := 0.0
var camera := Camera2D.new()
var city := City.new()
var tags := Node2D.new()
var smoke := Node2D.new()
var smoke_layer := CanvasLayer.new()


func _ready() -> void:
	z_index = 8
	city.visible = false
	tags.visible = false
	tags.draw.connect(_draw_tags)
	smoke.draw.connect(_draw_smoke)
	smoke_layer.add_child(smoke)
	for node in [camera, city, tags, smoke_layer]:
		add_child(node)
	camera.position = Vector2(320, 180)
	camera.make_current()
	machine.leaving = true
	sound.waiting.clear()
	sound.hush = 1.0


## Jump to the end, for people who have seen it.
func skip() -> void:
	clock = maxf(clock, T.RESULT_DELAY)


func _physics_process(delta: float) -> void:
	var was := clock
	clock += delta
	if absf(cart.velocity) < 6.0 and cart.down_for == 0.0 and clock > 0.5:
		cart.act = cart.LOOK_UP
	if was < T.END_CALL and clock >= T.END_CALL:
		sound.play("call", machine.position.x)
	for n in T.END_ANSWERS.size():
		if was < T.END_ANSWERS[n] and clock >= T.END_ANSWERS[n]:
			sound.play("call_far", [120.0, 560.0, 260.0, 420.0, 40.0][n])
	var climb := clampf(inverse_lerp(T.END_RISE, T.END_SMOKE, clock), 0.0, 1.0)
	camera.position.y = roundf(180.0 - 520.0 * climb * climb)
	if clock >= T.END_SMOKE and not city.visible:
		city.visible = true
		camera.enabled = false
		cart.can_push = false
	if city.visible:
		var out := clampf(inverse_lerp(T.END_SMOKE, T.END_WIDE, clock), 0.0, 1.0)
		city.zoom = lerpf(3.0, 1.0, 1.0 - pow(1.0 - out, 2.6))
	tags.visible = clock >= T.END_WIDE
	tags.queue_redraw()
	smoke.queue_redraw()


## A bank of smoke that rises over the view, hides the change, and clears.
func _draw_smoke() -> void:
	var t := (clock - T.END_SMOKE) / 1.25        # -1 arriving, 0 total, 1 gone
	if t > -1.0 and t < 1.0:
		var solid := smoothstep(0.35, 0.12, absf(t))
		for i in 90:
			var h := fposmod(i * 0.618, 1.0)
			var y := 180.0 - t * 560.0 + (h - 0.5) * 420.0
			var x := fposmod(i * 71.3, 720.0) - 40.0 + 14.0 * sin(clock * 1.3 + i)
			var at := Vector2(x, y).round()
			var r := 34.0 + i % 5 * 9.0
			var tone: Color = SMOKE[i * 7 % 3]
			smoke.draw_circle(at, r, tone)
			for k in 5:      # lumpy edges, catching a little light on top
				var a := -PI * (k + 0.5) / 5.0
				smoke.draw_circle((at + Vector2(cos(a), sin(a)) * r * 0.8).round(), roundf(r * 0.36), tone.lightened(0.035 * (k % 3)))
		if solid > 0.0:
			smoke.draw_rect(Rect2(0, 0, 640, 360), Color(SMOKE[1], solid))
	if clock < T.RESULT_DELAY:
		Text.draw(smoke, "SPACE TO SKIP", Vector2(628, 345), 1, Color(CREAM, 0.8), 1.0)


func _draw_tags() -> void:
	var age := clock - T.END_WIDE
	tags.draw_rect(Rect2(0, 0, 640, 17), Color(0.1, 0.06, 0.1, 0.8))
	Text.draw(tags, "DAY 1", Vector2(10, 5), 1, CREAM)
	var people := 811904 - int(age * 23.0) - int(age * 1.7) * 11
	Text.draw(tags, "POPULATION %d" % people, Vector2(630, 5), 1, CREAM, 1.0)
	# Your street, picked out like a tile on a map
	var shape: PackedVector2Array = city.home()
	var pulse := 0.65 + 0.35 * sin(clock * 5.0)
	tags.draw_colored_polygon(shape, Color(MUSTARD, 0.2 + 0.12 * pulse))
	tags.draw_polyline(PackedVector2Array([shape[0], shape[1], shape[2], shape[3], shape[0]]), MUSTARD, 1.0)
	for i in 4:
		for other in [shape[(i + 1) % 4], shape[(i + 3) % 4]]:
			tags.draw_line(shape[i], shape[i].lerp(other, 0.28), Color(CREAM, pulse), 3.0)
	_tag(city.home_middle() + Vector2(0, -12), "YOUR STREET", MUSTARD, 34.0)
	for i in ELSEWHERE.size():
		if age > 0.5 + i * 0.35:
			var lost: int = ELSEWHERE[i][1] + int(age * (1.0 + i * 0.7))
			_tag(ELSEWHERE[i][0], "%s   LOST %d" % [ELSEWHERE[i][2], lost], CREAM, 16.0)


func _tag(at: Vector2, words: String, color: Color, rise: float) -> void:
	var w := Text.width(words, 1) + 8.0
	var top := (at - Vector2(w / 2.0, rise + 13.0)).round()
	top.x = clampf(top.x, 4.0, 636.0 - w)
	tags.draw_line(at.round(), Vector2(roundf(at.x), top.y + 13.0), color, 1.0)
	tags.draw_rect(Rect2(top, Vector2(w, 13)), Color(0.1, 0.06, 0.1, 0.85))
	Text.draw(tags, words, top + Vector2(4, 3), 1, color)
