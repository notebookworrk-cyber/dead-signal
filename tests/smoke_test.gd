extends Node
## Headless smoke test for Milestones 1-3.
##
## Verifies the project boots, the district assembles, every layout reference
## exists, collision is present, and the player controller moves, sprints,
## jumps, and respawns. Then exercises the scout drone: deploy/recall, flight,
## battery drain, scanning, follow mode, range auto-recall and dock recharge.
## Finally drives the relay-shed interaction chain: dock terminal, locked door,
## maintenance log, gated breaker cabinet, sequence trip, power restore,
## powered lights and save/restore of the solved state.
##
## ProgressState is reset and persistence-disabled for the run, then restored,
## so a smoke run never overwrites a real save.
## Run:
##   godot --headless --path . res://tests/smoke_test.tscn

var _checks: int = 0
var _failures: int = 0
var _world: Node3D
var _player: PlayerController
var _original_progress: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- DEAD SIGNAL smoke test ---")
	_original_progress = ProgressState.export_state()
	ProgressState.persistence_enabled = false
	ProgressState.reset()
	_test_project_settings()
	await _boot_world()
	if _world == null:
		_finish()
		return
	_test_district()
	await _test_open_structures()
	await _test_perimeter_and_road()
	_test_collision_truth()
	_test_layout_references()
	# Movement checks drive actions synthetically; the guard test toggles that
	# off to exercise phantom-joypad filtering first.
	InputGuard.accept_synthetic_input = true
	await _test_input_guard()
	await _test_player_movement()
	_test_camera_look()
	_test_player_model()
	await _test_jump()
	await _test_checkpoint()
	await _test_drone()
	await _test_interactions()
	await _test_weather()
	await _test_pump_house()
	await _test_industrial_halls()
	await _test_streetlights()
	_test_pause()
	_test_save_system()
	await _test_progress_persistence()
	await _test_combat()
	await _test_content_pass()
	_finish()


func _test_project_settings() -> void:
	var main_scene := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_scene != "" and ResourceLoader.exists(main_scene), "main scene registered")
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump",
			"crouch", "interact", "pause_game", "drone_deploy", "drone_scan", "camera_reset",
			"fire", "aim", "reload", "melee", "weapon_1", "weapon_2", "weapon_next"]:
		_check(InputMap.has_action(action), "input action '%s' exists" % action)
	_check(String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility",
		"compatibility renderer configured")


func _boot_world() -> void:
	var packed := load("res://world/main.tscn") as PackedScene
	_check(packed != null, "world/main.tscn loads")
	if packed == null:
		return
	_world = packed.instantiate() as Node3D
	add_child(_world)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_player = _world.get_node_or_null("Player") as PlayerController
	_check(_player != null, "player instance present")
	# The encounters spawn their waves on ready. Clear them so the movement,
	# drone and interaction checks are not chased around the district; the combat
	# pass spawns its own bodies at known positions.
	for infected: Node in get_tree().get_nodes_in_group(&"infected"):
		infected.queue_free()
	await get_tree().process_frame


func _test_open_structures() -> void:
	# The lattice towers ship authored convex collision (`-convcolonly` meshes in
	# the GLB). The builder must not wrap them in a merged AABB again: that solid
	# box was the invisible wall that blocked the ground around and between the
	# legs.
	_check(
		not _ray_hits_world(Vector3(-36.0, 1.0, -43.4), Vector3(-8.0, 1.0, -43.4)),
		"water tower footprint is walkable between the legs"
	)
	_check(
		_ray_hits_world(Vector3(-30.0, 1.0, -42.3), Vector3(-14.0, 1.0, -42.3)),
		"water tower leg still blocks"
	)
	_check(
		not _ray_hits_world(Vector3(44.0, 1.0, -110.0), Vector3(44.0, 1.0, -80.0)),
		"radio tower footprint is open beside the mast"
	)
	_check(
		_ray_hits_world(Vector3(40.0, 1.0, -95.0), Vector3(52.0, 1.0, -95.0)),
		"radio tower mast still blocks"
	)


## Regression for the 0.8.0-m5 wall fix.
##
## The old `Bounds` node had East/West rotated 90 degrees, so their 300 m axis
## ran along X instead of Z: a 24 m tall, invisible slab straight across z = 0
## that cut the main road in half. The player reported a wall "in the middle,
## like there is road" walking straight out of spawn. These checks fail if any
## collider ever sits in the road corridor again, and they prove the perimeter
## is both solid and visible.
func _test_perimeter_and_road() -> void:
	# 1. The exact reported spot: the road corridor around z = 0 must be empty.
	var corridor := AABB(Vector3(-3.0, 0.05, -2.0), Vector3(6.0, 2.0, 4.0))
	var blockers := _box_blockers(corridor)
	_check(
		blockers.is_empty(),
		"road corridor at z = 0 has no collider%s" % (
			"" if blockers.is_empty() else " (blocked by %s)" % ", ".join(blockers)
		)
	)

	# 2. Walking straight out of spawn: a player capsule must fit the whole way.
	var blocked_at := -1.0
	var z := 58.0
	while z > -40.0:
		if not _capsule_fits(Vector3(0.0, 0.15, z)):
			blocked_at = z
			break
		z -= 1.5
	var walk_label := "player capsule walks spawn -> district centre"
	if blocked_at >= 0.0:
		walk_label = "player capsule blocked at z = %.1f" % blocked_at
	_check(blocked_at < 0.0, walk_label)
	_check(
		_ray_hits_world(Vector3(0.0, 1.2, 10.0), Vector3(0.0, 1.2, -10.0)) == false,
		"ray across z = 0 on the main road is clear"
	)

	# 3. The perimeter must still be solid in all four directions.
	for side: Array in [
		["north", Vector3(0.0, 1.2, -140.0), Vector3(0.0, 1.2, -150.0)],
		["south", Vector3(0.0, 1.2, 140.0), Vector3(0.0, 1.2, 150.0)],
		["east", Vector3(140.0, 1.2, -120.0), Vector3(150.0, 1.2, -120.0)],
		["west", Vector3(-140.0, 1.2, -120.0), Vector3(-150.0, 1.2, -120.0)],
	]:
		var hit := _ray_hit(side[1] as Vector3, side[2] as Vector3)
		_check(not hit.is_empty(), "perimeter %s wall blocks" % side[0])

	# 4. The perimeter must be visible: one MultiMesh per source mesh, covering
	#    all four sides, with no gaps between the collision and the geometry.
	var perimeter := _world.get_node_or_null("Perimeter")
	_check(perimeter != null, "perimeter node present")
	if perimeter == null:
		return
	var visible_instances := 0
	for mesh_node in perimeter.find_children("*", "MultiMeshInstance3D", true, false):
		var multimesh := (mesh_node as MultiMeshInstance3D).multimesh
		if multimesh != null and multimesh.visible_instance_count > 0:
			visible_instances += multimesh.visible_instance_count
	_check(visible_instances >= 300, "perimeter wall is drawn (%d instances)" % visible_instances)

	var collision_body := perimeter.get_node_or_null("Collision") as StaticBody3D
	_check(collision_body != null, "perimeter collision body present")
	if collision_body == null:
		return
	var shapes := collision_body.find_children("*", "CollisionShape3D", true, false)
	_check(shapes.size() == 4, "perimeter has four collision sides (%d)" % shapes.size())
	var bad_sides: Array[String] = []
	for node in shapes:
		var shape_node := node as CollisionShape3D
		if shape_node.shape is not BoxShape3D:
			bad_sides.append(shape_node.name + " (not a box)")
			continue
		var box := (shape_node.shape as BoxShape3D).size
		var long_axis := maxf(box.x, box.z)
		var thin_axis := minf(box.x, box.z)
		# A side is correct when its long axis runs along the edge it guards.
		var expects_long_z := shape_node.name in ["East", "West"]
		var correct := (box.z >= long_axis if expects_long_z else box.x >= long_axis) and thin_axis < 2.0
		if not correct:
			bad_sides.append("%s (%.1f x %.1f)" % [shape_node.name, box.x, box.z])
	_check(
		bad_sides.is_empty(),
		"perimeter sides are oriented along their own edge%s" % (
			"" if bad_sides.is_empty() else " (bad: %s)" % ", ".join(bad_sides)
		)
	)


func _test_district() -> void:
	var district := _world.get_node_or_null("District")
	_check(district != null, "district node present")
	if district == null:
		return
	_check(district.get_child_count() > 150, "district assembled (%d nodes)" % district.get_child_count())
	var collision_shapes := district.find_children("*", "CollisionShape3D", true, false)
	_check(collision_shapes.size() > 30, "collision shapes in the district (%d)" % collision_shapes.size())
	var shaped := 0
	for shape_node in collision_shapes:
		if shape_node is CollisionShape3D and (shape_node as CollisionShape3D).shape != null:
			shaped += 1
	_check(shaped == collision_shapes.size(), "every collision node carries a shape (%d)" % shaped)

	# Wind shader: batched vegetation must carry the sway material on its mesh.
	var sway_shader: Shader = load("res://shaders/vegetation.gdshader") as Shader
	var sway_surfaces := 0
	for mesh_node in district.find_children("*", "MultiMeshInstance3D", true, false):
		var multimesh := (mesh_node as MultiMeshInstance3D).multimesh
		if multimesh == null or multimesh.mesh == null:
			continue
		var mesh := multimesh.mesh
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as ShaderMaterial
			if material == null or material.shader != sway_shader:
				continue
			if float(material.get_shader_parameter(&"sway_height")) > 0.0:
				sway_surfaces += 1
	_check(sway_shader != null, "vegetation sway shader loads")
	_check(sway_surfaces > 0, "vegetation surfaces use the sway shader (%d)" % sway_surfaces)


