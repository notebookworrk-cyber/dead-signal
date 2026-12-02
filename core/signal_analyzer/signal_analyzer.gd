extends Node3D
## SignalAnalyzer
##
## Central authority for the signal triangulation loop. Tracks the hidden
## broadcast source, narrows the search radius as terminals are scanned,
## spawns the extraction point, and feeds the HUD signal strength/direction.
##
## Autoloaded as `SignalAnalyzer`.

signal search_radius_changed(radius: float)
signal sector_cleared(sector_id: StringName)
signal extract_ready(extract_position: Vector3)
signal signal_strength_updated(strength: float, direction: Vector3)
signal extraction_completed(run_summary: Dictionary)

enum SignalState { HUNTING, EXTRACT_READY, EXTRACTING, COMPLETE }

## Current high-level state of the signal hunt.
var state: SignalState = SignalState.HUNTING

## Hidden broadcast source position (set on new run).
var source_position: Vector3 = Vector3.ZERO

## Current search radius in meters. Starts district-wide (~500m), narrows per scan.
var search_radius: float = 500.0

## Number of terminals scanned this run.
var terminals_scanned: int = 0

## Terminals required before extract spawns.
@export var required_terminals: int = 3

## Minimum search radius clamp (prevents instant solve).
@export var min_search_radius: float = 25.0

## Extract activation radius.
@export var extract_activation_radius: float = 3.0

## Seconds player must hold in extract zone.
@export var extract_hold_duration: float = 5.0

var _extract_spawned: bool = false
var _extract_position: Vector3 = Vector3.ZERO
var _extract_node: Node3D = null
var _player_in_extract: bool = false
var _extract_tween: Tween = null
var _sector_states: Dictionary = {}
var _terminal_positions: Array[Vector3] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Listen for player registration to feed HUD
	GameManager.player_registered.connect(_on_player_registered)
	GameManager.state_changed.connect(_on_state_changed)


func _on_state_changed(new_state: GameManager.State) -> void:
	if new_state == GameManager.State.MENU:
		_reset_for_new_run()


func _on_player_registered(player: Node3D) -> void:
	# Player ready, HUD can now query signal strength
	pass


## Called by MainMenu when starting a new expedition (or daily).
## `seed_data` is a Dictionary from DailyRunManager.generate_seed().
func begin_new_run(seed_data: Dictionary) -> void:
	_reset_for_new_run()
	
	# Apply seed
	source_position = Vector3(seed_data.get("source_position", Vector3.ZERO))
	search_radius = 500.0
	terminals_scanned = 0
	_extract_spawned = false
	_player_in_extract = false
	state = SignalState.HUNTING
	
	# Store terminal positions for radius calculation
	_terminal_positions = []
	for pos_data in seed_data.get("terminal_positions", []):
		_terminal_positions.append(Vector3(pos_data))
	
	# Spawn terminals in world (world calls this via signal or direct)
	# For now, terminals are pre-placed in scene and activate via sector_id
	
	search_radius_changed.emit(search_radius)
	_calculate_signal_for_player()


## Called by DailyRunManager for daily runs.
func begin_daily_run(date_string: String) -> void:
	var seed_data := DailyRunManager.generate_seed_data(date_string)
	begin_new_run(seed_data)


## Called by SignalTerminal when player completes a scan.
func register_terminal_scan(sector_id: StringName, terminal_position: Vector3) -> void:
	if state != SignalState.HUNTING:
		return
	
	terminals_scanned += 1
	_sector_states[sector_id] = {"cleared": true, "position": terminal_position}
	_terminal_positions.append(terminal_position)
	
	_narrow_search_radius(terminal_position)
	sector_cleared.emit(sector_id)
	
	if terminals_scanned >= required_terminals and not _extract_spawned:
		_spawn_extract_point()
	
	_calculate_signal_for_player()


func _narrow_search_radius(terminal_pos: Vector3) -> void:
	# Each terminal reduces radius by ~60%, but never below distance to source * 0.5
	var to_source := (source_position - terminal_pos).length()
	var new_radius := maxf(search_radius * 0.4, to_source * 0.5)
	search_radius = maxf(new_radius, min_search_radius)
	search_radius_changed.emit(search_radius)


func _spawn_extract_point() -> void:
	_extract_spawned = true
	state = SignalState.EXTRACT_READY
	
	# Find valid extract position near source
	_extract_position = _find_valid_extract_position(source_position)
	
	# Spawn extract visual
	var extract_scene := load("res://world/extract_point/extract_point.tscn") as PackedScene
	if extract_scene != null:
		_extract_node = extract_scene.instantiate()
		_extract_node.global_position = _extract_position
		get_tree().root.add_child(_extract_node)
		# Wire extract signals
		_extract_node.extraction_completed.connect(_on_extraction_completed)
	
	extract_ready.emit(_extract_position)
	_calculate_signal_for_player()


