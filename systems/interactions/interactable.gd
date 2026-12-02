class_name Interactable
extends Area3D
## Base class for anything the on-foot player can point at and use.
##
## The interaction sensor raycasts against layer 4 ("Interactable") and resolves
## the hit Area3D to one of these. Subclasses override `_on_interact` for their
## behaviour and may override `interaction_prompt` / `_can_interact` for state
## dependent text and gating. Flags are checked automatically so most scenes
## only need a required flag plus a prompt pair.

signal interacted(actor: Node)
signal interaction_denied(actor: Node)

@export var interaction_id: StringName = &""
@export var prompt_text: String = "INTERACT"
## Shown instead of `prompt_text` while a requirement is missing.
@export var blocked_prompt: String = ""
## Seconds the action key must be held. 0 = single press.
@export var hold_seconds: float = 0.0
## Optional world flag that must be set before this can be used.
@export var required_flag: StringName = &""
## Optional world flag that disables this when set.
@export var deny_flag: StringName = &""
@export var enabled: bool = true
@export var one_shot: bool = false

var _used: bool = false
var _progress_state: Node = null


func _ready() -> void:
	collision_layer = 1 << 3  # Interactable
	collision_mask = 0
	monitoring = false
	monitorable = true
	_progress_state = get_node_or_null("/root/ProgressState")


func can_interact() -> bool:
	if not enabled:
		return false
	if one_shot and _used:
		return false
	if required_flag != &"" and _progress_state != null and not _progress_state.has_flag(required_flag):
		return false
	if deny_flag != &"" and _progress_state != null and _progress_state.has_flag(deny_flag):
		return false
	return _can_interact()


func interaction_prompt() -> String:
	if can_interact():
		return prompt_text
	return blocked_prompt if not blocked_prompt.is_empty() else "LOCKED"


## True while the focused prompt should be drawn in the warning colour.
func is_blocked() -> bool:
	return not can_interact()


func interact(actor: Node) -> bool:
	if not can_interact():
		denied(actor)
		return false
	_used = true
	var accepted := _on_interact(actor)
	if accepted:
		interacted.emit(actor)
	return accepted


func denied(actor: Node) -> void:
	_on_denied(actor)
	interaction_denied.emit(actor)


func set_interactable_enabled(value: bool) -> void:
	enabled = value
	collision_layer = (1 << 3) if value else 0


func is_used() -> bool:
	return _used


# --- Overridable hooks -----------------------------------------------------

func _can_interact() -> bool:
	return true


func _on_interact(_actor: Node) -> bool:
	return true


func _on_denied(_actor: Node) -> void:
	pass
