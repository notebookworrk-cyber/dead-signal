extends Node3D
## Skeletal locomotion for the explorer.
##
## The explorer is the `DS_Player_Male` rig from the character pipeline (see
## ASSET_CREDITS.md) instead of the old primitive box rig. The imported
## `AnimationPlayer` carries the full clip set, so this script only chooses a
## clip from ground speed and scales playback so the stride still tracks the
## character's real movement speed.
##
## The library is modelled and skinned in a 52 degree A-pose and its clips only
## key small upper-arm offsets, so the arms would stay out while the character
## walks. `_patch_arm_drop()` bakes a constant shoulder drop into every clip once
## on load instead of fighting the mixer every frame.

@export_group("Gait thresholds")
## Below this speed the walk clip plays; above it the jog clip takes over.
@export var walk_speed: float = 1.55
@export var jog_speed: float = 3.2
## Speed at which the run clip is fully selected.
@export var run_speed: float = 4.6
@export var blend_seconds: float = 0.18

@export_group("A-pose correction")
## Rotation (degrees) applied to each upper arm about the bone's local Z, which
## swings the arm toward the body. Set both to 0 to keep the authored A-pose.
@export var left_arm_drop: float = -28.0
@export var right_arm_drop: float = 28.0

@export_group("Combat")
## Retargeted Universal Animation Library. Loaded at runtime and merged into the
## default library so aim and action clips can be played by name.
@export var combat_library_path: String = "res://assets/animation/retargeted/UAL_Retargeted.tres"

const AIM_CLIP := &"UAL_Pistol_Aim_Neutral"
const ARMED_IDLE_CLIP := &"UAL_Pistol_Idle"

@onready var _character: Node3D = $Character
@onready var _anim: AnimationPlayer = $Character/AnimationPlayer
@onready var _skeleton: Skeleton3D = $Character/Skeleton3D

var _clip: StringName = &""
var _armed: bool = false
var _aiming: bool = false
var _action_clip: StringName = &""
var _loop_clips: Array[StringName] = [
	&"Idle", &"Breathing", &"Walking", &"Jogging", &"Running",
	&"CrouchWalking", &"LookingAround", &"InspectingObject",
	&"UAL_Pistol_Idle", &"UAL_Pistol_Aim_Neutral",
]


func _ready() -> void:
	for clip: StringName in _loop_clips:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_patch_arm_drop()
	_merge_combat_library()
	_play(&"Idle", 0.0)
	_anim.animation_finished.connect(_on_animation_finished)


## Merges the retargeted UAL clips into the default library. Doing it into the
## default library keeps every clip addressable by its plain name, which the
## aim/action helpers and the tests rely on.
func _merge_combat_library() -> void:
	if combat_library_path.is_empty() or not ResourceLoader.exists(combat_library_path):
		return
	var library := load(combat_library_path) as AnimationLibrary
	if library == null:
		push_warning("player_model: combat library missing at %s" % combat_library_path)
		return
	var base := _anim.get_animation_library(&"")
	for clip: StringName in library.get_animation_list():
		if base.has_animation(clip):
			continue
		base.add_animation(clip, library.get_animation(clip))


func update_locomotion(
	speed: float, grounded: bool, sprinting: bool, crouching: bool, _delta: float
) -> void:
	if _anim == null:
		return
	# A one-shot action (shot, swing, hit reaction) owns the whole body until it
	# finishes; locomotion resumes on the `animation_finished` signal.
	if not _action_clip.is_empty() and _anim.is_playing():
		return
	var want: StringName
	if not grounded:
		want = &"Falling"
	elif crouching:
		want = &"CrouchWalking" if speed > 0.3 else &"Crouching"
	elif speed > run_speed * 0.85:
		want = &"Running"
	elif speed > jog_speed * 0.75:
		want = &"Jogging"
	elif speed > 0.3:
		want = &"Walking"
	elif _armed and _aiming and _anim.has_animation(AIM_CLIP):
		want = AIM_CLIP
	elif _armed and _anim.has_animation(ARMED_IDLE_CLIP):
		want = ARMED_IDLE_CLIP
	else:
		want = &"Idle"
	_play(want, blend_seconds)
	_anim.speed_scale = _playback_scale(want, speed, sprinting)


