extends RefCounted
## Full screen and volumes, remembered between launches.

static var path := "user://settings.cfg"
static var full_screen := false
static var volume := {Music = 10, Sound = 10}      # 0 to 10
static var tune_unlocked := false                   # the secret: the jolly tune in normal play
static var ready := false


## Reads the saved settings and makes the two volume channels. Safe to call twice.
static func prepare() -> void:
	if ready:
		return
	ready = true
	var file := ConfigFile.new()
	if file.load(path) == OK:
		full_screen = bool(file.get_value("screen", "full", false))
		tune_unlocked = bool(file.get_value("secret", "tune", false))
		for bus in volume:
			volume[bus] = clampi(int(file.get_value("volume", bus, 10)), 0, 10)
	for bus in volume:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		_apply_volume(bus)


static func set_volume(bus: String, level: int) -> void:
	volume[bus] = clampi(level, 0, 10)
	_apply_volume(bus)
	save()


static func _apply_volume(bus: String) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, volume[bus] == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume[bus], 0.1) / 10.0))


static func set_full_screen(window: Window, on: bool) -> void:
	full_screen = on
	apply_screen(window)
	save()


static func apply_screen(window: Window) -> void:
	window.mode = Window.MODE_FULLSCREEN if full_screen else Window.MODE_WINDOWED


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("screen", "full", full_screen)
	file.set_value("secret", "tune", tune_unlocked)
	for bus in volume:
		file.set_value("volume", bus, volume[bus])
	file.save(path)
