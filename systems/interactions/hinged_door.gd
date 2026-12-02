class_name HingedDoor
extends Interactable
## Swinging door with a flag-based lock and a status lamp above the frame.
##
## The interaction volume stays put at the doorway; the leaf and its blocking
## body swing on a pivot. While open the blocker is moved off the world layer so
## the player can walk through.

const AUDIO_CLANK := preload("res://assets/audio/impact_clank.wav")

@export var open_angle_deg: float = 100.0
@export var swing_seconds: float = 0.65
@export var locked_prompt: String = "SEALED — ACCESS CODE REQUIRED"
@export var open_prompt: String = "OPEN RELAY SHED"
@export var open_message: String = "RELAY SHED UNLOCKED"
@export var closed_message: String = "RELAY SHED SEALED"

var is_open: bool = false

@onready var _pivot: Node3D = $Pivot
@onready var _blocker: StaticBody3D = $Pivot/Leaf/Blocker
@onready var _lamp: MeshInstance3D = $Lamp

var _lamp_material: StandardMaterial3D


func _ready() -> void:
	super()
	if prompt_text == "INTERACT":
		prompt_text = open_prompt
	_lamp_material = _lamp.material_override.duplicate() as StandardMaterial3D
	_lamp.material_override = _lamp_material
	ProgressState.flag_changed.connect(_on_flag_changed)
	_refresh_lamp()


func _on_flag_changed(flag: StringName, _value: bool) -> void:
	if flag == required_flag:
		_refresh_lamp()


func _refresh_lamp() -> void:
	if _lamp_material == null:
		return
	var unlocked := required_flag == &"" or ProgressState.has_flag(required_flag)
	var color := Color(0.38, 0.95, 0.7) if unlocked else Color(0.95, 0.38, 0.26)
	_lamp_material.albedo_color = color
	_lamp_material.emission = color


func interaction_prompt() -> String:
	if is_open:
		return "CLOSE DOOR"
	if not can_interact():
		return locked_prompt
	return open_prompt


func _can_interact() -> bool:
	return true


func _on_interact(_actor: Node) -> bool:
	set_open(not is_open)
	if is_open:
		ProgressState.emit_notice(open_message, 2.0)
	else:
		ProgressState.emit_notice(closed_message, 1.6)
	return true


func _on_denied(_actor: Node) -> void:
	ProgressState.emit_notice(locked_prompt, 3.0)
	AudioManager.play_at(AUDIO_CLANK, global_position, -12.0)


## Public so save-restore code and captures can set the door without a tween.
func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	_blocker.set_deferred("collision_layer", 0 if value else 1)
	AudioManager.play_at(AUDIO_CLANK, global_position, -5.0, 0.9 if value else 1.1)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_pivot, "rotation:y", deg_to_rad(open_angle_deg) if value else 0.0, swing_seconds)
