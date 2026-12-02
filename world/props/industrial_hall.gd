class_name IndustrialHall
extends Node3D
## A rectangular, powered interior hall attached to a hero building.
##
## The factory and warehouse block-outs are single imported shells with one box
## of generated collision, so they cannot be entered. Instead of carving the
## GLBs, this script builds a finished hall flush against the chosen facade: a
## modular wall/floor/roof shell with a power-gated door, a terminal and lit
## interior. The hero building keeps its own collision and stays the exterior
## landmark; the hall is the walkable space inside its footprint edge.
##
## Layout, props, batching and shadow staging follow the pump-house annex. Every
## repeated modular piece becomes a MultiMesh, floors/roofs skip the shadow pass
## and interior lamps are shadowless like the rest of the 940M budget.

enum Face { POS_Z, NEG_Z, POS_X, NEG_X }

const WALL_SCENE := preload("res://assets/architecture/MOD_WALL_STRAIGHT_01.glb")
const FLOOR_SCENE := preload("res://assets/architecture/MOD_FLOOR_4x4_01.glb")
const ROOF_SCENE := preload("res://assets/architecture/MOD_ROOF_01.glb")
const PIPE_SCENE := preload("res://assets/architecture/MOD_PIPE_01.glb")
const VENT_SCENE := preload("res://assets/architecture/MOD_VENT_DUCT_01.glb")
const ELECTRIC_BOX_SCENE := preload("res://assets/architecture/MOD_ELECTRIC_BOX_01.glb")
const DRAIN_SCENE := preload("res://assets/architecture/MOD_DRAIN_PIPE_01.glb")
const GENERATOR_SCENE := preload("res://assets/survival/SURV_GENERATOR_01.glb")
const CRATE_SCENE := preload("res://assets/survival/SURV_CRATE_01.glb")
const LOCKER_SCENE := preload("res://assets/survival/SURV_LOCKER_01.glb")
const TERMINAL_SCENE := preload("res://systems/interactions/data_terminal.tscn")
const DOOR_SCENE := preload("res://systems/interactions/hinged_door.tscn")
const LIGHT_SCENE := preload("res://systems/interactions/powered_light.tscn")

const WALL_HEIGHT := 3.0
const TILE := 4.0

@export_group("Shell")
@export var hall_width: float = 24.0
@export var hall_depth: float = 16.0
@export var hall_height: float = 6.0
@export_enum("+Z", "-Z", "+X", "-X") var door_face: int = Face.POS_Z
@export var door_offset: float = 0.0
@export var door_width: float = 1.7

@export_group("Identity")
@export var hall_group: StringName = &"industrial_hall"
@export var sign_text: String = "FACTORY FLOOR"
@export var required_flag: StringName = &"power_restored"
@export var locked_prompt: String = "SEALED — DISTRICT POWER REQUIRED"
@export var open_prompt: String = "OPEN HALL"
@export var open_message: String = "HALL UNLOCKED"
@export var closed_message: String = "HALL SEALED"

@export_group("Terminal")
@export var terminal_id: String = "hall_terminal"
@export var log_title: String = "HALL LOG"
@export_multiline var log_body: String = ""
@export var log_flag: String = "hall_log"

@export_group("Lighting")
@export var light_energy: float = 1.6
@export var light_range: float = 14.0

@export_group("Display")
## Model paths mounted flat on the walls as a display rack, spread over two rows
## of the three walls the door is not on. Everything else in a hall's interior is
## placed by the district layout, which already understands positions, rotation,
## scale and collision.
@export var rack_scenes: PackedStringArray = []
@export var rack_height: float = 1.78

var door: HingedDoor
var terminal: DataTerminal
var zone: InteriorZone

var _batch_jobs: Dictionary = {}


func _ready() -> void:
	add_to_group(&"industrial_hall")
	add_to_group(hall_group)
	_build_shell()
	_build_door()
	_build_interior()
	_build_zone()
	_flush_batches()


