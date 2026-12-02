class_name GroundPlane
extends StaticBody3D
## The district floor, with an optional rectangular hole for a stairwell.
##
## It used to be one 2000 m plane and one 400 m collision box, which is fine
## while every zone sits on top of the ground. The 0.8.0-m5 cistern is entered
## through a real opening cut in the yard, so the floor has to be four strips
## around a hole: one mesh quad and one box collider per strip, sharing the same
## rectangle so the visual and the collision can never disagree.
##
## The ground shader derives its colour from world position, so the strips need
## no UVs and read seamlessly across the seams.

## Visible extent. The horizon plane; much larger than the playable area.
@export var plane_size: Vector2 = Vector2(2000, 2000)
@export var material: Material
## Collision extent, slightly larger than the walled district.
@export var collision_size: Vector2 = Vector2(400, 400)
## Collision slab depth. It is deliberately shallow: the cistern vault passes
## just under the yard, so a 1 m slab would be a low ceiling at the stair foot.
@export var thickness: float = 1.0
## Hole centre in world XZ. Ignored when `hole_size` is zero.
@export var hole_center: Vector2 = Vector2(-44.25, 5.0)
@export var hole_size: Vector2 = Vector2(4.7, 1.4)


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		child.free()
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = _build_mesh()
	if material != null:
		visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	collision_mask = 0
	collision_layer = 1  # World
	for rect: Rect2 in _strips(collision_size):
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, thickness, rect.size.y)
		shape_node.shape = box
		shape_node.position = Vector3(
			rect.position.x + rect.size.x * 0.5, -thickness * 0.5,
			rect.position.y + rect.size.y * 0.5
		)
		add_child(shape_node)


## The plane split into rectangles around the hole. With no hole this is the
## single original rectangle, so the collision count stays at one.
func _strips(extent: Vector2) -> Array[Rect2]:
	var half := extent * 0.5
	var rects: Array[Rect2] = []
	var hole := _hole_rect()
	if hole.size.x <= 0.01 or hole.size.y <= 0.01:
		rects.append(Rect2(-half.x, -half.y, extent.x, extent.y))
		return rects
	# North and south run the full width; west and east fill the remaining band.
	rects.append(Rect2(-half.x, -half.y, extent.x, hole.position.y - (-half.y)))
	rects.append(Rect2(-half.x, hole.end.y, extent.x, half.y - hole.end.y))
	rects.append(Rect2(-half.x, hole.position.y, hole.position.x - (-half.x), hole.size.y))
	rects.append(Rect2(hole.end.x, hole.position.y, half.x - hole.end.x, hole.size.y))
	return rects


func _hole_rect() -> Rect2:
	if hole_size.x <= 0.01 or hole_size.y <= 0.01:
		return Rect2()
	return Rect2(
		hole_center.x - hole_size.x * 0.5,
		hole_center.y - hole_size.y * 0.5,
		hole_size.x, hole_size.y
	)


func _build_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for rect: Rect2 in _strips(plane_size):
		var x0 := rect.position.x
		var x1 := rect.end.x
		var z0 := rect.position.y
		var z1 := rect.end.y
		# Clockwise seen from above, which is the front face for +Y in Godot.
		var corners := [
			Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0),
			Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1),
		]
		for index: int in [0, 1, 2, 0, 2, 3]:
			vertices.append(corners[index] as Vector3)
			normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
