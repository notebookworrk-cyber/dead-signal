extends Node
## AudioManager
##
## Owns the audio bus layout and a small pool of one-shot players. Keep it thin:
## positional sounds can be played through any AudioStreamPlayer3D a scene owns.
##
## Autoloaded as `AudioManager`.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"

const POOL_SIZE := 6

var _ui_players: Array[AudioStreamPlayer] = []
var _next_ui_player := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = BUS_UI
		add_child(player)
		_ui_players.append(player)
	SaveSystem.settings_changed.connect(apply_saved_volumes)
	apply_saved_volumes()


func _ensure_buses() -> void:
	for bus_name: StringName in [BUS_MUSIC, BUS_SFX, BUS_UI]:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		var index := AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, BUS_MASTER)


func apply_saved_volumes() -> void:
	_set_bus_volume(BUS_MASTER, float(SaveSystem.get_setting("master_volume", 0.9)))
	_set_bus_volume(BUS_MUSIC, float(SaveSystem.get_setting("music_volume", 0.7)))
	_set_bus_volume(BUS_SFX, float(SaveSystem.get_setting("sfx_volume", 0.9)))
	_set_bus_volume(BUS_UI, float(SaveSystem.get_setting("sfx_volume", 0.9)))


func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var clamped := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(index, clamped <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(clamped))


## Fire-and-forget interface sound. Returns the player that will free itself.
func play_ui(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null or _ui_players.is_empty():
		return
	var player := _ui_players[_next_ui_player]
	_next_ui_player = (_next_ui_player + 1) % _ui_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.play()


## Plays a one-shot positional sound; the node removes itself when it finishes.
func play_at(stream: AudioStream, world_position: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if stream == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_SFX
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = 40.0
	scene_root.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()