## For every GLB placed in the district, the authored `-colonly` hull must not
## stick out past the visible mesh. Anything that does is an invisible wall: the
## 0.7.1 pass only re-centred misaligned bodies, it never measured how far a hull
## overshoots its mesh.
##
## Procedural scenes are excluded on purpose. An industrial hall has no single
## mesh AABB to compare against, and its collision is deliberately the walls and
## roof of a building; the door, wall and interior-zone checks in
## _test_industrial_halls cover it instead.
func _test_collision_truth() -> void:
	var district := _world.get_node_or_null("District")
	_check(district != null, "district present for the collision audit")
	if district == null:
		return
	var audited := 0
	var offenders: Array[String] = []
	var worst := 0.0
	for child in district.get_children():
		if not (child is Node3D) or not child.has_meta(&"layout_entry"):
			continue
		var instance := child as Node3D
		var entry: Dictionary = instance.get_meta(&"layout_entry")
		var scene_path := String(entry.get("scene", ""))
		if not scene_path.ends_with(".glb"):
			continue
		var mesh_box := _node_local_aabb(instance)
		if mesh_box.size == Vector3.ZERO:
			continue
		var body_box := AABB()
		var have := false
		for node in instance.find_children("*", "CollisionShape3D", true, false):
			var shape_node := node as CollisionShape3D
			if shape_node == null or shape_node.shape == null:
				continue
			var debug_mesh := shape_node.shape.get_debug_mesh()
			if debug_mesh == null:
				continue
			var box: AABB = _relative_xf(shape_node, instance) * debug_mesh.get_aabb()
			body_box = box if not have else body_box.merge(box)
			have = true
		if not have:
			continue
		audited += 1
		var scale := instance.scale.abs()
		var peak := maxf(
			maxf(
				maxf(0.0, mesh_box.position.x - body_box.position.x),
				maxf(0.0, mesh_box.position.z - body_box.position.z)
			),
			maxf(
				maxf(0.0, body_box.end.x - mesh_box.end.x),
				maxf(0.0, body_box.end.z - mesh_box.end.z)
			)
		) * maxf(maxf(scale.x, scale.y), scale.z)
		worst = maxf(worst, peak)
		if peak > 0.3:
			offenders.append("%s %.2f m" % [scene_path.get_file(), peak])
	_check(audited > 60, "collision audit covered the GLB district (%d instances)" % audited)
	_check(
		offenders.is_empty(),
		"no GLB collider overhangs its mesh by more than 0.3 m (worst %.2f m)%s" % [
			worst,
			"" if offenders.is_empty() else " (offenders: %s)" % ", ".join(offenders),
		]
	)


func _test_layout_references() -> void:
	var layouts: Array[String] = [
		"res://world/environments/layouts/district_01.json",
		"res://world/environments/layouts/district_library.json",
	]
	var missing: Array[String] = []
	var blockers := 0
	for layout_path: String in layouts:
		var text := FileAccess.get_file_as_string(layout_path)
		var parsed: Variant = JSON.parse_string(text)
		_check(parsed is Array, "%s parses" % layout_path.get_file())
		if not (parsed is Array):
			continue
		for entry: Dictionary in parsed as Array:
			if entry.has("scene"):
				var scene_path := String(entry["scene"])
				if not ResourceLoader.exists(scene_path):
					missing.append(scene_path)
			# A blocker is a raw collider, so nothing but the JSON can catch a
			# typo in `size`; a zero-sized box silently stops being solid.
			if String(entry.get("kind", "")) == "blocker":
				var size_value: Variant = entry.get("size", [])
				if not (size_value is Array) or (size_value as Array).size() < 3 \
						or float((size_value as Array)[0]) < 0.02 \
						or float((size_value as Array)[1]) < 0.02 \
						or float((size_value as Array)[2]) < 0.02:
					missing.append("blocker '%s' has a degenerate size" % String(entry.get("label", "?")))
				else:
					blockers += 1
	_check(missing.is_empty(), "every layout scene exists%s" % ("" if missing.is_empty() else " (missing: %s)" % ", ".join(missing)))
	_check(blockers >= 15, "library layout authors its hand-placed colliders (%d)" % blockers)


func _test_input_guard() -> void:
	var was_synthetic := InputGuard.accept_synthetic_input
	InputGuard.accept_synthetic_input = false
	var motion := InputEventJoypadMotion.new()
	motion.device = 7
	motion.axis = 0
	motion.axis_value = 1.0
	Input.parse_input_event(motion)
	await get_tree().process_frame
	await get_tree().process_frame
	var engine_vector := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var guarded_vector := InputGuard.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	motion.axis_value = 0.0
	Input.parse_input_event(motion)
	await get_tree().process_frame
	await get_tree().process_frame

	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	await get_tree().process_frame
	var keyboard_vector := InputGuard.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	key = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = false
	Input.parse_input_event(key)
	await get_tree().process_frame
	InputGuard.accept_synthetic_input = was_synthetic

	print("INFO  phantom joypad vector seen by engine: %.2f" % engine_vector.length())
	_check(guarded_vector == Vector2.ZERO, "input guard drops phantom joypad input")
	_check(keyboard_vector.length() > 0.5, "input guard keeps keyboard input")


func _test_camera_look() -> void:
	# Mouse look must move both axes by the same pixels-to-degrees ratio. The
	# pitch value is in degrees, so a radian delta would make vertical aim ~57x
	# too slow (the shipped bug: 0.5 degrees for a 120 px drag).
	if _player == null:
		return
	var rig := _player.get_node_or_null("CameraRig") as ThirdPersonCamera
	if rig == null:
		_check(false, "camera rig available for the look check")
		return
	var yaw_before := rig.get_yaw()
	var pitch_before := rig.get_pitch()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(80.0, 60.0)
	# Headless viewports rescale InputEventMouseMotion on push_input, so drive the
	# handler directly here. The real window path is covered by look_flow_test.
	rig.call("_unhandled_input", motion)
	var yaw_delta := rad_to_deg(rig.get_yaw() - yaw_before)
	var pitch_delta := rig.get_pitch() - pitch_before
	var expected := 60.0 * rig.mouse_sensitivity
	_check(absf(yaw_delta + 80.0 * rig.mouse_sensitivity) < 3.0,
		"mouse drag turns the view sideways (%.1f deg)" % yaw_delta)
	_check(absf(pitch_delta - expected) < 3.0,
		"mouse drag turns the view vertically (%.1f deg, expected %.1f)" % [pitch_delta, expected])
	# Leave the rig where the later aim checks expect it.
	rig.set("yaw", yaw_before)
	rig.set("pitch", pitch_before)
	rig.call("_apply_rotation")


func _test_player_model() -> void:
	# The explorer must be the rigged character, not a placeholder: the model
	# root exposes current_clip() and the imported AnimationPlayer carries the
	# full 16-clip set.
	if _player == null:
		return
	var model := _player.get_node_or_null("Model")
	_check(model != null and model.has_method("current_clip"), "player uses the rigged model")
	if model == null:
		return
	var anim := model.get_node_or_null("Character/AnimationPlayer") as AnimationPlayer
	_check(
		anim != null and anim.get_animation_list().size() >= 16,
		"player animation clips imported (%d)" % (anim.get_animation_list().size() if anim != null else 0)
	)
	_check(
		anim != null and anim.has_animation(&"UAL_Jump_Start") and anim.has_animation(&"UAL_Jump_Land"),
		"jump start and land clips merged into the rig"
	)


func _test_player_movement() -> void:
	if _player == null:
		return
	await _settle()
	var start := _player.global_position
	_check(start.y > -0.5, "player is above ground (y=%.2f)" % start.y)
	_check(_player.is_on_floor(), "player is grounded")

	Input.action_press(&"move_forward")
	for i in 30:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	var moved := start - _player.global_position
	_check(moved.length() > 0.8, "player moves with forward input (%.2f m)" % moved.length())
	_check(moved.z > 0.5, "camera-relative forward goes -Z")

	await _settle()
	Input.action_press(&"move_forward")
	for i in 45:
		await get_tree().physics_frame
	var walk_speed := _player.current_speed
	Input.action_press(&"sprint")
	for i in 45:
		await get_tree().physics_frame
	var run_speed := _player.current_speed
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	_check(run_speed > walk_speed + 0.5, "sprint is faster (%.2f -> %.2f m/s)" % [walk_speed, run_speed])

	var camera := _world.get_node_or_null("Player/CameraRig/SpringArm/Camera") as Camera3D
	_check(camera != null and camera.current, "third-person camera is current")


func _test_jump() -> void:
	if _player == null:
		return
	await _settle()
	var ground_y := _player.global_position.y
	var event := InputEventAction.new()
	event.action = &"jump"
	event.pressed = true
	var model := _player.get_node_or_null("Model")
	get_viewport().push_input(event)
	# The jump clip must actually play, not just exist in the library.
	var jump_clip := &""
	for i in 4:
		await get_tree().physics_frame
		if model != null and jump_clip.is_empty():
			jump_clip = StringName(model.call("current_clip"))
	_check(jump_clip == &"UAL_Jump_Start", "jump plays the jump-start clip (%s)" % jump_clip)
	var peak := _player.global_position.y
	for i in 20:
		await get_tree().physics_frame
		peak = maxf(peak, _player.global_position.y)
	_check(peak > ground_y + 0.4, "jump raises the player (%.2f m)" % (peak - ground_y))
	for i in 24:
		await get_tree().physics_frame
	_check(_player.is_on_floor(), "player lands again")


func _test_checkpoint() -> void:
	if _player == null:
		return
	GameManager.set_checkpoint(&"test", Vector3(4, 0.2, 44))
	_check(GameManager.respawn_player(), "respawn_player reports success")
	await get_tree().physics_frame
	var distance := _player.global_position.distance_to(Vector3(4, 0.2, 44))
	_check(distance < 0.6, "player teleported to checkpoint (%.2f m off)" % distance)


