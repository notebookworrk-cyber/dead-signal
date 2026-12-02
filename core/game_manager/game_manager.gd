extends Node
## GameManager
##
## Central owner of the run state (playing / paused / menu) and of the
## checkpoint the player respawns at. It is deliberately small: gameplay
## systems talk to it through signals instead of reaching into each other.
##
## Autoloaded as `GameManager`.

signal state_changed(new_state: State)
signal checkpoint_reached(checkpoint_id: StringName, world_position: Vector3)
signal quality_preset_changed(preset: StringName)
signal control_mode_changed(mode: ControlMode)
## Emitted by anything that makes a sound the infected can hear (gunshots,
## melee swings, footsteps once M6 lands). `radius` is in metres from the
## source position; listeners compare it against their own distance.
signal noise_made(world_position: Vector3, radius: float)
## Emitted when the player's health reaches zero. The world listens to play the
## death sequence; nothing respawns automatically.
signal player_died
## Emitted when player node registers itself (for HUD binding).
signal player_registered(player: Node3D)

enum State { BOOT, PLAYING, PAUSED, MENU }

## Which actor currently receives player input and owns the active camera.
enum ControlMode { ON_FOOT, DRONE }

const QUALITY_PRESETS: Array[StringName] = [&"low", &"medium", &"high"]

## Active high-level state of the game.
var state: State = State.MENU

## Last checkpoint the player touched.
var current_checkpoint_id: StringName = &"start"
var current_checkpoint_position: Vector3 = Vector3.ZERO

## Active graphics preset, applied by the settings screen (Milestone 6).
var quality_preset: StringName = &"medium"

## ON_FOOT while the character is controlled, DRONE while piloting the scout.
var control_mode: ControlMode = ControlMode.ON_FOOT

var _player: Node3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	state = State.BOOT
	_apply_quality_preset()


## Called by the player when it enters the world.
func register_player(player: Node3D) -> void:
	_player = player
	if is_instance_valid(_player):
		current_checkpoint_position = _player.global_position
	player_registered.emit(player)
	set_state(State.PLAYING)


func unregister_player() -> void:
	_player = null


func has_player() -> bool:
	return is_instance_valid(_player)


func set_state(next: State) -> void:
	if next == state:
		return
	state = next
	get_tree().paused = state == State.PAUSED
	state_changed.emit(state)


func toggle_pause() -> void:
	if state == State.PLAYING:
		set_state(State.PAUSED)
	elif state == State.PAUSED:
		set_state(State.PLAYING)


func set_control_mode(mode: ControlMode) -> void:
	if mode == control_mode:
		return
	control_mode = mode
	control_mode_changed.emit(mode)


## Stores a respawn point and notifies listeners (HUD toast, autosave, ...).
func set_checkpoint(checkpoint_id: StringName, world_position: Vector3) -> void:
	current_checkpoint_id = checkpoint_id
	current_checkpoint_position = world_position
	checkpoint_reached.emit(checkpoint_id, world_position)


## Teleports the player back to the last checkpoint. Returns false when there
## is no live player to move.
func respawn_player() -> bool:
	if not has_player():
		return false
	if _player.has_method("teleport_to"):
		_player.call("teleport_to", current_checkpoint_position)
	else:
		_player.global_position = current_checkpoint_position
	return true


func set_quality_preset(preset: StringName) -> void:
	if not QUALITY_PRESETS.has(preset):
		push_warning("GameManager: unknown quality preset '%s'." % preset)
		return
	quality_preset = preset
	_apply_quality_preset()
	quality_preset_changed.emit(preset)


func _apply_quality_preset() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	match quality_preset:
		&"low":
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			viewport.msaa_3d = Viewport.MSAA_DISABLED
		&"high":
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			viewport.msaa_3d = Viewport.MSAA_2X
		_:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			viewport.msaa_3d = Viewport.MSAA_DISABLED
