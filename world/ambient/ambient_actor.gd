class_name AmbientActor
extends Node3D
## A non-combat character placed for life and atmosphere: survivors, looters and
## wildlife. It has no health and no AI beyond idling, looking around and an
## optional short wander, so it never competes with the infected state machine.
##
## Built entirely at runtime from `ambient_population.gd`; the shipped models are
## instanced here so every character in the library can be used without one scene
## file per model.

@export var model_path: String = ""
@export var display_name: String = ""
## "survivor", "looter" or "animal" — only changes the tag colour.
@export var kind: String = "survivor"
@export var wander_radius: float = 0.0
@export var walk_speed: float = 1.1
@export var idle_seconds_min: float = 3.0
@export var idle_seconds_max: float = 7.0
@export var model_scale: float = 1.0
@export var label_height: float = 2.05
## Rotation applied to the model so it faces the project's forward (-Z). Most
## imported models face +Z and need the default half turn; packs that already
## face -Z (Kenney) pass 0.
@export var model_yaw: float = 180.0
## Extra scenes whose clips are copied onto a new AnimationPlayer. Some packs
## ship the rig and the clips as separate files (Kenney's FBX characters); the
## track paths already resolve from the model root, so a copy is enough.
@export var animation_sources: PackedStringArray = []
## Albedo override for imports that keep their UVs but lose their texture
## reference (the Kenney atlas is a sibling PNG, not an embedded texture).
@export_file("*.png", "*.jpg") var albedo_texture: String = ""
## Non-zero keeps the model off the ground and plays its flying clip (crows).
@export var hover_height: float = 0.0
## Animation is paused beyond this distance from the camera to keep the crowd cheap.
@export var animation_distance: float = 48.0

const UAL_LIBRARY := "res://assets/animation/retargeted/UAL_Retargeted.tres"

var _model: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _idle_clip: StringName = &"Idle"
var _walk_clip: StringName = &"Walking"
var _look_clip: StringName = &""
var _fly_clip: StringName = &""
var _rest_clip: StringName = &""
var _state: int = 0
var _timer: float = 0.0
var _wander_point: Vector3 = Vector3.ZERO
var _base_position: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _orbit: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_base_position = position
	_build_model()
	if _model == null:
		return
	_cache_clips()
	add_to_group(&"ambient_actor")
	if hover_height > 0.0:
		_orbit = _rng.randf_range(0.0, TAU)
	_timer = _rng.randf_range(0.5, 2.0)
	_play_idle()
	if not display_name.is_empty():
		_add_label()


func _build_model() -> void:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		push_warning("AmbientActor: missing model %s" % model_path)
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	_model = packed.instantiate() as Node3D
	if _model == null:
		return
	_model.rotation.y = deg_to_rad(model_yaw)
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	_anim = _find_animation_player(_model)
	if _anim == null and not animation_sources.is_empty():
		_anim = _install_external_animations()
	_skeleton = _find_skeleton(_model)
	if not albedo_texture.is_empty():
		_apply_albedo()
	if _anim == null:
		push_warning("AmbientActor: %s has no AnimationPlayer" % model_path)


## Builds one AnimationPlayer from clip-only scenes and renames the clips to the
## names `_cache_clips` looks for. Returns null when no source loads.
func _install_external_animations() -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "ExternalClips"
	_model.add_child(player)
	var library := AnimationLibrary.new()
	player.add_animation_library(&"", library)
	for source_path: String in animation_sources:
		if not ResourceLoader.exists(source_path):
			push_warning("AmbientActor: missing clip source %s" % source_path)
			continue
		var temp := (load(source_path) as PackedScene).instantiate()
		var source := _find_animation_player(temp)
		if source != null:
			for clip: StringName in source.get_animation_list():
				var alias := _clip_alias(String(clip))
				if alias.is_empty() or library.has_animation(alias):
					continue
				var anim := source.get_animation(clip).duplicate() as Animation
				anim.loop_mode = Animation.LOOP_LINEAR
				library.add_animation(alias, anim)
		temp.free()
	if library.get_animation_list().is_empty():
		player.queue_free()
		return null
	return player


## "Root|Run" -> "Walking", "Root|Idle" -> "Idle". The packs also ship a
## one-frame targeting pose, which has no place in the idle cycle.
func _clip_alias(clip_name: String) -> StringName:
	var leaf := clip_name.get_slice("|", clip_name.get_slice_count("|") - 1).strip_edges()
	if leaf.begins_with("0_"):
		return &""
	match leaf:
		"Run", "Jog", "Sprint", "Walk":
			return &"Walking"
		"Idle", "Jump":
			return StringName(leaf)
	return StringName(leaf)