func _test_drone() -> void:
	if _player == null:
		return
	var system := _world.get_node_or_null("DroneSystem") as DroneSystem
	var drone := _world.get_node_or_null("Drone") as ScoutDrone
	var hud := _world.get_node_or_null("GameHUD") as GameHUD
	var player_camera := _world.get_node_or_null("Player/CameraRig/SpringArm/Camera") as Camera3D
	var battery := (drone.get_node_or_null("Battery") as DroneBattery) if drone != null else null

	_check(system != null, "drone system present")
	_check(drone != null, "drone instance present")
	_check(hud != null, "game HUD present")
	_check(_world.get_node_or_null("ScanTargets/PadRelay") != null, "scan targets placed in the world")
	if system == null or drone == null or hud == null:
		return
	_check(drone.rotor_count() >= 4, "drone model exposes rotor nodes (%d)" % drone.rotor_count())
	_check(get_tree().get_nodes_in_group(&"scan_targets").size() == 4, "four scan targets registered")

	_check(not system.is_deployed(), "drone starts docked")
	_check(not drone.visible, "drone hidden while docked")
	_check(GameManager.control_mode == GameManager.ControlMode.ON_FOOT, "control starts on foot")

	var deployed := system.deploy()
	_check(deployed, "deploy succeeds")
	_check(system.is_deployed(), "drone reports deployed")
	_check(drone.visible and drone.active, "drone is visible and flying")
	_check(GameManager.control_mode == GameManager.ControlMode.DRONE, "control switches to the drone")
	var card := hud.get_node_or_null("Root/DroneCard") as ColorRect
	_check(card != null and card.visible, "drone telemetry card shown")

	# The character is frozen while the player pilots.
	var player_start := _player.global_position
	Input.action_press(&"move_forward")
	for i in 20:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	var drift := Vector2(_player.global_position.x - player_start.x, _player.global_position.z - player_start.z).length()
	_check(drift < 0.15, "player frozen while piloting (%.2f m)" % drift)

	for i in 30:
		await get_tree().physics_frame
	_check(drone.get_camera() != null and drone.get_camera().current, "drone camera becomes current")

	# Flight and battery drain.
	var charge_before := battery.charge if battery != null else 0.0
	var drone_start := drone.global_position
	Input.action_press(&"move_forward")
	for i in 40:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	var flown := drone.global_position.distance_to(drone_start)
	_check(flown > 1.0, "drone flies with forward input (%.2f m)" % flown)
	_check(battery != null and battery.charge < charge_before - 0.1, "flight drains the battery (%.1f -> %.1f)" % [charge_before, battery.charge if battery != null else 0.0])

	# Scan the pad relay from a clear vantage point.
	var scan_target := _world.get_node_or_null("ScanTargets/PadRelay") as ScanTarget
	drone.global_position = Vector3(0.6, 4.0, 58.0)
	for i in 10:
		await get_tree().physics_frame
	var scan_charge := battery.charge if battery != null else 0.0
	system.request_scan()
	_check(system.is_scanning(), "scan starts")
	var revealed := false
	for i in 180:
		await get_tree().process_frame
		if scan_target != null and scan_target.is_revealed:
			revealed = true
			break
	_check(revealed, "scan reveals the pad relay")
	_check(battery != null and battery.charge < scan_charge - 5.0, "scan spends battery charge")
	var prompt := hud.get_node_or_null("Root/ScanPanel/Prompt") as Label
	var discovery := hud.get_node_or_null("Root/Discovery") as ColorRect
	for i in 20:
		await get_tree().process_frame
	_check(prompt != null and prompt.text == "ANALYSIS COMPLETE", "HUD reports analysis complete")
	_check(discovery != null and discovery.modulate.a > 0.2, "HUD shows the discovery panel")

	# Follow mode hovers above the player.
	system.toggle_follow()
	_check(system.is_following(), "follow mode toggles on")
	for i in 120:
		await get_tree().physics_frame
	var height := drone.global_position.y - _player.global_position.y
	_check(height > 1.8 and height < 4.6, "drone hovers above the player (%.2f m)" % height)
	_check(drone.global_position.distance_to(_player.global_position) < 6.0, "follow mode stays near the player")
	system.toggle_follow()

	# Sealed transformer pen: the player is walled out, the drone flies in.
	_player.global_position = Vector3(14.0, 0.2, -76.0)
	drone.global_position = Vector3(14.0, 2.4, -84.4)
	var drone_rig := drone.get_node_or_null("CameraRig")
	if drone_rig != null:
		drone_rig.set("yaw", 0.0)
		drone_rig.set("pitch", 17.0)
		drone_rig.call("_apply_rotation")
	for i in 30:
		await get_tree().physics_frame

	_check(_ray_hits_world(Vector3(15, 1.0, -76.0), Vector3(15, 1.0, -88.0)), "pen wall blocks the player")
	_check(not _ray_hits_world(Vector3(15, 1.0, -83.0), Vector3(15, 1.0, -88.5)), "pen interior is open above the walls")
	var inside_pen := drone.global_position.x > 6.2 and drone.global_position.x < 21.8 \
		and drone.global_position.z > -89.8 and drone.global_position.z < -82.2
	_check(inside_pen, "drone occupies the sealed pen")

	var breaker := _world.get_node_or_null("ScanTargets/SubstationBreaker") as ScanTarget
	system.request_scan()
	var found_breaker := false
	for i in 180:
		await get_tree().process_frame
		if breaker != null and breaker.is_revealed:
			found_breaker = true
			break
	_check(found_breaker, "drone scans the breaker from inside the pen")

	# Range limit forces a recall.
	drone.global_position = _player.global_position + Vector3(0.0, 12.0, 80.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not system.is_deployed(), "drone auto-recalls beyond max range")
	_check(GameManager.control_mode == GameManager.ControlMode.ON_FOOT, "control returns on foot")
	for i in 30:
		await get_tree().physics_frame
	_check(player_camera != null and player_camera.current, "player camera becomes current again")
	_check(card != null and not card.visible, "drone telemetry card hidden after recall")

	# Dock recharge.
	_player.global_position = Vector3(0.0, 0.2, 51.0)
	if battery != null:
		battery.set_charge(40.0)
	for i in 90:
		await get_tree().physics_frame
	_check(system.is_charging(), "dock recharges the drone")
	_check(system.battery_ratio() > 0.55, "charge recovers at the dock (%.0f%%)" % (system.battery_ratio() * 100.0))

	# Deploy refuses when the battery is too low for a useful flight.
	if battery != null:
		battery.set_charge(4.0)
	var refused := system.deploy()
	_check(not refused and not system.is_deployed(), "deploy refuses at low charge")
	if battery != null:
		battery.set_charge(100.0)


func _test_interactions() -> void:
	if _player == null:
		return
	var shed := get_tree().get_first_node_in_group(&"relay_shed") as RelayShed
	var sensor := _player.get_node_or_null("InteractionSensor") as InteractionSensor
	_check(shed != null, "relay shed instance present")
	_check(sensor != null, "player interaction sensor present")
	_check(ProgressState.has_flag(&"feeder_map"), "scanning DS-07 recorded the feeder map")
	if shed == null or sensor == null:
		return
	_check(shed.door != null and shed.terminal != null and shed.cabinet != null,
		"relay shed door, terminal and cabinet wired")
	_check(shed.door.required_flag == &"shed_code_known", "relay shed door needs the dock code")
	var levers := _levers_of(shed.cabinet)
	_check(levers.size() == 4, "breaker cabinet exposes four levers")

	# The door is sealed until the dock terminal is read.
	await _aim(shed.door.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.0, 2.4))
	_check(sensor.has_focus(), "player can focus the sealed door")
	_check(sensor.focus_target() == shed.door, "sealed door is the focused interactable")
	_check(sensor.focus_blocked(), "door reports locked before the code")
	_check(sensor.focus_prompt().contains("ACCESS CODE"), "locked door prompt asks for the code")
	await _press_interact()
	await get_tree().create_timer(0.4).timeout
	_check(not shed.door.is_open, "sealed door refuses to open")

	# Dock terminal hands over the access code.
	var dock := _world.get_node_or_null("DockTerminal") as DataTerminal
	_check(dock != null, "dock terminal placed")
	if dock != null:
		await _aim(dock.global_position + Vector3.UP * 0.9, Vector3(0.0, 0.0, 2.2))
		_check(sensor.has_focus(), "player can focus the dock terminal")
		_check(sensor.focus_target() == dock, "dock terminal is the focused interactable")
		_check(not sensor.focus_blocked(), "dock terminal is readable")
		await _hold_interact(dock.hold_seconds + 0.3)
		_check(ProgressState.has_log("dock_terminal"), "dock terminal log recovered")
		_check(ProgressState.has_flag(&"shed_code_known"), "dock terminal sets the access code flag")

	# The door now swings open and clears its collision blocker.
	await _aim(shed.door.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.0, 2.4))
	_check(sensor.has_focus(), "player can focus the unlocked door")
	_check(sensor.focus_target() == shed.door, "unlocked door is the focused interactable")
	_check(not sensor.focus_blocked(), "door unlocks after the code")
	await _press_interact()
	await get_tree().create_timer(0.9).timeout
	_check(shed.door.is_open, "interaction opens the relay shed door")
	var blocker := shed.door.get_node_or_null("Pivot/Leaf/Blocker") as StaticBody3D
	_check(blocker != null and blocker.collision_layer == 0, "open door clears its collision blocker")

	# Maintenance terminal inside the shed.
	await _aim(shed.terminal.global_position + Vector3.UP * 0.9, Vector3(1.8, 0.0, 0.0))
	_check(sensor.has_focus(), "player can focus the maintenance terminal")
	_check(sensor.focus_target() == shed.terminal, "maintenance terminal is the focused interactable")
	_check(sensor.focus_prompt().contains("MAINTENANCE"), "maintenance terminal prompt shown")
	await _hold_interact(shed.terminal.hold_seconds + 0.3)
	_check(ProgressState.has_flag(&"shed_terminal_read"), "maintenance log sets its flag")
	_check(ProgressState.has_log("relay_shed_terminal"), "maintenance log stored in the field log")

	# The cabinet needs both the maintenance log and the scanned feeder map.
	var shutter := shed.cabinet.get_node_or_null("Shutter/Interact") as Interactable
	ProgressState.set_flag(&"feeder_map", false)
	await _aim(shed.cabinet.global_position + Vector3.UP * 1.45, Vector3(0.0, 0.0, 2.0))
	_check(sensor.has_focus(), "player can focus the breaker cabinet")
	_check(sensor.focus_target() == shutter, "breaker shutter is the focused interactable")
	_check(sensor.focus_blocked(), "cabinet stays sealed without the feeder map")
	_check(sensor.focus_prompt().contains("FEEDER MAP"), "sealed cabinet prompt names the missing record")
	await _press_interact()
	await get_tree().create_timer(0.3).timeout
	_check(not shed.cabinet.is_open(), "cabinet refuses to open while gated")
	ProgressState.set_flag(&"feeder_map", true)
	await get_tree().create_timer(0.12).timeout
	_check(not sensor.focus_blocked(), "cabinet unlocks once both records are on file")
	_check(sensor.focus_prompt() == "OPEN BREAKER CABINET", "unlocked cabinet offers its prompt")
	await _press_interact()
	await get_tree().create_timer(0.8).timeout
	_check(shed.cabinet.is_open(), "cabinet shutter opens")
	_check(shutter != null and not shutter.can_interact(), "open shutter can no longer be used")
	var enabled := 0
	for lever: BreakerLever in levers:
		if lever.can_interact():
			enabled += 1
	_check(enabled == 4, "all four breakers become usable (%d)" % enabled)

	# Wrong order trips the panel and resets the sequence.
	levers[0].interact(_player)
	await get_tree().create_timer(0.9).timeout
	var switched_on := 0
	for lever: BreakerLever in levers:
		if lever.is_on:
			switched_on += 1
	_check(switched_on == 0, "wrong first breaker trips and resets the levers")
	_check(not shed.cabinet.is_powered(), "a tripped panel does not restore power")

	# Correct order 3-1-4-2 restores the district feed.
	var by_index: Dictionary = {}
	for lever: BreakerLever in levers:
		by_index[lever.lever_index] = lever
	for index: int in [3, 1, 4, 2]:
		var lever := by_index[index] as BreakerLever
		lever.interact(_player)
		await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	_check(shed.cabinet.is_powered(), "correct sequence restores power")
	_check(ProgressState.has_flag(&"power_restored"), "power restore flag set")
	_check(ProgressState.has_log("power_restored"), "power restore recorded in the field log")
	_check(GameManager.current_checkpoint_id == &"relay_shed_power", "power restore sets the checkpoint")
	var objective := _world.get_node_or_null("GameHUD/Root/Objective") as Label
	_check(objective != null and objective.text.contains("DISTRICT FEED RESTORED"),
		"HUD objective reports the restored feed")

	await get_tree().create_timer(1.4).timeout
	var lights := _lights_of(shed)
	var lit := 0
	for light: PoweredLight in lights:
		if light.light_energy > 0.9:
			lit += 1
	_check(lights.size() >= 2 and lit == lights.size(), "powered lights come on (%d/%d)" % [lit, lights.size()])

	# Field log overlay reads the recovered entries.
	var log_panel := _world.get_node_or_null("GameHUD/Root/LogPanel") as Control
	var objective_event := InputEventAction.new()
	objective_event.action = &"objectives"
	objective_event.pressed = true
	get_viewport().push_input(objective_event)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(log_panel != null and log_panel.visible, "Tab opens the field log")
	var log_text := _world.get_node_or_null("GameHUD/Root/LogPanel/Text") as RichTextLabel
	_check(log_text != null and log_text.text.contains("EVACUATION NOTICE"), "field log lists the dock terminal")
	get_viewport().push_input(objective_event)
	await get_tree().process_frame
	_check(log_panel != null and not log_panel.visible, "Tab closes the field log")


