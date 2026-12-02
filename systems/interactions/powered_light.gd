class_name PoweredLight
extends OmniLight3D
## A ceiling / wall lamp that switches on when the district feed is restored.
## Starts dark so the shed reads as dead before the puzzle is solved.

const OFF_FIXTURE := Color(0.14, 0.13, 0.11, 1.0)

@export var power_flag: StringName = &"power_restored"
@export var on_energy: float = 1.6
@export var on_color: Color = Color(1.0, 0.82, 0.56, 1.0)
@export var flicker_on_power: bool = true

@onready var _fixture: MeshInstance3D = $Fixture

var _material: StandardMaterial3D


func _ready() -> void:
	light_color = on_color
	light_energy = 0.0
	_material = _fixture.material_override.duplicate() as StandardMaterial3D
	_fixture.material_override = _material
	_set_fixture(false)
	ProgressState.flag_changed.connect(_on_flag_changed)
	if ProgressState.has_flag(power_flag):
		_apply(true, false)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == power_flag and value:
		_apply(true, flicker_on_power)


func _apply(_on: bool, animate: bool) -> void:
	_set_fixture(true)
	if not animate:
		light_energy = on_energy
		return
	if flicker_on_power:
		var tween := create_tween()
		tween.tween_property(self, "light_energy", on_energy * 0.3, 0.05)
		tween.tween_property(self, "light_energy", 0.0, 0.06)
		tween.tween_property(self, "light_energy", on_energy * 0.75, 0.08)
		tween.tween_property(self, "light_energy", on_energy * 0.1, 0.05)
		tween.tween_property(self, "light_energy", on_energy, 0.35)
	else:
		create_tween().tween_property(self, "light_energy", on_energy, 0.6)


func _set_fixture(on: bool) -> void:
	if _material == null:
		return
	_material.albedo_color = on_color if on else OFF_FIXTURE
	_material.emission = on_color if on else OFF_FIXTURE
	_material.emission_energy_multiplier = 2.4 if on else 0.0


func is_lit() -> bool:
	return light_energy > 0.4
