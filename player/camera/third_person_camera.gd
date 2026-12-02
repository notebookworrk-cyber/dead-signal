class_name ThirdPersonCamera
extends Node3D
## Third-person orbit camera.
##
## Lives outside the player's rotation (top_level) and eases toward the player
## position, so the character can turn instantly without dragging the view.
## Pitch is applied on the SpringArm3D, which also handles wall collision.
## Mouse look is raw (no smoothing) so aiming and drone scanning stay precise.

@export_group("Look")
@export var mouse_sensitivity: float = 0.25
@export var gamepad_sensitivity: float = 110.0
@export var pitch_min: float = -65.0
@export var pitch_max: float = 55.0
@export var invert_y: bool = false

@export_group("Rig")
@export var follow_height: float = 1.45
@export var position_smoothing: float = 14.0
@export var shoulder_offset: float = 0.28
@export var spring_length: float = 4.0
@export var default_fov: float = 72.0

@export_group("Aiming")
## Field of view while the aim action is held.
@export var aim_fov: float = 54.0
## The camera slides further over the shoulder when aiming so the crosshair is
## not blocked by the character.
@export var aim_shoulder_offset: float = 0.46
@export var aim_spring_length: float = 2.4
@export var aim_smoothing: float = 13.0

@export_group("Recoil")
## Degrees the view is pushed up per shot; it decays back at `recoil_recovery`.
@export var recoil_recovery: float = 9.0

@export_group("References")
@export var spring_arm_path: NodePath
@export var camera_path: NodePath

var yaw: float = 0.0
var pitch: float = 12.0

var _spring_arm: SpringArm3D
var _camera: Camera3D
var _target: Node3D
var _yaw_input: float = 0.0
var _pitch_input: float = 0.0
var _aiming: bool = false
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0


func _ready() -> void:
	_spring_arm = get_node_or_null(spring_arm_path) as SpringArm3D
	_camera = get_node_or_null(camera_path) as Camera3D
	if _spring_arm != null:
		_spring_arm.spring_length = spring_length
		_spring_arm.position.x = shoulder_offset
		_spring_arm.collision_mask = 1 << 0  # World
		_spring_arm.margin = 0.15
	if _camera != null:
		_camera.fov = default_fov
		_camera.near = 0.05
	_sync_from_settings()
	SaveSystem.settings_changed.connect(_sync_from_settings)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_rotation()
	if get_parent() is Node3D:
		bind_target(get_parent() as Node3D)


func _sync_from_settings() -> void:
	mouse_sensitivity = float(SaveSystem.get_setting("mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(SaveSystem.get_setting("invert_camera_y", invert_y))


func bind_target(target: Node3D) -> void:
	_target = target
	if is_instance_valid(_target):
		global_position = _target.global_position + Vector3.UP * follow_height


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.control_mode != GameManager.ControlMode.ON_FOOT:
		return
	if InputGuard.event_is_phantom(event):
		return
	if event is InputEventMouseMotion and GameManager.state == GameManager.State.PLAYING:
		# Re-capture the cursor if it was released (alt-tab, focus loss) so a
		# horizontal drag always turns the view instead of silently doing nothing.
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var motion := event as InputEventMouseMotion
		yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		# `pitch` is stored in degrees (see _apply_rotation), so the delta must
		# not be converted to radians or vertical aim crawls.
		var pitch_delta := motion.relative.y * mouse_sensitivity
		pitch += -pitch_delta if invert_y else pitch_delta
		pitch = clampf(pitch, pitch_min, pitch_max)
		_apply_rotation()
	elif event.is_action_pressed(&"camera_reset"):
		yaw = 0.0
		pitch = 12.0
		_apply_rotation()


func _process(delta: float) -> void:
	if GameManager.control_mode == GameManager.ControlMode.ON_FOOT:
		# The cursor can be released by any focus change (alt-tab, overlay). Grab
		# it again while the run is live so look input is never silently dead.
		if GameManager.state == GameManager.State.PLAYING \
				and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var stick := InputGuard.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		if stick.length_squared() > 0.0001:
			yaw -= deg_to_rad(stick.x * gamepad_sensitivity * delta)
			# pitch is in degrees, right stick in deg/second.
			var pitch_delta := stick.y * gamepad_sensitivity * delta
			pitch += -pitch_delta if invert_y else pitch_delta
			pitch = clampf(pitch, pitch_min, pitch_max)
			_apply_rotation()
	_follow_target(delta)
	_update_aim_rig(delta)
	_decay_recoil(delta)


## Called by `PlayerCombat` when the aim action is pressed or released.
func set_aiming(value: bool) -> void:
	if _aiming == value:
		return
	_aiming = value
	if _camera != null:
		_update_aim_rig(1.0)


func is_aiming() -> bool:
	return _aiming


## Adds a view kick. Positive pitch pushes the aim up; the offset decays on its
## own so recoil never permanently steals the player's camera.
func kick(pitch_degrees: float, yaw_degrees: float = 0.0) -> void:
	_recoil_pitch = clampf(_recoil_pitch + pitch_degrees, -6.0, 18.0)
	_recoil_yaw += yaw_degrees
	_apply_rotation()


func _update_aim_rig(delta: float) -> void:
	if _camera == null or _spring_arm == null:
		return
	var weight := 1.0 - exp(-aim_smoothing * maxf(delta, 0.0))
	var target_fov := aim_fov if _aiming else default_fov
	var target_shoulder := aim_shoulder_offset if _aiming else shoulder_offset
	var target_length := aim_spring_length if _aiming else spring_length
	_camera.fov = lerpf(_camera.fov, target_fov, weight)
	_spring_arm.position.x = lerpf(_spring_arm.position.x, target_shoulder, weight)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_length, weight)


func _decay_recoil(delta: float) -> void:
	if is_zero_approx(_recoil_pitch) and is_zero_approx(_recoil_yaw):
		return
	var weight := 1.0 - exp(-recoil_recovery * delta)
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, weight)
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, weight)
	if absf(_recoil_pitch) < 0.01:
		_recoil_pitch = 0.0
	if absf(_recoil_yaw) < 0.01:
		_recoil_yaw = 0.0
	_apply_rotation()


func _follow_target(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var goal := _target.global_position + Vector3.UP * follow_height
	var weight := 1.0 - exp(-position_smoothing * delta)
	global_position = global_position.lerp(goal, weight)


func _apply_rotation() -> void:
	rotation.y = yaw + deg_to_rad(_recoil_yaw)
	if _spring_arm != null:
		_spring_arm.rotation.x = -deg_to_rad(pitch - _recoil_pitch)


func get_yaw() -> float:
	return yaw


## Camera pitch in degrees (positive looks down). The sidearm viewmodel mirrors
## it so the barrel follows the crosshair instead of staying level.
func get_pitch() -> float:
	return pitch


func get_camera() -> Camera3D:
	return _camera


func is_first_person_available() -> bool:
	return _camera != null
