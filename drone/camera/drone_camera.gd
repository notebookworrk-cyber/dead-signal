class_name DroneCameraRig
extends Node3D
## Chase camera for the scout drone.
##
## Same orbit rules as the character camera (raw mouse yaw, pitch on a
## SpringArm3D so walls shorten the arm) but a shorter arm and a wider FOV so the
## player can read the space ahead. Input is only accepted while the drone owns
## control, so both cameras can stay alive without fighting over the mouse.

@export_group("Look")
@export var mouse_sensitivity: float = 0.25
@export var gamepad_sensitivity: float = 115.0
@export var pitch_min: float = -78.0
@export var pitch_max: float = 34.0
@export var invert_y: bool = false

@export_group("Rig")
@export var follow_height: float = 0.18
@export var position_smoothing: float = 18.0
@export var spring_length: float = 2.5
@export var default_fov: float = 82.0

@export_group("References")
@export var spring_arm_path: NodePath
@export var camera_path: NodePath

var yaw: float = 0.0
var pitch: float = 17.0

var _spring_arm: SpringArm3D
var _camera: Camera3D
var _target: Node3D


func _ready() -> void:
	_spring_arm = get_node_or_null(spring_arm_path) as SpringArm3D
	_camera = get_node_or_null(camera_path) as Camera3D
	if _spring_arm != null:
		_spring_arm.spring_length = spring_length
		_spring_arm.collision_mask = 1 << 0  # World
		_spring_arm.margin = 0.12
	if _camera != null:
		_camera.fov = default_fov
		_camera.near = 0.05
	_sync_from_settings()
	SaveSystem.settings_changed.connect(_sync_from_settings)
	_apply_rotation()


func _sync_from_settings() -> void:
	mouse_sensitivity = float(SaveSystem.get_setting("mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(SaveSystem.get_setting("invert_camera_y", invert_y))


func bind_target(target: Node3D) -> void:
	_target = target
	snap_to_target(target)


func snap_to_target(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	global_position = target.global_position + Vector3.UP * follow_height
	_apply_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.control_mode != GameManager.ControlMode.DRONE:
		return
	if InputGuard.event_is_phantom(event):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		# pitch is stored in degrees; a radian delta made vertical aim crawl.
		var pitch_delta := motion.relative.y * mouse_sensitivity
		pitch += -pitch_delta if invert_y else pitch_delta
		pitch = clampf(pitch, pitch_min, pitch_max)
		_apply_rotation()
	elif event.is_action_pressed(&"camera_reset"):
		yaw = 0.0
		pitch = 17.0
		_apply_rotation()


func _process(delta: float) -> void:
	if GameManager.control_mode == GameManager.ControlMode.DRONE:
		var stick := InputGuard.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		if stick.length_squared() > 0.0001:
			yaw -= deg_to_rad(stick.x * gamepad_sensitivity * delta)
			var pitch_delta := stick.y * gamepad_sensitivity * delta
			pitch += -pitch_delta if invert_y else pitch_delta
			pitch = clampf(pitch, pitch_min, pitch_max)
			_apply_rotation()
	_follow_target(delta)


func _follow_target(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var lead := Vector3.ZERO
	if _target is CharacterBody3D:
		lead = (_target as CharacterBody3D).velocity * 0.12
		lead.y = 0.0
	var goal := _target.global_position + Vector3.UP * follow_height + lead
	var weight := 1.0 - exp(-position_smoothing * delta)
	global_position = global_position.lerp(goal, weight)


func _apply_rotation() -> void:
	rotation.y = yaw
	if _spring_arm != null:
		_spring_arm.rotation.x = -deg_to_rad(pitch)


func get_yaw() -> float:
	return yaw


func get_camera() -> Camera3D:
	return _camera
