class_name DroneSystem
extends Node3D
## Scout drone orchestration.
##
## Owns the rules that make the drone a decision: deploy/recall, battery drain,
## dock recharge, range limits and the camera hand-off. Flight, scanning and
## battery maths live in their own nodes; this class only coordinates them and
## reports state to the HUD.

signal drone_mode_changed(active: bool)

const SCAN_COST := 7.0
const FLIGHT_DRAIN_PER_SECOND := 0.7
const BOOST_DRAIN_PER_SECOND := 1.5
const AUDIO_CLICK := preload("res://assets/audio/ui_click.wav")
const AUDIO_SIGNAL_LOST := preload("res://assets/audio/signal_lost.wav")
const AUDIO_OBJECTIVE := preload("res://assets/audio/objective.wav")
const AUDIO_PING := preload("res://assets/audio/radar_ping.wav")

@export_group("References")
@export var player_path: NodePath
@export var drone_path: NodePath
@export var dock_path: NodePath
@export var hud_path: NodePath
@export var player_camera_path: NodePath

@export_group("Limits")
@export var weak_range: float = 40.0
@export var max_range: float = 68.0
@export var deploy_min_charge: float = 8.0
@export var recharge_radius: float = 5.0
@export var recharge_per_second: float = 22.0
@export var camera_blend_seconds: float = 0.3

var _player: PlayerController
var _drone: ScoutDrone
var _dock: Node3D
var _hud: GameHUD
var _player_camera: Camera3D
var _scanner: DroneScanner
var _battery: DroneBattery
var _blend_camera: Camera3D
var _deployed: bool = false
var _following: bool = false
var _blending: bool = false
var _charging: bool = false
var _recharge_announced: bool = false
var _low_announced: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_drone = get_node_or_null(drone_path) as ScoutDrone
	_dock = get_node_or_null(dock_path) as Node3D
	_hud = get_node_or_null(hud_path) as GameHUD
	_player_camera = get_node_or_null(player_camera_path) as Camera3D
	if _player == null or _drone == null:
		push_error("DroneSystem: player or drone is missing.")
		return
	_scanner = _drone.get_node_or_null("Scanner") as DroneScanner
	_battery = _drone.get_node_or_null("Battery") as DroneBattery
	_build_blend_camera()
	var rig := _drone.get_camera_rig()
	if rig != null:
		rig.bind_target(_drone)
	_drone.visible = false
	_drone.set_active(false)
	if _scanner != null:
		_scanner.scan_started.connect(_on_scan_started)
		_scanner.scan_completed.connect(_on_scan_completed)
		_scanner.scan_failed.connect(_on_scan_failed)
	if _hud != null:
		_hud.bind_drone(self)
	GameManager.set_control_mode(GameManager.ControlMode.ON_FOOT)


func _build_blend_camera() -> void:
	_blend_camera = Camera3D.new()
	_blend_camera.name = "DroneBlendCamera"
	_blend_camera.near = 0.05
	_blend_camera.far = 600.0
	_blend_camera.current = false
	add_child(_blend_camera)


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.state != GameManager.State.PLAYING:
		return
	if InputGuard.event_is_phantom(event):
		return
	if event.is_action_pressed(&"drone_deploy"):
		if _blending:
			return
		if _deployed:
			recall()
		else:
			deploy()
		get_viewport().set_input_as_handled()
	elif _deployed and event.is_action_pressed(&"drone_scan"):
		request_scan()
		get_viewport().set_input_as_handled()
	elif _deployed and event.is_action_pressed(&"interact"):
		toggle_follow()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _battery == null or _drone == null:
		return
	if not _deployed:
		_charging = _update_dock_recharge(delta)
		return
	_charging = false
	_drain_battery(delta)
	var distance := current_range()
	if _battery.is_empty():
		_auto_recall("BATTERY DEPLETED — DRONE RETURNED")
	elif distance > max_range:
		_auto_recall("SIGNAL LOST — DRONE RETURNED")
	elif _battery.ratio() <= _battery.low_threshold_ratio and not _low_announced:
		_low_announced = true
		_toast("DRONE BATTERY LOW — RETURN TO THE DOCK", 4.0)


func _drain_battery(delta: float) -> void:
	if _battery == null:
		return
	var rate := BOOST_DRAIN_PER_SECOND if _drone.is_boosting() else FLIGHT_DRAIN_PER_SECOND
	_battery.drain(rate * delta)


func _update_dock_recharge(delta: float) -> bool:
	if _dock == null or _player == null or _battery == null:
		return false
	var near_dock := _player.global_position.distance_to(_dock.global_position) <= recharge_radius
	if not near_dock:
		_recharge_announced = false
		return false
	if _battery.ratio() >= 1.0:
		return false
	_battery.recharge(recharge_per_second * delta)
	if not _recharge_announced:
		_recharge_announced = true
		_toast("SCOUT DRONE RECHARGING", 3.0)
	return true


# --- Public actions ---------------------------------------------------------

