extends Area3D
class_name ExtractPoint
## Extract Point
##
## Spawned by SignalAnalyzer when enough terminals are scanned.
## Player must stand in the zone for `hold_duration` seconds to extract.

signal extraction_started
signal extraction_progress(progress: float)
signal extraction_completed

@export_group("Extract Config")
@export var activation_radius: float = 3.0
@export var hold_duration: float = 5.0

@export_group("Visual")
@export var flare_particles: CPUParticles3D
@export var progress_ring: ProgressBar
@export var zone_marker: MeshInstance3D

@export_group("Audio")
@export var extraction_start_sound: AudioStream
@export var extraction_loop_sound: AudioStream
@export var extraction_complete_sound: AudioStream

var _state: State = State.INACTIVE
var _player_in_zone: bool = false
var _hold_tween: Tween = null
var _progress: float = 0.0
var _audio_player: AudioStreamPlayer3D

enum State { INACTIVE, READY, EXTRACTING, COMPLETED }


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 << 2  # Player layer
	monitoring = true
	monitorable = false
	
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	# Audio
	_audio_player = AudioStreamPlayer3D.new()
	_audio_player.bus = "SFX"
	_audio_player.max_distance = 30.0
	add_child(_audio_player)
	
	# Visual init
	if flare_particles != null:
		flare_particles.emitting = false
	if progress_ring != null:
		progress_ring.visible = false
	if zone_marker != null:
		zone_marker.visible = false
	_zone_marker_tween = create_tween()
	_zone_marker_tween.set_loops()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and _state == State.READY:
		_player_in_zone = true
		SignalAnalyzer._on_player_entered_extract()
		_start_extraction()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and _player_in_zone:
		_player_in_zone = false
		SignalAnalyzer._on_player_exited_extract()
		_cancel_extraction()


func _start_extraction() -> void:
	_state = State.EXTRACTING
	_progress = 0.0
	
	# Visual
	if flare_particles != null:
		flare_particles.emitting = true
	if progress_ring != null:
		progress_ring.visible = true
		progress_ring.value = 0
	if zone_marker != null:
		zone_marker.visible = true
		# Pulse animation
		_zone_marker_tween.kill()
		_zone_marker_tween = create_tween()
		_zone_marker_tween.set_loops()
		_zone_marker_tween.tween_property(zone_marker, "modulate:a", 0.3, 0.5).set_trans(Tween.TRANS_SINE)
		_zone_marker_tween.tween_property(zone_marker, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	
	# Audio
	if extraction_start_sound != null:
		_audio_player.stream = extraction_start_sound
		_audio_player.play()
	if extraction_loop_sound != null:
		_audio_player.stream = extraction_loop_sound
		_audio_player.play(0.0)
	
	# Hold timer
	_hold_tween = create_tween()
	_hold_tween.tween_property(self, "_progress", 1.0, hold_duration)
	_hold_tween.tween_callback(_update_progress_ring).set_delay(0.0)
	_hold_tween.finished.connect(_on_extraction_complete)
	
	extraction_started.emit()


func _update_progress_ring() -> void:
	if progress_ring != null:
		progress_ring.value = _progress * 100.0
	extraction_progress.emit(_progress)


func _cancel_extraction() -> void:
	if _state != State.EXTRACTING:
		return
	
	_state = State.READY
	_progress = 0.0
	
	if _hold_tween != null and is_instance_valid(_hold_tween):
		_hold_tween.kill()
		_hold_tween = null
	
	if progress_ring != null:
		progress_ring.visible = false
		progress_ring.value = 0
	
	if zone_marker != null:
		zone_marker.visible = false
		_zone_marker_tween.kill()
	
	if flare_particles != null:
		flare_particles.emitting = false
	
	if extraction_loop_sound != null:
		_audio_player.stop()
	if extraction_start_sound != null:
		# Play cancel sound if we have one
		pass


func _on_extraction_complete() -> void:
	_state = State.COMPLETED
	
	if flare_particles != null:
		flare_particles.emitting = false
	if progress_ring != null:
		progress_ring.visible = false
	if zone_marker != null:
		zone_marker.visible = false
		_zone_marker_tween.kill()
	
	if extraction_loop_sound != null:
		_audio_player.stop()
	if extraction_complete_sound != null:
		_audio_player.stream = extraction_complete_sound
		_audio_player.play()
	
	extraction_completed.emit()
	
	# Disable collision
	monitoring = false


## Called by SignalAnalyzer to arm the extract point.
func activate() -> void:
	_state = State.READY
	monitoring = true
	
	if flare_particles != null:
		flare_particles.emitting = true
	if zone_marker != null:
		zone_marker.visible = true
		# Slow pulse when ready
		_zone_marker_tween = create_tween()
		_zone_marker_tween.set_loops()
		_zone_marker_tween.tween_property(zone_marker, "modulate:a", 0.5, 1.5).set_trans(Tween.TRANS_SINE)
		_zone_marker_tween.tween_property(zone_marker, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_SINE)