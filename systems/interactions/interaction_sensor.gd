class_name InteractionSensor
extends Node3D
## Points at interactables from the player's chest along the camera aim.
##
## Lives under the player rather than the camera so "range" is measured from the
## character (the camera sits several metres behind), while the aim direction is
## still exactly what the crosshair looks at. It only runs while on foot and
## unpaused, so the drone's own `interact` binding never double-fires.

signal focus_changed(target: Interactable)

## Chest height above the player origin; set by the scene transform too.
@export var range: float = 3.6
@export var camera_path: NodePath
@export var ray_mask: int = 1 | (1 << 3)  # World + Interactable

var _camera: Camera3D
var _focus: Interactable = null
var _hold: float = 0.0
var _holding: bool = false
var _press_queued: bool = false


func _ready() -> void:
	add_to_group(&"interaction_sensors")
	_camera = get_node_or_null(camera_path) as Camera3D


func _process(delta: float) -> void:
	if not _is_active():
		_clear_focus()
		return
	_refresh_focus()
	_update_input(delta)


## Single-press interactions are event driven so a press is never lost between
## frames; holding still works off the polled action state below.
func _unhandled_input(event: InputEvent) -> void:
	if not _is_active():
		return
	if InputGuard.event_is_phantom(event):
		return
	if event.is_action_pressed(&"interact") and not event.is_echo():
		_press_queued = true


func _is_active() -> bool:
	return GameManager.state == GameManager.State.PLAYING \
		and GameManager.control_mode == GameManager.ControlMode.ON_FOOT


func _refresh_focus() -> void:
	var hit := _raycast()
	var target: Interactable = null
	if not hit.is_empty():
		target = _resolve(hit.get("collider"))
	if target != _focus:
		_focus = target
		_hold = 0.0
		_holding = false
		focus_changed.emit(_focus)


func _raycast() -> Dictionary:
	var camera := _resolve_camera()
	if camera == null:
		return {}
	var forward := -camera.global_transform.basis.z
	var from := global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * range, ray_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var space := get_world_3d().direct_space_state
	return space.intersect_ray(query)


func _resolve(collider: Variant) -> Interactable:
	var node := collider as Node
	while node != null:
		var interactable := node as Interactable
		if interactable != null:
			return interactable
		node = node.get_parent()
	return null


func _resolve_camera() -> Camera3D:
	if is_instance_valid(_camera):
		return _camera
	if is_inside_tree():
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player != null:
			_camera = player.get_node_or_null("CameraRig/SpringArm/Camera") as Camera3D
	return _camera


func _update_input(delta: float) -> void:
	if _focus == null:
		_press_queued = false
		return
	var pressed := _press_queued or Input.is_action_just_pressed(&"interact")
	_press_queued = false
	if not _focus.can_interact():
		_hold = 0.0
		_holding = false
		if pressed:
			_focus.denied(_actor())
		return

	var duration := maxf(_focus.hold_seconds, 0.0)
	if duration <= 0.0:
		_hold = 0.0
		if pressed:
			_focus.interact(_actor())
		return

	if InputGuard.is_pressed(&"interact"):
		_holding = true
		_hold = minf(_hold + delta, duration)
		if _hold >= duration:
			_hold = 0.0
			_holding = false
			_focus.interact(_actor())
	elif _holding:
		_holding = false
		_hold = 0.0


func _actor() -> Node:
	if is_inside_tree():
		var player := get_tree().get_first_node_in_group(&"player")
		if player != null:
			return player
	return self


func _clear_focus() -> void:
	_press_queued = false
	if _focus == null:
		return
	_focus = null
	_hold = 0.0
	_holding = false
	focus_changed.emit(null)


# --- Read-only state for the HUD -------------------------------------------

func has_focus() -> bool:
	return _focus != null


func focus_target() -> Interactable:
	return _focus


func focus_prompt() -> String:
	return _focus.interaction_prompt() if _focus != null else ""


func focus_blocked() -> bool:
	return _focus != null and _focus.is_blocked()


func focus_hold_seconds() -> float:
	return _focus.hold_seconds if _focus != null else 0.0


func hold_ratio() -> float:
	if _focus == null:
		return 0.0
	var duration := maxf(_focus.hold_seconds, 0.001)
	return clampf(_hold / duration, 0.0, 1.0)