func deploy() -> bool:
	if _deployed or _blending or _drone == null or _player == null:
		return false
	if _battery != null and _battery.charge < deploy_min_charge:
		_toast("DRONE CHARGE TOO LOW — RECHARGE AT THE DOCK", 4.0)
		AudioManager.play_ui(AUDIO_CLICK, -8.0)
		return false
	_deployed = true
	_following = false
	_low_announced = false
	var yaw := _player.get_camera_yaw()
	var forward := Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -1.0)
	var launch_position := _player.global_position + Vector3.UP * 2.25 + forward * 1.15
	_drone.launch_from(launch_position, yaw)
	_drone.set_follow_target(null)
	_drone.visible = true
	_drone.set_active(true)
	_player.set_control_enabled(false)
	GameManager.set_control_mode(GameManager.ControlMode.DRONE)
	drone_mode_changed.emit(true)
	if _hud != null:
		_hud.set_drone_mode(true)
	_start_camera_blend(_player_camera, _drone.get_camera())
	AudioManager.play_ui(AUDIO_CLICK, -6.0)
	_toast("SCOUT DRONE ONLINE — R SCAN · E FOLLOW · F RECALL", 4.5)
	return true


func recall(auto: bool = false, reason: String = "") -> void:
	if not _deployed or _blending:
		return
	_deployed = false
	_following = false
	_drone.set_active(false)
	_drone.set_follow_target(null)
	_drone.visible = false
	_player.set_control_enabled(true)
	GameManager.set_control_mode(GameManager.ControlMode.ON_FOOT)
	drone_mode_changed.emit(false)
	if _hud != null:
		_hud.set_drone_mode(false)
	_start_camera_blend(_drone.get_camera(), _player_camera)
	if auto and not reason.is_empty():
		AudioManager.play_ui(AUDIO_SIGNAL_LOST, -4.0)
		_toast(reason, 4.5)
	else:
		AudioManager.play_ui(AUDIO_CLICK, -6.0)
		_toast("SCOUT DRONE RECALLED", 2.0)


func _auto_recall(reason: String) -> void:
	recall(true, reason)


func request_scan() -> void:
	if not _deployed or _scanner == null:
		return
	if _battery != null and _battery.charge < SCAN_COST:
		_toast("INSUFFICIENT CHARGE FOR SCAN", 3.0)
		AudioManager.play_ui(AUDIO_CLICK, -8.0)
		return
	if not _scanner.request_scan():
		return
	if _battery != null:
		_battery.spend(SCAN_COST)


func toggle_follow() -> void:
	if not _deployed or _drone == null or _player == null:
		return
	_following = not _following
	if _following:
		_drone.set_follow_target(_player)
		_toast("FOLLOW MODE — DRONE HOLDING OVER YOU", 2.5)
	else:
		_drone.set_follow_target(null)
		_toast("EXPLORATION MODE", 1.8)


func _start_camera_blend(from: Camera3D, to: Camera3D) -> void:
	if from == null or to == null:
		if to != null:
			to.current = true
		return
	_blending = true
	_blend_camera.global_transform = from.global_transform
	_blend_camera.fov = from.fov
	_blend_camera.current = true
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_blend_camera, "global_transform", to.global_transform, camera_blend_seconds)
	tween.tween_property(_blend_camera, "fov", to.fov, camera_blend_seconds)
	await tween.finished
	to.current = true
	_blend_camera.current = false
	_blending = false


# --- Scanner callbacks ------------------------------------------------------

func _on_scan_started() -> void:
	AudioManager.play_at(AUDIO_PING, _drone.global_position, -3.0)
	if _hud != null:
		_hud.set_scan_state("SCANNING", true)


func _on_scan_completed(targets: Array) -> void:
	if targets.is_empty():
		if _hud != null:
			_hud.set_scan_state("NO SIGNAL IN RANGE", false)
		return
	var names: PackedStringArray = []
	for target in targets:
		var scan_target := target as ScanTarget
		if scan_target != null:
			names.append(scan_target.scan_label())
	if _hud != null:
		_hud.set_scan_state("ANALYSIS COMPLETE", false)
		_hud.show_discovery(names[0], (targets[0] as ScanTarget).detail)
		if targets.size() > 1:
			_hud.show_toast("MULTIPLE SIGNALS RESOLVED", 3.0)
	AudioManager.play_ui(AUDIO_OBJECTIVE, -4.0)


func _on_scan_failed(reason: String) -> void:
	if _hud != null:
		_hud.set_scan_state(reason, false)


func _toast(text: String, seconds: float) -> void:
	if _hud != null:
		_hud.show_toast(text, seconds)


# --- Read-only state for the HUD -------------------------------------------

func is_deployed() -> bool:
	return _deployed


func is_following() -> bool:
	return _following


func battery_ratio() -> float:
	return _battery.ratio() if _battery != null else 0.0


func current_range() -> float:
	if _drone == null or _player == null or not _deployed:
		return 0.0
	return _drone.global_position.distance_to(_player.global_position)


func signal_quality() -> float:
	var distance := current_range()
	if distance <= weak_range:
		return 0.0
	return clampf((distance - weak_range) / maxf(max_range - weak_range, 0.001), 0.0, 1.0)


func is_charging() -> bool:
	return _charging


func is_scanning() -> bool:
	return _scanner.is_scanning() if _scanner != null else false


func scan_progress() -> float:
	return _scanner.progress() if _scanner != null else 0.0


func is_scan_ready() -> bool:
	return _scanner.can_start() if _scanner != null else false
