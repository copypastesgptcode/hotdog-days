extends SceneTree
## Run: godot --headless --fixed-fps 60 --path . -s tests/test_cart.gd

const T := preload("res://scripts/tuning.gd")
var failures := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _initialize() -> void:
	load("res://scripts/settings.gd").path = "user://no_settings.cfg"      # not the player's own
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.get_node("Searchlight").sweeps.clear()
	await frames(5)
	var cart: Node2D = main.get_node("Cart")
	var start := cart.position.x
	check(cart.velocity == 0.0, "stands still with no keys")
	key(KEY_D, true)
	await frames(10)
	check(cart.velocity > 0.0 and cart.velocity < T.CART_MAX_SPEED, "takes a moment to get rolling")
	await frames(30)
	check(is_equal_approx(cart.velocity, T.CART_MAX_SPEED), "reaches full speed")
	var seen := {}
	for i in 24:
		await physics_frame
		seen[cart.person_frame()] = true
	check(seen.size() == 8 and seen.keys().max() == 7, "plays all 8 pushing frames")
	check(cart.pusher_x < 0.0, "person is behind the cart going right")
	key(KEY_D, false)
	var let_go := cart.position.x
	await frames(8)
	check(cart.person_frame() == 12, "leans back to brake")
	await frames(32)
	check(cart.person_frame() >= 8 and cart.person_frame() <= 11, "stands and breathes when stopped")
	var roll := cart.position.x - let_go
	check(cart.velocity == 0.0 and roll > 10.0 and roll < 60.0, "rolls to a stop (%.0f px)" % roll)
	key(KEY_LEFT, true)
	await frames(6)
	check(cart.person_frame() >= 13, "runs around the cart to change sides")
	await frames(24)
	check(cart.velocity < 0.0 and cart.pusher_x > 0.0, "arrow key goes left, person swaps sides")
	await frames(240)
	check(is_equal_approx(cart.position.x, T.CART_EDGE), "stops at the left edge")
	key(KEY_LEFT, false)
	key(KEY_RIGHT, true)
	var n := 0
	while cart.position.x < T.SCREEN_W - T.CART_EDGE - 0.5 and n < 600:
		await physics_frame
		n += 1
	check(n < 600, "stops at the right edge; full street takes %.1f s" % (n / 60.0))
	key(KEY_RIGHT, false)
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(failures)
