class_name Encounter
extends Node3D
## Spawns and tracks the infected for the district.
##
## A wave is placed on a ring around `spawn_center`, each spawn dropped onto the
## ground with a downward ray, then left entirely to its own state machine. The
## encounter never steers or damages anything; it only counts the living and
## reports when the street is clear.

signal wave_started(count: int)
signal infected_died(remaining: int)
signal wave_cleared

@export var infected_scene: PackedScene
## Optional extra bodies: the wave cycles through these so a single encounter can
## mix runners, brutes, hounds and PSX shamblers instead of only drifters.
@export var variant_scenes: Array[PackedScene] = []
@export_group("Placement")
## Centre of the ring the wave spawns on.
@export var spawn_center: Vector3 = Vector3.ZERO
@export var spawn_radius: float = 16.0
## Spawns are pushed at least this far from the player so nothing pops in on top
## of the camera.
@export var player_clearance: float = 10.0
@export_group("Wave")
@export var wave_size: int = 4
@export var spawn_on_ready: bool = true

var _alive: Array[Infected] = []


func _ready() -> void:
	if infected_scene == null:
		infected_scene = load("res://enemies/infected/infected.tscn") as PackedScene
	if spawn_on_ready:
		spawn_wave.call_deferred()


func remaining() -> int:
	return _alive.size()


func alive() -> Array[Infected]:
	return _alive.duplicate()


func spawn_wave(count: int = -1) -> int:
	if infected_scene == null:
		push_warning("encounter: no infected scene")
		return 0
	var total := wave_size if count < 0 else count
	var spawned := 0
	for index in total:
		var point := _spawn_point(index, total)
		if point == Vector3.INF:
			continue
		var scene := _scene_for(index)
		if scene == null:
			continue
		var body := scene.instantiate() as Infected
		if body == null:
			continue
		body.home_position = point
		add_child(body)
		body.global_position = point
		body.died.connect(_on_infected_died)
		_alive.append(body)
		spawned += 1
	if spawned > 0:
		wave_started.emit(spawned)
	return spawned


func _scene_for(index: int) -> PackedScene:
	if variant_scenes.is_empty():
		return infected_scene
	var pool: Array[PackedScene] = []
	pool.append(infected_scene)
	pool.append_array(variant_scenes)
	return pool[index % pool.size()]


func _spawn_point(index: int, total: int) -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var angle := TAU * float(index) / float(maxi(total, 1)) + randf_range(-0.25, 0.25)
	var radius := spawn_radius * randf_range(0.72, 1.0)
	var flat := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var candidate := spawn_center + flat
	if player != null and candidate.distance_to(player.global_position) < player_clearance:
		candidate = spawn_center - flat
	var ground := _ground_below(candidate)
	if ground == Vector3.INF:
		return Vector3.INF
	return ground


func _ground_below(point: Vector3) -> Vector3:
	var from := point + Vector3.UP * 12.0
	var to := point - Vector3.UP * 6.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return point
	var position: Vector3 = hit["position"]
	return position + Vector3.UP * 0.05


func _on_infected_died(infected: Infected) -> void:
	_alive.erase(infected)
	infected_died.emit(_alive.size())
	if _alive.is_empty():
		wave_cleared.emit()
