class_name BreakerPanel
extends Node3D
## Relay cabinet controller.
##
## The shutter is a separate interactable that asks the panel to open. Once open
## the four levers become usable. The panel validates the order (3-1-4-2), trips
## and resets on a mistake, and restores the district feed on success.

signal power_restored

const AUDIO_CLANK := preload("res://assets/audio/impact_clank.wav")
const AUDIO_CHECKPOINT := preload("res://assets/audio/checkpoint.wav")
const SEQUENCE: Array[int] = [3, 1, 4, 2]
const SHUTTER_TRAVEL := 0.95

@export var power_flag: StringName = &"power_restored"
@export var required_flags: PackedStringArray = ["feeder_map", "shed_terminal_read"]
@export var checkpoint_id: StringName = &"relay_shed_power"
@export var restore_position: Vector3 = Vector3(12.0, 0.2, -60.0)
@export var sequence_hint: String = "3 · 1 · 4 · 2"

var _levers: Array[BreakerLever] = []
var _progress: Array[int] = []
var _open: bool = false
var _powered: bool = false
var _tripping: bool = false

@onready var _shutter: Node3D = $Shutter
@onready var _shutter_interact: CabinetShutter = $Shutter/Interact


func _ready() -> void:
	for node: Node in find_children("*", "", true, false):
		var lever := node as BreakerLever
		if lever != null:
			_levers.append(lever)
	_levers.sort_custom(func(a: BreakerLever, b: BreakerLever) -> bool: return a.lever_index < b.lever_index)
	for lever: BreakerLever in _levers:
		lever.set_interactable_enabled(false)
		lever.thrown.connect(_on_lever_thrown)
	if ProgressState.has_flag(power_flag):
		_restore_powered_state()


func is_open() -> bool:
	return _open


func is_powered() -> bool:
	return _powered


func can_unlock() -> bool:
	for flag: String in required_flags:
		if not ProgressState.has_flag(StringName(flag)):
			return false
	return true


func locked_prompt() -> String:
	if not ProgressState.has_flag(&"shed_terminal_read"):
		return "SEALED — MAINTENANCE LOG REQUIRED"
	if not ProgressState.has_flag(&"feeder_map"):
		return "SEALED — FEEDER MAP REQUIRED"
	return "SEALED — CABINET JAMMED"


## Called by the shutter interactable once its gates pass.
func open_cabinet() -> bool:
	if _open or not can_unlock():
		return false
	_open = true
	_shutter_interact.set_interactable_enabled(false)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_shutter, "position:y", _shutter.position.y + SHUTTER_TRAVEL, 0.55)
	for lever: BreakerLever in _levers:
		lever.set_interactable_enabled(true)
	AudioManager.play_at(AUDIO_CLANK, global_position, -4.0, 0.85)
	ProgressState.emit_notice("BREAKER CABINET OPEN — THROW %s" % sequence_hint, 4.0)
	return true


func _on_lever_thrown(lever: BreakerLever) -> void:
	if _powered or _tripping:
		return
	_progress.append(lever.lever_index)
	var index := _progress.size() - 1
	if index >= SEQUENCE.size() or SEQUENCE[index] != lever.lever_index:
		_trip()
		return
	if _progress.size() == SEQUENCE.size():
		_restore_power()


func _trip() -> void:
	_tripping = true
	ProgressState.emit_notice("BREAKER TRIPPED — SEQUENCE RESET", 3.5)
	AudioManager.play_at(AUDIO_CLANK, global_position, -2.0, 0.72)
	await get_tree().create_timer(0.4).timeout
	_progress.clear()
	for lever: BreakerLever in _levers:
		lever.reset()
	_tripping = false


func _restore_power() -> void:
	if _powered:
		return
	_powered = true
	ProgressState.set_flag(power_flag, true)
	ProgressState.add_log(
		"power_restored",
		"DISTRICT FEED RESTORED",
		"Breakers %s closed in order. The relay shed is live again and the district grid is holding." % sequence_hint
	)
	ProgressState.emit_notice("DISTRICT FEED RESTORED", 5.0)
	GameManager.set_checkpoint(checkpoint_id, restore_position)
	AudioManager.play_ui(AUDIO_CHECKPOINT, -4.0)
	AudioManager.play_at(AUDIO_CLANK, global_position, -2.0, 1.05)
	power_restored.emit()


## Save restore: cabinet already solved.
func _restore_powered_state() -> void:
	_powered = true
	_open = true
	_shutter.position.y += SHUTTER_TRAVEL
	_shutter_interact.set_interactable_enabled(false)
	for lever: BreakerLever in _levers:
		lever.force_on()
		lever.set_interactable_enabled(false)
