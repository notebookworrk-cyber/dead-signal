extends Node3D
## Compares limb *directions* between the source rig (playing the original clip)
## and the target rig (playing the retargeted clip). Directions are what drives
## the silhouette; a large error means the mapping, not the proportions.

const BONE_MAP := {
	"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "neck_01": "Neck",
	"Head": "Head", "clavicle_l": "LeftShoulder", "upperarm_l": "LeftUpperArm",
	"lowerarm_l": "LeftLowerArm", "hand_l": "LeftHand", "clavicle_r": "RightShoulder",
	"upperarm_r": "RightUpperArm", "lowerarm_r": "RightLowerArm", "hand_r": "RightHand",
	"thigh_l": "LeftUpperLeg", "calf_l": "LeftLowerLeg", "foot_l": "LeftFoot",
	"ball_l": "LeftToes", "thigh_r": "RightUpperLeg", "calf_r": "RightLowerLeg",
	"foot_r": "RightFoot", "ball_r": "RightToes",
}


func _ready() -> void:
	var src := (load("res://assets/animation/universal/UAL1_Standard.glb") as PackedScene).instantiate()
	var dst := (load("res://player/player_model.tscn") as PackedScene).instantiate()
	add_child(src)
	add_child(dst)
	await get_tree().process_frame
	var s: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var p: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var t: Skeleton3D = dst.get_node("Character/Skeleton3D")
	var tp: AnimationPlayer = dst.get_node("Character/AnimationPlayer")
	var library: AnimationLibrary = load("res://assets/animation/retargeted/UAL_Retargeted.tres")
	var base := tp.get_animation_library(&"")
	for clip: StringName in library.get_animation_list():
		base.add_animation(clip, library.get_animation(clip))

	for clip: String in ["Idle", "Walk", "A_TPose"]:
		p.play(StringName(clip))
		tp.play(StringName("UAL_" + clip))
		for frame in 3:
			await get_tree().process_frame
		print("--- ", clip, " ---")
		for src_name: String in BONE_MAP:
			var si := s.find_bone(StringName(src_name))
			var ti := t.find_bone(StringName(BONE_MAP[src_name]))
			if si < 0 or ti < 0:
				continue
			var dir_s := (s.get_bone_global_pose(si).basis * Vector3.UP).normalized()
			var dir_t := (t.get_bone_global_pose(ti).basis * Vector3.UP).normalized()
			var err := rad_to_deg(dir_s.angle_to(dir_t))
			if err > 8.0:
				print("%-12s -> %-14s err=%5.1f°  src=%s dst=%s" % [
					src_name, BONE_MAP[src_name], err, str(dir_s.snapped(Vector3.ONE * 0.01)), str(dir_t.snapped(Vector3.ONE * 0.01)),
				])
	get_tree().quit(0)