func _test_weather() -> void:
	var weather := _world.get_node_or_null("Weather") as WeatherSystem
	_check(weather != null, "weather system present")
	if weather == null:
		return
	var environment := _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_check(environment != null, "world environment present")
	var rain := weather.get_node_or_null("Rain") as CPUParticles3D
	_check(rain != null and rain.amount > 0, "rain emitter built")
	var audio := _world.get_node_or_null("WorldAudio") as WorldAudio
	_check(audio != null, "world audio node present")
	_check(ProjectSettings.has_setting("shader_globals/wetness"), "wetness global registered")

	var original_auto := weather.auto_cycle
	var original_lightning := weather.lightning_enabled
	weather.auto_cycle = false
	weather.lightning_enabled = false

	_check(weather.weather == WeatherSystem.Weather.OVERCAST, "weather starts overcast")
	_check(weather.get_wetness() < 0.01, "ground starts dry")
	_check(ProjectSettings.has_setting("shader_globals/wind_strength"), "wind global registered")
	var light_wind := weather.get_wind_strength()

	weather.set_weather(WeatherSystem.Weather.RAIN, true)
	await get_tree().process_frame
	_check(weather.weather == WeatherSystem.Weather.RAIN, "rain state applies")
	_check(weather.get_wetness() > 0.5, "rain wets the ground (%.2f)" % weather.get_wetness())
	_check(weather.get_wind_strength() > light_wind + 0.2,
		"rain strengthens the wind (%.2f -> %.2f)" % [light_wind, weather.get_wind_strength()])
	_check(environment != null and environment.environment.tonemap_exposure < 0.97,
		"rain lowers exposure")
	_check(rain != null and rain.emitting, "rain particles emit")
	# The dummy renderer used by --headless has no global shader parameters, so
	# only assert the live value when a real renderer is running.
	var wet_global: Variant = RenderingServer.global_shader_parameter_get(&"wetness")
	if wet_global != null:
		_check(float(wet_global) > 0.5, "wetness shader global updated (%.2f)" % float(wet_global))

	weather.set_weather(WeatherSystem.Weather.STORM, true)
	await get_tree().process_frame
	_check(weather.get_wetness() > 0.95, "storm fully wets the ground")
	_check(weather.get_wind_strength() > 0.9, "storm drives the strongest wind")
	var wind_dir := weather.get_wind_direction()
	_check(wind_dir.length() > 0.9 and wind_dir.length() < 1.1, "wind direction is normalised")
	_check(environment != null and environment.environment.fog_density > 0.005,
		"storm thickens the fog")
	var lightning := weather.get_node_or_null("Lightning") as DirectionalLight3D
	_check(lightning != null, "lightning light present")
	weather.flash(1.0)
	_check(lightning != null and lightning.light_energy >= 0.0, "lightning flash starts")

	weather.set_weather(WeatherSystem.Weather.OVERCAST, true)
	await get_tree().process_frame
	_check(weather.get_wetness() < 0.01, "overcast dries the ground")
	_check(rain == null or not rain.emitting, "rain particles stop")

	var f4 := InputEventKey.new()
	f4.physical_keycode = KEY_F4
	f4.pressed = true
	get_viewport().push_input(f4)
	await get_tree().process_frame
	_check(weather.weather == WeatherSystem.Weather.RAIN, "F4 cycles the weather")
	weather.set_weather(WeatherSystem.Weather.OVERCAST, true)

	weather.auto_cycle = original_auto
	weather.lightning_enabled = original_lightning


func _test_pump_house() -> void:
	var pump := get_tree().get_first_node_in_group(&"pump_house") as PumpHouse
	_check(pump != null, "pump house annex present")
	if pump == null:
		return
	_check(pump.door != null and pump.terminal != null, "pump house door and terminal wired")
	_check(pump.zone != null and pump.zone.is_in_group(&"interior_zone"),
		"pump house registers an interior zone")
	var sensor := _player.get_node_or_null("InteractionSensor") as InteractionSensor if _player != null else null
	_check(sensor != null, "player interaction sensor available for the annex")

	# The annex stays sealed while the district feed is down.
	ProgressState.set_flag(&"power_restored", false)
	await get_tree().physics_frame
	_check(not pump.door.can_interact(), "annex door stays sealed without power")
	_check(pump.door.interaction_prompt().contains("POWER"), "sealed annex prompt names the power feed")
	await _aim(pump.door.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.0, 2.4))
	if sensor != null:
		_check(sensor.focus_target() == pump.door, "player can focus the annex door")
		_check(sensor.focus_blocked(), "annex door is locked before power")
	await _press_interact()
	await get_tree().create_timer(0.4).timeout
	_check(not pump.door.is_open, "sealed annex refuses to open")
	var doorway_from := pump.global_position + Vector3(0.0, 1.1, 5.0)
	var doorway_to := pump.global_position + Vector3(0.0, 1.1, 7.0)
	_check(_ray_hits_world(doorway_from, doorway_to), "sealed door blocks the doorway")

	# Restoring the feed unlocks it.
	ProgressState.set_flag(&"power_restored", true)
	await get_tree().create_timer(0.8).timeout
	_check(pump.door.can_interact(), "annex door unlocks once power is restored")
	await _aim(pump.door.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.0, 2.4))
	await _press_interact()
	await get_tree().create_timer(0.9).timeout
	_check(pump.door.is_open, "interaction opens the annex door")
	_check(not _ray_hits_world(doorway_from, doorway_to), "open annex door clears the doorway")

	var lights: Array[PoweredLight] = []
	for node: Node in pump.find_children("*", "", true, false):
		var light := node as PoweredLight
		if light != null:
			lights.append(light)
	_check(lights.size() >= 3, "annex lamps built (%d)" % lights.size())
	var lit := 0
	for light: PoweredLight in lights:
		if light.is_lit():
			lit += 1
	_check(not lights.is_empty() and lit == lights.size(),
		"powered annex lamps come on (%d/%d)" % [lit, lights.size()])

	# Catwalk and ramp collision: the deck must be standable, the ramp sloped.
	var deck := _ray_hit(
		pump.global_position + Vector3(0.0, 5.0, -4.8),
		pump.global_position + Vector3(0.0, 0.0, -4.8)
	)
	var deck_y := float(deck.get("position", Vector3.ZERO).y) - pump.global_position.y
	_check(not deck.is_empty() and absf(deck_y - 2.8) < 0.12, "catwalk deck sits at 2.8 m (%.2f)" % deck_y)
	var ramp := _ray_hit(
		pump.global_position + Vector3(-4.2, 4.0, -1.35),
		pump.global_position + Vector3(-4.2, 0.0, -1.35)
	)
	var ramp_y := float(ramp.get("position", Vector3.ZERO).y) - pump.global_position.y
	_check(not ramp.is_empty() and ramp_y > 1.0 and ramp_y < 1.8, "ramp collision forms the slope (%.2f m)" % ramp_y)
	_player.global_position = pump.global_position + Vector3(0.0, 3.4, -4.8)
	await get_tree().create_timer(0.7).timeout
	var landed := _player.global_position.y - pump.global_position.y
	_check(absf(landed - 2.8) < 0.2, "player stands on the catwalk (%.2f m)" % landed)

	# The maintenance log lives up on the catwalk.
	await _aim(
		pump.terminal.global_position + Vector3.UP * 0.9,
		Vector3(0.0, 0.0, 1.6),
		pump.global_position.y + 2.95
	)
	if sensor != null:
		_check(sensor.focus_target() == pump.terminal, "catwalk terminal is focusable")
		_check(not sensor.focus_blocked(), "annex terminal is readable")
	await _hold_interact(pump.terminal.hold_seconds + 0.4)
	_check(ProgressState.has_flag(&"pump_house_log"), "annex log sets its flag")
	_check(ProgressState.has_log("pump_house_terminal"), "annex log stored in the field log")

	# The roof counts as indoors: no rain, and the weather system agrees.
	await _settle()
	_check(pump.zone.is_occupied(), "player inside marks the annex zone occupied")
	var weather := _world.get_node_or_null("Weather") as WeatherSystem
	_check(weather != null and weather.is_inside(), "weather reports the player indoors")
	var rain := weather.get_node_or_null("Rain") as CPUParticles3D if weather != null else null
	if weather != null and rain != null:
		var original_auto := weather.auto_cycle
		weather.auto_cycle = false
		weather.set_weather(WeatherSystem.Weather.RAIN, true)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not rain.emitting, "annex roof keeps the rain outside")
		weather.set_weather(WeatherSystem.Weather.OVERCAST, true)
		weather.auto_cycle = original_auto
	_player.global_position = pump.global_position + Vector3(0.0, 0.15, 8.0)
	await _settle()
	_check(not pump.zone.is_occupied(), "leaving the annex clears the indoor state")

	# A fresh annex must start dark, like the relay shed did.
	ProgressState.set_flag(&"power_restored", false)
	var cold := (load("res://world/props/pump_house.tscn") as PackedScene).instantiate() as PumpHouse
	_world.add_child(cold)
	await get_tree().process_frame
	await get_tree().process_frame
	var cold_lights := 0
	var cold_lit := 0
	for node: Node in cold.find_children("*", "", true, false):
		var light := node as PoweredLight
		if light != null:
			cold_lights += 1
			if light.is_lit():
				cold_lit += 1
	_check(cold_lights >= 3 and cold_lit == 0,
		"a cold annex starts dark (%d lit of %d)" % [cold_lit, cold_lights])
	cold.queue_free()
	await get_tree().process_frame
	ProgressState.set_flag(&"power_restored", true)


