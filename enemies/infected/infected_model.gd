class_name InfectedModel
extends Node3D
## Animation front-end for an infected body.
##
## The DS infected rig shares the 22-bone skeleton with the explorer, so the
## retargeted UAL library can be merged in and used for the actions the shared
## infected clip set does not cover (punch, hit reaction, death). Other shipped
## monsters (the PSX shamblers and hounds) use their own rigs and clip names, so
## every clip is an export with an automatic fallback to the common names.
##
## This script does not decide anything: `infected.gd` drives it.

const COMBAT_LIBRARY := "res://assets/animation/retargeted/UAL_Retargeted.tres"

@export_group("Clips")
@export var idle_clip: StringName = &"InfectedIdle"
@export var walk_clip: StringName = &"InfectedWalking"
@export var run_clip: StringName = &"InfectedRunning"
@export var alert_clip: StringName = &"InfectedAlert"
@export var stagger_clip: StringName = &"InfectedStaggering"
@export var hit_clip: StringName = &"UAL_Hit_Chest"
@export var death_clip: StringName = &"UAL_Death01"
@export var attack_clips: Array[StringName] = [&"UAL_Punch_Jab", &"UAL_Punch_Cross"]
## Clips forced to loop after the model loads.
@export var loop_clips: Array[StringName] = [
	&"InfectedIdle", &"InfectedBreathing", &"InfectedWalking",
	&"InfectedRunning", &"InfectedLookingAround", &"InfectedAlert",
	&"Idle", &"Walk", &"Run", &"Walking", &"Running", &"Breathing",
]
## Merge the retargeted humanoid combat library. Only valid for the 22-bone DS
## rig; it is skipped automatically for models that lack the DS infected clips.
@export var merge_combat_library: bool = true

@onready var _anim: AnimationPlayer = $Character/AnimationPlayer

var _current: StringName = &""


func _ready() -> void:
	# Only the DS infected rig shares the 22-bone skeleton with the retargeted
	# humanoid library; merging into a PSX monster would add tracks it cannot use.
	if merge_combat_library and _anim.has_animation(&"InfectedIdle"):
		_merge_combat_library()
	_resolve_clips()
	_apply_loop_modes()


## Picks the first clip that actually exists, so the same state machine can
## drive the DS infected rig, the PSX monsters and future variants.
func _resolve_clips() -> void:
	idle_clip = _first_clip([idle_clip, &"Idle"])
	walk_clip = _first_clip([walk_clip, &"Walk", &"Walking"])
	run_clip = _first_clip([run_clip, &"Run", &"Running"])
	alert_clip = _first_clip([alert_clip, &"Scream", &"Idle"])
	stagger_clip = _first_clip([stagger_clip, &"Stagger", &"Hit"])
	hit_clip = _first_clip([hit_clip, &"Hit", &"Stagger", &"Scream"])
	death_clip = _first_clip([death_clip, &"Death", &"Falling"])
	var usable: Array[StringName] = []
	for clip: StringName in attack_clips:
		if _anim.has_animation(clip):
			usable.append(clip)
	if usable.is_empty():
		usable = _existing([&"Attack", &"Attack2", &"Scream"])
	if not usable.is_empty():
		attack_clips = usable


func _first_clip(candidates: Array) -> StringName:
	for candidate: Variant in candidates:
		var clip := StringName(candidate)
		if _anim.has_animation(clip):
			return clip
	return StringName(candidates[0]) if not candidates.is_empty() else &""


func _existing(candidates: Array) -> Array[StringName]:
	var found: Array[StringName] = []
	for candidate: Variant in candidates:
		var clip := StringName(candidate)
		if _anim.has_animation(clip):
			found.append(clip)
	return found


func _apply_loop_modes() -> void:
	for clip: StringName in loop_clips:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


func _merge_combat_library() -> void:
	if not ResourceLoader.exists(COMBAT_LIBRARY):
		return
	var library := load(COMBAT_LIBRARY) as AnimationLibrary
	if library == null:
		return
	var base := _anim.get_animation_library(&"")
	for clip: StringName in library.get_animation_list():
		if base.has_animation(clip):
			continue
		base.add_animation(clip, library.get_animation(clip))


func play(clip: StringName, blend: float = 0.18) -> void:
	if clip == _current or not _anim.has_animation(clip):
		return
	_current = clip
	_anim.play(clip, blend)


func play_once(clip: StringName, blend: float = 0.06) -> float:
	if not _anim.has_animation(clip):
		return 0.0
	_current = clip
	_anim.play(clip, blend)
	return _anim.get_animation(clip).length


# --- State helpers used by `infected.gd` -----------------------------------

func play_idle(blend: float = 0.25) -> void:
	play(idle_clip, blend)


func play_walk(blend: float = 0.3) -> void:
	play(walk_clip, blend)


func play_run(blend: float = 0.2) -> void:
	play(run_clip, blend)


func play_alert() -> float:
	return play_once(alert_clip)


func play_attack(rng: RandomNumberGenerator) -> float:
	if attack_clips.is_empty():
		return 0.0
	var clip := attack_clips[rng.randi_range(0, attack_clips.size() - 1)]
	return play_once(clip)


func play_stagger() -> float:
	return play_once(stagger_clip)


func play_hit() -> float:
	return play_once(hit_clip)


func play_death() -> float:
	return play_once(death_clip)


func current_clip() -> StringName:
	return _current


func animation_player() -> AnimationPlayer:
	return _anim
