extends Node3D
## Visible district perimeter, replacing the four invisible bound boxes that
## used to surround the map (0.8.0-m5 "wall fix").
##
## The old `Bounds` node had East/West rotated 90 degrees, so their 300 m axis
## ran along X instead of Z: a 24 m tall, invisible slab across z = 0 that cut
## the main road in half. This node owns both the collision and the wall meshes
## from one shared definition, so they can never drift apart again.
##
## Visuals are MultiMesh: the whole perimeter is a few draw calls no matter how
## many panels it takes.

const GROUP_COLLISION := &"world_collision"

## Half the playable extent. The wall sits on x/z = +/- half_extent.
@export var half_extent: float = 145.0
## Wall panel model. Its local X axis is the panel width.
@export var panel_scene: PackedScene
## Pillar model, dropped every `pillar_spacing` metres.
@export var pillar_scene: PackedScene
@export var pillar_spacing: float = 24.0
## How far the collision slab extends above the visible wall. The player caps
## out around 2.5 m, so the extra height only exists to keep the scout drone
## inside the district. It is above anything the player can reach.
@export var collision_height: float = 24.0
@export var collision_thickness: float = 0.7


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		child.free()
	if panel_scene == null:
		push_error("PerimeterWall: panel_scene is not set; the edge is visible-free.")
		return
	var panel_width := _panel_width()
	if panel_width <= 0.01:
		return
	var panels: Array[Transform3D] = []
	var pillars: Array[Transform3D] = []
	var span := half_extent * 2.0
	var count := int(round(span / panel_width))
	# Re-centre the run on the span so the wall stays symmetrical even when the
	# panel width does not divide the edge length exactly.
	var start := -float(count) * panel_width * 0.5 + panel_width * 0.5
	for i in count:
		var offset := start + float(i) * panel_width
		# North (-Z) and south (+Z) walls: panel width already lies along X.
		panels.append(Transform3D(Basis.IDENTITY, Vector3(offset, 0.0, -half_extent)))
		panels.append(Transform3D(Basis.IDENTITY, Vector3(offset, 0.0, half_extent)))
		# East (+X) and west (-X) walls: rotate the panel width onto Z.
		var yaw := Basis(Vector3.UP, PI * 0.5)
		panels.append(Transform3D(yaw, Vector3(half_extent, 0.0, offset)))
		panels.append(Transform3D(yaw, Vector3(-half_extent, 0.0, offset)))
	if pillar_scene != null:
		var pillar_count := maxi(int(round(span / pillar_spacing)), 1)
		var pillar_start := -float(pillar_count) * pillar_spacing * 0.5
		for i in pillar_count + 1:
			var offset := pillar_start + float(i) * pillar_spacing
			for side: float in [-1.0, 1.0]:
				pillars.append(Transform3D(
					Basis.IDENTITY, Vector3(offset, 0.0, side * half_extent)
				))
				pillars.append(Transform3D(
					Basis(Vector3.UP, PI * 0.5), Vector3(side * half_extent, 0.0, offset)
				))
	_build_multimesh(panel_scene, panels, "PerimeterPanels")
	_build_multimesh(pillar_scene, pillars, "PerimeterPillars")
	_build_collision()


## Width of one panel along its local X axis, taken from the model itself.
func _panel_width() -> float:
	var source := panel_scene.instantiate()
	if source == null:
		return 0.0
	var widest := 0.0
	for node in source.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var aabb := mesh_instance.mesh.get_aabb()
		widest = maxf(widest, aabb.size.x)
	source.free()
	return widest


## One MultiMeshInstance3D per MeshInstance3D in the source scene, shared across
## every side. Draw calls stay flat as the perimeter length grows.
func _build_multimesh(scene: PackedScene, transforms: Array[Transform3D], node_name: String) -> void:
	if transforms.is_empty():
		return
	var source := scene.instantiate() as Node3D
	if source == null:
		return
	var mesh_instances := source.find_children("*", "MeshInstance3D", true, false)
	for index in mesh_instances.size():
		var mesh_instance := mesh_instances[index] as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var local := _relative_transform(mesh_instance, source)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh_instance.mesh
		multimesh.instance_count = transforms.size()
		multimesh.visible_instance_count = transforms.size()
		for i in transforms.size():
			multimesh.set_instance_transform(i, local * transforms[i])
		var batch := MultiMeshInstance3D.new()
		batch.name = "%s_%d" % [node_name, index]
		batch.multimesh = multimesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(batch)
	source.free()


func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var transform := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			transform = (current as Node3D).transform * transform
		current = current.get_parent()
	return transform


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1  # World
	body.collision_mask = 0
	body.add_to_group(GROUP_COLLISION)
	add_child(body)
	var span := half_extent * 2.0 + 4.0
	var sides := {
		"North": [Vector3(0.0, 8.0, -half_extent), Vector3(span, collision_height, collision_thickness)],
		"South": [Vector3(0.0, 8.0, half_extent), Vector3(span, collision_height, collision_thickness)],
		"East": [Vector3(half_extent, 8.0, 0.0), Vector3(collision_thickness, collision_height, span)],
		"West": [Vector3(-half_extent, 8.0, 0.0), Vector3(collision_thickness, collision_height, span)],
	}
	for side_name: String in sides:
		var spec: Array = sides[side_name]
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1] as Vector3
		shape_node.name = side_name
		shape_node.shape = box
		shape_node.position = spec[0] as Vector3
		body.add_child(shape_node)
