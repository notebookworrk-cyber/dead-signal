extends Interactable
class_name SignalTerminal
## Signal Terminal
##
## Interactable terminal that scans the signal when activated.
## Emits noise while scanning, registers with SignalAnalyzer on completion.
##
## Sector ID must match one of DailyRunManager.TERMINAL_DEFINITIONS keys.

signal scan_started(sector_id: StringName)
signal scan_complete(sector_id: StringName, position: Vector3)

@export_group("Terminal Config")
@export var sector_id: StringName = &"armoury_comms"
@export var scan_duration: float = 3.0
@export var noise_radius: float = 15.0
@export var cooldown_duration: float = 1.0
@export var log_id: StringName = &""

@export_group("Visual")
@export var idle_material: Material
@export var scanning_material: Material
@export var completed_material: Material
@export var screen_mesh_name: StringName = &"Screen"

@export_group("Audio")
@export var scan_start_sound: AudioStream
@export var scan_loop_sound: AudioStream
@export var scan_complete_sound: AudioStream

@export_group("References")
@export var interaction_marker_path: NodePath
@export var progress_ring_path: NodePath

var _state: State = State.IDLE
var _progress: float = 0.0
var _scan_tween: Tween = null
var _audio_player: AudioStreamPlayer3D
var _screen_mesh: MeshInstance3D
var _progress_ring: ProgressBar
var _interaction_marker: Node3D

# Cached autoload references
var _game_manager: Node
var _signal_analyzer: Node
var _field_log: Node

enum State { IDLE, SCANNING, COMPLETED, COOLDOWN }


func _ready() -> void:
	# Setup collision for interaction (handled by Interactable base)
	# Cache autoload references
	_game_manager = get_node_or_null("/root/GameManager")
	_signal_analyzer = get_node_or_null("/root/SignalAnalyzer")
	_field_log = get_node_or_null("/root/FieldLog")
	
	# Get refs
	_screen_mesh = get_node_or_null(NodePath(screen_mesh_name)) as MeshInstance3D
	_progress_ring = get_node_or_null(progress_ring_path) as ProgressBar
	_interaction_marker = get_node_or_null(interaction_marker_path) as Node3D
	
	# Audio player
	_audio_player = AudioStreamPlayer3D.new()
	_audio_player.bus = "SFX"
	_audio_player.max_distance = 20.0
	_audio_player.attenuation_filter_cutoff_hz = 5000.0
	add_child(_audio_player)
	
	# Load persisted state
	_load_persisted_state()
	
	# Visual init
	_set_visual_state(State.IDLE)
	
	# Set interaction properties
	interaction_id = sector_id
	prompt_text = "SCAN TERMINAL"
	hold_seconds = scan_duration
	one_shot = true
	
	# log_id is set per-instance in the scene (see main.tscn)


func _can_interact() -> bool:
	return _state == State.IDLE


func _on_interact(actor: Node) -> bool:
	if _state != State.IDLE:
		return false
	
	_state = State.SCANNING
	_progress = 0.0
	_set_visual_state(State.SCANNING)
	
	# Emit noise via GameManager signal
	if _game_manager != null:
		_game_manager.noise_made.emit(global_position, noise_radius)
	
	# Audio
	if scan_start_sound != null:
		_audio_player.stream = scan_start_sound
		_audio_player.play()
	if scan_loop_sound != null:
		_audio_player.stream = scan_loop_sound
		_audio_player.play(0.0)
	
	# Progress tween
	_scan_tween = create_tween()
	_scan_tween.tween_property(self, "_progress", 1.0, scan_duration)
	_scan_tween.tween_callback(_on_scan_progress.bind(_progress_ring)).set_delay(0.0)
	_scan_tween.finished.connect(_on_scan_finished.bind(actor))
	
	scan_started.emit(sector_id)
	return true


func _on_scan_progress(ring: ProgressBar, value: float) -> void:
	_progress = value
	if ring != null:
		ring.value = value * 100.0


func _on_scan_finished(actor: Node) -> void:
	_state = State.COMPLETED
	_used = true
	_set_visual_state(State.COMPLETED)
	
	# Audio
	if scan_loop_sound != null:
		_audio_player.stop()
	if scan_complete_sound != null:
		_audio_player.stream = scan_complete_sound
		_audio_player.play()
	
	# Register with SignalAnalyzer
	if _signal_analyzer != null:
		_signal_analyzer.register_terminal_scan(sector_id, global_position)
	
	# Persist
	_save_persisted_state()
	
	# Cooldown then disable
	_scan_tween = create_tween()
	_scan_tween.tween_callback(_enter_cooldown).set_delay(cooldown_duration)
	
	scan_complete.emit(sector_id, global_position)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	enabled = false
	collision_layer = 0


func _set_visual_state(new_state: State) -> void:
	match new_state:
		State.IDLE:
			if idle_material != null and _screen_mesh != null:
				_screen_mesh.material_override = idle_material
			if _progress_ring != null:
				_progress_ring.visible = false
		State.SCANNING:
			if scanning_material != null and _screen_mesh != null:
				_screen_mesh.material_override = scanning_material
			if _progress_ring != null:
				_progress_ring.visible = true
				_progress_ring.value = 0
		State.COMPLETED:
			if completed_material != null and _screen_mesh != null:
				_screen_mesh.material_override = completed_material
			if _progress_ring != null:
				_progress_ring.visible = true
				_progress_ring.value = 100
		State.COOLDOWN:
			pass


## Persistence ----------------------------------------------------------------

func _save_persisted_state() -> void:
	if _progress_state == null or not _progress_state.persistence_enabled:
		return
	var data := {
		"state": _state,
		"sector_id": sector_id
	}
	_progress_state.set_terminal_state(sector_id, data)


func _load_persisted_state() -> void:
	if _progress_state == null or not _progress_state.persistence_enabled:
		return
	var data: Dictionary = _progress_state.get_terminal_state(sector_id)
	if data != null:
		_state = data.get("state", State.IDLE)
		if _state == State.COMPLETED:
			_set_visual_state(State.COMPLETED)
			_used = true
			enabled = false
			collision_layer = 0
		elif _state == State.SCANNING:
			# Shouldn't happen on load, but reset to idle
			_state = State.IDLE
			_set_visual_state(State.IDLE)