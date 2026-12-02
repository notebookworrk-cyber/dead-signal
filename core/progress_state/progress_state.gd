extends Node
## ProgressState
##
## Single in-memory record of everything the player has learned or changed in
## the world: boolean flags, recovered logs and resolved signal codes. Systems
## report progress here instead of talking to each other, and the HUD listens
## to the signals to update objectives, toasts and the field log.
##
## The whole record is persisted through SaveSystem under the `world` progress
## key, so a restart resumes the same puzzle state. Autoloaded as
## `ProgressState`, after `SaveSystem`.

signal flag_changed(flag: StringName, value: bool)
signal log_read(log: Dictionary)
signal notice(text: String, seconds: float)
signal state_changed

const SAVE_KEY := "world"

## Tests turn this off so a smoke run never overwrites a real save file.
var persistence_enabled: bool = true

var _flags: Dictionary = {}
var _logs: Array[Dictionary] = []
var _signals: Dictionary = {}


func _ready() -> void:
	_load_from_save()


# --- Flags -----------------------------------------------------------------

func has_flag(flag: Variant) -> bool:
	return bool(_flags.get(String(flag), false))


func set_flag(flag: Variant, value: bool = true) -> bool:
	var key := String(flag)
	if bool(_flags.get(key, false)) == value:
		return false
	_flags[key] = value
	_persist()
	flag_changed.emit(StringName(key), value)
	return true


func flags() -> Dictionary:
	return _flags.duplicate(true)


# --- Logs ------------------------------------------------------------------

func has_log(log_id: String) -> bool:
	for entry: Dictionary in _logs:
		if String(entry.get("id", "")) == log_id:
			return true
	return false


func add_log(log_id: String, title: String, body: String) -> bool:
	if log_id.is_empty() or has_log(log_id):
		return false
	var entry := {"id": log_id, "title": title, "body": body}
	_logs.append(entry)
	_persist()
	log_read.emit(entry)
	return true


func logs() -> Array[Dictionary]:
	return _logs.duplicate(true)


# --- Signals ---------------------------------------------------------------

func register_signal(code: String, title: String, detail: String = "") -> bool:
	if code.is_empty() or _signals.has(code):
		return false
	_signals[code] = {"title": title, "detail": detail}
	_persist()
	return true


func has_signal_record(code: String) -> bool:
	return _signals.has(code)


func signal_records() -> Dictionary:
	return _signals.duplicate(true)


## Convenience for systems that want a HUD toast without their own reference.
func emit_notice(text: String, seconds: float = 3.0) -> void:
	notice.emit(text, seconds)


# --- Lifecycle -------------------------------------------------------------

func reset() -> void:
	_flags.clear()
	_logs.clear()
	_signals.clear()
	state_changed.emit()


## Snapshot used by tests and by the save file.
func export_state() -> Dictionary:
	return {
		"flags": _flags.duplicate(true),
		"logs": _logs.duplicate(true),
		"signals": _signals.duplicate(true),
	}


func import_state(state: Dictionary) -> void:
	_flags = (state.get("flags", {}) as Dictionary).duplicate(true)
	_logs = []
	var stored_logs: Variant = state.get("logs", [])
	if stored_logs is Array:
		for entry: Variant in stored_logs as Array:
			if entry is Dictionary:
				_logs.append((entry as Dictionary).duplicate(true))
	_signals = (state.get("signals", {}) as Dictionary).duplicate(true)
	state_changed.emit()


func save() -> void:
	SaveSystem.set_progress(SAVE_KEY, export_state())


func _persist() -> void:
	if persistence_enabled:
		save()


func _load_from_save() -> void:
	var stored: Variant = SaveSystem.get_progress(SAVE_KEY, {})
	if stored is Dictionary and not (stored as Dictionary).is_empty():
		import_state(stored as Dictionary)
