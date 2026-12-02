class_name WeatherSystem
extends Node3D
## Drives the district's weather.
##
## Responsibilities: grade the sky, sun, fog and exposure; drive the rain
## particle volume; fire lightning and report thunder; push the global
## `wetness` shader parameter consumed by the ground shader. The system
## auto-cycles overcast -> rain -> storm and can be pinned for tests and
## captures. `world/main.gd` maps F4 to `cycle_weather()`.
##
## Everything is procedural: no textures, no time-of-day system, no networking.

signal weather_changed(weather: int)
signal thunder(strength: float, delay: float)

enum Weather { OVERCAST, RAIN, STORM }

const GROUP := &"weather_system"
const TRANSITION_SPEED := 1.35

@export var environment_path: NodePath
@export var sun_path: NodePath
@export var fill_path: NodePath
@export var camera_path: NodePath
@export_enum("Overcast", "Rain", "Storm") var start_weather: int = Weather.OVERCAST
@export var auto_cycle: bool = true
@export var lightning_enabled: bool = true
@export var rain_amount: int = 1100
@export var cycle_min_seconds: float = 50.0
@export var cycle_max_seconds: float = 95.0
@export var storm_chance: float = 0.35

var weather: int = Weather.OVERCAST

var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _camera: Camera3D
var _rain: CPUParticles3D
var _lightning: DirectionalLight3D
var _lightning_tween: Tween
var _presets: Dictionary = {}
var _current: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _next_change: float = 0.0
var _flash_timer: float = 0.0
var _interior_count: int = 0
var _last_wetness: float = -1.0
var _last_wind: float = -1.0
var _last_wind_dir := Vector2.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = 47021
	var world_env := get_node_or_null(environment_path) as WorldEnvironment
	_env = world_env.environment if world_env != null else null
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	_fill = get_node_or_null(fill_path) as DirectionalLight3D
	_camera = get_node_or_null(camera_path) as Camera3D
	if _env == null or _sun == null:
		push_error("WeatherSystem: environment or sun path is missing.")
		return
	_presets = _build_presets()
	_current = (_presets[start_weather] as Dictionary).duplicate(true)
	weather = start_weather
	_create_rain()
	_create_lightning()
	_commit()
	_connect_interior_zones()
	_next_change = _rng.randf_range(cycle_min_seconds, cycle_max_seconds)
	_flash_timer = _rng.randf_range(4.0, 9.0)
	weather_changed.emit(weather)


func _process(delta: float) -> void:
	_apply_blend(delta)
	_update_rain(delta)
	_update_lightning(delta)
	if auto_cycle:
		_next_change -= delta
		if _next_change <= 0.0:
			set_weather(_pick_next())


## Cycles overcast -> rain -> storm -> overcast. Used by the F4 debug key.
func cycle_weather() -> void:
	match weather:
		Weather.OVERCAST:
			set_weather(Weather.RAIN)
		Weather.RAIN:
			set_weather(Weather.STORM)
		_:
			set_weather(Weather.OVERCAST)


## Pins the weather. `instant` snaps every blend value, which is what tests and
## capture scenes want; gameplay transitions smoothly over about a second.
func set_weather(state: int, instant: bool = false) -> void:
	if not _presets.has(state):
		push_error("WeatherSystem: unknown weather state %s." % state)
		return
	weather = state
	if instant:
		_current = (_presets[state] as Dictionary).duplicate(true)
		_commit()
	weather_changed.emit(weather)
	if auto_cycle:
		_next_change = _rng.randf_range(cycle_min_seconds, cycle_max_seconds)
	if state == Weather.STORM:
		_flash_timer = _rng.randf_range(3.5, 8.0)


func get_wetness() -> float:
	return float(_current.get("wetness", 0.0))


func get_wind_strength() -> float:
	return float(_current.get("wind_strength", 0.0))


func get_wind_direction() -> Vector2:
	var wind := _current.get("wind_dir", Vector3.FORWARD) as Vector3
	return Vector2(wind.x, wind.z).normalized()


func weather_name() -> String:
	match weather:
		Weather.RAIN:
			return "RAIN"
		Weather.STORM:
			return "STORM"
		_:
			return "OVERCAST"


func is_inside() -> bool:
	return _interior_count > 0


