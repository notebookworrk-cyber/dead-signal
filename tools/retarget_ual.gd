extends SceneTree
## Bakes the Universal Animation Library (Quaternius, CC0) onto the 22-bone
## DEAD SIGNAL humanoid rig.
##
## Why a bake instead of a runtime modifier: the target rig and UAL share no
## bone names (UAL is the Unreal mannequin: pelvis, spine_01, upperarm_l ...)
## and their rest orientations differ, so clips cannot be copied across. For
## every source bone we take the rotation from its rest world pose to its
## animated world pose (the world-space delta) and apply that delta to the
## target bone's rest world pose. That is orientation-agnostic: it needs no
## matching local axes, only a matching hierarchy.
##
## The clips are sampled straight from the Animation resource's key tracks
## rather than by playing them: AnimationPlayer playback is deferred to the
## process step, so seeking in a headless one-shot script reads stale poses.
##
## Output: res://assets/animation/retargeted/UAL_Retargeted.tres, an
## AnimationLibrary of clips named UAL_<clip>. Run headless:
##   godot --headless --path <project> --script res://tools/retarget_ual.gd

const SOURCE_SCENE := "res://assets/animation/universal/UAL1_Standard.glb"
const TARGET_SCENE := "res://assets/characters/player/male/DS_Player_Male.glb"
const OUTPUT := "res://assets/animation/retargeted/UAL_Retargeted.tres"
const SAMPLE_HZ := 30.0

## source UAL bone -> target DS bone. Unmapped source bones (fingers, spine_03,
## ball_leaf) simply do not contribute; their motion is carried by the nearest
## mapped parent, which is acceptable for a five-spine-bone rig folded into four.
const BONE_MAP := {
	"pelvis": "Hips",
	"spine_01": "Spine",
	"spine_02": "Chest",
	"neck_01": "Neck",
	"Head": "Head",
	"clavicle_l": "LeftShoulder",
	"upperarm_l": "LeftUpperArm",
	"lowerarm_l": "LeftLowerArm",
	"hand_l": "LeftHand",
	"clavicle_r": "RightShoulder",
	"upperarm_r": "RightUpperArm",
	"lowerarm_r": "RightLowerArm",
	"hand_r": "RightHand",
	"thigh_l": "LeftUpperLeg",
	"calf_l": "LeftLowerLeg",
	"foot_l": "LeftFoot",
	"ball_l": "LeftToes",
	"thigh_r": "RightUpperLeg",
	"calf_r": "RightLowerLeg",
	"foot_r": "RightFoot",
	"ball_r": "RightToes",
}

var _source: Skeleton3D
var _target: Skeleton3D
var _player: AnimationPlayer
var _pairs: Array[Dictionary] = []
var _target_order: Array[int] = []
var _source_order: Array[int] = []
var _source_tracks: Dictionary = {}
var _debug_clip: StringName = &""


func _initialize() -> void:
	var source_root := (load(SOURCE_SCENE) as PackedScene).instantiate()
	var target_root := (load(TARGET_SCENE) as PackedScene).instantiate()
	root.add_child(source_root)
	root.add_child(target_root)
	_source = _find_skeleton(source_root)
	_target = _find_skeleton(target_root)
	_player = _find_anim_player(source_root)
	if _source == null or _target == null or _player == null:
		push_error("retarget: missing skeleton or AnimationPlayer")
		quit(1)
		return

	_collect_pairs()
	print("retarget: source bones %d, target bones %d, mapped pairs %d" % [
		_source.get_bone_count(), _target.get_bone_count(), _pairs.size(),
	])

	var library := AnimationLibrary.new()
	for clip: StringName in _player.get_animation_list():
		var animation := _bake_clip(clip)
		if animation != null:
			library.add_animation(StringName("UAL_" + String(clip)), animation)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/animation/retargeted"))
	var err := ResourceSaver.save(library, OUTPUT)
	print("retarget: wrote %d clips to %s (err %d)" % [library.get_animation_list().size(), OUTPUT, err])
	quit(0)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found != null:
			return found
	return null


func _hierarchy_order(skeleton: Skeleton3D) -> Array[int]:
	var order: Array[int] = []
	var pending: Array[int] = []
	for index in skeleton.get_bone_count():
		pending.append(index)
	while not pending.is_empty():
		var before := pending.size()
		var remaining: Array[int] = []
		for index: int in pending:
			var parent := skeleton.get_bone_parent(index)
			if parent < 0 or order.has(parent):
				order.append(index)
			else:
				remaining.append(index)
		pending = remaining
		if pending.size() == before:
			order.append_array(pending)  # cycle guard; cannot happen in practice
			break
	return order


func _collect_pairs() -> void:
	_target_order = _hierarchy_order(_target)
	_source_order = _hierarchy_order(_source)
	for source_name: String in BONE_MAP:
		var source_index := _source.find_bone(StringName(source_name))
		var target_index := _target.find_bone(StringName(BONE_MAP[source_name]))
		if source_index < 0 or target_index < 0:
			push_warning("retarget: skipped %s -> %s" % [source_name, BONE_MAP[source_name]])
			continue
		_pairs.append({
			"source": source_index,
			"target": target_index,
			"rest_src_global": _source.get_bone_global_rest(source_index),
			"rest_dst_global": _target.get_bone_global_rest(target_index),
			"rest_dst_local": _target.get_bone_rest(target_index),
		})