func _test_industrial_halls() -> void:
	var factory := get_tree().get_first_node_in_group(&"factory_floor") as IndustrialHall
	var bay := get_tree().get_first_node_in_group(&"warehouse_bay") as IndustrialHall
	_check(factory != null, "factory floor hall present")
	_check(bay != null, "warehouse bay hall present")
	if factory == null or bay == null:
		return
	await _test_hall(factory, "factory floor", &"factory_floor_log", "factory_floor_terminal")
	await _test_hall(bay, "warehouse bay", &"warehouse_bay_log", "warehouse_bay_terminal")


func _test_hall(
	hall: IndustrialHall, label: String, log_flag: StringName, terminal_id: String
) -> void:
	var door := hall.door
	var terminal := hall.terminal
	_check(door != null and terminal != null, "%s door and terminal wired" % label)
	if door == null or terminal == null:
		return
	_check(hall.zone != null and hall.zone.is_in_group(&"interior_zone"),
		"%s registers an interior zone" % label)

	var batches := 0
	for child: Node in hall.get_children():
		if child is MultiMeshInstance3D:
			batches += 1
	_check(batches > 0, "%s shell is batched (%d draw nodes)" % [label, batches])

	var outward := door.global_position - hall.global_position
	outward.y = 0.0
	outward = outward.normalized()
	var doorway_from := door.global_position + outward * 1.4 + Vector3.UP * 1.1
	var doorway_to := door.global_position - outward * 1.4 + Vector3.UP * 1.1

	# Sealed until the district feed returns.
	ProgressState.set_flag(&"power_restored", false)
	await get_tree().physics_frame
	_check(not door.can_interact(), "%s door stays sealed without power" % label)
	_check(door.interaction_prompt().contains("POWER"), "%s sealed prompt names the feed" % label)
	_check(_ray_hits_world(doorway_from, doorway_to), "%s sealed door blocks the doorway" % label)
	await _aim(door.global_position + Vector3.UP * 1.0, outward * 2.4)
	await _press_interact()
	await get_tree().create_timer(0.4).timeout
	_check(not door.is_open, "%s sealed door refuses to open" % label)

	ProgressState.set_flag(&"power_restored", true)
	await get_tree().create_timer(0.6).timeout
	_check(door.can_interact(), "%s door unlocks with the feed" % label)
	await _aim(door.global_position + Vector3.UP * 1.0, outward * 2.4)
	await _press_interact()
	await get_tree().create_timer(0.9).timeout
	_check(door.is_open, "%s interaction opens the door" % label)
	_check(not _ray_hits_world(doorway_from, doorway_to), "%s open door clears the doorway" % label)

	# Walls and roof exist: a ray across the hall stops at the far wall.
	var inside := hall.global_position + Vector3.UP * 1.2
	_check(_ray_hits_world(inside, inside + Vector3(hall.hall_width, 0.0, 0.0)),
		"%s walls stop the player" % label)

	var lights: Array[PoweredLight] = []
	for node: Node in hall.find_children("*", "", true, false):
		var light := node as PoweredLight
		if light != null:
			lights.append(light)
	var lit := 0
	for light: PoweredLight in lights:
		if light.is_lit():
			lit += 1
	_check(lights.size() >= 3, "%s lamps built (%d)" % [label, lights.size()])
	_check(not lights.is_empty() and lit == lights.size(),
		"%s lamps follow the feed (%d/%d)" % [label, lit, lights.size()])

	# The log is readable from inside.
	_player.global_position = hall.global_position + Vector3(0.0, 0.15, 0.0)
	await _settle()
	_check(hall.zone.is_occupied(), "%s interior zone reads occupied" % label)
	await _aim(terminal.global_position + Vector3.UP * 0.9, outward * 1.7)
	var sensor := _player.get_node_or_null("InteractionSensor") as InteractionSensor
	if sensor != null:
		_check(sensor.focus_target() == terminal, "%s hall terminal is focusable" % label)
		_check(not sensor.focus_blocked(), "%s hall terminal is readable" % label)
	await _hold_interact(terminal.hold_seconds + 0.4)
	_check(ProgressState.has_flag(log_flag), "%s log sets its flag" % label)
	_check(ProgressState.has_log(terminal_id), "%s log stored in the field log" % label)

	# Stepping outside clears the indoor state.
	_player.global_position = door.global_position + outward * 4.0 + Vector3.UP * 0.15
	await _settle()
	_check(not hall.zone.is_occupied(), "%s leaving clears the indoor state" % label)
	_check(not _ray_hits_world(
		door.global_position + outward * 0.4 + Vector3.UP * 1.1,
		door.global_position + outward * 2.0 + Vector3.UP * 1.1
	), "%s doorway approach stays clear" % label)


func _test_streetlights() -> void:
	var bank := get_tree().get_first_node_in_group(&"streetlight_bank") as StreetLightBank
	_check(bank != null, "streetlight bank present")
	if bank == null:
		return
	await get_tree().process_frame
	_check(bank.lamp_count() >= 10, "streetlight bank wired every post (%d)" % bank.lamp_count())

	ProgressState.set_flag(&"power_restored", false)
	await get_tree().create_timer(0.25).timeout
	_check(not bank.is_powered(), "streetlights cut with the feed")
	_check(bank.lit_count() == 0, "streetlights stay dark without power")

	ProgressState.set_flag(&"power_restored", true)
	await get_tree().create_timer(1.6).timeout
	_check(bank.is_powered(), "streetlights follow the power flag")
	_check(bank.lit_count() == bank.lamp_count(),
		"every streetlight lights up (%d/%d)" % [bank.lit_count(), bank.lamp_count()])


func _test_progress_persistence() -> void:
	var snapshot := ProgressState.export_state()
	var flags: Dictionary = snapshot.get("flags", {}) as Dictionary
	var logs: Array = snapshot.get("logs", []) as Array
	_check(bool(flags.get("power_restored", false)), "progress snapshot carries the power flag")
	_check(logs.size() >= 3, "progress snapshot carries recovered logs (%d)" % logs.size())

	if _world != null:
		_world.queue_free()
		_world = null
	await get_tree().process_frame
	await get_tree().process_frame

	var shed_scene := load("res://world/props/relay_shed.tscn") as PackedScene
	_check(shed_scene != null, "relay shed scene loads standalone")
	if shed_scene == null:
		return

	ProgressState.reset()
	var cold := shed_scene.instantiate() as RelayShed
	add_child(cold)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not cold.cabinet.is_open() and not cold.cabinet.is_powered(), "fresh shed starts unpowered")
	var cold_lights := _lights_of(cold)
	_check(not cold_lights.is_empty() and cold_lights.all(func(light: PoweredLight) -> bool: return light.light_energy <= 0.01),
		"fresh shed lights are dark")
	cold.queue_free()
	await get_tree().process_frame

	ProgressState.import_state(snapshot)
	var restored := shed_scene.instantiate() as RelayShed
	add_child(restored)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(restored.cabinet.is_open(), "saved shed restores the open cabinet")
	_check(restored.cabinet.is_powered(), "saved shed restores the powered state")
	var restored_levers := _levers_of(restored.cabinet)
	_check(restored_levers.size() == 4 and restored_levers.all(func(lever: BreakerLever) -> bool: return lever.is_on),
		"saved shed restores every breaker")
	var restored_lights := _lights_of(restored)
	_check(restored_lights.size() >= 2 and restored_lights.all(func(light: PoweredLight) -> bool: return light.light_energy > 0.9),
		"saved shed restores the powered lights")
	restored.queue_free()
	await get_tree().process_frame


func _test_pause() -> void:
	var pause_panel := _world.get_node_or_null("GameHUD/Root/PausePanel") as Control
	GameManager.toggle_pause()
	_check(get_tree().paused, "pause stops the scene tree")
	_check(pause_panel != null and pause_panel.visible, "pause overlay shown by the HUD")
	GameManager.toggle_pause()
	_check(not get_tree().paused, "unpause resumes the scene tree")
	_check(pause_panel != null and not pause_panel.visible, "pause overlay hidden after resume")


func _test_save_system() -> void:
	var original := float(SaveSystem.get_setting("mouse_sensitivity", 0.25))
	SaveSystem.set_setting("mouse_sensitivity", 0.31, false)
	_check(is_equal_approx(float(SaveSystem.get_setting("mouse_sensitivity", 0.25)), 0.31), "settings round-trip in memory")
	SaveSystem.set_setting("mouse_sensitivity", original, false)


func _aim(target: Vector3, offset: Vector3 = Vector3(0.0, 0.0, 2.2), feet_y: float = 0.15) -> void:
	if _player == null:
		return
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(target.x + offset.x, feet_y, target.z + offset.z)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var chest := _player.global_position + Vector3(0.0, 1.25, 0.0)
	var direction := (target - chest).normalized()
	var rig := _player.get_node_or_null("CameraRig")
	if rig != null:
		rig.set("yaw", atan2(-direction.x, -direction.z))
		rig.set("pitch", rad_to_deg(asin(-direction.y)))
		rig.call("_apply_rotation")
	await get_tree().physics_frame
	await get_tree().create_timer(0.2).timeout


func _hold_interact(seconds: float) -> void:
	Input.action_press(&"interact")
	await get_tree().create_timer(seconds + 0.15).timeout
	Input.action_release(&"interact")
	await get_tree().create_timer(0.08).timeout


func _press_interact() -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	get_viewport().push_input(press)
	await get_tree().create_timer(0.12).timeout
	var release := InputEventAction.new()
	release.action = &"interact"
	release.pressed = false
	get_viewport().push_input(release)
	await get_tree().create_timer(0.12).timeout