## Fires a lightning flash and schedules the matching thunder. Public so
## captures and tests can force a flash instead of waiting for the storm timer.
func flash(strength: float = 1.0) -> void:
	if _lightning == null:
		return
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	_lightning_tween = create_tween()
	_lightning_tween.tween_property(_lightning, "light_energy", 7.5 * strength, 0.05)
	_lightning_tween.tween_property(_lightning, "light_energy", 0.8 * strength, 0.09)
	_lightning_tween.tween_property(_lightning, "light_energy", 5.5 * strength, 0.05)
	_lightning_tween.tween_property(_lightning, "light_energy", 0.0, 0.45)
	thunder.emit(strength, _rng.randf_range(0.4, 1.7))


func _apply_blend(delta: float) -> void:
	var target: Dictionary = _presets[weather]
	var k := clampf(delta * TRANSITION_SPEED, 0.0, 1.0)
	for key: String in target:
		var to: Variant = target[key]
		if not _current.has(key):
			_current[key] = to
			continue
		var from: Variant = _current[key]
		if to is float:
			_current[key] = lerpf(float(from), float(to), k)
		elif to is Color:
			_current[key] = (from as Color).lerp(to as Color, k)
		elif to is Vector3:
			_current[key] = (from as Vector3).lerp(to as Vector3, k)
	_commit()


func _commit() -> void:
	var sky_material: ProceduralSkyMaterial = null
	if _env.sky != null:
		sky_material = _env.sky.sky_material as ProceduralSkyMaterial
	_env.ambient_light_energy = float(_current["ambient_energy"])
	_env.tonemap_exposure = float(_current["exposure"])
	_env.fog_density = float(_current["fog_density"])
	_env.fog_light_color = _current["fog_color"] as Color
	if sky_material != null:
		sky_material.sky_top_color = _current["sky_top"] as Color
		sky_material.sky_horizon_color = _current["sky_horizon"] as Color
		sky_material.ground_horizon_color = _current["sky_ground"] as Color
	_sun.light_energy = float(_current["sun_energy"])
	_sun.light_color = _current["sun_color"] as Color
	if _fill != null:
		_fill.light_energy = float(_current["fill_energy"])
	var wet := float(_current["wetness"])
	if absf(wet - _last_wetness) > 0.002:
		_last_wetness = wet
		RenderingServer.global_shader_parameter_set(&"wetness", wet)
	# Vegetation sway: strength and horizontal direction drive the vertex shader.
	var wind := float(_current["wind_strength"])
	var wind_dir := _current["wind_dir"] as Vector3
	var dir := Vector2(wind_dir.x, wind_dir.z)
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
	if absf(wind - _last_wind) > 0.002 or not dir.is_equal_approx(_last_wind_dir):
		_last_wind = wind
		_last_wind_dir = dir
		RenderingServer.global_shader_parameter_set(&"wind_strength", wind)
		RenderingServer.global_shader_parameter_set(&"wind_direction", dir)


func _update_rain(delta: float) -> void:
	if _rain == null or _camera == null:
		return
	var visible_rain := float(_current["rain"])
	if is_inside():
		visible_rain = 0.0
	_rain.emitting = visible_rain > 0.03
	# CPUParticles3D has no amount_ratio (that is a GPU-particles property), so
	# density differences come from fall speed and slant rather than reallocating
	# the pool every frame.
	_rain.direction = _current["rain_dir"] as Vector3
	_rain.initial_velocity_min = float(_current["rain_speed"]) * 0.8
	_rain.initial_velocity_max = float(_current["rain_speed"])
	# Keep the volume over the camera; local_coords is false so drops keep
	# falling in world space while the emitter follows the view.
	_rain.global_position = _camera.global_position + Vector3(0.0, 11.0, 0.0)


func _update_lightning(delta: float) -> void:
	if not lightning_enabled or _lightning == null:
		return
	if weather != Weather.STORM:
		_flash_timer = maxf(_flash_timer, 3.0)
		return
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		flash(_rng.randf_range(0.7, 1.15))
		_flash_timer = _rng.randf_range(5.0, 13.0)


