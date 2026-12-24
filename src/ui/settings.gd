class_name Settings
## Réglages du joueur, communs à toutes ses parties.

const PATH: String = "user://settings.cfg"
const VOLUME_MAX: int = 10


static func read(section: String, key: String, default: Variant) -> Variant:
	var config := ConfigFile.new()
	return config.get_value(section, key, default) if config.load(PATH) == OK else default


static func write(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	config.set_value(section, key, value)
	config.save(PATH)


static func volume() -> int:
	return clampi(int(read("audio", "volume", VOLUME_MAX)), 0, VOLUME_MAX)


static func set_volume(value: int) -> void:
	write("audio", "volume", clampi(value, 0, VOLUME_MAX))
	apply_volume()


static func apply_volume() -> void:
	AudioServer.set_bus_volume_linear(0, float(volume()) / VOLUME_MAX)


static func fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static func set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	write("display", "fullscreen", on)


## Au lancement. Un navigateur n'accepte le plein écran qu'après un clic.
static func apply() -> void:
	apply_volume()
	if not OS.has_feature("web") and read("display", "fullscreen", false):
		set_fullscreen(true)
