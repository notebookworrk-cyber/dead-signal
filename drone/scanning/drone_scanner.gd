class_name DroneScanner
extends Node3D
## Scan cone for the scout drone.
##
## A scan is a timed pulse: once started it completes even if the drone moves,
## then reveals every scan target that was inside the cone and had clear line of
## sight at the moment of activation. That keeps the result readable (no partial
## progress bookkeeping per target) and makes positioning the drone the actual
## player decision.

signal scan_started
signal scan_progress(progress: float)
signal scan_completed(targets: Array)
signal scan_failed(reason: String)

@export var scan_range: float = 18.0
@export var cone_half_angle_deg: float = 32.0
@export var duration: float = 1.1
@export var cooldown: float = 1.4
@export var camera_path: NodePath

var _camera: Camera3D
var _pending: Array[ScanTarget] = []
var _progress: float = 0.0
var _scanning: bool = false
var _cooldown_left: float = 0.0


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D


func is_scanning() -> bool:
	return _scanning


func progress() -> float:
	return _progress


func can_start() -> bool:
	return not _scanning and _cooldown_left <= 0.0


func request_scan() -> bool:
	if not can_start():
		scan_failed.emit("SCANNER RECHARGING")
		return false
	_pending = _collect_targets()
	_scanning = true
	_progress = 0.0
	_spawn_pulse()
	scan_started.emit()
	return true


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if not _scanning:
		return
	_progress = minf(_progress + delta / maxf(duration, 0.05), 1.0)
	scan_progress.emit(_progress)
	if _progress >= 1.0:
		_finish_scan()


func _finish_scan() -> void:
	_scanning = false
	_cooldown_left = cooldown
	_progress = 0.0
	var found := _pending.duplicate()
	_pending.clear()
	for target in found:
		target.reveal()
	scan_completed.emit(found)


func _collect_targets() -> Array[ScanTarget]:
	var result: Array[ScanTarget] = []
	var camera := _resolve_camera()
	if camera == null:
		return result
	var origin := global_position
	var forward := -camera.global_transform.basis.z
	var min_dot := cos(deg_to_rad(cone_half_angle_deg))
	for node in get_tree().get_nodes_in_group(&"scan_targets"):
		var target := node as ScanTarget
		if target == null or not target.can_scan():
			continue
		var to_target := target.global_position + Vector3.UP * 0.5 - origin
		var distance := to_target.length()
		if distance <= 0.05 or distance > scan_range:
			continue
		if forward.dot(to_target / distance) < min_dot:
			continue
		if not _has_line_of_sight(origin, target.global_position + Vector3.UP * 0.5):
			continue
		result.append(target)
	return result


func _resolve_camera() -> Camera3D:
	if is_instance_valid(_camera):
		return _camera
	var drone := get_parent() as ScoutDrone
	return drone.get_camera() if drone != null else null


func _has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1 << 0  # World
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_position: Vector3 = hit.position
	return hit_position.distance_to(to) < 0.75


func _spawn_pulse() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.965
	torus.outer_radius = 1.0
	torus.rings = 56
	torus.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.4, 0.95, 0.88, 0.6)
	material.emission_enabled = true
	material.emission = Color(0.35, 0.95, 0.85)
	material.emission_energy_multiplier = 2.5
	torus.material = material

	var pulse := MeshInstance3D.new()
	pulse.mesh = torus
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.top_level = true
	get_parent().add_child(pulse)
	pulse.global_position = Vector3(global_position.x, 0.06, global_position.z)
	pulse.scale = Vector3.ONE * 0.6

	var tween := pulse.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pulse, "scale", Vector3(scan_range, 1.0, scan_range), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.6)
	tween.chain().tween_callback(pulse.queue_free)

	var flash := OmniLight3D.new()
	flash.light_color = Color(0.4, 0.95, 0.88)
	flash.light_energy = 2.2
	flash.omni_range = 10.0
	pulse.add_child(flash)
	var flash_tween := flash.create_tween()
	flash_tween.tween_property(flash, "light_energy", 0.0, 0.5)
	flash_tween.tween_callback(flash.queue_free)