func _levers_of(panel: BreakerPanel) -> Array[BreakerLever]:
	var found: Array[BreakerLever] = []
	if panel == null:
		return found
	for node: Node in panel.find_children("*", "", true, false):
		var lever := node as BreakerLever
		if lever != null:
			found.append(lever)
	found.sort_custom(func(a: BreakerLever, b: BreakerLever) -> bool: return a.lever_index < b.lever_index)
	return found


func _lights_of(shed: RelayShed) -> Array[PoweredLight]:
	var found: Array[PoweredLight] = []
	if shed == null:
		return found
	for node: Node in shed.find_children("*", "", true, false):
		var light := node as PoweredLight
		if light != null:
			found.append(light)
	return found


func _test_combat() -> void:
	print("--- combat ---")
	# `_test_progress_persistence` tears the world down to test the shed
	# standalone, so the combat pass boots a fresh one.
	if _world == null or not is_instance_valid(_world):
		await _boot_world()
	if _world == null or not is_instance_valid(_world):
		return
	var combat := _player.get_node_or_null("Combat") as PlayerCombat
	_check(combat != null, "player has a combat component")
	if combat == null:
		return
	var health := _player.get_node_or_null("Health") as HealthComponent
	_check(health != null, "player has a health component")
	_check(combat.pistol != null and combat.melee != null, "pistol and melee slots exist")
	if combat.pistol == null:
		return
	_check(combat.pistol.magazine == 12 and combat.pistol.reserve == 48, "pistol starts with a full load")
	var skeleton := _player.get_node("Model").find_child("Skeleton3D", true, false) as Skeleton3D
	var attachment := skeleton.find_child("WeaponBone", false, false) as BoneAttachment3D
	_check(attachment != null and attachment.bone_name == &"RightHand", "sidearm rides the right hand bone")
	_check(attachment != null and attachment.get_child_count() > 0, "sidearm mesh is instantiated")

	# The viewmodel calibration is a pair of hand-tuned numbers, so pin the
	# result: with the aim clip playing, the barrel must point where the body
	# faces. A wrong sign here is invisible in the ballistics but obvious on
	# screen, which is exactly the kind of regression a numeric check catches.
	if attachment != null:
		var model := _player.get_node("Model") as Node3D
		var anim := model.get_node("Character/AnimationPlayer") as AnimationPlayer
		anim.play(&"UAL_Pistol_Aim_Neutral")
		await get_tree().process_frame
		await get_tree().process_frame
		var gun := attachment.get_node_or_null("Sidearm") as Node3D
		_check(gun != null, "sidearm has a calibrated root")
		if gun != null:
			var barrel := (gun.global_transform.basis * Vector3.RIGHT).normalized()
			var forward := -model.global_transform.basis.z.normalized()
			var error := rad_to_deg(barrel.angle_to(forward))
			_check(error < 6.0, "aimed sidearm points along the body (%.1f deg)" % error)
		anim.play(&"Idle")

	# The death clip has to carry the hips all the way down; the old bake left
	# the body lying flat at standing height.
	var library := load("res://assets/animation/retargeted/UAL_Retargeted.tres") as AnimationLibrary
	_check(library != null, "retargeted combat library loads")
	if library != null:
		var death := library.get_animation(&"UAL_Death01")
		_check(death != null, "retargeted death clip exists")
		if death != null:
			var hips_track := -1
			for index in death.get_track_count():
				if death.track_get_type(index) == Animation.TYPE_POSITION_3D:
					hips_track = index
			_check(hips_track >= 0, "death clip animates the hips")
			if hips_track >= 0:
				var settled := death.position_track_interpolate(hips_track, death.length)
				_check(settled.y < 0.4, "death clip settles the hips on the floor (y=%.2f)" % settled.y)

	var noises: Array[int] = [0]
	var noise_counter := func(_p: Vector3, _r: float) -> void: noises[0] += 1
	GameManager.noise_made.connect(noise_counter)

	combat.pistol.magazine = 2
	combat.pistol.start_reload()
	_check(combat.pistol.is_reloading(), "reload starts")
	await get_tree().create_timer(combat.pistol.reload_seconds + 0.1).timeout
	_check(combat.pistol.magazine == 12, "reload refills the magazine")

	var enemy := (load("res://enemies/infected/infected.tscn") as PackedScene).instantiate() as Infected
	_world.add_child(enemy)
	enemy.global_position = _player.global_position + Vector3(0.0, 0.1, -5.0)
	enemy.rotation.y = PI
	await _settle()
	_check(enemy.state == Infected.State.ALERT or enemy.state == Infected.State.CHASE,
		"infected spots the player and reacts")
	_check(enemy.target != null, "infected acquires the player as target")

	var enemy_health := enemy.get_node("Health") as HealthComponent
	var before := enemy_health.current_health
	var muzzle := _player.global_position + Vector3.UP * 1.45
	var aim_point := enemy.global_position + Vector3.UP * 1.1
	var fired_ok := combat.pistol.trigger(muzzle, (aim_point - muzzle).normalized())
	_check(fired_ok, "pistol spends a round")
	_check(enemy_health.current_health < before, "hitscan damages the infected")
	_check(noises[0] >= 1, "gunshot emits a noise event")

	# Hearing must respect the noise radius, not a wider hearing floor: a 26 m
	# gunshot 28 m away is silent, the same shot 20 m away is heard.
	var listener := (load("res://enemies/infected/infected.tscn") as PackedScene).instantiate() as Infected
	listener.process_mode = Node.PROCESS_MODE_DISABLED
	listener.position = Vector3(0.0, -60.0, 0.0)
	_world.add_child(listener)
	await get_tree().process_frame
	GameManager.noise_made.emit(listener.global_position + Vector3(28.0, 0.0, 0.0), 26.0)
	await get_tree().process_frame
	_check(listener.state == Infected.State.IDLE,
		"a 28 m gunshot stays outside the 26 m radius")
	GameManager.noise_made.emit(listener.global_position + Vector3(20.0, 0.0, 0.0), 26.0)
	await get_tree().process_frame
	_check(listener.state == Infected.State.ALERT,
		"a 20 m gunshot alerts the infected")
	listener.queue_free()

	for shot in 8:
		if enemy.is_dead():
			break
		var origin := _player.global_position + Vector3.UP * 1.45
		var point := enemy.global_position + Vector3.UP * 1.1
		combat.pistol.trigger(origin, (point - origin).normalized())
		await get_tree().create_timer(0.25).timeout
	_check(enemy.is_dead(), "sustained fire kills the infected")
	_check(enemy.state == Infected.State.DEAD, "dead infected enters the DEAD state")

	combat._equip(1)
	_check(combat._active_weapon() == combat.melee, "melee slot equips")
	var brawler := (load("res://enemies/infected/infected.tscn") as PackedScene).instantiate() as Infected
	_world.add_child(brawler)
	brawler.global_position = _player.global_position + Vector3(0.0, 0.1, -1.5)
	brawler.rotation.y = PI
	await _settle()
	var brawler_health := brawler.get_node("Health") as HealthComponent
	var melee_before := brawler_health.current_health
	var swing_origin := _player.global_position + Vector3.UP * 1.25
	combat.melee.trigger(swing_origin, -_player.global_transform.basis.z)
	_check(brawler_health.current_health < melee_before, "melee swing damages a close infected")

	var taken: Array[float] = [0.0]
	var on_damage := func(amount: float, _source: Vector3) -> void: taken[0] += amount
	combat.damage_taken.connect(on_damage)
	health.take_damage(25.0, Vector3.ZERO)
	_check(taken[0] >= 24.9, "player damage reaches the combat layer")

	var died: Array[bool] = [false]
	var on_player_died := func() -> void: died[0] = true
	GameManager.player_died.connect(on_player_died)
	health.take_damage(500.0)
	_check(health.dead, "player health can reach zero")
	_check(died[0], "player death is reported to GameManager")
	await get_tree().process_frame
	_check(health.ratio() == 0.0, "player death empties the health bar")

	GameManager.noise_made.disconnect(noise_counter)
	combat.damage_taken.disconnect(on_damage)
	GameManager.player_died.disconnect(on_player_died)


func _test_content_pass() -> void:
	print("--- content pass (collision, aim, healing, cast, south yard) ---")
	if _world == null or not is_instance_valid(_world):
		await _boot_world()
	if _world == null or not is_instance_valid(_world):
		return
	_test_collider_alignment()
	await _test_aim_tracking()
	# These helpers pause on physics frames; each one teleports the player, so
	# they must run one after another instead of as overlapping coroutines.
	await _test_medkits()
	await _test_ambient_cast()
	await _test_infected_variants()
	await _test_south_yard()
	await _test_library_zones()


func _test_collider_alignment() -> void:
	# The imported hero buildings ship collision whose pivot is offset from the
	# mesh. Left alone that gap reads as an invisible wall, so the builder must
	# slide the collider bodies back onto the visible footprint.
	var district := _world.get_node_or_null("District")
	var cases: Array[Dictionary] = [
		{"label": "warehouse", "pos": Vector3(70, 0, -5)},
		{"label": "workshop", "pos": Vector3(42, 0, 52)},
		{"label": "south-yard workshop", "pos": Vector3(98, 0, 117)},
		{"label": "storage depot", "pos": Vector3(0, 0, 82)},
		{"label": "utility building", "pos": Vector3(-45, 0, 48)},
	]
	var checked := 0
	for entry: Dictionary in cases:
		var target: Vector3 = entry["pos"]
		var model := _district_model_at(district, target)
		_check(model != null, "%s model found" % entry["label"])
		if model == null:
			continue
		var mesh_box := _global_mesh_box(model)
		var shape_box := _global_shape_box(model)
		if mesh_box.size.x < 0.1 or shape_box.size.x < 0.1:
			continue
		var offset := shape_box.get_center() - mesh_box.get_center()
		offset.y = 0.0
		_check(offset.length() < 0.45,
			"%s collider sits on the mesh (%.2f m off)" % [entry["label"], offset.length()])
		checked += 1
	_check(checked >= 5, "collider alignment covered the offset buildings (%d)" % checked)


func _district_model_at(district: Node3D, point: Vector3) -> Node3D:
	for child: Node in district.get_children():
		var model := child as Node3D
		if model == null:
			continue
		if model.global_position.distance_to(point) > 0.5:
			continue
		if not _global_mesh_box(model).size.x > 0.5:
			continue
		return model
	return null


