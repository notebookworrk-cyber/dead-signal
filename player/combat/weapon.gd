class_name Weapon
extends Node3D
## Shared ammunition, cadence and reload bookkeeping for every weapon.
##
## Subclasses implement `_fire()` with their own hit resolution (hitscan for
## firearms, a shape sweep for melee). The HUD listens to `ammo_changed` and
## `reload_started`, so new weapons need no UI work.

signal fired
signal ammo_changed(magazine: int, reserve: int)
signal reload_started(duration: float)
signal reload_finished
signal dry_fired

@export_group("Identity")
## Shown in the HUD and the weapon wheel.
@export var display_name: String = "Weapon"
## When true, holding the trigger keeps firing at the cooldown rate.
@export var automatic: bool = false

@export_group("Ammunition")
## Rounds per magazine. Melee weapons set this to 0 and `uses_ammo` to false.
@export var magazine_size: int = 12
@export var reserve_ammo: int = 48
@export var reload_seconds: float = 1.5
@export var uses_ammo: bool = true

@export_group("Timing")
## Seconds between two shots.
@export var cooldown: float = 0.25

var magazine: int = 0
var reserve: int = 0

var _cooldown_left: float = 0.0
var _reload_left: float = 0.0


func _ready() -> void:
	magazine = magazine_size if uses_ammo else 0
	reserve = reserve_ammo
	ammo_changed.emit(magazine, reserve)


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()


func is_reloading() -> bool:
	return _reload_left > 0.0


func can_fire() -> bool:
	if is_reloading() or _cooldown_left > 0.0:
		return false
	return magazine > 0 if uses_ammo else true


## Fires if the weapon is ready. Returns true when a shot/swing was spent.
func trigger(origin: Vector3, direction: Vector3) -> bool:
	if is_reloading() or _cooldown_left > 0.0:
		return false
	if uses_ammo and magazine <= 0:
		dry_fired.emit()
		start_reload()
		return false
	if uses_ammo:
		magazine -= 1
		ammo_changed.emit(magazine, reserve)
	_cooldown_left = cooldown
	fired.emit()
	_fire(origin, direction)
	return true


func start_reload() -> void:
	if not uses_ammo or is_reloading() or magazine >= magazine_size or reserve <= 0:
		return
	_reload_left = reload_seconds
	reload_started.emit(reload_seconds)


func cancel_reload() -> void:
	_reload_left = 0.0


func add_ammo(rounds: int) -> void:
	if rounds <= 0:
		return
	reserve += rounds
	ammo_changed.emit(magazine, reserve)


func _finish_reload() -> void:
	var needed := magazine_size - magazine
	var moved := mini(needed, reserve)
	magazine += moved
	reserve -= moved
	ammo_changed.emit(magazine, reserve)
	reload_finished.emit()


## Subclass hook: resolve the shot or swing that was just paid for.
func _fire(_origin: Vector3, _direction: Vector3) -> void:
	pass
