class_name PlayerController
extends CharacterBody3D
## Third-person player controller.
##
## Movement is camera-relative, acceleration-based and deliberately tight:
## input is read every physics frame, horizontal velocity is eased toward the
## target, and the visual model turns toward travel direction independently of
## the collision capsule. The camera rig is a sibling node driven by its own
## script, so mouse look never waits on movement.

signal footstep(speed: float)
signal jumped
signal landed(impact_speed: float)
signal state_changed(moving: bool, sprinting: bool, airborne: bool)

@export_group("Movement")
@export var walk_speed: float = 3.1
@export var sprint_speed: float = 5.4
@export var crouch_speed: float = 1.6
@export var acceleration: float = 14.0
@export var deceleration: float = 18.0
@export var air_control: float = 0.28
@export var jump_velocity: float = 6.0
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
## Walk speed multiplier while the aim action is held.
@export var aim_speed_scale: float = 0.55

@export_group("References")
@export var camera_rig_path: NodePath
@export var model_path: NodePath

const STRIDE_LENGTH := 0.78
const SPRINT_STRIDE_LENGTH := 1.05
const MIN_FOOTSTEP_SPEED := 0.6
const JUMP_START_CLIP := &"UAL_Jump_Start"
const JUMP_LAND_CLIP := &"UAL_Jump_Land"

var current_speed: float = 0.0
var is_sprinting: bool = false
var is_crouching: bool = false
## Set by PlayerCombat while the aim action is held: the body squares up to the
## camera and movement is slowed.
var combat_aiming: bool = false

var _control_enabled: bool = true

var _gravity: float = 18.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _last_emit_state := Vector3.ZERO
var _model: Node3D
var _rig: Node
var _camera_rig: Node3D
var _step_phase: float = 0.0
var _fall_speed: float = 0.0


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = 1 << 1  # Player
	collision_mask = 1 << 0  # World
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 18.0))
	_model = get_node_or_null(model_path) as Node3D
	_camera_rig = get_node_or_null(camera_rig_path) as Node3D
	# Locomotion lives on the model root; the nested "Rig" only holds bones.
	_rig = _model if _model != null else null
	GameManager.register_player(self)


func _unhandled_input(event: InputEvent) -> void:
	if InputGuard.event_is_phantom(event):
		return
	if _control_enabled and event.is_action_pressed(&"jump"):
		_jump_buffer_timer = jump_buffer_time


## DroneSystem freezes the character while the drone is piloted.
func set_control_enabled(enabled: bool) -> void:
	_control_enabled = enabled
	if not enabled:
		is_sprinting = false
		is_crouching = false
		_jump_buffer_timer = 0.0


func _physics_process(delta: float) -> void:
	_read_input_state()
	_apply_gravity(delta)
	_apply_horizontal_movement(delta)
	_apply_jump(delta)
	move_and_slide()
	_update_landing()
	_update_animation(delta)
	_emit_state_if_changed()


func _read_input_state() -> void:
	if not _control_enabled:
		is_crouching = false
		is_sprinting = false
		return
	is_crouching = InputGuard.is_pressed(&"crouch") and is_on_floor()
	is_sprinting = InputGuard.is_pressed(&"sprint") and not is_crouching


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= _gravity * delta


func _apply_horizontal_movement(delta: float) -> void:
	var input := Vector2.ZERO
	if _control_enabled:
		input = InputGuard.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var direction := _camera_relative_direction(input)
	var target_speed := _target_speed(input.length())

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var target := direction * target_speed
	var rate := acceleration if direction.length_squared() > 0.001 else deceleration
	if not is_on_floor():
		rate *= air_control
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	current_speed = horizontal.length()

	if direction.length_squared() > 0.001 and _model != null:
		var target_yaw := atan2(-direction.x, -direction.z)
		# Aiming wins over movement: the body stays square to the camera so the
		# gun keeps pointing at the crosshair while strafing.
		if combat_aiming:
			target_yaw = _camera_yaw()
		var turn_rate := 18.0 if combat_aiming else 12.0
		_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))
	elif combat_aiming and _model != null:
		var target_yaw := _camera_yaw()
		_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, 1.0 - exp(-18.0 * delta))


func _camera_yaw() -> float:
	if _camera_rig != null and _camera_rig.has_method("get_yaw"):
		return float(_camera_rig.call("get_yaw"))
	return _model.rotation.y


func _camera_relative_direction(input: Vector2) -> Vector3:
	if input.length_squared() < 0.0001:
		return Vector3.ZERO
	var yaw := 0.0
	if _camera_rig != null and _camera_rig.has_method("get_yaw"):
		yaw = _camera_rig.call("get_yaw")
	var basis_yaw := Basis(Vector3.UP, yaw)
	var direction := (basis_yaw * Vector3(input.x, 0.0, input.y)).normalized()
	return direction


func _target_speed(input_strength: float) -> float:
	var speed := walk_speed
	if is_crouching:
		return crouch_speed * clampf(input_strength, 0.0, 1.0)
	if is_sprinting:
		speed = sprint_speed
	elif combat_aiming:
		speed *= aim_speed_scale
	return speed * clampf(input_strength, 0.0, 1.0)


func _apply_jump(delta: float) -> void:
	_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if not _control_enabled:
		return
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_play_rig_action(JUMP_START_CLIP)
		jumped.emit()


func _update_landing() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > 2.0:
		_play_rig_action(JUMP_LAND_CLIP)
		landed.emit(_fall_speed)
	_was_on_floor = on_floor
	_fall_speed = 0.0 if on_floor else absf(velocity.y)


## Sends a one-shot clip name to the model rig so jump start / landing play
## through the same action path as fire and melee.
func _play_rig_action(clip: StringName) -> void:
	if _rig != null and _rig.has_method("play_action"):
		_rig.call("play_action", clip, 0.05)


func _update_animation(delta: float) -> void:
	if _rig == null:
		return
	_rig.call("update_locomotion", current_speed, is_on_floor(), is_sprinting, is_crouching, delta)
	if not is_on_floor() or current_speed < MIN_FOOTSTEP_SPEED:
		_step_phase = 0.0
		return
	var stride := SPRINT_STRIDE_LENGTH if is_sprinting else STRIDE_LENGTH
	_step_phase += current_speed * delta / stride
	if _step_phase >= 1.0:
		_step_phase -= 1.0
		footstep.emit(current_speed)


func _emit_state_if_changed() -> void:
	var packed := Vector3(current_speed, float(is_sprinting), float(not is_on_floor()))
	if packed.is_equal_approx(_last_emit_state):
		return
	_last_emit_state = packed
	state_changed.emit(current_speed > 0.05, is_sprinting, not is_on_floor())


## Called by checkpoints / respawn logic. Resets momentum so the player does
## not slide away from the spawn point.
func teleport_to(world_position: Vector3) -> void:
	global_position = world_position
	velocity = Vector3.ZERO
	_step_phase = 0.0
	reset_physics_interpolation()


func get_camera_yaw() -> float:
	if _camera_rig != null and _camera_rig.has_method("get_yaw"):
		return float(_camera_rig.call("get_yaw"))
	return 0.0
