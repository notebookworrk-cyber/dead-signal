class_name PistolWeapon
extends Weapon
## Hitscan sidearm.
##
## One ray per trigger pull from the camera-aimed muzzle toward the crosshair.
## Damage lands on any body carrying a `HealthComponent`, the shot announces
## itself to the infected through `GameManager.noise_made`, and a short-lived
## tracer plus impact spark give the player something to read.
##
## The pistol model itself is owned by `PlayerCombat` (it is bone-attached), so
## this node only supplies the ballistics and the bookkeeping from `Weapon`.

@export_group("Ballistics")
## Damage per round before any falloff.
@export var damage: float = 24.0
## Emitted whenever a round actually removed health, so the HUD can flash a hit marker.
signal hit_confirmed(amount: float)

@export var max_range: float = 70.0
## Cone half-angle in degrees. 0 is a perfect laser.
@export var spread_degrees: float = 0.65
## Rays per trigger pull. 1 is a rifle/pistol; a shotgun fires a cluster.
@export var pellets: int = 1
## Physics layers a shot can hit. World | Player | Infected.
@export var hit_mask: int = 1 | (1 << 1) | (1 << 7)

@export_group("Feedback")
## How far the shot is heard. The infected use this to converge on the player.
@export var noise_radius: float = 26.0
@export var tracer_enabled: bool = true
@export var tracer_lifetime: float = 0.055
@export var impact_enabled: bool = true
@export var muzzle_flash_seconds: float = 0.045

## Set by `PlayerCombat`: bodies the ray must ignore (the shooter).
var exclude: Array[RID] = []

var _tracer_mesh: BoxMesh
var _tracer_material: StandardMaterial3D
var _impact_mesh: SphereMesh
var _impact_material: StandardMaterial3D


func _ready() -> void:
	super()
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.018, 0.018, 1.0)
	_tracer_material = _emissive_material(Color(1.0, 0.86, 0.55), 2.4)
	_impact_mesh = SphereMesh.new()
	_impact_mesh.radius = 0.055
	_impact_mesh.height = 0.11
	_impact_material = _emissive_material(Color(1.0, 0.72, 0.32), 3.0)


func _fire(origin: Vector3, direction: Vector3) -> void:
	for _pellet in maxi(pellets, 1):
		_fire_ray(origin, direction)
	if is_inside_tree():
		GameManager.noise_made.emit(origin, noise_radius)


func _fire_ray(origin: Vector3, direction: Vector3) -> void:
	var dir := _apply_spread(direction.normalized())
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range, hit_mask, exclude)
	query.collide_with_areas = true
	var hit := space.intersect_ray(query)
	var end := origin + dir * max_range
	if not hit.is_empty():
		end = hit["position"]
		var collider: Object = hit["collider"]
		if collider is Node:
			var applied := _damage_body(collider as Node, end)
			if applied > 0.0:
				hit_confirmed.emit(applied)
		if impact_enabled:
			_spawn_impact(end, hit.get("normal", -dir))
	if tracer_enabled:
		_spawn_tracer(origin, end)


func _apply_spread(direction: Vector3) -> Vector3:
	if spread_degrees <= 0.001:
		return direction
	var angle := deg_to_rad(spread_degrees)
	var basis := Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT)
	var yaw := randf_range(-angle, angle)
	var pitch := randf_range(-angle, angle)
	return (basis * Vector3(sin(yaw), sin(pitch), -cos(yaw) * cos(pitch))).normalized()


func _damage_body(body: Node, point: Vector3) -> float:
	var health := body.get_node_or_null("Health") as HealthComponent
	if health == null:
		health = body.find_child("Health", true, false) as HealthComponent
	if health != null:
		return health.take_damage(damage, point)
	return 0.0


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var tracer := MeshInstance3D.new()
	tracer.mesh = _tracer_mesh
	tracer.material_override = _tracer_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := _effect_root()
	tracer.top_level = true
	root.add_child(tracer)
	var span := to - from
	var length := span.length()
	if length < 0.05:
		tracer.queue_free()
		return
	tracer.global_position = from + span * 0.5
	tracer.global_basis = Basis.looking_at(span.normalized(), Vector3.UP).scaled(
		Vector3(1.0, 1.0, length)
	)
	get_tree().create_timer(tracer_lifetime).timeout.connect(tracer.queue_free)


func _spawn_impact(point: Vector3, normal: Vector3) -> void:
	var spark := MeshInstance3D.new()
	spark.mesh = _impact_mesh
	spark.material_override = _impact_material
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := _effect_root()
	spark.top_level = true
	root.add_child(spark)
	spark.global_position = point + normal * 0.03
	get_tree().create_timer(maxf(tracer_lifetime, 0.09)).timeout.connect(spark.queue_free)


func _effect_root() -> Node3D:
	var root := get_tree().current_scene
	if root is Node3D:
		return root as Node3D
	return self


func _emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
