extends Node
## Visual verification captures.
##
## Runs the real renderer (not --headless), frames the district from several
## fixed viewpoints and writes PNGs to res://screenshots. Used to review layout
## and lighting while iterating; not part of the shipped game. ProgressState is
## reset for a cold world and restored at the end, so captures never write to
## the real save.
##
## Runs as a scene so autoloads resolve exactly like the game:
##   godot --path . res://tests/capture.tscn --resolution 1280x720

const OUTPUT_DIR := "res://screenshots"

var _world: Node3D
var _progress: Node = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_progress = get_node_or_null("/root/ProgressState")
	var original_progress: Dictionary = {}
	if _progress != null:
		original_progress = _progress.call("export_state") as Dictionary
		_progress.set("persistence_enabled", false)
		_progress.call("reset")

	var packed := load("res://world/main.tscn") as PackedScene
	if packed == null:
		printerr("capture: cannot load main scene")
		get_tree().quit(1)
		return
	_world = packed.instantiate() as Node3D
	add_child(_world)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout

	var hud := _world.get_node_or_null("DevHUD") as CanvasLayer
	if hud != null:
		hud.visible = false

	await _shot("zone_start.png", Vector3(0, 1.9, 58), Vector3(0, 1.4, 30), 68.0)
	await _shot("zone_yard.png", Vector3(0, 24, 92), Vector3(0, 1.5, 10), 62.0)
	await _shot("zone_factory.png", Vector3(-18, 4.5, 26), Vector3(-70, 12, -8), 66.0)
	await _shot("zone_warehouse.png", Vector3(20, 3.0, 26), Vector3(70, 8, -5), 66.0)
	await _shot("zone_tower.png", Vector3(0, 2.2, 20), Vector3(48, 15, -95), 62.0)
	await _shot("zone_road.png", Vector3(0, 2.4, 118), Vector3(0, 3.0, -20), 70.0)
	# 0.8.0-m5 wall fix: the stretch of road that used to dead-end on an
	# invisible 24 m slab at z = 0, plus the now-visible perimeter.
	await _shot("wall_road_open.png", Vector3(0, 2.1, 26), Vector3(0, 1.7, -20), 66.0)
	await _shot("perimeter_north.png", Vector3(0, 2.0, -124), Vector3(0, 2.2, -146), 62.0)
	await _shot("perimeter_east.png", Vector3(118, 2.3, 18), Vector3(146, 2.3, 18), 62.0)
	await _shot("zone_aerial.png", Vector3(0, 140, 180), Vector3(0, 0, -20), 58.0)
	await _shot("zone_pen.png", Vector3(14, 24, -66), Vector3(14, 0.6, -86), 46.0)

	await _shot_gameplay("player_spawn.png", Vector3(0, 0.15, 58), 0.55, 8.0)
	await _shot_gameplay("player_factory.png", Vector3(-26, 0.15, 14), -1.2, 10.0)
	await _shot_gameplay("player_pen.png", Vector3(14, 0.2, -75.5), 0.0, 6.0)

	await _shot_drone("drone_mode.png", Vector3(0, 0.15, 58), Vector3(0, 9, 30), 0.0, 9.0, 0.0)
	await _shot_drone("drone_scan.png", Vector3(0, 0.15, 58), Vector3(0.6, 4.0, 56.0), 0.0, 33.0, 1.3)
	await _shot_drone("drone_range.png", Vector3(0, 0.15, 58), Vector3(0, 20, -2), 0.0, 8.0, 0.0)
	await _shot_drone("drone_pen.png", Vector3(14, 0.2, -76.0), Vector3(14, 2.4, -84.4), 0.0, 17.0, 1.3)
	await _shot_drone("drone_scan_pulse.png", Vector3(0, 0.15, -70), Vector3(12, 4.5, -83.5), 0.0, 22.0, 0.05)

	# Back on foot for the interior captures.
	var system := _world.get_node_or_null("DroneSystem")
	if system != null and bool(system.call("is_deployed")):
		system.call("recall")
	await get_tree().create_timer(1.0).timeout

	# Milestone 4: pump house annex, still sealed before the feed is restored.
	var pump := get_tree().get_first_node_in_group(&"pump_house") as PumpHouse
	if pump == null:
		printerr("capture: pump house missing")
	else:
		await _aim_player(Vector3(-46.0, 0.15, 22.6), 0.0, 4.0)
		await _shot("pump_house_sealed.png", Vector3(-43.2, 2.1, 24.6), Vector3(-46.0, 2.0, 19.9), 62.0)

	# Milestone 3: relay shed exterior, interaction prompts and powered interior.
	var shed := get_tree().get_first_node_in_group(&"relay_shed") as RelayShed
	if shed == null:
		printerr("capture: relay shed missing")
	else:
		await _aim_player(Vector3(13.2, 0.15, -53.2), 0.4, 5.6)
		await _shot("shed_exterior.png", Vector3(14.8, 1.9, -49.9), Vector3(11.6, 1.35, -56.0), 58.0)

		_set_flag(&"shed_code_known")
		shed.door.set_open(true)
		await get_tree().create_timer(0.8).timeout
		await _aim_player(Vector3(10.2, 0.15, -60.6), 1.17, 14.0)
		await _shot("shed_terminal_prompt.png", Vector3(11.3, 1.72, -59.0), Vector3(8.5, 1.0, -61.5), 56.0)

		_set_flag(&"shed_terminal_read")
		_set_flag(&"feeder_map")
		await _aim_player(Vector3(11.3, 0.15, -61.2), -0.3, -3.0)
		await _shot("shed_cabinet_prompt.png", Vector3(14.1, 1.72, -60.4), Vector3(11.6, 1.35, -63.8), 56.0)

		var opened := bool(shed.cabinet.call("open_cabinet"))
		print("capture: breaker cabinet open=", opened)
		await get_tree().create_timer(0.8).timeout
		var player := _world.get_node_or_null("Player") as PlayerController
		if player != null:
			player.global_position = Vector3(12.0, 0.15, -45.0)
		await get_tree().create_timer(0.3).timeout
		await _shot("shed_cabinet_open.png", Vector3(12.0, 1.55, -61.65), Vector3(12.0, 1.35, -63.9), 52.0)

		var by_index: Dictionary = {}
		for node: Node in shed.cabinet.find_children("*", "", true, false):
			var lever := node as BreakerLever
			if lever != null:
				by_index[lever.lever_index] = lever
		for index: int in [3, 1, 4, 2]:
			var lever := by_index.get(index) as BreakerLever
			if lever != null:
				lever.interact(player)
				await get_tree().process_frame
		await get_tree().create_timer(1.6).timeout
		await _shot("shed_powered.png", Vector3(12.0, 1.62, -57.15), Vector3(12.0, 1.15, -63.9), 70.0)
		await _shot("shed_exterior_powered.png", Vector3(12.0, 2.05, -49.6), Vector3(12.0, 1.9, -56.0), 58.0)

	# Milestone 4: the annex with the feed restored.
	if pump != null:
		_reset_notifications()
		await _shot("pump_house_exterior.png", Vector3(-33.0, 3.1, 27.0), Vector3(-46.0, 2.7, 14.0), 62.0)
		await _shot_gameplay("pump_house_door.png", Vector3(-46.0, 0.15, 22.4), 0.0, 3.0)
		pump.door.set_open(true)
		await get_tree().create_timer(1.0).timeout
		await _aim_player(Vector3(-48.8, 0.15, 16.4), 0.7, 2.0)
		await _shot("pump_house_interior.png", Vector3(-46.0, 1.75, 19.4), Vector3(-46.0, 2.5, 9.0), 72.0)
		await _shot("pump_house_catwalk.png", Vector3(-41.2, 4.1, 16.4), Vector3(-46.8, 2.4, 10.2), 64.0)
		await _aim_player(Vector3(-43.8, 2.95, 9.9), 0.0, 8.0)
		await _shot("pump_house_terminal_prompt.png", Vector3(-41.7, 4.3, 10.7), Vector3(-43.9, 3.25, 8.55), 60.0)

	# Milestone 4: factory floor and warehouse bay interiors.
	var factory := get_tree().get_first_node_in_group(&"factory_floor") as IndustrialHall
	var bay := get_tree().get_first_node_in_group(&"warehouse_bay") as IndustrialHall
	if factory == null or bay == null:
		printerr("capture: industrial halls missing")
	else:
		factory.door.set_open(true)
		bay.door.set_open(true)
		await get_tree().create_timer(1.0).timeout

		_reset_notifications()
		await _aim_player(Vector3(-80.0, 0.15, 26.2), 0.0, 2.0)
		await _shot("factory_hall_exterior.png", Vector3(-72.5, 2.7, 31.0), Vector3(-80.0, 2.4, 20.0), 66.0)
		await _aim_player(Vector3(-80.0, 0.15, 10.2), 0.0, 2.0)
		await _shot("factory_hall_interior.png", Vector3(-80.0, 1.75, 22.5), Vector3(-80.0, 1.6, 8.0), 74.0)
		await _shot("factory_hall_terminal_prompt.png", Vector3(-77.2, 1.9, 12.4), Vector3(-80.0, 1.15, 8.1), 60.0)

		_reset_notifications()
		await _aim_player(Vector3(70.0, 0.15, 55.6), 0.0, 2.0)
		await _shot("warehouse_bay_exterior.png", Vector3(77.5, 2.7, 60.0), Vector3(70.0, 2.5, 49.0), 66.0)
		await _aim_player(Vector3(70.0, 0.15, 39.4), 0.0, 2.0)
		await _shot("warehouse_bay_interior.png", Vector3(70.0, 1.75, 51.6), Vector3(70.0, 1.7, 37.5), 74.0)
		await _shot("warehouse_bay_terminal_prompt.png", Vector3(72.8, 1.9, 41.6), Vector3(70.0, 1.2, 37.5), 60.0)

	# Milestone 4: wind-reactive vegetation close-ups.
	_reset_notifications()
	await _shot("vegetation_grass.png", Vector3(-16.0, 1.15, 52.0), Vector3(-22.0, 0.5, 44.0), 52.0)
	await _shot("vegetation_undergrowth.png", Vector3(50.0, 1.6, 72.0), Vector3(58.0, 1.2, 62.0), 58.0)

	# Milestone 5.1: south-yard expansion, ambient cast and field medicine.
	# Park the explorer in the new zone first so no stale terminal prompt from the
	# warehouse capture floats over the free-camera shots.
	var yard_player := _world.get_node_or_null("Player") as PlayerController
	if yard_player != null:
		yard_player.global_position = Vector3(88.0, 0.15, 112.0)
		await get_tree().create_timer(0.5).timeout
	_reset_notifications()
	await _shot("south_yard_aerial.png", Vector3(4.0, 78.0, 198.0), Vector3(86.0, 0.0, 116.0), 55.0)
	await _shot("south_yard_entry.png", Vector3(46.0, 2.9, 90.0), Vector3(88.0, 1.6, 118.0), 68.0)
	await _shot("south_yard_containers.png", Vector3(62.0, 3.4, 104.0), Vector3(92.0, 2.0, 128.0), 70.0)
	await _shot_gameplay("south_yard_player.png", Vector3(66.0, 0.15, 104.0), -1.45, 6.0)
	await _shot("ambient_survivors.png", Vector3(4.0, 2.4, 66.0), Vector3(-6.0, 1.2, 55.0), 52.0)

	# Field medicine: take damage, walk onto the dock medkit and frame the toast.
	var dock_player := _world.get_node_or_null("Player") as PlayerController
	var dock_health := dock_player.get_node_or_null("Health") as HealthComponent if dock_player != null else null
	if dock_health != null:
		dock_health.reset()
		dock_health.take_damage(55.0)
		dock_player.global_position = Vector3(-2.5, 0.2, 51.5)
		await get_tree().create_timer(0.7).timeout
		await _shot("medkit_heal.png", Vector3(-0.4, 2.2, 57.6), Vector3(-2.5, 1.0, 51.6), 58.0)

	# Milestone 5: the model library zones. Open both hall doors so the interior
	# shots show the room, not the sealed slab.
	var armoury := get_tree().get_first_node_in_group(&"armoury") as IndustrialHall
	var clinic := get_tree().get_first_node_in_group(&"clinic") as IndustrialHall
	if armoury != null and clinic != null:
		armoury.door.set_open(true)
		clinic.door.set_open(true)
		await get_tree().create_timer(0.8).timeout
		_reset_notifications()
		await _shot("armoury_exterior.png", Vector3(-118.0, 3.2, -80.5), Vector3(-105.0, 1.8, -89.0), 62.0)
		await _aim_player(Vector3(-105.0, 0.15, -85.6), 0.0, 4.0)
		await _shot("armoury_door.png", Vector3(-105.0, 1.85, -84.2), Vector3(-105.0, 1.5, -91.0), 62.0)
		await _shot("armoury_rack.png", Vector3(-112.4, 1.95, -90.2), Vector3(-113.0, 1.5, -102.0), 76.0)
		await _shot("armoury_pickups.png", Vector3(-112.2, 1.95, -88.9), Vector3(-106.2, 0.75, -97.2), 74.0)

		_reset_notifications()
		await _aim_player(Vector3(-30.0, 0.15, -110.0), 0.0, 4.0)
		await _shot("field_clinic_interior.png", Vector3(-30.0, 1.8, -108.2), Vector3(-35.0, 1.3, -118.4), 72.0)
		await _shot("field_clinic_ward.png", Vector3(-37.8, 1.95, -119.7), Vector3(-31.2, 0.85, -121.6), 70.0)

	_reset_notifications()
	await _shot("fuel_depot.png", Vector3(-122.0, 6.5, 34.0), Vector3(-110.0, 0.5, 17.5), 62.0)

	# Korean village: aerial layout, the street approach and the inside of the
	# open-fronted mud house.
	_reset_notifications()
	await _shot("village_aerial.png", Vector3(-66.0, 28.0, 74.0), Vector3(-98.0, 1.0, 102.0), 55.0)
	await _shot("village_street.png", Vector3(-84.0, 2.3, 88.0), Vector3(-100.0, 1.3, 104.0), 68.0)
	await _aim_player(Vector3(-99.2, 0.15, 100.0), PI, 4.0)
	await _shot("village_house_interior.png", Vector3(-102.1, 1.7, 97.9), Vector3(-96.8, 1.1, 101.6), 74.0)

	# Cistern: the cut in the yard, the stair, and the chamber under the vault.
	_reset_notifications()
	await _shot("cistern_descent.png", Vector3(-58.0, 2.6, 7.4), Vector3(-54.8, -2.2, 15.2), 64.0)
	await _aim_player(Vector3(-54.85, 0.15, 8.4), PI, 12.0)
	await _shot("cistern_entrance.png", Vector3(-54.85, 2.1, 8.0), Vector3(-54.85, -2.4, 15.0), 66.0)
	await _shot("cistern_chamber.png", Vector3(-54.6, -2.1, 14.5), Vector3(-53.0, -2.1, 21.5), 74.0)

	# Milestone 4: weather states. Pinned so captures never race the auto-cycle.
	_reset_notifications()
	var weather := _world.get_node_or_null("Weather") as WeatherSystem
	if weather == null:
		printerr("capture: weather system missing")
	else:
		weather.auto_cycle = false
		weather.lightning_enabled = false
		var rain_camera := Vector3(0.0, 0.15, 44.0)
		weather.set_weather(WeatherSystem.Weather.RAIN, true)
		await get_tree().create_timer(1.4).timeout
		await _shot_gameplay("weather_rain.png", rain_camera, 0.12, 4.0)

		weather.set_weather(WeatherSystem.Weather.STORM, true)
		await get_tree().create_timer(1.4).timeout
		await _shot_gameplay("weather_storm.png", rain_camera, 0.12, 4.0)

		# Hold the flash light on for the exposure instead of racing a 50 ms peak.
		var lightning := weather.get_node_or_null("Lightning") as DirectionalLight3D
		if lightning != null:
			lightning.light_energy = 6.0
		await _shot_gameplay("weather_lightning.png", rain_camera, 0.12, 4.0)
		if lightning != null:
			lightning.light_energy = 0.0
		# Sodium streetlights against the storm: the district feed at work.
		await _shot("streetlights_powered.png", Vector3(0.0, 2.8, 56.0), Vector3(0.0, 3.8, -10.0), 68.0)
		weather.set_weather(WeatherSystem.Weather.OVERCAST, true)
		await get_tree().create_timer(0.4).timeout

	if _progress != null:
		_progress.call("import_state", original_progress)
		_progress.set("persistence_enabled", true)

	get_tree().quit(0)


