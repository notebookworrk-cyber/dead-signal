class_name HealthComponent
extends Node
## Hit points for the player and the infected.
##
## Kept as a child node instead of a base class so any body (player, infected,
## and later factions or props) can opt in without changing its own hierarchy.
## Attacks call `take_damage()` directly; nothing polls health.

signal changed(current: float, maximum: float)
signal damaged(amount: float, source_position: Vector3)
signal died(source_position: Vector3)

@export var max_health: float = 100.0
## Set while a scripted sequence or a spawn fade should not be interrupted.
@export var invulnerable: bool = false

var current_health: float = 0.0
var dead: bool = false


func _ready() -> void:
	reset()


func reset() -> void:
	dead = false
	current_health = max_health
	changed.emit(current_health, max_health)


## Returns the amount actually removed (0 when dead, invulnerable or a no-op).
func take_damage(amount: float, source_position: Vector3 = Vector3.ZERO) -> float:
	if dead or invulnerable or amount <= 0.0:
		return 0.0
	var applied := minf(amount, current_health)
	current_health -= applied
	damaged.emit(applied, source_position)
	changed.emit(current_health, max_health)
	if current_health <= 0.0:
		dead = true
		died.emit(source_position)
	return applied


func heal(amount: float) -> float:
	if dead or amount <= 0.0:
		return 0.0
	var before := current_health
	current_health = minf(current_health + amount, max_health)
	var restored := current_health - before
	if restored > 0.0:
		changed.emit(current_health, max_health)
	return restored


func ratio() -> float:
	return 0.0 if max_health <= 0.0 else clampf(current_health / max_health, 0.0, 1.0)
