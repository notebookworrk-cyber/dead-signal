extends Control
class_name SignalHUD
## Signal HUD
##
## Displays signal strength, direction, and terminal progress.
## Added as child of GameHUD.

@export_group("References")
@onready var _strength_meter: ProgressBar = $Container/StrengthMeter/Bar
@onready var _strength_label: Label = $Container/StrengthMeter/Label
@onready var _direction_arrow: TextureRect = $Container/DirectionArrow
@onready var _radius_label: Label = $Container/Info/RadiusLabel
@onready var _terminals_label: Label = $Container/Info/TerminalsLabel
@onready var _extract_indicator: TextureRect = $Container/ExtractIndicator
@onready var _extract_distance: Label = $Container/Info/ExtractDistance

@export_group("Visual")
@export var arrow_rotation_speed: float = 8.0
@export var pulse_speed: float = 2.0

var _current_strength: float = 0.0
var _target_strength: float = 0.0
var _current_direction: float = 0.0
var _target_direction: float = 0.0
var _extract_visible: bool = false

# Cached autoload references
var _signal_analyzer: Node
var _game_manager: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	# Cache autoload references
	_signal_analyzer = get_node_or_null("/root/SignalAnalyzer")
	_game_manager = get_node_or_null("/root/GameManager")
	
	if _signal_analyzer != null:
		_signal_analyzer.search_radius_changed.connect(_on_radius_changed)
		_signal_analyzer.sector_cleared.connect(_on_sector_cleared)
		_signal_analyzer.extract_ready.connect(_on_extract_ready)
		_signal_analyzer.extraction_completed.connect(_on_extraction_completed)
		_signal_analyzer.signal_strength_updated.connect(_on_strength_updated)
	
	if _game_manager != null:
		_game_manager.state_changed.connect(_on_game_state_changed)
	
	# Initial state
	_strength_meter.value = 0
	_direction_arrow.rotation = 0
	_extract_indicator.visible = false
	_extract_distance.visible = false


func _process(delta: float) -> void:
	if _game_manager == null or _game_manager.state != GameManager.State.PLAYING:
		return
	
	# Smooth strength meter
	_current_strength = lerp(_current_strength, _target_strength, delta * 5.0)
	_strength_meter.value = _current_strength * 100.0
	
	# Smooth direction arrow
	var diff := _angle_diff(_current_direction, _target_direction)
	_current_direction += diff * minf(delta * arrow_rotation_speed, 1.0)
	_direction_arrow.rotation = _current_direction
	
	# Pulse arrow when signal strong
	if _current_strength > 0.7:
		var pulse := sin(Time.get_ticks_msec() * 0.001 * pulse_speed) * 0.15 + 1.0
		_direction_arrow.scale = Vector2.ONE * pulse
	else:
		_direction_arrow.scale = Vector2.ONE
	
	# Update extract distance
	if _extract_visible and _signal_analyzer != null and _signal_analyzer.is_extract_ready() and _game_manager != null and _game_manager.has_player():
		var player: Node3D = _game_manager.get_player()
		var dist := player.global_position.distance_to(_signal_analyzer.get_extract_position())
		_extract_distance.text = "EXTRACT: %dm" % roundi(dist)


func _on_game_state_changed(state: int) -> void:
	visible = (state == GameManager.State.PLAYING)
	if state == GameManager.State.MENU:
		_reset()


func _reset() -> void:
	_current_strength = 0.0
	_target_strength = 0.0
	_current_direction = 0.0
	_target_direction = 0.0
	_extract_visible = false
	_extract_indicator.visible = false
	_extract_distance.visible = false


func _on_strength_updated(strength: float, direction: Vector3) -> void:
	_target_strength = strength
	
	# Convert direction to angle for arrow (UI: 0 = up, clockwise)
	var angle := atan2(direction.x, -direction.z)  # Forward is -Z
	_target_direction = angle


func _on_radius_changed(radius: float) -> void:
	_radius_label.text = "RADIUS: %dm" % roundi(radius)


func _on_sector_cleared(sector_id: StringName) -> void:
	_terminals_label.text = "TERMINALS: %d/%d" % [
		_signal_analyzer.get_terminals_scanned(),
		_signal_analyzer.get_required_terminals()
	]
	# Pulse effect
	_create_pulse_tween(_terminals_label)


func _on_extract_ready(position: Vector3) -> void:
	_extract_visible = true
	_extract_indicator.visible = true
	_extract_distance.visible = true
	
	# Pulse animation
	var tween := create_tween()
	tween.set_loops()
	tween.tween_property(_extract_indicator, "modulate:a", 0.4, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_extract_indicator, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)


func _on_extraction_completed(summary: Dictionary) -> void:
	_extract_visible = false
	_extract_indicator.visible = false
	_extract_distance.visible = false
	# Run summary shown by MainMenu


func _create_pulse_tween(label: Label) -> void:
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 0.3, 0.1)
	tween.tween_property(label, "modulate:a", 1.0, 0.2)
	tween.tween_property(label, "scale", Vector2.ONE * 1.2, 0.1)
	tween.tween_property(label, "scale", Vector2.ONE, 0.2)


func _angle_diff(from: float, to: float) -> float:
	var diff := fposmod(to - from + PI, TAU) - PI
	return diff