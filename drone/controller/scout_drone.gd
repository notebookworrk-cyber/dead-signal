class_name ScoutDrone
extends CharacterBody3D
## Scout drone flight actor.
##
## Deliberately not a rigid body: a CharacterBody3D with custom velocity gives
## predictable, responsive hovering that suits a scout tool. The drone only reads
## input while `active`; DroneSystem owns deploy/recall and freezes it otherwise.
## Rotor nodes are found by name from the imported GLB, so the model can be
## swapped without code changes as long as it keeps `Rotor_*` nodes.

signal boost_changed(boosting: bool)

@export_group("Flight")
@export var cruise_speed: float = 7.0
@export var boost_speed: float = 11.0
@export var vertical_speed: float = 3.6
@export var acceleration: float = 13.0
@export var min_altitude: float = 0.35
@export var max_altitude: float = 55.0
@export var rotor_spin_speed: float = 46.0

@export_group("References")
@export var model_path: NodePath
@export var camera_rig_path: NodePath
@export var motor_path: NodePath

var active: bool = false
var follow_target: Node3D = null
var _boost: bool = false
var _model: Node3D
var _camera_rig: Node3D
var _motor: AudioStreamPlayer3D
var _rotors: Array[Node3D] = []
var _hover_time: float = 0.0
var _last_move_yaw: float = 0.0


func _ready() -> void:
	add_to_group(&"scout_drone")
	collision_layer = 1 << 2  # Drone
	collision_mask = 1 << 0   # World
	_model = get_node_or_null(model_path) as Node3D
	_camera_rig = get_node_or_null(camera_rig_path) as Node3D
	_motor = get_node_or_null(motor_path) as AudioStreamPlayer3D
	_collect_rotors()
	_prepare_motor_loop()
	_last_move_yaw = rotation.y


func _collect_rotors() -> void:
	_rotors.clear()
	if _model == null:
		return
	for node in _model.find_children("*", "Node3D", true, false):
		if String(node.name).begins_with("Rotor_"):
			_rotors.append(node as Node3D)


func _prepare_motor_loop() -> void:
	if _motor == null:
		return
	var stream := _motor.stream as AudioStreamWAV
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * float(stream.mix_rate))


func set_active(value: bool) -> void:
	active = value
	if not active:
		velocity = Vector3.ZERO
		_boost = false
		boost_changed.emit(false)
		if _motor != null:
			_motor.stop()
		return
	if _motor != null:
		_motor.volume_db = -9.0
		_motor.pitch_scale = 1.0
		if not _motor.playing:
			_motor.play()


func is_boosting() -> bool:
	return _boost


func rotor_count() -> int:
	return _rotors.size()


## Follow mode: hover above the player, ignoring flight input until disabled.
func set_follow_target(target: Node3D) -> void:
	follow_target = target
	if target == null:
		velocity = Vector3.ZERO


func get_camera_rig() -> DroneCameraRig:
	return _camera_rig as DroneCameraRig


func get_camera() -> Camera3D:
	var rig := get_camera_rig()
	return rig.get_camera() if rig != null else null


func _physics_process(delta: float) -> void:
	_hover_time += delta
	_spin_rotors(delta)
	if not active:
		velocity = velocity.move_toward(Vector3.ZERO, acceleration * 2.0 * delta)
		_apply_visuals(delta)
		return

	if follow_target != null:
		_process_follow(delta)
		return

	var input := InputGuard.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var yaw := _read_camera_yaw()
	var direction := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	var wants_boost := InputGuard.is_pressed(&"sprint")
	if wants_boost != _boost:
		_boost = wants_boost
		boost_changed.emit(_boost)

	var speed := boost_speed if _boost else cruise_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var vertical_input := 0.0
	if InputGuard.is_pressed(&"jump"):
		vertical_input += 1.0
	if InputGuard.is_pressed(&"crouch"):
		vertical_input -= 1.0
	velocity.y = move_toward(velocity.y, vertical_input * vertical_speed, acceleration * delta)

	move_and_slide()
	_keep_inside_altitude()

	if direction.length_squared() > 0.001:
		_last_move_yaw = atan2(-direction.x, -direction.z)
	var target_yaw := _last_move_yaw if direction.length_squared() > 0.001 else yaw
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-7.0 * delta))
	_apply_visuals(delta)
	_update_motor()


func _read_camera_yaw() -> float:
	var rig := get_camera_rig()
	return rig.get_yaw() if rig != null else rotation.y


func _process_follow(delta: float) -> void:
	if not is_instance_valid(follow_target):
		follow_target = null
		return
	var goal := follow_target.global_position + Vector3.UP * 3.2
	var desired := (goal - global_position) * 1.6
	desired = desired.limit_length(9.0)
	velocity = velocity.move_toward(desired, acceleration * delta)
	move_and_slide()
	_keep_inside_altitude()
	rotation.y = lerp_angle(rotation.y, _read_camera_yaw(), 1.0 - exp(-5.0 * delta))
	_apply_visuals(delta)
	_update_motor()


func _keep_inside_altitude() -> void:
	if global_position.y < min_altitude:
		global_position.y = min_altitude
		velocity.y = maxf(velocity.y, 0.0)
	elif global_position.y > max_altitude:
		global_position.y = max_altitude
		velocity.y = minf(velocity.y, 0.0)


func _spin_rotors(delta: float) -> void:
	if _rotors.is_empty():
		return
	var spin := rotor_spin_speed * delta * (1.35 if _boost else 1.0)
	for rotor in _rotors:
		rotor.rotate_y(spin)


func _apply_visuals(delta: float) -> void:
	if _model == null:
		return
	var local_velocity := global_transform.basis.inverse() * velocity
	var target_pitch := clampf(local_velocity.z * 0.028, -0.18, 0.18)
	var target_roll := clampf(-local_velocity.x * 0.055, -0.32, 0.32)
	_model.rotation.x = lerp_angle(_model.rotation.x, target_pitch, 1.0 - exp(-6.0 * delta))
	_model.rotation.z = lerp_angle(_model.rotation.z, target_roll, 1.0 - exp(-6.0 * delta))
	_model.position.y = sin(_hover_time * 2.3) * 0.018


func _update_motor() -> void:
	if _motor == null or not _motor.playing:
		return
	var speed_ratio := clampf(Vector2(velocity.x, velocity.z).length() / boost_speed, 0.0, 1.0)
	_motor.pitch_scale = 0.92 + speed_ratio * 0.38
	_motor.volume_db = -9.0 + speed_ratio * 3.0


## Snaps the drone to a launch position without touching the player.
func launch_from(world_position: Vector3, yaw: float) -> void:
	global_position = world_position
	rotation.y = yaw
	_last_move_yaw = yaw
	velocity = Vector3.ZERO
	if _model != null:
		_model.scale = Vector3.ONE * 0.72
		var tween := _model.create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_model, "scale", Vector3.ONE, 0.24)
	var rig := get_camera_rig()
	if rig != null:
		rig.snap_to_target(self)