## Arms the character: idle switches to a weapon-ready stance instead of the
## empty-handed one. Sprinting still uses the normal gait.
func set_armed(value: bool) -> void:
	_armed = value


## Raises the weapon and pulls the camera-side stance in. Ignored while moving
## because locomotion clips own the body then.
func set_aiming(value: bool) -> void:
	_aiming = value


## Plays a one-shot full-body clip (fire, swing, stagger, death). Returns the
## clip length in seconds, or 0 when the clip is missing.
func play_action(clip: StringName, blend: float = 0.06) -> float:
	if _anim == null or not _anim.has_animation(clip):
		return 0.0
	_action_clip = clip
	_clip = clip
	_anim.speed_scale = 1.0
	_anim.play(clip, blend)
	return _anim.get_animation(clip).length


func is_playing_action() -> bool:
	return not _action_clip.is_empty()


func _on_animation_finished(clip: StringName) -> void:
	if clip == _action_clip:
		_action_clip = &""
		_clip = &""
		# Re-evaluate with the body's real airborne state so a finished jump
		# clip falls back to Falling instead of snapping to a grounded pose.
		var grounded := true
		var body := get_parent()
		if body != null and body.has_method("is_on_floor"):
			grounded = bool(body.call("is_on_floor"))
		update_locomotion(0.0, grounded, false, false, 0.0)


## Exposed for tests and for a future quality setting.
func current_clip() -> StringName:
	return _clip


func set_character_visible(value: bool) -> void:
	_character.visible = value


## Bakes the A-pose correction into duplicated copies of every clip: existing
## arm rotation tracks get the offset appended to each key, and clips that do
## not key an arm get a constant track so the arms never snap back to the
## bind pose mid-animation.
func _patch_arm_drop() -> void:
	if _skeleton == null or is_zero_approx(left_arm_drop) and is_zero_approx(right_arm_drop):
		return
	var drops := {&"LeftUpperArm": left_arm_drop, &"RightUpperArm": right_arm_drop}
	var library := _anim.get_animation_library(&"")
	for clip: StringName in _anim.get_animation_list():
		var source := _anim.get_animation(clip)
		if source == null:
			continue
		var patched := source.duplicate() as Animation
		for bone: StringName in drops:
			_patch_bone(patched, bone, float(drops[bone]))
		library.add_animation(clip, patched)


func _patch_bone(anim: Animation, bone: StringName, degrees: float) -> void:
	var offset := Quaternion(Vector3(0.0, 0.0, 1.0), deg_to_rad(degrees))
	var track := _rotation_track(anim, bone)
	if track < 0:
		var bone_index := _skeleton.find_bone(bone)
		if bone_index < 0:
			return
		var rest := _skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
		var value := (rest * offset).normalized()
		track = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, NodePath("Skeleton3D:" + String(bone)))
		anim.track_insert_key(track, 0.0, value)
		anim.track_insert_key(track, anim.length, value)
		return
	for key in anim.track_get_key_count(track):
		var current: Quaternion = anim.track_get_key_value(track, key)
		anim.track_set_key_value(track, key, (current * offset).normalized())


func _rotation_track(anim: Animation, bone: StringName) -> int:
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		if String(anim.track_get_path(track)).ends_with(":" + String(bone)):
			return track
	return -1


func _play(clip: StringName, blend: float) -> void:
	if clip == _clip or not _anim.has_animation(clip):
		return
	_clip = clip
	_anim.play(clip, blend)


func _playback_scale(clip: StringName, speed: float, sprinting: bool) -> float:
	if clip == &"Walking":
		return clampf(speed / walk_speed, 0.6, 1.6)
	if clip == &"Jogging":
		return clampf(speed / (jog_speed + 0.3), 0.7, 1.5)
	if clip == &"Running":
		return clampf(speed / run_speed, 0.75, 1.4) * (1.08 if sprinting else 1.0)
	if clip == &"CrouchWalking":
		return clampf(speed / 1.6, 0.6, 1.4)
	return 1.0
