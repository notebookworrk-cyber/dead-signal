class_name MeleeWeapon
extends Weapon
## Close-quarters swing.
##
## A single sphere overlap in front of the player rather than a physics body,
## because a swing has to hit everything in the arc at once and the infected
## are mostly capsules that would slide under a thin sweep. The swing lands on
## the same `HealthComponent` contract the pistol uses.

signal hit_confirmed(amount: float)

@export_group("Swing")
## Damage applied to every body inside the arc.
@export var damage: float = 34.0
## Distance in front of the eye the sphere is placed.
@export var reach: float = 1.7
@export var radius: float = 0.95
## Physics layers a swing can hit. World | Player | Infected.
@export var hit_mask: int = 1 | (1 << 1) | (1 << 7)
## Extra damage for hitting the same body after this many seconds is skipped:
## one swing should hit a body once even when several of its shapes overlap.
@export var max_targets: int = 4

@export_group("Feedback")
@export var noise_radius: float = 9.0

## Set by `PlayerCombat`: bodies the overlap must ignore (the swinger).
var exclude: Array[RID] = []


func _fire(origin: Vector3, direction: Vector3) -> void:
	var center := origin + direction.normalized() * reach
	var shape := SphereShape3D.new()
	shape.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, center)
	params.collision_mask = hit_mask
	params.collide_with_areas = true
	params.exclude = exclude
	var space := get_world_3d().direct_space_state
	var results := space.intersect_shape(params, max_targets * 3)
	var hit_bodies: Array[Node] = []
	for result: Dictionary in results:
		var collider: Object = result.get("collider")
		if not collider is Node:
			continue
		var body := collider as Node
		if hit_bodies.size() >= max_targets:
			break
		if hit_bodies.has(body):
			continue
		hit_bodies.append(body)
		var health := body.get_node_or_null("Health") as HealthComponent
		if health == null:
			health = body.find_child("Health", true, false) as HealthComponent
		if health != null:
			var applied := health.take_damage(damage, center)
			if applied > 0.0:
				hit_confirmed.emit(applied)
	if is_inside_tree():
		GameManager.noise_made.emit(origin, noise_radius)