func _test_aim_tracking() -> void:
	var combat := _player.get_node_or_null("Combat") as PlayerCombat
	var rig := _player.get_node_or_null("CameraRig") as ThirdPersonCamera
	var health := _player.get_node_or_null("Health") as HealthComponent
	_check(combat != null and rig != null and health != null, "combat, camera and health available")
	if combat == null or rig == null or health == null:
		return
	health.reset()
	_player.set_control_enabled(true)
	combat._equip(0)

	# Aim high and to the side while strafing: the body must follow the camera
	# yaw (not the movement direction) and the sidearm must pitch with it.
	rig.set("yaw", deg_to_rad(38.0))
	rig.set("pitch", 24.0)
	rig.call("_apply_rotation")
	Input.action_press(&"aim")
	Input.action_press(&"move_right")
	for i in 40:
		await get_tree().physics_frame
	for i in 30:
		await get_tree().process_frame
	var model := _player.get_node_or_null("Model") as Node3D
	var yaw_error := rad_to_deg(angle_difference(rig.get_yaw(), model.rotation.y))
	_check(yaw_error < 8.0, "aiming faces the camera while strafing (%.1f deg)" % yaw_error)

	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var attachment := skeleton.find_child("WeaponBone", false, false) as BoneAttachment3D if skeleton != null else null
	var gun := attachment.get_node_or_null("Sidearm") as Node3D if attachment != null else null
	_check(gun != null, "sidearm root available for the aim check")
	if gun != null:
		var camera := rig.get_camera()
		var aim_direction := -camera.global_transform.basis.z
		var barrel := (gun.global_transform.basis * Vector3.RIGHT).normalized()
		var pitch_error := rad_to_deg(barrel.angle_to(aim_direction))
		_check(pitch_error < 10.0,
			"sidearm barrel tracks the crosshair (%.1f deg off)" % pitch_error)
		_check(barrel.y < -0.15, "raised camera tips the muzzle down (y=%.2f)" % barrel.y)
	Input.action_release(&"aim")
	Input.action_release(&"move_right")
	await get_tree().process_frame


func _test_medkits() -> void:
	var kits := get_tree().get_nodes_in_group(&"health_pickups")
	_check(kits.size() >= 4, "medkits placed around the district (%d)" % kits.size())
	var dock_kit := _world.get_node_or_null("MedkitDock") as HealthPickup
	var yard_kit := _world.get_node_or_null("MedkitSouthYard") as HealthPickup
	_check(dock_kit != null and yard_kit != null, "dock and south-yard medkits present")
	var health := _player.get_node_or_null("Health") as HealthComponent
	if dock_kit == null or health == null:
		return

	var notices: Array[String] = []
	var on_notice := func(text: String, _seconds: float) -> void: notices.append(text)
	ProgressState.notice.connect(on_notice)
	health.reset()
	health.take_damage(40.0)
	_check(is_equal_approx(health.current_health, 60.0), "player starts the medkit test wounded")
	_player.global_position = dock_kit.global_position + Vector3.UP * 0.2
	for i in 12:
		await get_tree().physics_frame
	_check(health.current_health > 95.0, "walking over a medkit heals the player (%.0f)" % health.current_health)
	_check(dock_kit.collected, "used medkit is consumed")
	_check(notices.any(func(text: String) -> bool: return text.contains("MEDKIT")),
		"medkit announces the heal")
	ProgressState.notice.disconnect(on_notice)

	# A full-health body leaves the next kit on the ground.
	_player.global_position = yard_kit.global_position + Vector3.UP * 0.2
	for i in 12:
		await get_tree().physics_frame
	_check(not yard_kit.collected, "a full-health player does not waste a medkit")


func _test_ambient_cast() -> void:
	var ambient := _world.get_node_or_null("Ambient") as AmbientPopulation
	_check(ambient != null, "ambient population node present")
	if ambient == null:
		return
	_check(ambient.actor_count() == 17, "seventeen ambient actors placed (%d)" % ambient.actor_count())
	var names: Array[String] = []
	var animated := 0
	for child: Node in ambient.actors():
		var actor := child as AmbientActor
		if actor == null:
			continue
		names.append(String(actor.name))
		var anim := actor.animation_player()
		if anim != null and anim.get_animation_list().size() > 0:
			animated += 1
	_check(animated == ambient.actor_count(), "every ambient actor has animation (%d)" % animated)
	var expected: Array[String] = [
		"DS_NPC_Medic", "DS_NPC_Engineer", "DS_NPC_RadioOperator",
		"DS_NPC_Scavenger", "DS_NPC_Scientist", "DS_NPC_VeteranSurvivor",
		"DS_Player_Female", "characterMedium", "DS_Faction_Patrol",
		"DS_Faction_Scout", "DS_Faction_Heavy", "DS_Faction_Leader",
		"DS_Animal_Deer", "DS_Animal_Dog", "DS_Animal_Fox", "DS_Animal_Rat",
		"DS_Animal_Crow",
	]
	var missing: Array[String] = []
	for wanted: String in expected:
		if not names.has(wanted):
			missing.append(wanted)
	_check(missing.is_empty(), "survivor, faction and wildlife roster complete%s" % (
		"" if missing.is_empty() else " (missing: %s)" % ", ".join(missing)))


func _test_infected_variants() -> void:
	var variants: Array[String] = [
		"runner", "brute", "stalker", "crawler", "overgrown",
		"shambler_patient", "shambler_worker", "hound_black", "hound_flayed",
	]
	var loaded := 0
	for variant: String in variants:
		var path := "res://enemies/infected/variants/infected_%s.tscn" % variant
		var packed := load(path) as PackedScene
		if packed == null:
			_check(false, "variant scene loads: %s" % variant)
			continue
		var enemy := packed.instantiate() as Infected
		# Park the body below the district with processing off: gravity and the
		# out-of-bounds cleanup would otherwise free it before the check runs.
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.position = Vector3(0.0, -60.0, 0.0)
		_world.add_child(enemy)
		await get_tree().process_frame
		var model := enemy.get_node_or_null("Model") as InfectedModel
		var has_idle := model != null and model.current_clip() != &""
		var has_attack := model != null and not model.attack_clips.is_empty()
		_check(has_idle and has_attack, "variant %s resolves its clips" % variant)
		loaded += 1
		enemy.queue_free()
	await get_tree().process_frame
	_check(loaded == variants.size(), "all nine infected variants instantiate (%d)" % loaded)

	var main_encounter := _world.get_node_or_null("Encounter") as Encounter
	var yard_encounter := _world.get_node_or_null("SouthYardEncounter") as Encounter
	var main_variants := main_encounter.variant_scenes.size() if main_encounter != null else 0
	var yard_variants := yard_encounter.variant_scenes.size() if yard_encounter != null else 0
	_check(main_variants >= 5, "street encounter mixes variants (%d)" % main_variants)
	_check(yard_encounter != null and yard_variants >= 4,
		"south-yard encounter mixes variants (%d)" % yard_variants)


func _test_south_yard() -> void:
	_check(_world.get_node_or_null("SouthYardSign") != null, "south-yard gate sign placed")
	var district := _world.get_node_or_null("District")
	_check(district.get_child_count() > 230, "district grew with the expansion (%d nodes)" % district.get_child_count())

	# The yard apron is a 64x38 patch at (85, 117); it proves the new zone was
	# actually built, not only declared in the layout.
	var apron := false
	for child: Node in district.get_children():
		var mesh_instance := child as MeshInstance3D
		if mesh_instance == null or not (mesh_instance.mesh is PlaneMesh):
			continue
		var plane := mesh_instance.mesh as PlaneMesh
		if plane.size.x > 60.0 and mesh_instance.position.distance_to(Vector3(85, 0.004, 117)) < 1.0:
			apron = true
			break
	_check(apron, "south-yard apron built")

	var workshop := _district_model_at(district, Vector3(98, 0, 117))
	_check(workshop != null, "south-yard workshop placed")

	_check(_ray_hits_world(Vector3(85, 0.6, 138.0), Vector3(85, 0.6, 134.0)),
		"south-yard barrier blocks the player")
	_check(not _ray_hits_world(Vector3(85, 0.6, 130.0), Vector3(85, 0.6, 128.0)),
		"south-yard gate approach stays open")
	var ground := _ray_hit(Vector3(85, 4.0, 117.0), Vector3(85, -2.0, 117.0))
	_check(not ground.is_empty() and absf(float(ground["position"].y)) < 0.6,
		"south-yard ground is walkable")
	_check(_world.get_node_or_null("MedkitSouthYard") != null, "south-yard medkit cache placed")


