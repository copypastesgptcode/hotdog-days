extends Node2D
## Plays every sound. Things that happen on the street are heard from where they
## happen, left to right.

const T := preload("res://scripts/tuning.gd")
const VOICES := 20

# name: [volume in dB, how much the pitch varies]
const MIX := {
	call = [-3.0, 0.03], call_far = [-6.0, 0.05], barks = [-4.0, 0.06], footfall = [-13.0, 0.12],
	slam = [-2.0, 0.05], rear_up = [-9.0, 0.06], snatch = [-11.0, 0.12], splat = [-5.0, 0.12],
	caught = [-7.0, 0.1], spill = [-7.0, 0.05], step = [-17.0, 0.15],
}

var sounds := {}
var voices: Array[AudioStreamPlayer2D] = []
var next_voice := 0
var wind := AudioStreamPlayer.new()
var wheels := AudioStreamPlayer.new()
var hush := 0.0          # the street goes quiet for a moment after someone dies
var last_frame := -1
var played := {}         # how many times each sound has been used, for tests
var cart: Node2D


func _ready() -> void:
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for key in MIX:
		sounds[key] = load("res://sounds/%s.wav" % key)
	for i in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.max_distance = 4000.0
		voice.attenuation = 0.2
		voice.panning_strength = 0.8
		add_child(voice)
		voices.append(voice)
	_loop(wind, "wind", -15.0)
	_loop(wheels, "wheels", -80.0)


func _loop(player: AudioStreamPlayer, key: String, volume: float) -> void:
	var stream: AudioStreamWAV = load("res://sounds/%s.wav" % key).duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	player.play()


func _exit_tree() -> void:
	for player in get_children():
		player.stop()
		player.stream = null


func play(key: String, x := T.SCREEN_W / 2.0) -> void:
	played[key] = played.get(key, 0) + 1
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % VOICES
	voice.stream = sounds[key]
	voice.position = Vector2(x, 180)
	voice.volume_db = MIX[key][0]
	voice.pitch_scale = 1.0 + randf_range(-MIX[key][1], MIX[key][1])
	voice.play()


func died(x: float) -> void:
	play("splat", x)
	hush = 0.7


func _physics_process(delta: float) -> void:
	hush = maxf(0.0, hush - delta)
	wind.volume_db = move_toward(wind.volume_db, -34.0 if hush > 0.0 else -15.0, (90.0 if hush > 0.0 else 16.0) * delta)
	var roll := absf(cart.velocity) / T.CART_MAX_SPEED
	wheels.volume_db = lerpf(-46.0, -17.0, sqrt(roll)) if roll > 0.02 else -80.0
	wheels.pitch_scale = 0.7 + 0.45 * roll
	# A footstep each time a boot lands
	var frame: int = cart.person_frame()
	if frame != last_frame and cart.down_for == 0.0 and frame in [cart.PUSH, cart.PUSH + 4, cart.RUN, cart.RUN + 4]:
		play("step", cart.position.x + cart.pusher_x)
	last_frame = frame
