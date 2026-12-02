extends Node3D
## World root for the playable district.
##
## Responsibilities: spawn bookkeeping, pause routing and applying saved
## graphics settings. It intentionally does not own gameplay logic; missions,
## drone and interaction systems hang off their own nodes in later milestones.

@export var player_path: NodePath
@export var spawn_path: NodePath
@export var dev_hud_path: NodePath
@export var weather_path: NodePath

var _player: Node3D
var _spawn: Node3D
var _dev_hud: CanvasLayer
var _weather: WeatherSystem


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_spawn = get_node_or_null(spawn_path) as Node3D
	_dev_hud = get_node_or_null(dev_hud_path) as CanvasLayer
	_weather = get_node_or_null(weather_path) as WeatherSystem
	if _player == null or _spawn == null:
		push_error("World: player or spawn marker is missing.")
		return
	_player.global_position = _spawn.global_position
	GameManager.set_checkpoint(&"district_01_start", _spawn.global_position)
	GameManager.set_quality_preset(StringName(SaveSystem.get_setting("quality_preset", "medium")))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if InputGuard.event_is_phantom(event):
		return
	# Clicking into the window re-grabs the cursor if it was released (alt-tab).
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and GameManager.state == GameManager.State.PLAYING \
			and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause_game"):
		GameManager.toggle_pause()
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE if GameManager.state == GameManager.State.PAUSED
			else Input.MOUSE_MODE_CAPTURED
		)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_dev_hud") and _dev_hud != null:
		_dev_hud.visible = not _dev_hud.visible
	elif event is InputEventKey and event.pressed and not event.echo:
		# F4 cycles overcast -> rain -> storm. Debug-only weather control.
		if (event as InputEventKey).physical_keycode == KEY_F4 and _weather != null:
			_weather.cycle_weather()
			get_viewport().set_input_as_handled()
		# F9 draws every collision hull in the world, F10 names the one the player
		# is pressed against. Between them a "wall" stops being a guess.
		elif (event as InputEventKey).physical_keycode == KEY_F9:
			get_tree().debug_collisions_hint = not get_tree().debug_collisions_hint
			print("Collision x-ray: %s" % ("on" if get_tree().debug_collisions_hint else "off"))
			get_viewport().set_input_as_handled()
		elif (event as InputEventKey).physical_keycode == KEY_F10:
			_report_contact_collider()


## Prints the collider the player is touching and what is 2 m ahead. Diagnostic
## only: nothing here runs unless F10 is pressed.
func _report_contact_collider() -> void:
	if _player == null:
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.9)
	query.collision_mask = 1
	query.collide_with_areas = false
	var touching := space.intersect_shape(query, 8)
	print("Collision contact at %s:" % _player.global_position)
	if touching.is_empty():
		print("  nothing within 0.4 m")
	for hit: Dictionary in touching:
		var collider := hit.get("collider") as Node
		if collider != null:
			print("  %s  layer=%d" % [collider.get_path(), (collider as CollisionObject3D).collision_layer])