func _test_library_zones() -> void:
	print("--- library zones (armoury, clinic, cistern, pickups) ---")
	var armoury := _world.get_node_or_null("Armoury") as Node3D
	var clinic := _world.get_node_or_null("FieldClinic") as Node3D
	var cistern := _world.get_node_or_null("Cistern") as Node3D
	_check(armoury != null and armoury.is_in_group(&"armoury"), "armoury built and open")
	_check(clinic != null and clinic.is_in_group(&"clinic"), "field clinic built and open")
	_check(cistern != null, "cistern built")
	if armoury == null or clinic == null or cistern == null:
		return

	# Both halls are enterable from the start (`required_flag` empty), so a
	# player capsule must fit through the door and stand in the room. An
	# interior zone proves the rain and audio state switches indoors.
	_check(_capsule_fits(Vector3(-105.0, 0.05, -95.0)), "armoury interior is walkable")
	_check(_capsule_fits(Vector3(-30.0, 0.05, -115.0)), "clinic interior is walkable")
	_check(armoury.get_node_or_null("InteriorZone") != null and clinic.get_node_or_null("InteriorZone") != null,
		"both new halls register an interior zone")

	# 21 display guns: one instance per unique Polyy model that is not one of the
	# four functional pickups and not the starting pistol.
	var display := get_tree().get_nodes_in_group(&"weapon_display")
	_check(display.size() == 21, "twenty-one display guns hang in the armoury (%d)" % display.size())
	var display_ids: Dictionary = {}
	for node: Node in display:
		display_ids[String(node.get_scene_file_path())] = true
	_check(display_ids.size() == display.size(), "every display gun is a distinct model")

	# Four functional pickups, one per catalog id, all inside the armoury and
	# clear of the display racks (the pedestals sit in the open middle).
	var pickups := get_tree().get_nodes_in_group(&"weapon_pickups")
	_check(pickups.size() == 4, "four weapon pickups placed (%d)" % pickups.size())
	var ids: Array[StringName] = []
	var separated := true
	for node: Node in pickups:
		var pickup := node as WeaponPickup
		if pickup == null:
			continue
		ids.append(pickup.weapon_id)
		_check(WeaponCatalog.has(pickup.weapon_id), "pickup '%s' is in the catalog" % pickup.weapon_id)
		_check(not pickup.find_children("*", "MeshInstance3D", true, false).is_empty(),
			"pickup '%s' shows its model" % pickup.weapon_id)
		var local := pickup.global_position - armoury.global_position
		_check(absf(local.x) < 9.0 and absf(local.z) < 7.0,
			"pickup '%s' sits inside the armoury" % pickup.weapon_id)
		for other: Node in pickups:
			if other != node and other.global_position.distance_to(pickup.global_position) < 1.5:
				separated = false
	_check(separated, "the four pickups do not overlap")
	ids.sort()
	var expected: Array[StringName] = WeaponCatalog.PICKUP_ORDER.duplicate()
	expected.sort()
	_check(str(ids) == str(expected), "the pickups cover the catalog order")

	var combat := _player.get_node_or_null("Combat") as PlayerCombat
	var health := _player.get_node_or_null("Health") as HealthComponent
	_check(combat != null and health != null, "combat rig available for the pickup pass")
	if combat == null or health == null:
		return
	health.reset()
	_player.set_control_enabled(true)

	# The shotgun is the only multi-ray weapon, so prove the pellets actually
	# fire: eight rays at 3 m should land most of their damage on a body.
	_check(combat.acquire_weapon(&"pump_shotgun"), "shotgun installs into the loadout")
	_check(combat.has_weapon(&"pump_shotgun"), "loadout records the shotgun")
	_check(not combat.acquire_weapon(&"pump_shotgun"), "a duplicate shotgun is refused")
	var shotgun := combat._active_weapon() as PistolWeapon
	_check(shotgun != null and shotgun.display_name == "PUMP SHOTGUN", "shotgun becomes the active weapon")
	_check(shotgun != null and shotgun.pellets == 8, "shotgun fires eight pellets")
	_check(shotgun != null and shotgun.magazine == 6 and shotgun.reserve == 30,
		"shotgun starts with a full load")
	_check(String(combat.get("_viewmodel_id")) == "pump_shotgun", "hand mesh swaps to the shotgun")

	_player.global_position = Vector3(-54.0, -2.95, 19.0)
	await _settle()
	var target := (load("res://enemies/infected/infected.tscn") as PackedScene).instantiate() as Infected
	_world.add_child(target)
	target.global_position = Vector3(-52.0, -2.95, 19.0)
	await get_tree().process_frame
	var target_health := target.get_node("Health") as HealthComponent
	var before := target_health.current_health
	var muzzle := Vector3(-54.0, -1.5, 19.0)
	_check(shotgun != null and shotgun.trigger(muzzle, Vector3.RIGHT), "shotgun spends a shell")
	var dealt := before - target_health.current_health
	_check(dealt >= 36.0, "several shotgun pellets connect (%.0f damage)" % dealt)
	_check(shotgun != null and shotgun.magazine == 5, "shotgun chamber drops by one")
	target.queue_free()

	# The remaining three guns share the same path. Slots stay ordered:
	# pistol, the four pickups, then the blade.
	for id: StringName in [&"compact_smg", &"revolver", &"bolt_rifle"]:
		_check(combat.acquire_weapon(id), "%s installs into the loadout" % id)
	_check(combat._weapons.size() == 6, "loadout holds the pistol, four guns and the blade")
	_check(String(combat._weapon_ids.get(combat._weapons[4], &"")) == "bolt_rifle",
		"the rifle sorts before the blade")
	var rifle := combat._weapons[4] as PistolWeapon
	_check(rifle != null and is_equal_approx(rifle.damage, 95.0), "rifle keeps its catalog damage")
	combat._equip(5)
	_check(combat._active_weapon() == combat.melee, "the blade stays the last slot")

	# A pickup whose gun is already carried must not be consumed.
	var guard_pickup := pickups[0] as WeaponPickup
	if guard_pickup != null:
		guard_pickup.collected = false
		guard_pickup._on_body_entered(_player)
		_check(not guard_pickup.collected, "a carried gun leaves its pickup on the ground")

	# The stair trench is a real cut in the yard: the old flat ground has a hole
	# and the ramp is continuous from the lip down to the chamber floor.
	var yard_hit := _ray_hit(Vector3(-54.85, 3.0, 9.0), Vector3(-54.85, -1.0, 9.0))
	_check(not yard_hit.is_empty() and absf(float(yard_hit["position"].y)) < 0.2,
		"the yard is solid north of the cut")
	var lip_hit := _ray_hit(Vector3(-54.85, 3.0, 12.0), Vector3(-54.85, -5.0, 12.0))
	_check(not lip_hit.is_empty() and float(lip_hit["position"].y) < -1.0,
		"the ground has a hole over the cistern stair")
	var ramp_ok := true
	var ramp_error := 0.0
	for i in 9:
		var t := float(i) / 8.0
		var z := lerpf(10.15, 14.0, t)
		var probe := _ray_hit(Vector3(-54.85, 3.0, z), Vector3(-54.85, -5.0, z))
		if probe.is_empty():
			ramp_ok = false
			continue
		var expected_y := -0.02 - (z - 10.0) * 0.6545
		ramp_error = maxf(ramp_error, absf(float(probe["position"].y) - expected_y))
	_check(ramp_ok, "the cistern stair has a continuous surface")
	_check(ramp_error < 0.2, "the stair collider follows the descent (%.2f m off)" % ramp_error)
	_check(_capsule_fits(Vector3(-54.85, -2.70, 14.3)), "the stair foot takes a player capsule")
	_check(_capsule_fits(Vector3(-53.0, -2.93, 19.0)), "the chamber floor takes a player capsule")

	# Walk it for real: from the yard down the ramp, through the arch, to the
	# middle of the chamber. This is the check that would have caught a
	# stair-shaped collider or a leftover ground cap.
	var rig := _player.get_node_or_null("CameraRig") as ThirdPersonCamera
	if rig != null:
		_player.global_position = Vector3(-54.85, 0.4, 8.6)
		_player.velocity = Vector3.ZERO
		rig.set("yaw", PI)
		rig.set("pitch", 8.0)
		rig.call("_apply_rotation")
		await _settle()
		Input.action_press(&"move_forward")
		for i in 300:
			await get_tree().physics_frame
		Input.action_release(&"move_forward")
		await _settle()
		var inventory_end := _player.global_position
		_check(inventory_end.y < -2.0, "the player walks down to the cistern floor (y=%.2f)" % inventory_end.y)
		_check(inventory_end.z > 5.0, "the player passes the arch into the chamber (z=%.2f)" % inventory_end.z)
	_check(cistern.get_node_or_null("CisternZone") != null,
		"the cistern registers an interior zone")

	# Seeded tree rings predate these zones, so the builder must refuse to
	# scatter inside a hand-built interior. A dead tree through the armoury wall
	# was the visible symptom in the first 0.8.0-m5 capture.
	var builder := DistrictBuilder.new()
	_check(bool(builder.call("_blocked_by_keep_out", Vector3(-105.0, 0.0, -95.0))),
		"the armoury footprint keeps scatter out")
	_check(bool(builder.call("_blocked_by_keep_out", Vector3(-30.0, 0.0, -115.0))),
		"the clinic footprint keeps scatter out")
	_check(bool(builder.call("_blocked_by_keep_out", Vector3(-53.0, 0.0, 19.0))),
		"the cistern yard keeps scatter out")
	_check(not bool(builder.call("_blocked_by_keep_out", Vector3(0.0, 0.0, 58.0))),
		"the spawn road is not a keep-out")
	builder.free()

	_player.global_position = Vector3(0.0, 0.2, 58.0)
	await _settle()


func _global_mesh_box(root: Node3D) -> AABB:
	var merged := AABB()
	var have := false
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		merged = box if not have else merged.merge(box)
		have = true
	return merged


func _global_shape_box(root: Node3D) -> AABB:
	var merged := AABB()
	var have := false
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var shape_node := node as CollisionShape3D
		if shape_node.shape == null:
			continue
		var debug_mesh := shape_node.shape.get_debug_mesh()
		if debug_mesh == null:
			continue
		var box: AABB = shape_node.global_transform * debug_mesh.get_aabb()
		merged = box if not have else merged.merge(box)
		have = true
	return merged


func _settle() -> void:
	for i in 12:
		await get_tree().physics_frame


func _ray_hits_world(from: Vector3, to: Vector3) -> bool:
	return not _ray_hit(from, to).is_empty()


## Every layer-1 static collider whose world AABB overlaps `box`, minus the
## ground plane. Used to prove the road corridor stays clear.
func _box_blockers(box: AABB) -> Array[String]:
	var hits: Array[String] = []
	var ground := _world.get_node_or_null("Ground")
	for node in _world.find_children("*", "CollisionShape3D", true, false):
		var shape_node := node as CollisionShape3D
		if shape_node == null or shape_node.shape == null or shape_node.disabled:
			continue
		var body := shape_node.get_parent()
		if body == null or not (body is StaticBody3D) or body == ground:
			continue
		if ((body as StaticBody3D).collision_layer & 1) == 0:
			continue
		var aabb := _shape_world_aabb(shape_node)
		if aabb.size == Vector3.ZERO:
			continue
		if aabb.intersects(box):
			hits.append(String(_world.get_path_to(shape_node)))
	return hits


func _shape_world_aabb(shape_node: CollisionShape3D) -> AABB:
	var debug_mesh := shape_node.shape.get_debug_mesh()
	if debug_mesh == null:
		return AABB()
	return shape_node.global_transform * debug_mesh.get_aabb()


## Merged AABB of every MeshInstance3D under `root`, expressed in root space.
func _node_local_aabb(root: Node) -> AABB:
	var merged := AABB()
	var has_bounds := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var box: AABB = _relative_xf(mesh_instance, root) * mesh_instance.get_aabb()
		merged = box if not has_bounds else merged.merge(box)
		has_bounds = true
	return merged


func _relative_xf(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf


## True when a player-sized capsule can stand with its feet at `feet`.
func _capsule_fits(feet: Vector3) -> bool:
	var space := _world.get_world_3d().direct_space_state
	var params := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.75
	params.shape = capsule
	params.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, 0.9, 0.0))
	params.collision_mask = 1
	params.collide_with_areas = false
	return space.intersect_shape(params, 1).is_empty()


func _ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	var space := _world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	return space.intersect_ray(query)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)


func _finish() -> void:
	print("--- %d checks, %d failures ---" % [_checks, _failures])
	ProgressState.import_state(_original_progress)
	ProgressState.persistence_enabled = true
	# Let one-shot UI audio finish so quitting does not leak a live playback.
	await get_tree().create_timer(0.35).timeout
	get_tree().quit(0 if _failures == 0 else 1)


