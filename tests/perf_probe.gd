extends Node
## Performance probe.
##
## Loads the district in the real renderer, discards the first second (shader
## compilation and import warmup) and reports frame-time statistics plus draw
## calls. Runs as a scene so autoloads resolve exactly like the game:
##   godot --path . res://tests/perf_probe.tscn --resolution 1280x720
## Add `-- --drone` to sample the wide drone view instead of the on-foot view,
## `-- --powered` to switch the district feed on, `-- --uncapped` to disable
## vsync and measure real frame times, `-- --yard` to sample the south-yard
## expansion instead of the spawn view, and `-- --no-rain`,
## `-- --no-streetlights` or `-- --no-pump` to isolate what a frame costs.

const WARMUP_FRAMES := 90
const SAMPLE_FRAMES := 300


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	var progress := get_node_or_null("/root/ProgressState")
	if progress != null:
		progress.set("persistence_enabled", false)
		progress.call("reset")
	var packed := load("res://world/main.tscn") as PackedScene
	if packed == null:
		printerr("perf: cannot load world")
		get_tree().quit(1)
		return
	var world := packed.instantiate()
	add_child(world)
	var user_args := OS.get_cmdline_user_args()
	# Uncapped mode: vsync normally pins every frame at 16.7 ms, which says
	# nothing about headroom. Disable it to read the real frame cost.
	var uncapped := user_args.has("--uncapped")
	if uncapped:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	# Optional worst case: all powered lights on (street bank plus interiors).
	var powered := user_args.has("--powered")
	if powered:
		var progress_state := get_node_or_null("/root/ProgressState")
		if progress_state != null:
			progress_state.call("set_flag", &"power_restored", true)
	await get_tree().create_timer(1.2).timeout

	# Diagnostic toggles: drop one feature at a time to see its frame cost.
	var skipped: Array[String] = []
	if user_args.has("--no-rain"):
		var rain := world.get_node_or_null("Weather/Rain") as Node
		if rain != null:
			rain.queue_free()
			skipped.append("rain")
	if user_args.has("--no-streetlights"):
		var bank := world.get_node_or_null("StreetLights") as Node
		if bank != null:
			bank.queue_free()
			skipped.append("streetlights")
	if user_args.has("--no-pump"):
		for pump: Node in get_tree().get_nodes_in_group(&"pump_house"):
			pump.queue_free()
			skipped.append("pump")
	if not skipped.is_empty():
		await get_tree().process_frame
		await get_tree().process_frame

	var drone_mode := user_args.has("--drone")
	if drone_mode:
		await _prepare_drone(world)
		await get_tree().create_timer(0.8).timeout
	var player_node := world.get_node_or_null("Player") as Node3D
	var camera_node := world.get_node_or_null("Player/CameraRig/SpringArm/Camera") as Camera3D

	# Optional second hot spot: the south-yard expansion, seen from the apron.
	if user_args.has("--yard") and player_node != null:
		player_node.global_position = Vector3(86.0, 0.15, 122.0)
		var rig := world.get_node_or_null("Player/CameraRig")
		if rig != null:
			rig.set("yaw", 3.0)
			rig.set("pitch", 6.0)
			rig.call("_apply_rotation")
		await get_tree().create_timer(0.5).timeout

	for i in WARMUP_FRAMES:
		await get_tree().process_frame

	var samples: Array[float] = []
	var draws: Array[int] = []
	for i in SAMPLE_FRAMES:
		var start := Time.get_ticks_usec()
		await get_tree().process_frame
		samples.append(float(Time.get_ticks_usec() - start) / 1000.0)
		draws.append(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		))

	samples.sort()
	draws.sort()
	var total := 0.0
	for value in samples:
		total += value
	var average := total / samples.size()
	var median := samples[samples.size() / 2]
	var p95 := samples[int(samples.size() * 0.95)]
	var worst := samples[samples.size() - 1]
	print("PERF viewport=%s preset=%s mode=%s%s%s%s" % [
		DisplayServer.window_get_size(),
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		"drone" if drone_mode else "on_foot",
		" powered" if powered else "",
		" uncapped" if uncapped else "",
		" minus=" + ",".join(skipped) if not skipped.is_empty() else "",
	])
	print("PERF frames=%d avg=%.2f ms (%.0f fps) median=%.2f ms p95=%.2f ms worst=%.2f ms" % [
		samples.size(), average, 1000.0 / average, median, p95, worst,
	])
	print("PERF scene player=%s cam=%s weather=%s" % [
		player_node.global_position if player_node != null else "?",
		camera_node.global_position if camera_node != null else "?",
		(world.get_node_or_null("Weather") as Node).get("weather") if world.get_node_or_null("Weather") != null else "?",
	])
	print("PERF draw_calls=%d (median of %d frames) max=%d primitives=%d objects=%d" % [
		draws[draws.size() / 2],
		draws.size(),
		draws[draws.size() - 1],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
	])
	get_tree().quit(0)


## Deploys the drone and parks it over the yard so the sample covers the
## wide drone view (more visible geometry than the on-foot test).
func _prepare_drone(world: Node) -> void:
	var player := world.get_node_or_null("Player") as Node3D
	var system := world.get_node_or_null("DroneSystem")
	var drone := world.get_node_or_null("Drone") as Node3D
	if player == null or system == null or drone == null:
		printerr("perf: drone rig missing")
		return
	player.global_position = Vector3(0, 0.15, 58)
	system.call("deploy")
	await get_tree().create_timer(0.4).timeout
	drone.global_position = Vector3(0, 18, 10)
	var rig := world.get_node_or_null("Drone/CameraRig")
	if rig != null:
		rig.set("pitch", 14.0)
		rig.call("_apply_rotation")
	await get_tree().create_timer(0.3).timeout
