class_name InteriorZone
extends Area3D
## Marks an interior volume so weather and ambience can react to the player
## being indoors. Emits `occupancy_changed` whenever the player crosses the
## boundary; WeatherSystem hides rain inside and WorldAudio swaps the wind bed
## for a room hum.
##
## The area only watches the player layer, so props or drones entering it do
## not count.

signal occupancy_changed(inside: bool)

var _occupants: int = 0


func _ready() -> void:
	add_to_group(&"interior_zone")
	collision_layer = 0
	collision_mask = 1 << 1  # Player
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_occupied() -> bool:
	return _occupants > 0


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	_occupants += 1
	if _occupants == 1:
		occupancy_changed.emit(true)


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	_occupants = maxi(_occupants - 1, 0)
	if _occupants == 0:
		occupancy_changed.emit(false)
