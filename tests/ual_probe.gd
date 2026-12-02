extends Node3D
## Renders the untouched Universal Animation Library model so a retargeted clip
## can be compared against its source. Temporary tool:
##   godot --path . res://tests/ual_probe.tscn --resolution 900x720

const SOURCE := "res://assets/animation/universal/UAL1_Standard.glb"
const OUTPUT_DIR := "res://screenshots/m5/ual"

var _model: Node3D
var _camera: Camera3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_add_environment()
	_model = (load(SOURCE) as PackedScene).instantiate() as Node3D
	add_child(_model)
	await get_tree().process_frame

	var meshes := _model.find_children("*", "MeshInstance3D", true, false)
	var box := AABB()
	var first := true
	for instance: MeshInstance3D in meshes:
		var local := instance.global_transform * instance.get_aabb()
		if first:
			box = local
			first = false
		else:
			box = box.merge(local)
	print("ual_probe: bounds ", box, " meshes ", meshes.size())
	var skeleton := _find_skeleton(_model)
	if skeleton != null:
		print("ual_probe: skeleton xf ", skeleton.transform,
			" global ", skeleton.global_transform)
		var pelvis := skeleton.find_bone(&"pelvis")
		if pelvis >= 0:
			print("ual_probe: pelvis rest ", skeleton.get_bone_rest(pelvis).origin,
				" global rest ", skeleton.get_bone_global_rest(pelvis).origin)

	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	_camera.current = true

	var center := box.get_center()
	var radius := maxf(box.size.x, maxf(box.size.y, box.size.z)) * 1.4

	for i in 4:
		var angle := TAU * float(i) / 4.0
		var from := center + Vector3(sin(angle) * radius, radius * 0.35, cos(angle) * radius)
		await _shot("00_rest_%d" % i, from, center)

	for clip in [&"Punch_Jab", &"Punch_Cross", &"Hit_Chest", &"Pistol_Aim_Neutral", &"Idle"]:
		var player := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player == null or not player.has_animation(clip):
			print("ual_probe: missing ", clip)
			continue
		player.play(clip)
		player.seek(0.2, true)
		await get_tree().process_frame
		await _shot("10_%s_front" % clip, center + Vector3(0, radius * 0.25, -radius), center)
		await _shot("11_%s_side" % clip, center + Vector3(-radius, radius * 0.25, 0), center)

	# Does Death01 actually carry the body down to the floor at its last frame?
	var death_player := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if death_player != null and death_player.has_animation(&"Death01"):
		var clip_length: float = death_player.get_animation(&"Death01").length
		death_player.play(&"Death01")
		death_player.seek(maxf(clip_length - 0.02, 0.0), true)
		await get_tree().process_frame
		var skel := _find_skeleton(_model)
		if skel != null:
			var hips := skel.find_bone(&"pelvis")
			if hips >= 0:
				print("ual_probe: death pelvis rest ", skel.get_bone_rest(hips).origin,
					" end pose ", skel.get_bone_global_pose(hips).origin,
					" world ", skel.global_transform * skel.get_bone_global_pose(hips).origin)
		var end_box := AABB()
		var began := false
		for instance: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			var local := instance.global_transform * instance.get_aabb()
			if began:
				end_box = end_box.merge(local)
			else:
				end_box = local
				began = true
		print("ual_probe: Death01 length ", clip_length, " end bounds ", end_box)
		await _shot("20_death_settled_front", center + Vector3(0, radius * 0.18, -radius), center + Vector3(0, -0.4, 0))
		await _shot("21_death_settled_side", center + Vector3(-radius, radius * 0.18, 0), center + Vector3(0, -0.4, 0))

	print("ual_probe: done")
	get_tree().quit(0)


func _shot(name: String, from: Vector3, look: Vector3) -> void:
	_camera.look_at_from_position(from, look, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUTPUT_DIR + "/" + name + ".png"))
	print("ual_probe: " + name)


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _add_environment() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.14, 0.16, 0.18)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.58, 0.62, 0.68)
	environment.ambient_light_energy = 0.9
	env.environment = environment
	add_child(env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 38, 0)
	key.light_energy = 1.6
	key.shadow_enabled = true
	add_child(key)

