class_name RelayShed
extends Node3D
## The relay shed puzzle room, assembled at runtime from modular wall pieces.
##
## Procedural rather than hand-placed so the door gap and interior wall anchors
## stay exact: the shell is 8x8 m with a 1.2 m doorway on the +Z face, the
## breaker cabinet on the north wall, the maintenance terminal on the west wall
## and two powered lamps that only light after the feed is restored.

const WALL_SCENE := preload("res://assets/architecture/MOD_WALL_STRAIGHT_01.glb")
const FLOOR_SCENE := preload("res://assets/architecture/MOD_FLOOR_4x4_01.glb")
const ROOF_SCENE := preload("res://assets/architecture/MOD_ROOF_01.glb")
const LOCKER_SCENE := preload("res://assets/survival/SURV_LOCKER_01.glb")
const CRATE_SCENE := preload("res://assets/survival/SURV_CRATE_01.glb")
const GENERATOR_SCENE := preload("res://assets/survival/SURV_GENERATOR_01.glb")
const DOOR_SCENE := preload("res://systems/interactions/hinged_door.tscn")
const TERMINAL_SCENE := preload("res://systems/interactions/data_terminal.tscn")
const CABINET_SCENE := preload("res://systems/interactions/breaker_cabinet.tscn")
const LIGHT_SCENE := preload("res://systems/interactions/powered_light.tscn")

const HALF := 4.0
const WALL_HEIGHT := 3.0
const DOOR_GAP := 1.2

var door: HingedDoor
var terminal: DataTerminal
var cabinet: BreakerPanel


func _ready() -> void:
	add_to_group(&"relay_shed")
	_build_shell()
	_build_door()
	_build_interior()


func _build_shell() -> void:
	# Floors and roof: four 4x4 modular tiles each.
	for x: float in [-2.0, 2.0]:
		for z: float in [-2.0, 2.0]:
			_place(FLOOR_SCENE, Vector3(x, 0.0, z), 0.0)
			_place(ROOF_SCENE, Vector3(x, 3.36, z), 0.0)
	# Back wall (north).
	_wall(Vector3(-2.0, 0.0, -HALF), 0.0, 4.0)
	_wall(Vector3(2.0, 0.0, -HALF), 0.0, 4.0)
	# Side walls.
	_wall(Vector3(-HALF, 0.0, -2.0), 90.0, 4.0)
	_wall(Vector3(-HALF, 0.0, 2.0), 90.0, 4.0)
	_wall(Vector3(HALF, 0.0, -2.0), 90.0, 4.0)
	_wall(Vector3(HALF, 0.0, 2.0), 90.0, 4.0)
	# Front wall (south) split around the doorway.
	var side_length := HALF - DOOR_GAP * 0.5
	var side_center := DOOR_GAP * 0.5 + side_length * 0.5
	_wall(Vector3(-side_center, 0.0, HALF), 0.0, side_length)
	_wall(Vector3(side_center, 0.0, HALF), 0.0, side_length)
	# Lintel above the door so the gap reads as a doorway, not a missing wall.
	var lintel := _place_mesh(Vector3(DOOR_GAP + 0.1, WALL_HEIGHT - 2.2, 0.3), Color(0.4, 0.41, 0.39))
	lintel.position = Vector3(0.0, 2.2 + (WALL_HEIGHT - 2.2) * 0.5, HALF)
	_add_blocker(Vector3(0.0, 2.2, HALF), Vector3(DOOR_GAP + 0.1, WALL_HEIGHT - 2.2, 0.3), 0.0)
	# Exterior sign above the lintel.
	var sign_label := Label3D.new()
	sign_label.text = "RELAY SHED  07"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.0038
	sign_label.modulate = Color(0.72, 0.78, 0.7, 1.0)
	sign_label.position = Vector3(0.0, 2.62, HALF + 0.17)
	add_child(sign_label)


func _build_door() -> void:
	door = DOOR_SCENE.instantiate() as HingedDoor
	door.position = Vector3(0.0, 0.0, HALF)
	door.required_flag = &"shed_code_known"
	door.locked_prompt = "SEALED — ACCESS CODE REQUIRED"
	door.open_message = "RELAY SHED UNLOCKED"
	add_child(door)


func _build_interior() -> void:
	cabinet = CABINET_SCENE.instantiate() as BreakerPanel
	cabinet.position = Vector3(0.0, 0.0, -HALF + 0.12)
	cabinet.restore_position = Vector3(12.0, 0.2, -60.0)
	add_child(cabinet)

	terminal = TERMINAL_SCENE.instantiate() as DataTerminal
	terminal.position = Vector3(-HALF + 0.3, 0.0, -1.4)
	terminal.rotation.y = deg_to_rad(90.0)
	terminal.required_flag = &"shed_code_known"
	terminal.terminal_id = "relay_shed_terminal"
	terminal.log_title = "MAINTENANCE LOG 07"
	terminal.log_body = (
		"The district feed trips on a closed loop. The feeder map is stamped on the "
		+ "substation breaker in the transformer pen, but the pen was sealed after the "
		+ "evacuation.\n\nSend the drone in and scan the breaker. The cabinet shutter "
		+ "will not release until the maintenance log and the feeder map are both on record."
	)
	terminal.sets_flags = PackedStringArray(["shed_terminal_read"])
	terminal.hold_seconds = 1.0
	terminal.prompt_text = "READ MAINTENANCE LOG"
	terminal.blocked_prompt = "SEALED — ACCESS CODE REQUIRED"
	add_child(terminal)

	_place(LOCKER_SCENE, Vector3(3.15, 0.0, -3.45), 0.0)
	_place(CRATE_SCENE, Vector3(-2.9, 0.0, 2.7), 25.0)
	_place(GENERATOR_SCENE, Vector3(2.75, 0.0, 2.7), -30.0)

	var ceiling_light := LIGHT_SCENE.instantiate() as PoweredLight
	ceiling_light.position = Vector3(0.0, 2.55, -0.4)
	ceiling_light.omni_range = 8.5
	ceiling_light.on_energy = 1.7
	add_child(ceiling_light)

	var door_light := LIGHT_SCENE.instantiate() as PoweredLight
	door_light.position = Vector3(0.0, 3.05, HALF + 0.55)
	door_light.omni_range = 7.0
	door_light.on_energy = 1.2
	add_child(door_light)

	# Keep the player out of the decorative props.
	_add_blocker(Vector3(3.15, 0.0, -3.45), Vector3(0.95, 1.95, 0.6), 0.0)
	_add_blocker(Vector3(-2.9, 0.0, 2.7), Vector3(0.9, 0.9, 0.9), 25.0)
	_add_blocker(Vector3(2.75, 0.0, 2.7), Vector3(1.3, 1.0, 0.9), -30.0)


func _wall(position: Vector3, rotation_deg: float, length: float) -> void:
	var wall := _place(WALL_SCENE, position, rotation_deg)
	if not is_equal_approx(length, 4.0):
		wall.scale.x = length / 4.0
	_add_blocker(position, Vector3(length, WALL_HEIGHT, 0.26), rotation_deg)


func _place(packed: PackedScene, position: Vector3, rotation_deg: float) -> Node3D:
	var node := packed.instantiate() as Node3D
	node.position = position
	node.rotation.y = deg_to_rad(rotation_deg)
	add_child(node)
	return node


func _place_mesh(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	add_child(instance)
	return instance


func _add_blocker(base: Vector3, size: Vector3, rotation_deg: float) -> void:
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
