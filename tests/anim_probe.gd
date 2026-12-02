extends Node3D
## Animation contact sheet for the retargeted Universal Animation Library clips.
##
## Loads the player model, swaps in the UAL library and renders one still per
## clip/time pair so the retarget can be checked by eye. Temporary tool:
##   godot --path . res://tests/anim_probe.tscn --resolution 640x720 --fixed-fps 60 --disable-vsync

const MODEL := "res://player/player_model.tscn"
const LIBRARY := "res://assets/animation/retargeted/UAL_Retargeted.tres"
const OUTPUT_DIR := "res://screenshots/anim"

## clip -> seconds into the clip to capture
const SHOTS := {
	"UAL_Idle": [0.5],
	"UAL_Walk": [0.25, 0.6],
	"UAL_Sprint": [0.3],
	"UAL_Crouch_Idle": [0.5],
	"UAL_Pistol_Aim_Neutral": [0.6],
	"UAL_Pistol_Shoot": [0.1, 0.25],
	"UAL_Pistol_Reload": [0.4],
	"UAL_Sword_Attack": [0.15, 0.4],
	"UAL_Punch_Jab": [0.15],
	"UAL_Death01": [0.8],
	"UAL_Hit_Chest": [0.2],
	"UAL_Jump_Start": [0.2],
	"UAL_Roll": [0.3],
}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var camera := Camera3D.new()
	camera.position = Vector3(2.6, 1.15, 3.6)
	camera.look_at_from_position(camera.position, Vector3(0, 0.95, 0), Vector3.UP)
	camera.fov = 42.0
	add_child(camera)
	camera.current = true

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 34, 0)
	light.light_energy = 1.5
	light.shadow_enabled = true
	add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -140, 0)
	fill.light_energy = 0.7
	add_child(fill)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.18, 0.2)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.6, 0.66)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)

	var model := (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	model.set("left_arm_drop", 0.0)
	model.set("right_arm_drop", 0.0)
	var player: AnimationPlayer = model.get_node("Character/AnimationPlayer")
	var library: AnimationLibrary = load(LIBRARY)
	var base := player.get_animation_library(&"")
	for clip: StringName in library.get_animation_list():
		base.add_animation(clip, library.get_animation(clip))

	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout

	for clip: String in SHOTS:
		for time: float in SHOTS[clip]:
			player.play(clip)
			player.seek(time, true)
			await get_tree().process_frame
			await get_tree().process_frame
			var name := "%s_%03d.png" % [clip.to_lower(), roundi(time * 100.0)]
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			image.save_png(ProjectSettings.globalize_path(OUTPUT_DIR + "/" + name))
			print("anim_probe: " + name)
	get_tree().quit(0)