func _build_shell() -> void:
	var half_w := hall_width * 0.5
	var half_d := hall_depth * 0.5
	# Floors and roofs: flat slabs that can never cast a visible shadow.
	var x := -half_w + TILE * 0.5
	while x < half_w:
		var z := -half_d + TILE * 0.5
		while z < half_d:
			_queue_batch(FLOOR_SCENE, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)), false)
			_queue_batch(
				ROOF_SCENE,
				Transform3D(Basis.IDENTITY, Vector3(x, hall_height + 0.36, z)),
				true
			)
			z += TILE
		x += TILE

	for y: float in [0.0, WALL_HEIGHT]:
		for face: int in [Face.POS_Z, Face.NEG_Z, Face.POS_X, Face.NEG_X]:
			if face == door_face:
				continue
			_wall_run(_face_start(face), _face_end(face), y, face)
	# Door wall: lower course splits around the opening, upper course is solid.
	var gap_start := door_offset - door_width * 0.5
	var gap_end := door_offset + door_width * 0.5
	_wall_run(_face_start(door_face), gap_start, 0.0, door_face)
	_wall_run(gap_end, _face_end(door_face), 0.0, door_face)
	_wall_run(_face_start(door_face), _face_end(door_face), WALL_HEIGHT, door_face)
	# Lintel over the opening.
	var lintel_height := WALL_HEIGHT - 2.3
	var lintel := _place_mesh(
		Vector3(door_width + 0.2, lintel_height, 0.32), Color(0.34, 0.35, 0.33)
	)
	lintel.transform = _face_transform(door_face, door_offset, 2.3 + lintel_height * 0.5, 0.0)
	_add_blocker_at(
		_face_point(door_face, door_offset, 2.3),
		Vector3(door_width + 0.2, lintel_height, 0.32),
		_face_rotation(door_face)
	)
	var sign_label := Label3D.new()
	sign_label.text = sign_text
	sign_label.font_size = 48
	sign_label.pixel_size = 0.0042
	sign_label.modulate = Color(0.86, 0.62, 0.28, 1.0)
	sign_label.transform = _face_transform(door_face, door_offset, 3.55, 0.3)
	add_child(sign_label)

	# Facade detail so the long blank wall reads as a working building: a vent
	# stack over the door plus conduit runs and a meter box flanking it.
	_place(VENT_SCENE, _face_point(door_face, door_offset, 2.2, 0.1), _face_rotation(door_face), false)
	for side: float in [-1.0, 1.0]:
		var along := door_offset + side * (door_width * 0.5 + 1.05)
		_place(PIPE_SCENE, _face_point(door_face, along, 0.0, 0.2), _face_rotation(door_face), false)
	_place(
		ELECTRIC_BOX_SCENE,
		_face_point(door_face, door_offset + door_width * 0.5 + 2.6, 1.85, 0.24),
		_face_rotation(door_face),
		false
	)


func _build_door() -> void:
	door = DOOR_SCENE.instantiate() as HingedDoor
	door.transform = _face_transform(door_face, door_offset, 0.0, 0.12)
	door.required_flag = required_flag
	door.locked_prompt = locked_prompt
	door.open_prompt = open_prompt
	door.open_message = open_message
	door.closed_message = closed_message
	add_child(door)