func _set_flag(flag: StringName) -> void:
	if _progress != null:
		_progress.call("set_flag", flag, true)


## Places the on-foot player so the interaction sensor focuses a target, without
## taking the screenshot: a free camera then frames the prompt from a better angle.
func _aim_player(player_pos: Vector3, yaw: float, pitch: float) -> void:
	var player := _world.get_node_or_null("Player") as PlayerController
	var rig := _world.get_node_or_null("Player/CameraRig")
	if player == null or rig == null:
		printerr("capture: player rig missing")
		return
	player.velocity = Vector3.ZERO
	player.global_position = player_pos
	rig.set("yaw", yaw)
	rig.set("pitch", pitch)
	rig.call("_apply_rotation")
	rig.call("bind_target", player)
	await get_tree().create_timer(0.8).timeout


func _shot_drone(file_name: String, player_pos: Vector3, drone_pos: Vector3, yaw: float,
		pitch: float, scan_wait: float) -> void:
	var player := _world.get_node_or_null("Player") as Node3D
	var system := _world.get_node_or_null("DroneSystem")
	var drone := _world.get_node_or_null("Drone") as Node3D
	var rig := _world.get_node_or_null("Drone/CameraRig")
	var camera := _world.get_node_or_null("Drone/CameraRig/SpringArm/Camera") as Camera3D
	if player == null or system == null or drone == null or rig == null or camera == null:
		printerr("capture: drone rig missing")
		return
	player.global_position = player_pos
	if bool(system.call("is_deployed")):
		system.call("recall")
	await get_tree().create_timer(0.5).timeout
	if not bool(system.call("is_deployed")):
		system.call("deploy")
	await get_tree().create_timer(0.55).timeout
	drone.global_position = drone_pos
	rig.call("bind_target", drone)
	rig.set("yaw", yaw)
	rig.set("pitch", pitch)
	rig.call("_apply_rotation")
	camera.current = true
	_reset_notifications()
	if scan_wait > 0.0:
		var waited := 0.0
		while not bool(system.call("is_scan_ready")) and waited < 3.0:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		system.call("request_scan")
		await get_tree().create_timer(scan_wait).timeout
	await get_tree().create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.15).timeout
	camera.current = true
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		printerr("capture: null image for %s" % file_name)
		return
	var err := image.save_png(OUTPUT_DIR.path_join(file_name))
	print("capture: %s -> %s" % [file_name, "ok" if err == OK else "error %d" % err])


