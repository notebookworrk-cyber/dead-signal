class_name ScanTarget
extends Node3D
## A discoverable signal echo.
##
## ScanTarget is deliberately interface-only: the drone scanner asks
## `can_scan()`, and on success calls `reveal()`. Visuals are local to each
## instance (materials are duplicated in _ready), so revealing one target never
## changes another.
##
## A reveal records itself in ProgressState: the signal is registered, an
## optional log is added and optional flags are set (the substation breaker
## supplies the relay shed's feeder map). The auto `signal_<code>` flag also
## restores the revealed look after a reload.

signal revealed(target: ScanTarget)

@export var title: String = "SIGNAL ECHO"
@export_multiline var detail: String = ""
@export var signal_code: String = ""
## Extra world flags set when this signal is resolved.
@export var progress_flags: PackedStringArray = []
@export var progress_log_title: String = ""
@export_multiline var progress_log_body: String = ""
## Optional explicit restore flag; defaults to the auto signal flag.
@export var restore_flag: StringName = &""

@onready var _ring: MeshInstance3D = $Ring
@onready var _beam: MeshInstance3D = $Beam
@onready var _light: OmniLight3D = $Light
@onready var _label: Label3D = $Label

const COLOR_UNSCANNED := Color(0.85, 0.55, 0.2)
const COLOR_SCANNED := Color(0.35, 0.9, 0.82)

var is_revealed: bool = false


func _ready() -> void:
	add_to_group(&"scan_targets")
	_ring.material_override = _make_material(COLOR_UNSCANNED, 1.1)
	_beam.material_override = _make_material(COLOR_UNSCANNED, 0.8)
	_light.light_color = COLOR_UNSCANNED
	_label.text = title
	_label.modulate = Color(0.65, 0.95, 0.9, 1.0)
	_label.visible = false
	_pulse_idle()
	if ProgressState.has_flag(_restore_key()):
		_apply_revealed(false)


func _make_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r, color.g, color.b, 0.55)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _pulse_idle() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_ring, "scale", Vector3.ONE * 1.25, 1.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_ring, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_SINE)


func can_scan() -> bool:
	return not is_revealed


func scan_label() -> String:
	if signal_code.is_empty():
		return title
	return "%s · %s" % [signal_code, title]


func reveal() -> void:
	if is_revealed:
		return
	_apply_revealed(true)
	_record_progress()
	revealed.emit(self)


func _apply_revealed(animate: bool) -> void:
	is_revealed = true
	_ring.material_override = _make_material(COLOR_SCANNED, 2.2)
	_beam.material_override = _make_material(COLOR_SCANNED, 1.4)
	_light.light_color = COLOR_SCANNED
	_label.visible = true
	if not animate:
		_light.light_energy = 0.35
		return
	_light.light_energy = 1.3
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_ring, "scale", Vector3.ONE * 2.0, 0.18)
	tween.tween_property(_ring, "scale", Vector3.ONE, 0.5).set_delay(0.18)
	tween.tween_property(_light, "light_energy", 0.35, 1.6)


func _record_progress() -> void:
	if signal_code.is_empty():
		return
	ProgressState.register_signal(signal_code, title, detail)
	ProgressState.set_flag(_signal_flag(), true)
	for flag: String in progress_flags:
		ProgressState.set_flag(StringName(flag), true)
	if not progress_log_title.is_empty():
		ProgressState.add_log("scan_" + signal_code.to_lower(), progress_log_title, progress_log_body)


func _signal_flag() -> StringName:
	return StringName("signal_" + signal_code.to_lower())


func _restore_key() -> StringName:
	if restore_flag != &"":
		return restore_flag
	if not signal_code.is_empty():
		return _signal_flag()
	return &""
