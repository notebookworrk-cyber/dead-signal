extends Node3D
## Visual check for Milestone 5: sidearm placement in the hand and the infected
## rig playing both its authored clips and the retargeted UAL actions.
##
## Renders stills to res://screenshots/m5. Temporary tool:
##   godot --path . res://tests/combat_probe.tscn --resolution 900x720 --fixed-fps 60 --disable-vsync

const OUTPUT_DIR := "res://screenshots/m5"

var _player: Node3D
var _model: Node3D
var _enemy: Node3D
var _enemy_model: Node3D
var _camera: Camera3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_add_environment()
	_add_floor()

	_player = (load("res://player/player.tscn") as PackedScene).instantiate() as Node3D
	add_child(_player)
	_player.set_physics_process(false)
	_model = _player.get_node("Model")
	_model.rotation_degrees.y = -18.0

	_enemy = (load("res://enemies/infected/infected.tscn") as PackedScene).instantiate() as Node3D
	add_child(_enemy)
	_enemy.set_physics_process(false)
	_enemy.position = Vector3(-1.15, 0.0, -0.6)
	_enemy.rotation_degrees.y = 8.0
	_enemy_model = _enemy.get_node("Model")

	await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout

	_camera = Camera3D.new()
	_camera.fov = 38.0
	add_child(_camera)
	_camera.current = true

	await _shot("01_player_idle", Vector3(2.2, 1.32, -2.7), Vector3(0, 1.02, 0))
	await _shot("02_player_sidearm_closeup", Vector3(1.05, 1.4, -1.5), Vector3(0.2, 1.08, 0.0))
	await _gun_macro("02b_gun_macro_lowered")

	_model.call("set_armed", true)
	_model.call("set_aiming", true)
	_play(_model, &"UAL_Pistol_Aim_Neutral", 0.4)
	await get_tree().process_frame
	await get_tree().process_frame
	_report_hand()
	await _shot("03_player_aiming", Vector3(2.2, 1.32, -2.7), Vector3(0, 1.02, 0))
	await _shot("04_player_aiming_closeup", Vector3(1.05, 1.4, -1.5), Vector3(0.2, 1.08, 0.0))
	await _gun_macro("04b_gun_macro_aiming")

	_play(_model, &"UAL_Pistol_Shoot", 0.12)
	await _shot("05_player_shoot", Vector3(2.2, 1.32, -2.7), Vector3(0, 1.02, 0))

	# Armed but not aiming, then walking with the sidearm out: the DS gait clips
	# are unarmed, so this is where a bone-mounted weapon looks worst.
	_play(_model, &"UAL_Pistol_Idle", 0.5)
	await _shot("05b_player_armed_idle", Vector3(2.2, 1.32, -2.7), Vector3(0, 1.02, 0))
	await _gun_macro("05c_gun_macro_armed_idle")
	_play(_model, &"Walking", 0.6)
	await _shot("05d_player_walking_armed", Vector3(2.2, 1.32, -2.7), Vector3(0, 1.02, 0))
	await _gun_macro("05e_gun_macro_walking")

	_play(_model, &"UAL_Punch_Jab", 0.18)
	await _shot("11_player_punch_front", Vector3(0.0, 1.32, -3.2), Vector3(0, 1.02, 0))
	_play(_model, &"UAL_Punch_Cross", 0.22)
	await _shot("12_player_cross_front", Vector3(0.0, 1.32, -3.2), Vector3(0, 1.02, 0))

	await _shot("06_infected_idle", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 1.0, -0.6))
	_play(_enemy_model, &"InfectedRunning", 0.3)
	await _shot("07_infected_run", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 1.0, -0.6))
	_play(_enemy_model, &"UAL_Punch_Jab", 0.18)
	await _shot("08_infected_punch", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 1.0, -0.6))
	_play(_enemy_model, &"UAL_Hit_Chest", 0.2)
	await _shot("09_infected_hit", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 1.0, -0.6))
	_play(_enemy_model, &"UAL_Death01", 0.9)
	await _shot("10_infected_death", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 0.7, -0.6))
	_play_end(_enemy_model, &"UAL_Death01")
	await _shot("10b_infected_death_settled", Vector3(1.7, 1.35, -2.8), Vector3(-1.15, 0.4, -0.6))
	var dead_skeleton := _enemy_model.find_child("Skeleton3D", true, false) as Skeleton3D
	if dead_skeleton != null:
		var hips_bone := dead_skeleton.find_bone(&"Hips")
		print("combat_probe: infected hips rest ", dead_skeleton.get_bone_rest(hips_bone).origin,
			" settled ", dead_skeleton.get_bone_global_pose(hips_bone).origin)

	# Report where the sidearm actually ended up relative to the hand bone.
	var skeleton := _player.get_node("Model").find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := skeleton.find_bone(&"RightHand")
	var hand := skeleton.get_bone_global_pose(bone).origin
	var attachment := skeleton.find_child("WeaponBone", false, false) as BoneAttachment3D
	if attachment != null:
		var mesh := attachment.find_child("Sidearm", true, false) as Node3D
		print("combat_probe: hand=%s weapon=%s" % [str(hand), str(mesh.global_position if mesh != null else Vector3.ZERO)])
	print("combat_probe: done")
	get_tree().quit(0)