func _reset_notifications() -> void:
	for path in ["GameHUD/Root/Toast", "GameHUD/Root/Discovery"]:
		var item := _world.get_node_or_null(path) as CanvasItem
		if item != null:
			item.modulate.a = 0.0


func _shot_gameplay(file_name: String, player_pos: Vector3, yaw: float, pitch: float) -> void:
	var player := _world.get_node_or_null("Player") as Node3D
	var camera_rig := _world.get_node_or_null("Player/CameraRig")
	var camera := _world.get_node_or_null("Player/CameraRig/SpringArm/Camera") as Camera3D
	if player == null or camera == null or camera_rig == null:
		printerr("capture: player rig missing")
		return
	player.global_position = player_pos
	camera_rig.set("yaw", yaw)
	camera_rig.set("pitch", pitch)
	camera_rig.call("_apply_rotation")
	camera_rig.call("bind_target", player)
	camera.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image != null:
		var err := image.save_png(OUTPUT_DIR.path_join(file_name))
		print("capture: %s -> %s" % [file_name, "ok" if err == OK else "error %d" % err])


func _shot(file_name: String, eye: Vector3, look_at_point: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.fov = fov
	camera.near = 0.1
	camera.far = 800.0
	_world.add_child(camera)
	camera.global_position = eye
	camera.look_at(look_at_point, Vector3.UP)
	camera.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		printerr("capture: null image for %s" % file_name)
	else:
		var path := OUTPUT_DIR.path_join(file_name)
		var err := image.save_png(path)
		print("capture: %s -> %s" % [file_name, "ok" if err == OK else "error %d" % err])
	camera.queue_free()
	await get_tree().process_frame
