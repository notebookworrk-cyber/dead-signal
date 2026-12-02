class_name StreetLightBank
extends Node3D
## Sodium street lighting for the district road.
##
## The streetlight props come from the district layout as plain meshes. This node
## finds them once the district has built, hangs an emissive lens and an
## OmniLight3D on each, and switches the whole bank on when `power_restored` is
## set. Until then the road stays dark, so the feed restore is the moment the
## district visibly comes back to life.
##
## Only the lamp heads are added here; the posts stay layout-owned so the level
## data keeps describing the street.

const HEAD_OFFSET := Vector3(0.82, 5.86, 0.0)
const HEAD_SIZE := Vector3(0.55, 0.14, 0.26)
const SODIUM := Color(1.0, 0.62, 0.26, 1.0)
const LAMP_ENERGY := 3.2
const LAMP_RANGE := 17.0
const STAGGER_SECONDS := 0.07
const FADE_SECONDS := 0.35
const HEAD_VISIBILITY_END := 110.0

@export var district_path: NodePath
@export var power_flag: StringName = &"power_restored"

var _heads: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _tweens: Array[Tween] = []
var _powered := false


func _ready() -> void:
	add_to_group(&"streetlight_bank")
	ProgressState.flag_changed.connect(_on_flag_changed)
	# The district builds in its own _ready; scan after that has settled.
	_scan.call_deferred()


func _scan() -> void:
	var district := get_node_or_null(district_path)
	if district == null:
		push_warning("StreetLightBank: district path is missing.")
		return
	for child: Node in district.get_children():
		var post := child as Node3D
		if post == null:
			continue
		if not String(post.scene_file_path).contains("STREETLIGHT"):
			continue
		_add_head(post)
	set_powered(ProgressState.has_flag(power_flag))


func _add_head(post: Node3D) -> void:
	var head := MeshInstance3D.new()
	head.name = "SodiumLens"
	var mesh := BoxMesh.new()
	mesh.size = HEAD_SIZE
	head.mesh = mesh
	head.position = HEAD_OFFSET
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.visibility_range_end = HEAD_VISIBILITY_END
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _lens_off_color()
	material.emission_enabled = true
	material.emission = SODIUM
	material.emission_energy_multiplier = 0.0
	head.material_override = material
	post.add_child(head)

	var light := OmniLight3D.new()
	light.name = "SodiumLight"
	light.light_color = SODIUM
	light.light_energy = 0.0
	light.omni_range = LAMP_RANGE
	light.omni_attenuation = 0.9
	light.shadow_enabled = false
	light.position = HEAD_OFFSET + Vector3(0.0, -0.15, 0.0)
	post.add_child(light)

	_heads.append(head)
	_materials.append(material)
	_lights.append(light)


## Public so tests and captures can drive the bank without touching the flag.
func set_powered(value: bool) -> void:
	if value == _powered:
		return
	_powered = value
	_kill_tweens()
	if value:
		for i in _lights.size():
			_tweens.append(_fade_in(i))
	else:
		for i in _lights.size():
			_lights[i].light_energy = 0.0
			_materials[i].albedo_color = _lens_off_color()
			_materials[i].emission_energy_multiplier = 0.0


func is_powered() -> bool:
	return _powered


func lamp_count() -> int:
	return _lights.size()


func lit_count() -> int:
	var lit := 0
	for light: OmniLight3D in _lights:
		if light.light_energy > 0.4:
			lit += 1
	return lit


func _fade_in(index: int) -> Tween:
	var delay := float(index) * STAGGER_SECONDS
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		_materials[index].albedo_color = SODIUM
	)
	tween.tween_property(_materials[index], "emission_energy_multiplier", 1.7, FADE_SECONDS)
	tween.parallel().tween_property(_lights[index], "light_energy", LAMP_ENERGY, FADE_SECONDS)
	return tween


func _kill_tweens() -> void:
	for tween: Tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()


func _lens_off_color() -> Color:
	return Color(0.17, 0.16, 0.13, 1.0)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == power_flag:
		set_powered(value)
