extends Node2D
## Flakes of ash drifting down past the buildings.

const COLORS := [Color("e8b888"), Color("a87a62"), Color("5f4440")]

var clock := 0.0


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()


func _draw() -> void:
	for i in 34:
		var speed := 7.0 + i % 5 * 3.0
		var x := fposmod(i * 97.3 + clock * (9.0 + i % 4 * 4.0) + 6.0 * sin(clock * 0.9 + i), 650.0) - 5.0
		var y := fposmod(i * 53.7 + clock * speed, 340.0)
		draw_rect(Rect2(roundf(x), roundf(y), 1 + i % 2, 1), COLORS[i % 3])
