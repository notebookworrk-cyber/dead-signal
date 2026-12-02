extends Node
## End-to-end check: boot the real menu, enter the world, then feed a horizontal
## mouse motion through the viewport and confirm the camera yaw actually changes.
##
## Runs with a real renderer (mouse capture needs a window):
##   godot --path . res://tests/look_flow_test.tscn

var _menu: Control = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load("res://UI/main_menu/main_menu.tscn") as PackedScene
	if packed == null:
		print("LOOK_FAIL: menu scene missing")
		get_tree().quit(1)
		return
	_menu = packed.instantiate()
	get_tree().root.add_child(_menu)
	await get_tree().process_frame
	await get_tree().process_frame
	_menu.call("_begin", true)

	var world: Node = null
	for i in 600:
		await get_tree().process_frame
		world = get_tree().current_scene
		if world != null and world.get_node_or_null("Player/CameraRig") != null:
			break
	if world == null or world.get_node_or_null("Player/CameraRig") == null:
		print("LOOK_FAIL: world never loaded")
		get_tree().quit(1)
		return

	for i in 20:
		await get_tree().process_frame

	var rig := world.get_node_or_null("Player/CameraRig")
	var model := world.get_node_or_null("Player/Model") as Node3D
	var start_yaw := float(rig.call("get_yaw"))

	# Visual proof of the post-menu world for the screenshots folder.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/flow_ingame.png")

	# Horizontal drag, exactly what a physical mouse sends while captured.
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(160.0, 0.0)
	motion.screen_relative = motion.relative
	get_viewport().push_input(motion)
	await get_tree().process_frame
	await get_tree().process_frame
	var end_yaw := float(rig.call("get_yaw"))
	var delta_deg := rad_to_deg(end_yaw - start_yaw)

	# Vertical drag: the camera pitch (and the spring arm that carries the
	# camera) must move too, otherwise the player can only aim sideways.
	var start_pitch := float(rig.call("get_pitch"))
	var v_motion := InputEventMouseMotion.new()
	v_motion.relative = Vector2(0.0, 120.0)
	v_motion.screen_relative = v_motion.relative
	get_viewport().push_input(v_motion)
	await get_tree().process_frame
	await get_tree().process_frame
	var end_pitch := float(rig.call("get_pitch"))
	var pitch_delta := end_pitch - start_pitch
	var spring := rig.get_node_or_null("SpringArm") as Node3D
	var camera := rig.get_node_or_null("SpringArm/Camera") as Camera3D
	var look_dir := -camera.global_transform.basis.z if camera != null else Vector3.ZERO

	Input.action_press(&"aim")
	for i in 30:
		await get_tree().physics_frame
	var model_yaw := model.rotation.y if model != null else 0.0
	var model_error := rad_to_deg(angle_difference(end_yaw, model_yaw))
	Input.action_release(&"aim")

	print("LOOK_INFO mouse_mode=%d delta_deg=%.2f pitch_delta=%.2f spring_x=%.2f look_y=%.2f model_error=%.2f" % [
		Input.mouse_mode, delta_deg, pitch_delta,
		rad_to_deg(spring.rotation.x) if spring != null else 0.0,
		look_dir.y, model_error
	])
	var ok := absf(delta_deg) > 5.0 \
		and absf(pitch_delta) > 5.0 \
		and absf(look_dir.y) > 0.05 \
		and model_error < 12.0
	print("LOOK_PASS" if ok else "LOOK_FAIL: aim did not move on both axes")
	get_tree().quit(0 if ok else 1)
