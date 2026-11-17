class_name GameSettings
## Player options (volumes, fullscreen), shared by the main menu and the game.
## Stored in user://settings.cfg.

const PATH := "user://settings.cfg"
const SAVE_PATH := "user://save_game.json"
const LEGACY_SAVE_PATH := "user://room_layout.json"


## Loaded once, then kept in memory (sounds read the volumes often).
static var _config: ConfigFile


static func _loaded() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(PATH)
	return _config


static func get_value(key: String, default):
	return _loaded().get_value("options", key, default)


static func set_value(key: String, value) -> void:
	_loaded().set_value("options", key, value)
	_config.save(PATH)


## Music volume as a 0..1 slider value.
static func music_volume() -> float:
	return float(get_value("music_volume", 0.8))


static func effects_volume() -> float:
	return float(get_value("effects_volume", 0.8))


## Offsets in dB to add to each player's base volume.
static func music_db() -> float:
	return linear_to_db(maxf(music_volume(), 0.0001))


static func effects_db() -> float:
	return linear_to_db(maxf(effects_volume(), 0.0001))


## "story" (clients, orders, prices) or "sandbox" (creative, everything free).
static func game_mode() -> String:
	return str(get_value("game_mode", "story"))


## The tilt-shift "miniature" blur at the top and bottom of the screen.
static func diorama_effect() -> bool:
	# Off unless the player turns it on: the full-screen blur is costly.
	return bool(get_value("diorama_effect", false))


static func is_fullscreen() -> bool:
	return bool(get_value("fullscreen", false))


static func apply_window_mode() -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if is_fullscreen() else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(LEGACY_SAVE_PATH)


static func delete_save() -> void:
	for path in [SAVE_PATH, LEGACY_SAVE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
