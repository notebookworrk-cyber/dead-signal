extends Node
## SaveSystem
##
## Single ConfigFile at `user://dead_signal.cfg` holding player settings and a
## small amount of progress data. Gameplay systems never write files directly;
## they ask SaveSystem to persist named records so the format stays in one place.
##
## Autoloaded as `SaveSystem`.

signal settings_changed

const SAVE_PATH := "user://dead_signal.cfg"
const SETTINGS_SECTION := "settings"
const PROGRESS_SECTION := "progress"

const DEFAULT_SETTINGS := {
	"master_volume": 0.9,
	"music_volume": 0.7,
	"sfx_volume": 0.9,
	"mouse_sensitivity": 0.25,
	"invert_camera_y": false,
	"quality_preset": "medium",
	"fullscreen": false,
	"subtitles": true,
}

var _config := ConfigFile.new()
var _settings: Dictionary = {}


func _ready() -> void:
	_settings = DEFAULT_SETTINGS.duplicate(true)
	load_from_disk()


func load_from_disk() -> void:
	var err := _config.load(SAVE_PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("SaveSystem: could not read %s (error %d)." % [SAVE_PATH, err])
	for key: String in DEFAULT_SETTINGS:
		_settings[key] = _config.get_value(SETTINGS_SECTION, key, DEFAULT_SETTINGS[key])


func save_to_disk() -> bool:
	for key: String in _settings:
		_config.set_value(SETTINGS_SECTION, key, _settings[key])
	var err := _config.save(SAVE_PATH)
	if err != OK:
		push_error("SaveSystem: could not write %s (error %d)." % [SAVE_PATH, err])
		return false
	return true


func get_setting(key: String, fallback: Variant = null) -> Variant:
	if _settings.has(key):
		return _settings[key]
	return fallback


func set_setting(key: String, value: Variant, persist: bool = true) -> void:
	if _settings.get(key) == value:
		return
	_settings[key] = value
	settings_changed.emit()
	if persist:
		save_to_disk()


# --- Progress helpers -------------------------------------------------------

func set_progress(key: String, value: Variant) -> void:
	_config.set_value(PROGRESS_SECTION, key, value)
	save_to_disk()


func get_progress(key: String, fallback: Variant = null) -> Variant:
	return _config.get_value(PROGRESS_SECTION, key, fallback)


func has_progress(key: String) -> bool:
	return _config.has_section_key(PROGRESS_SECTION, key)


func clear_progress() -> void:
	_config.remove_section(PROGRESS_SECTION)
	save_to_disk()