func _find_valid_extract_position(near: Vector3) -> Vector3:
	# Try to find a flat navmesh point within 30m of source, with sky visibility
	var nav := get_world_3d().get_navigation_map()
	var best_pos := near
	var best_score := -1.0
	
	for i in 20:
		var angle := randf() * TAU
		var dist := randf_range(15.0, 30.0)
		var candidate := near + Vector3(cos(angle), 0, sin(angle)) * dist
		
		# Check navmesh
		var query := NavigationServer3D.map_get_closest_point(nav, candidate)
		if query.distance_to(candidate) > 2.0:
			continue
		
		# Check sky visibility (raycast up)
		var space: PhysicsDirectSpaceState3D = PhysicsServer3D.space_get_direct_state(get_world_3d().space)
		var ray_query := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 0.5, candidate + Vector3.UP * 50.0)
		ray_query.collision_mask = 1  # World geometry
		ray_query.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(ray_query)
		
		var score := 1.0
		if hit:
			score -= 0.5  # Obstructed
		score -= query.distance_to(candidate) * 0.01
		
		if score > best_score:
			best_score = score
			best_pos = query
	
	return best_pos


## Called by ExtractPoint when player enters zone.
func _on_player_entered_extract() -> void:
	if state != SignalState.EXTRACT_READY:
		return
	_player_in_extract = true
	state = SignalState.EXTRACTING
	
	# Start hold timer via ExtractPoint (visual feedback there)
	# We just track state


## Called by ExtractPoint when player leaves zone.
func _on_player_exited_extract() -> void:
	_player_in_extract = false
	if state == SignalState.EXTRACTING:
		state = SignalState.EXTRACT_READY


## Called by ExtractPoint when hold completes.
func _on_extraction_completed() -> void:
	state = SignalState.COMPLETE
	
	# Build run summary
	var player_pos := Vector3.ZERO
	if GameManager.has_player():
		var player: Node3D = GameManager.get_player()
		player_pos = player.global_position
	var summary := {
		"time": Time.get_unix_time_from_system(),
		"terminals_scanned": terminals_scanned,
		"final_radius": search_radius,
		"source_position": source_position,
		"extract_position": _extract_position,
		"player_position": player_pos
	}
	
	extraction_completed.emit(summary)
	
	# Return to menu after brief delay
	var timer := get_tree().create_timer(2.0)
	timer.timeout.connect(_return_to_menu)


func _return_to_menu() -> void:
	GameManager.set_state(GameManager.State.MENU)
	# MainMenu will show run summary from the signal


## Called every frame to update HUD for current player position.
func _calculate_signal_for_player() -> void:
	if not GameManager.has_player():
		return
	var player: Node3D = GameManager.get_player()
	var strength := get_signal_strength_at(player.global_position)
	var direction := get_signal_direction_at(player.global_position)
	signal_strength_updated.emit(strength, direction)


## Public API for HUD ---------------------------------------------------------

func get_signal_strength_at(position: Vector3) -> float:
	# Inverse falloff within search radius, clamped 0-1
	var dist := (position - source_position).length()
	if dist >= search_radius:
		return 0.0
	return 1.0 - (dist / search_radius)


func get_signal_direction_at(position: Vector3) -> Vector3:
	# Horizontal direction toward source (for HUD arrow)
	var dir := (source_position - position).normalized()
	dir.y = 0.0
	return dir.normalized()


func get_search_radius() -> float:
	return search_radius


func get_terminals_scanned() -> int:
	return terminals_scanned


func get_required_terminals() -> int:
	return required_terminals


func is_extract_ready() -> bool:
	return _extract_spawned


func get_extract_position() -> Vector3:
	return _extract_position


## Persistence ----------------------------------------------------------------

func export_state() -> Dictionary:
	return {
		"source_position": [source_position.x, source_position.y, source_position.z],
		"search_radius": search_radius,
		"terminals_scanned": terminals_scanned,
		"required_terminals": required_terminals,
		"extract_spawned": _extract_spawned,
		"extract_position": [_extract_position.x, _extract_position.y, _extract_position.z],
		"state": state,
		"sector_states": _sector_states,
		"terminal_positions": _terminal_positions.map(func(v): return [v.x, v.y, v.z])
	}


func import_state(data: Dictionary) -> void:
	source_position = Vector3(data.get("source_position", [0, 0, 0]))
	search_radius = data.get("search_radius", 500.0)
	terminals_scanned = data.get("terminals_scanned", 0)
	required_terminals = data.get("required_terminals", 3)
	_extract_spawned = data.get("extract_spawned", false)
	_extract_position = Vector3(data.get("extract_position", [0, 0, 0]))
	state = data.get("state", SignalState.HUNTING)
	_sector_states = data.get("sector_states", {})
	_terminal_positions = data.get("terminal_positions", []).map(func(a): return Vector3(a))
	
	# Re-spawn extract if it was spawned
	if _extract_spawned and _extract_node == null:
		call_deferred("_deferred_spawn_extract")


func _deferred_spawn_extract() -> void:
	var extract_scene := load("res://world/extract_point/extract_point.tscn") as PackedScene
	if extract_scene != null:
		_extract_node = extract_scene.instantiate()
		_extract_node.global_position = _extract_position
		get_tree().root.add_child(_extract_node)
		_extract_node.extraction_completed.connect(_on_extraction_completed)


func _reset_for_new_run() -> void:
	state = SignalState.HUNTING
	source_position = Vector3.ZERO
	search_radius = 500.0
	terminals_scanned = 0
	_extract_spawned = false
	_extract_position = Vector3.ZERO
	_player_in_extract = false
	_sector_states.clear()
	_terminal_positions.clear()
	
	if _extract_node != null and is_instance_valid(_extract_node):
		_extract_node.queue_free()
		_extract_node = null
	
	if _extract_tween != null and is_instance_valid(_extract_tween):
		_extract_tween.kill()
		_extract_tween = null