func _create_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = maxi(rain_amount, 1)
	_rain.lifetime = 1.1
	_rain.preprocess = 0.8
	_rain.local_coords = false
	_rain.emitting = false
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(21.0, 0.6, 21.0)
	_rain.direction = Vector3(0.18, -1.0, 0.08)
	_rain.spread = 4.0
	_rain.initial_velocity_min = 17.0
	_rain.initial_velocity_max = 22.0
	_rain.gravity = Vector3(0.0, -7.0, 0.0)
	_rain.scale_amount_min = 0.6
	_rain.scale_amount_max = 1.25
	_rain.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak := QuadMesh.new()
	streak.size = Vector2(0.03, 0.72)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.66, 0.73, 0.8, 0.38)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	streak.material = material
	_rain.mesh = streak
	add_child(_rain)


func _create_lightning() -> void:
	_lightning = DirectionalLight3D.new()
	_lightning.name = "Lightning"
	_lightning.light_color = Color(0.78, 0.85, 1.0)
	_lightning.light_energy = 0.0
	_lightning.shadow_enabled = false
	_lightning.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_lightning.rotation_degrees = Vector3(-62.0, 24.0, 0.0)
	add_child(_lightning)


func _connect_interior_zones() -> void:
	for zone: Node in get_tree().get_nodes_in_group(&"interior_zone"):
		if zone.has_signal(&"occupancy_changed"):
			zone.connect(&"occupancy_changed", _on_interior_changed)


func _on_interior_changed(inside: bool) -> void:
	_interior_count = maxi(_interior_count + (1 if inside else -1), 0)


func _pick_next() -> int:
	match weather:
		Weather.OVERCAST:
			return Weather.RAIN
		Weather.RAIN:
			return Weather.STORM if _rng.randf() < storm_chance else Weather.OVERCAST
		_:
			return Weather.OVERCAST


func _build_presets() -> Dictionary:
	return {
		Weather.OVERCAST: {
			"sun_energy": 0.95,
			"sun_color": Color(1.0, 0.94, 0.85),
			"fill_energy": 0.28,
			"ambient_energy": 0.46,
			"exposure": 0.98,
			"fog_density": 0.0022,
			"fog_color": Color(0.47, 0.514, 0.541),
			"sky_top": Color(0.145, 0.184, 0.231),
			"sky_horizon": Color(0.361, 0.388, 0.404),
			"sky_ground": Color(0.47, 0.51, 0.54),
			"wetness": 0.0,
			"rain": 0.0,
			"rain_dir": Vector3(0.18, -1.0, 0.08),
			"rain_speed": 20.0,
			"wind_strength": 0.4,
			"wind_dir": Vector3(0.92, 0.0, 0.39),
		},
		Weather.RAIN: {
			"sun_energy": 0.5,
			"sun_color": Color(0.83, 0.87, 0.92),
			"fill_energy": 0.32,
			"ambient_energy": 0.4,
			"exposure": 0.93,
			"fog_density": 0.0046,
			"fog_color": Color(0.4, 0.44, 0.47),
			"sky_top": Color(0.1, 0.128, 0.155),
			"sky_horizon": Color(0.28, 0.31, 0.335),
			"sky_ground": Color(0.36, 0.39, 0.41),
			"wetness": 0.62,
			"rain": 0.85,
			"rain_dir": Vector3(0.24, -1.0, 0.1),
			"rain_speed": 22.0,
			"wind_strength": 0.75,
			"wind_dir": Vector3(0.95, 0.0, 0.31),
		},
		Weather.STORM: {
			"sun_energy": 0.3,
			"sun_color": Color(0.74, 0.8, 0.88),
			"fill_energy": 0.36,
			"ambient_energy": 0.33,
			"exposure": 0.84,
			"fog_density": 0.0068,
			"fog_color": Color(0.33, 0.37, 0.4),
			"sky_top": Color(0.065, 0.085, 0.11),
			"sky_horizon": Color(0.22, 0.25, 0.28),
			"sky_ground": Color(0.29, 0.32, 0.35),
			"wetness": 1.0,
			"rain": 1.0,
			"rain_dir": Vector3(0.45, -1.0, 0.22),
			"rain_speed": 26.0,
			"wind_strength": 1.0,
			"wind_dir": Vector3(0.88, 0.0, 0.47),
		},
	}
