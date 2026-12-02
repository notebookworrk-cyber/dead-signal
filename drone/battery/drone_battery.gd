class_name DroneBattery
extends Node
## Battery model for the scout drone.
##
## Charge is stored as a float 0..max_charge. The node only owns numbers and
## signals; DroneSystem decides when to drain, spend or recharge so the rules stay
## in one place.

signal charge_changed(ratio: float)
signal low_charge
signal depleted

@export var max_charge: float = 100.0
@export var low_threshold_ratio: float = 0.25

var charge: float = 100.0

var _low_emitted: bool = false


func _ready() -> void:
	charge = max_charge


func ratio() -> float:
	return clampf(charge / maxf(max_charge, 0.001), 0.0, 1.0)


func is_empty() -> bool:
	return charge <= 0.01


func drain(amount: float) -> void:
	if amount <= 0.0:
		return
	set_charge(charge - amount)


func spend(amount: float) -> bool:
	if charge < amount:
		return false
	set_charge(charge - amount)
	return true


func recharge(amount: float) -> void:
	if amount <= 0.0:
		return
	set_charge(charge + amount)


func set_charge(value: float) -> void:
	var clamped := clampf(value, 0.0, max_charge)
	if is_equal_approx(clamped, charge):
		return
	charge = clamped
	charge_changed.emit(ratio())
	if ratio() <= low_threshold_ratio and not _low_emitted and ratio() > 0.0:
		_low_emitted = true
		low_charge.emit()
	if is_empty():
		depleted.emit()
	elif ratio() > low_threshold_ratio + 0.05:
		_low_emitted = false