func _build_interior() -> void:
	var half_w := hall_width * 0.5
	var half_d := hall_depth * 0.5
	# Terminal against the wall opposite the door.
	var terminal_face := _opposite(door_face)
	terminal = TERMINAL_SCENE.instantiate() as DataTerminal
	terminal.transform = _face_transform(terminal_face, door_offset, 0.0, -0.55)
	terminal.terminal_id = terminal_id
	terminal.log_title = log_title
	terminal.log_body = log_body
	terminal.sets_flags = PackedStringArray([log_flag])
	terminal.hold_seconds = 1.2
	terminal.prompt_text = "READ HALL LOG"
	add_child(terminal)

	# Props stay clear of the door-to-terminal walking line.
	_place(GENERATOR_SCENE, Vector3(half_w * 0.62, 0.0, half_d * 0.55), -25.0, false)
	_add_blocker_at(Vector3(half_w * 0.62, 0.0, half_d * 0.55), Vector3(1.4, 1.5, 1.0), -25.0)
	_place(LOCKER_SCENE, Vector3(-half_w + 0.55, 0.0, half_d * 0.55), 90.0, false)
	_add_blocker_at(Vector3(-half_w + 0.55, 0.0, half_d * 0.55), Vector3(0.8, 1.95, 0.9), 0.0)
	_queue_batch(CRATE_SCENE, _xform(Vector3(half_w * 0.35, 0.0, -half_d * 0.45), 18.0), true)
	_add_blocker_at(Vector3(half_w * 0.35, 0.0, -half_d * 0.45), Vector3(0.9, 0.9, 0.9), 18.0)
	_queue_batch(CRATE_SCENE, _xform(Vector3(half_w * 0.35 + 0.7, 0.0, -half_d * 0.45 + 0.7), -12.0), true)
	_add_blocker_at(Vector3(half_w * 0.35 + 0.7, 0.0, -half_d * 0.45 + 0.7), Vector3(0.9, 0.9, 0.9), -12.0)
	_place(DRAIN_SCENE, Vector3(-half_w + 0.6, 0.0, -half_d + 0.8), 0.0, false)
	for z: float in [-2.4, -0.8, 0.8, 2.4]:
		_queue_batch(PIPE_SCENE, Transform3D(Basis.IDENTITY, Vector3(half_w - 0.35, 0.0, z)), false)
	_place(VENT_SCENE, Vector3(0.0, hall_height - 2.6, -half_d * 0.3), 0.0, false)
	_place(ELECTRIC_BOX_SCENE, Vector3(-half_w + 0.35, 2.0, -half_d * 0.2), 90.0, false)

	for entry: Array in [
		[Vector3(-half_w * 0.3, hall_height - 0.06, 0.0), light_energy],
		[Vector3(half_w * 0.3, hall_height - 0.06, 0.0), light_energy * 0.8],
	]:
		var lamp := LIGHT_SCENE.instantiate() as PoweredLight
		lamp.position = entry[0] as Vector3
		lamp.omni_range = light_range
		lamp.on_energy = float(entry[1])
		add_child(lamp)
	# Door lamp outside, below the sign.
	var door_light := LIGHT_SCENE.instantiate() as PoweredLight
	door_light.transform = _face_transform(door_face, door_offset, 3.02, 0.34)
	door_light.omni_range = 8.0
	door_light.on_energy = 1.25
	add_child(door_light)
	_build_rack()


## Mounts the display rack: guns flat against the walls, two rows, spread evenly.
## Every model keeps its authored scale unless the weapon catalog knows better.
func _build_rack() -> void:
	if rack_scenes.is_empty():
		return
	var faces: Array[int] = [Face.POS_Z, Face.POS_X, Face.NEG_X]
	faces.erase(door_face)
	var slots: Array[Transform3D] = []
	for face: int in faces:
		var span := (hall_depth if _is_x_face(face) else hall_width) - 1.8
		if span <= 0.4:
			continue
		var per_row := maxi(int(span / 1.28), 1)
		for row in 2:
			for i in per_row:
				var along := -span * 0.5 + span * (float(i) + 0.5) / float(per_row)
				slots.append(_face_transform(face, along, rack_height - float(row) * 1.02, -0.16))
	if slots.is_empty():
		return
	for i in rack_scenes.size():
		var scene_path := rack_scenes[i]
		if not ResourceLoader.exists(scene_path):
			push_warning("IndustrialHall: rack scene missing: %s" % scene_path)
			continue
		var packed := load(scene_path) as PackedScene
		if packed == null:
			continue
		var node := packed.instantiate() as Node3D
		if node == null:
			continue
		node.transform = slots[i % slots.size()]
		var scale_factor := 0.55
		for id: StringName in WeaponCatalog.WEAPONS:
			var def := WeaponCatalog.definition(id)
			if String(def.get("scene", "")) == scene_path:
				scale_factor = float(def.get("scale", scale_factor))
				break
		node.scale = Vector3.ONE * scale_factor
		node.add_to_group(&"weapon_display")
		add_child(node)
		for instance in node.find_children("*", "MeshInstance3D", true, false):
			(instance as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_zone() -> void:
	zone = InteriorZone.new()
	zone.name = "InteriorZone"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(hall_width - 1.2, hall_height - 0.6, hall_depth - 1.2)
	shape_node.shape = shape
	shape_node.position = Vector3(0.0, (hall_height - 0.6) * 0.5, 0.0)
	zone.add_child(shape_node)
	add_child(zone)


# --- Geometry helpers -------------------------------------------------------

func _is_x_face(face: int) -> bool:
	return face == Face.POS_X or face == Face.NEG_X


func _face_start(face: int) -> float:
	return -(hall_depth if _is_x_face(face) else hall_width) * 0.5


func _face_end(face: int) -> float:
	return (hall_depth if _is_x_face(face) else hall_width) * 0.5


func _face_rotation(face: int) -> float:
	match face:
		Face.NEG_Z:
			return 180.0
		Face.POS_X:
			return 90.0
		Face.NEG_X:
			return -90.0
		_:
			return 0.0


## Local point on a wall face. `along` runs along the face (x for Z faces, z for
## X faces) and `outward` pushes away from the hall.
func _face_point(face: int, along: float, height: float, outward: float = 0.0) -> Vector3:
	var half_w := hall_width * 0.5
	var half_d := hall_depth * 0.5
	match face:
		Face.NEG_Z:
			return Vector3(along, height, -half_d - outward)
		Face.POS_X:
			return Vector3(half_w + outward, height, along)
		Face.NEG_X:
			return Vector3(-half_w - outward, height, along)
		_:
			return Vector3(along, height, half_d + outward)


func _face_transform(face: int, along: float, height: float, outward: float) -> Transform3D:
	return Transform3D(
		Basis(Vector3.UP, deg_to_rad(_face_rotation(face))),
		_face_point(face, along, height, outward)
	)


func _opposite(face: int) -> int:
	match face:
		Face.NEG_Z:
			return Face.POS_Z
		Face.POS_X:
			return Face.NEG_X
		Face.NEG_X:
			return Face.POS_X
		_:
			return Face.NEG_Z


func _wall_run(from_along: float, to_along: float, y: float, face: int) -> void:
	var length := to_along - from_along
	if length <= 0.01:
		return
	var tiles := maxi(int(ceil(length / TILE - 0.001)), 1)
	var tile_length := length / tiles
	var rotation := _face_rotation(face)
	for i in tiles:
		var along := from_along + tile_length * (float(i) + 0.5)
		var xform := Transform3D(
			Basis(Vector3.UP, deg_to_rad(rotation)),
			_face_point(face, along, y)
		)
		if not is_equal_approx(tile_length, TILE):
			xform.basis = xform.basis * Basis.from_scale(Vector3(tile_length / TILE, 1.0, 1.0))
		_queue_batch(WALL_SCENE, xform, true)
		_add_blocker_at(
			_face_point(face, along, y),
			Vector3(tile_length, WALL_HEIGHT, 0.26),
			rotation
		)


func _xform(position: Vector3, rotation_deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(rotation_deg)), position)