func _apply_albedo() -> void:
	var texture := load(albedo_texture) as Texture2D
	if texture == null:
		push_warning("AmbientActor: missing albedo %s" % albedo_texture)
		return
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for index in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(index) as StandardMaterial3D
			if material == null:
				continue
			var copy := material.duplicate() as StandardMaterial3D
			copy.albedo_texture = texture
			mesh_instance.set_surface_override_material(index, copy)


func _cache_clips() -> void:
	_idle_clip = _clip([&"Idle", &"Breathing"])
	_walk_clip = _clip([&"Walking", &"Walk"])
	_look_clip = _clip([&"LookingAround", &"TurningLeft"])
	_fly_clip = _clip([&"Flying"])
	_rest_clip = _clip([&"Resting"])
	for clip: StringName in [_idle_clip, _walk_clip, _fly_clip, _rest_clip]:
		if not clip.is_empty() and _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if _anim.has_animation(&"Breathing"):
		_anim.get_animation(&"Breathing").loop_mode = Animation.LOOP_LINEAR


func _clip(candidates: Array) -> StringName:
	for candidate: Variant in candidates:
		var clip := StringName(candidate)
		if _anim.has_animation(clip):
			return clip
	return &""


func _process(delta: float) -> void:
	if _anim == null:
		return
	if _should_pause_animation():
		return
	if hover_height > 0.0:
		_orbit += delta * 0.16
		position = _base_position + Vector3(
			cos(_orbit) * maxf(wander_radius, 0.0),
			0.0,
			sin(_orbit) * maxf(wander_radius, 0.0)
		)
		rotation.y = -_orbit + PI * 0.5
	if _state == 1:
		_tick_wander(delta)
		return
	_timer -= delta
	if _timer > 0.0:
		return
	if wander_radius > 0.0 and hover_height <= 0.0 and _rng.randf() < 0.42:
		_begin_wander()
	else:
		_play_look()
		_timer = _rng.randf_range(idle_seconds_min, idle_seconds_max)


func _begin_wander() -> void:
	_state = 1
	var angle := _rng.randf_range(0.0, TAU)
	var radius := _rng.randf_range(0.35, 1.0) * wander_radius
	_wander_point = _base_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	if not _walk_clip.is_empty():
		_anim.play(_walk_clip, 0.35)
	_timer = 12.0


func _tick_wander(delta: float) -> void:
	var to_point := _wander_point - position
	to_point.y = 0.0
	if to_point.length() < 0.6 or _timer <= 0.0:
		_state = 0
		_play_idle()
		_timer = _rng.randf_range(idle_seconds_min, idle_seconds_max)
		return
	var direction := to_point.normalized()
	position += direction * walk_speed * delta
	var target_yaw := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-6.0 * delta))
	_timer -= delta


func _play_idle() -> void:
	if _anim != null and not _idle_clip.is_empty():
		_anim.play(_idle_clip, 0.3)


func _play_look() -> void:
	if _anim == null:
		return
	if hover_height > 0.0 and not _fly_clip.is_empty():
		_anim.play(_fly_clip, 0.4)
		return
	if not _look_clip.is_empty() and _rng.randf() < 0.6:
		_anim.play(_look_clip, 0.4)
	elif not _idle_clip.is_empty():
		_anim.play(_idle_clip, 0.4)


func _should_pause_animation() -> bool:
	if _anim == null:
		return true
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return false
	var far := camera.global_position.distance_squared_to(global_position) > animation_distance * animation_distance
	_anim.active = not far
	return far


func _add_label() -> void:
	var label := Label3D.new()
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 6
	label.outline_modulate = Color(0.03, 0.03, 0.03, 1.0)
	match kind:
		"looter":
			label.modulate = Color(1.0, 0.42, 0.36, 1.0)
		"animal":
			label.modulate = Color(0.86, 0.82, 0.64, 1.0)
		_:
			label.modulate = Color(0.62, 1.0, 0.76, 1.0)
	label.position.y = label_height
	add_child(label)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func animation_player() -> AnimationPlayer:
	return _anim


func current_clip() -> StringName:
	return _anim.current_animation if _anim != null else &""
