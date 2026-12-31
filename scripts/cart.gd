extends Node2D
## The hotdog cart and the person pushing it.

const T := preload("res://scripts/tuning.gd")

var velocity := 0.0
var facing := 1.0
var pusher_x := -T.PUSHER_OFFSET


func _ready() -> void:
	position = Vector2(T.SCREEN_W / 2.0, T.GROUND_Y)


func _physics_process(delta: float) -> void:
	var push := Input.get_axis("push_left", "push_right")
	if push == 0.0:
		velocity = move_toward(velocity, 0.0, T.CART_BRAKE * delta)
	else:
		facing = signf(push)
		var rate := T.CART_TURN if velocity * push < 0.0 else T.CART_ACCEL
		velocity = move_toward(velocity, push * T.CART_MAX_SPEED, rate * delta)

	position.x += velocity * delta
	var clamped := clampf(position.x, T.CART_EDGE, T.SCREEN_W - T.CART_EDGE)
	if clamped != position.x:
		position.x = clamped
		velocity = 0.0

	pusher_x = move_toward(pusher_x, -facing * T.PUSHER_OFFSET, T.PUSHER_SWAP_SPEED * delta)
	queue_redraw()


func _draw() -> void:
	# Person, 24 pixels tall
	var px := roundf(pusher_x)
	draw_rect(Rect2(px - 3, -24, 6, 6), Color("d9a679"))
	draw_rect(Rect2(px - 4, -18, 8, 10), Color("3f4a5c"))
	draw_rect(Rect2(px - 3, -8, 6, 8), Color("241d26"))
	# Cart
	draw_rect(Rect2(-18, -20, 36, 14), Color("a89272"))
	draw_rect(Rect2(-17, -36, 2, 16), Color("4a3b34"))
	draw_rect(Rect2(15, -36, 2, 16), Color("4a3b34"))
	draw_circle(Vector2(-11, -5), 5, Color("1d161c"))
	draw_circle(Vector2(11, -5), 5, Color("1d161c"))
	# Awning: the part that catches people
	var w := T.AWNING_HALF_W
	draw_rect(Rect2(-w, -T.AWNING_HEIGHT, w * 2, 6), Color("efe0bd"))
	for i in range(0, int(w * 2), 8):
		draw_rect(Rect2(-w + i, -T.AWNING_HEIGHT, 4, 6), Color("7a5236"))
