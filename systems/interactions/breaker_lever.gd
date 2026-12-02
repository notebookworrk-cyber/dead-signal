class_name BreakerLever
extends Interactable
## One breaker lever in the relay cabinet. The panel owns the sequence; the
## lever only reports that it was thrown.

signal thrown(lever: BreakerLever)

const AUDIO_CLANK := preload("res://assets/audio/impact_clank.wav")

@export var lever_index: int = 1
@export var lever_label: String = "1"

var is_on: bool = false

@onready var _pivot: Node3D = $Pivot
@onready var _label: Label3D = $Label


func _ready() -> void:
	super()
	add_to_group(&"breaker_levers")
	_label.text = lever_label
	prompt_text = "THROW BREAKER %s" % lever_label
	_apply_visual(false, false)


func interaction_prompt() -> String:
	if is_on:
		return "BREAKER %s ENGAGED" % lever_label
	if not can_interact():
		return "CABINET SEALED"
	return prompt_text


func _on_interact(_actor: Node) -> bool:
	if is_on:
		return false
	is_on = true
	_apply_visual(true, true)
	AudioManager.play_at(AUDIO_CLANK, global_position, -6.0, 0.95)
	thrown.emit(self)
	return true


## Cleared by the panel after a wrong sequence.
func reset() -> void:
	if not is_on:
		return
	is_on = false
	_apply_visual(false, true)


## Restores an already powered save without emitting `thrown`.
func force_on() -> void:
	is_on = true
	_apply_visual(true, false)


func _apply_visual(on: bool, animate: bool) -> void:
	var target := 0.95 if on else 0.0
	if animate:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(_pivot, "rotation:x", target, 0.16)
	else:
		_pivot.rotation.x = target
	_label.modulate = Color(0.42, 0.95, 0.76, 1.0) if on else Color(0.78, 0.84, 0.82, 1.0)