func _queue_batch(packed: PackedScene, xform: Transform3D, cast_shadow: bool) -> void:
	var key := packed.resource_path
	if not _batch_jobs.has(key):
		_batch_jobs[key] = {"scene": packed, "transforms": [], "shadows": cast_shadow}
	var job: Dictionary = _batch_jobs[key]
	if not cast_shadow:
		job["shadows"] = false
	(job["transforms"] as Array).append(xform)


func _flush_batches() -> void:
	for key: String in _batch_jobs:
		var job: Dictionary = _batch_jobs[key]
		var transforms: Array = job["transforms"]
		var source := (job["scene"] as PackedScene).instantiate() as Node3D
		var layer := 0
		for node: Node in source.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			var local := _relative_transform(mesh_instance, source)
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = mesh_instance.mesh
			multimesh.instance_count = transforms.size()
			multimesh.visible_instance_count = transforms.size()
			for i in transforms.size():
				multimesh.set_instance_transform(i, local * (transforms[i] as Transform3D))
			var batch := MultiMeshInstance3D.new()
			batch.name = "Batch_%s_%d" % [key.get_file().get_basename(), layer]
			batch.multimesh = multimesh
			batch.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(job["shadows"])
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			if mesh_instance.material_override != null:
				batch.material_override = mesh_instance.material_override
			add_child(batch)
			layer += 1
		source.free()
	_batch_jobs.clear()


func _relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf


func _place(
	packed: PackedScene, position: Vector3, rotation_deg: float, cast_shadow: bool = true
) -> Node3D:
	var node := packed.instantiate() as Node3D
	node.position = position
	node.rotation.y = deg_to_rad(rotation_deg)
	add_child(node)
	if not cast_shadow:
		_set_cast_shadow(node)
	return node


func _place_mesh(size: Vector3, color: Color, cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(instance)
	return instance


func _set_cast_shadow(node: Node) -> void:
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_blocker_at(base: Vector3, size: Vector3, rotation_deg: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.rotation.y = deg_to_rad(rotation_deg)
	body.position = base + Vector3.UP * size.y * 0.5
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)