func _play_end(model: Node3D, clip: StringName) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(clip):
		return
	var length := player.get_animation(clip).length
	player.play(clip)
	player.seek(maxf(length - 0.02, 0.0), true)


func _gun_macro(shot_name: String) -> void:
	var skeleton := _player.get_node("Model").find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var attachment := skeleton.find_child("WeaponBone", false, false) as BoneAttachment3D
	if attachment == null:
		return
	var gun := attachment.find_child("Sidearm", false, false) as Node3D
	if gun == null:
		return
	# Gun frame: +X along the barrel, +Y up, +Z to the character's right.
	var frame := gun.global_transform.basis.orthonormalized()
	var origin := gun.global_position
	var from := origin + frame * Vector3(-0.10, 0.06, 0.42)
	await _shot(shot_name, from, origin)


func _shot(name: String, from: Vector3, look: Vector3) -> void:
	_camera.position = from
	_camera.look_at_from_position(from, look, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUTPUT_DIR + "/" + name + ".png"))
	print("combat_probe: " + name)


func _report_hand() -> void:
	var skeleton := _player.get_node("Model").find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := skeleton.find_bone(&"RightHand")
	var attachment := skeleton.find_child("WeaponBone", false, false) as BoneAttachment3D
	if attachment == null:
		print("combat_probe: no WeaponBone")
		return
	# Work in world space so the Character node's 180 yaw is included.
	var hand_basis := attachment.global_transform.basis.orthonormalized()
	var forward := -_model.global_transform.basis.z.normalized()
	var target := Basis(forward, Vector3.UP, forward.cross(Vector3.UP)).orthonormalized()
	var local := hand_basis.inverse() * target
	print("combat_probe: hand basis ", hand_basis)
	print("combat_probe: calibrated euler deg ", local.get_euler() * (180.0 / PI))
	print("combat_probe: barrel -> ", (hand_basis * local * Vector3.RIGHT).normalized())
	var gun := attachment.find_child("Sidearm", false, false) as Node3D
	if gun != null:
		var gun_basis := gun.global_transform.basis.orthonormalized()
		var barrel := (gun_basis * Vector3.RIGHT).normalized()
		print("combat_probe: gun barrel world ", barrel,
			" angle_to_forward ", rad_to_deg(barrel.angle_to(forward)))
		print("combat_probe: gun up world ", (gun_basis * Vector3.UP).normalized())
		# Where does the model sit inside the calibrated gun frame?
		var mesh := _first_mesh(gun)
		if mesh != null:
			var box := mesh.get_aabb()
			var corners: Array[Vector3] = []
			for i in 8:
				var corner := box.position + box.size * Vector3(
					float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1))
				corners.append(gun_basis.inverse() * (mesh.global_transform * corner
					- gun.global_position))
			var lo: Vector3 = corners[0]
			var hi: Vector3 = corners[0]
			for corner: Vector3 in corners:
				lo = Vector3(minf(lo.x, corner.x), minf(lo.y, corner.y), minf(lo.z, corner.z))
				hi = Vector3(maxf(hi.x, corner.x), maxf(hi.y, corner.y), maxf(hi.z, corner.z))
			print("combat_probe: mesh in gun frame lo ", lo, " hi ", hi)


func _first_mesh(root: Node) -> MeshInstance3D:
	for child in root.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
		var found := _first_mesh(child)
		if found != null:
			return found
	return null


func _play(model: Node3D, clip: StringName, time: float) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(clip):
		print("combat_probe: missing clip ", clip)
		return
	player.play(clip)
	player.seek(time, true)


func _add_environment() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.14, 0.16, 0.18)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.56, 0.6, 0.66)
	environment.ambient_light_energy = 0.85
	env.environment = environment
	add_child(env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 38, 0)
	key.light_energy = 1.7
	key.shadow_enabled = true
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, -145, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.72, 0.82, 1.0)
	add_child(rim)


func _add_floor() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 0.4, 12)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.2, 0)
	add_child(floor_body)

	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	mesh.mesh = plane
	mesh.position = Vector3(0, 0.001, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.21, 0.22)
	mesh.material_override = material
	add_child(mesh)