func _bake_clip(clip: StringName) -> Animation:
	_debug_clip = clip
	var source_anim := _player.get_animation(clip)
	if source_anim == null:
		return null
	var length := source_anim.length
	if length <= 0.001:
		return null
	_index_tracks(source_anim)

	var animation := Animation.new()
	animation.length = length
	# The glTF importer strips the "_Loop" suffix and records looping on the
	# source clip, so copy the mode rather than guess from the name.
	animation.loop_mode = source_anim.loop_mode

	var rot_tracks := {}
	var pos_track := -1
	for pair: Dictionary in _pairs:
		var target_index: int = pair["target"]
		var bone_name := _target.get_bone_name(target_index)
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("Skeleton3D:" + bone_name))
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		rot_tracks[target_index] = track
		if bone_name == "Hips":
			pos_track = animation.add_track(Animation.TYPE_POSITION_3D)
			animation.track_set_path(pos_track, NodePath("Skeleton3D:Hips"))
			animation.track_set_interpolation_type(pos_track, Animation.INTERPOLATION_LINEAR)

	var sample_count := maxi(2, int(ceil(length * SAMPLE_HZ)) + 1)
	for sample in sample_count:
		var t := length * float(sample) / float(sample_count - 1)
		_write_sample(source_anim, animation, rot_tracks, pos_track, t)
	return animation


func _index_tracks(anim: Animation) -> void:
	## bone name -> { "rot": track, "pos": track } for this clip.
	_source_tracks.clear()
	for track in anim.get_track_count():
		var path := String(anim.track_get_path(track))
		var bone := path.get_slice(":", 1)
		if bone.is_empty():
			continue
		var entry: Dictionary = _source_tracks.get(bone, {})
		if anim.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			entry["rot"] = track
		elif anim.track_get_type(track) == Animation.TYPE_POSITION_3D:
			entry["pos"] = track
		_source_tracks[bone] = entry


func _write_sample(anim: Animation, out: Animation, rot_tracks: Dictionary, pos_track: int, time: float) -> void:
	# Godot's imported skeletal tracks hold the bone's *absolute local* transform
	# (get_bone_global_pose() == parent_global * pose; rest is only the bind
	# pose), so rebuild the source world pose from those values directly.
	var source_global := {}
	for bone_index: int in _source_order:
		var parent := _source.get_bone_parent(bone_index)
		var rest_local := _source.get_bone_rest(bone_index)
		var local := rest_local
		var tracks: Dictionary = _source_tracks.get(String(_source.get_bone_name(bone_index)), {})
		if tracks.has("rot"):
			local.basis = Basis(anim.rotation_track_interpolate(int(tracks["rot"]), time))
		if tracks.has("pos"):
			local.origin = anim.position_track_interpolate(int(tracks["pos"]), time)
		var parent_global: Transform3D = source_global.get(parent, Transform3D.IDENTITY)
		source_global[bone_index] = parent_global * local

	if _debug_clip == &"A_TPose" and time == 0.0:
		for nm: String in ["clavicle_l", "upperarm_l", "lowerarm_l"]:
			var bi := _source.find_bone(StringName(nm))
			var tr: Dictionary = _source_tracks.get(nm, {})
			print("SRC %-12s tracks=%s dir=%s" % [
				nm, str(tr), str((source_global[bi].basis * Vector3.UP).normalized())
			])

	# Map the world-space rest -> animated delta onto the target's rest pose.
	var target_global := {}
	for target_index: int in _target_order:
		target_global[target_index] = _target.get_bone_global_rest(target_index)

	for pair: Dictionary in _pairs:
		var source_index: int = pair["source"]
		var target_index: int = pair["target"]
		var rest_src: Transform3D = pair["rest_src_global"]
		var animated: Transform3D = source_global.get(source_index, rest_src)
		# Copy the source orientation outright. A delta against each rig's own
		# rest would stack UAL's T-pose base on top of the DS A-pose base and
		# fold the arms 50 degrees too far; absolute orientation keeps the
		# silhouette the clip was authored for. Translation is the plain
		# world-space displacement of the bone: `animated * rest^-1` returns the
		# residual in the rest frame, which silently ignores the contribution of
		# the rotation and left the death clip's hips hovering at standing
		# height while the body lay flat.
		var rest_dst: Transform3D = pair["rest_dst_global"]
		var wanted := Transform3D(
			animated.basis.orthonormalized(),
			rest_dst.origin + (animated.origin - rest_src.origin)
		)
		target_global[target_index] = wanted

		var parent_index := _target.get_bone_parent(target_index)
		var parent_global: Transform3D = target_global.get(
			parent_index,
			_target.get_bone_global_rest(parent_index) if parent_index >= 0 else Transform3D.IDENTITY
		)
		var local_pose := parent_global.affine_inverse() * wanted
		out.rotation_track_insert_key(
			int(rot_tracks[target_index]), time, local_pose.basis.get_rotation_quaternion().normalized()
		)
		if pos_track >= 0 and String(_target.get_bone_name(target_index)) == "Hips":
			out.position_track_insert_key(pos_track, time, local_pose.origin)







