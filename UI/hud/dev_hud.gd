extends CanvasLayer
## Minimal developer overlay: frame time, draw calls, player state, position.
## Hidden by default; toggled with F3. Gameplay UI lives in GameHUD.

@onready var _info: Label = $Root/Info

var _player: PlayerController = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	var lines: Array[String] = []
	lines.append("FPS %d   frame %.2f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)])
	lines.append("Draw calls %d   primitives %d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
	])
	if is_instance_valid(_player):
		var pos := _player.global_position
		lines.append("Pos %.1f, %.1f, %.1f   speed %.2f m/s" % [pos.x, pos.y, pos.z, _player.current_speed])
		lines.append("State %s   mode %s" % [
			"sprint" if _player.is_sprinting else "walk",
			"DRONE" if GameManager.control_mode == GameManager.ControlMode.DRONE else "ON FOOT",
		])
	var weather := get_tree().get_first_node_in_group(&"weather_system") as WeatherSystem
	if weather != null:
		lines.append("Weather %s   wetness %.2f   indoors %s" % [
			weather.weather_name(), weather.get_wetness(), "yes" if weather.is_inside() else "no",
		])
	_info.text = "\n".join(lines)
