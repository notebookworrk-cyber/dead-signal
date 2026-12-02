class_name Cistern
extends Node3D
## The old stone cistern under the pump house: a 10 x 10 m vaulted chamber
## entered by a stair trench cut into the yard, plus a short landing at the top.
##
## Why it is built in code: the chamber is a 2 m module grid (walls, floor
## tiles and vault sections), and the stair has to land exactly on the chamber
## floor. Placing 90 modules by hand in JSON would drift; a loop cannot.
##
## Collision is authored here as six slabs and a ramp rather than as a box per
## module. The player capsule has no step-up logic in this project (the pump
## house catwalk uses a ramp for the same reason), so a stair mesh made of
## 0.37 m risers would stop the player dead. The ramp collider follows the
## stair's slope, which keeps the descent walkable; the last 0.5 m of the stair
## pokes into the chamber under the arch.
##
## Dungeon kit: Avramania's Dungeon Ruins, CC0. Every piece from that pack is
## placed somewhere here, including the ones that are pure dressing (the
## collapsed stair, the cell door, the barred niche and the vault end trims).

const WALL := preload("res://assets/library/dungeon/mdvl_dungeon_wall_01.glb")
const WALL_TORCH := preload("res://assets/library/dungeon/mdvl_dungeon_wall_torch_01.glb")
const FLOOR := preload("res://assets/library/dungeon/mdvl_dungeon_floor_01.glb")
const VAULT := preload("res://assets/library/dungeon/mdvl_dungeon_vault_01.glb")
const VAULT_END := preload("res://assets/library/dungeon/mdvl_dungeon_vault_end_01.glb")
const JUNCTION := preload("res://assets/library/dungeon/mdvl_dungeon_junction_01.glb")
const ARCH := preload("res://assets/library/dungeon/mdvl_dungeon_arch_01.glb")
const PILLAR := preload("res://assets/library/dungeon/mdvl_dungeon_pillar_01.glb")
const CORNER := preload("res://assets/library/dungeon/mdvl_dungeon_corner_01.glb")
const BARS := preload("res://assets/library/dungeon/mdvl_dungeon_bars_01.glb")
const CELL_DOOR := preload("res://assets/library/dungeon/mdvl_dungeon_door_cell_01.glb")
const STAIR := preload("res://assets/library/dungeon/mdvl_dungeon_stair_01.glb")
const CHEST := preload("res://assets/library/dungeon/mdvl_dungeon_chest_01.glb")
const RUBBLE := preload("res://assets/library/dungeon/mdvl_dungeon_rubble_01.glb")
const SKULL := preload("res://assets/library/dungeon/mdvl_dungeon_skull_01.glb")
const WEB := preload("res://assets/library/dungeon/mdvl_dungeon_web_01.glb")
const FLAME := preload("res://assets/library/dungeon/mdvl_dungeon_flame_01.glb")

const CONCRETE_WALL := preload("res://assets/architecture/MOD_WALL_STRAIGHT_01.glb")
const CONCRETE_FLOOR := preload("res://assets/architecture/MOD_FLOOR_4x4_01.glb")
const STAIR_GEOMETRY := preload("res://assets/architecture/MOD_STAIR_01.glb")

const TERMINAL_SCENE := preload("res://systems/interactions/data_terminal.tscn")
const MEDKIT_SCENE := preload("res://world/props/medkit_pickup.tscn")

const GROUP_COLLISION := &"world_collision"

# Chamber bounds in local space: x -10..0, z -10..0.
const SIZE := 10.0
const FLOOR_Y := -3.0
## Walls are 2.4 m modules; their top sits where the vault springs.
const WALL_TOP := FLOOR_Y + 2.4
const VAULT_Y := WALL_TOP - 0.02
## Stair trench to the north of the chamber, z -14..-10.
const TRENCH := Rect2(-8.2, -14.0, 2.7, 4.0)
const STAIR_TOP := Vector3(-7.0, FLOOR_Y, -9.52)

const TERMINAL_ID := "cistern_terminal"
const LOG_FLAG := &"cistern_log"

var _batch: Dictionary = {}
var _shapes: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(&"cistern")
	_build_chamber()
	_build_trench()
	_build_dressing()
	_build_lights()
	_build_zone()
	_build_terminal()
	_build_medkit()
	_build_blockers()
	_build_collision()
	_flush_batches()


# --- Chamber ----------------------------------------------------------------

func _build_chamber() -> void:
	for i in 5:
		for j in 5:
			var x := -SIZE + float(i) * 2.0
			var z := -float(j) * 2.0
			_queue(FLOOR, _xform(Vector3(x, FLOOR_Y, z), 0.0))
			_queue(VAULT, _xform(Vector3(x, VAULT_Y, z), 0.0))
	# South wall (z = 0) and the north wall (z = -10) with the arch opening at
	# x -8..-6, where the trench stair arrives.
	for i in 5:
		var x := -SIZE + float(i) * 2.0
		_queue(WALL, _xform(Vector3(x, FLOOR_Y, 0.0), 0.0))
		if x < -8.0 or x > -6.0:
			_queue(WALL, _xform(Vector3(x, FLOOR_Y, -SIZE), 0.0))
		else:
			_queue(ARCH, _xform(Vector3(x + 1.0, FLOOR_Y, -SIZE), 0.0))
	# Side walls run along Z, so they are the same module yawed 90 degrees.
	for j in 5:
		var z := -float(j) * 2.0
		_queue(WALL, _xform(Vector3(-SIZE, FLOOR_Y, z), 90.0))
		# The east wall holds the barred niche; the module around it is a torch
		# sconce instead, which is the only lit wall in the room.
		if z <= -4.0 and z > -6.0:
			_queue(BARS, _xform(Vector3(-0.28, FLOOR_Y, -5.0), 90.0))
			_queue(WALL, _xform(Vector3(0.0, FLOOR_Y, z), 90.0))
		elif z <= -2.0 and z > -4.0:
			_queue(WALL_TORCH, _xform(Vector3(0.0, FLOOR_Y, z), 90.0))
		else:
			_queue(WALL, _xform(Vector3(0.0, FLOOR_Y, z), 90.0))
	# Corner trims hide the L-joints.
	for at: Vector2 in [Vector2(-0.25, -0.25), Vector2(-9.75, -0.25),
			Vector2(-0.25, -9.75), Vector2(-9.75, -9.75)]:
		_queue(CORNER, _xform(Vector3(at.x, FLOOR_Y, at.y), 0.0))
	# Four pillars carry the vault; a ceiling boss sits on each.
	for at: Vector2 in [Vector2(-2.5, -2.5), Vector2(-7.5, -2.5),
			Vector2(-2.5, -7.5), Vector2(-7.5, -7.5)]:
		_queue(PILLAR, _xform(Vector3(at.x, FLOOR_Y, at.y), 0.0))
		_queue(JUNCTION, _xform(Vector3(at.x - 1.0, VAULT_Y, at.y + 1.0), 0.0))
	# Vault end trims close the barrel at the north and south walls.
	for i in 5:
		var x := -SIZE + float(i) * 2.0
		_queue(VAULT_END, _xform(Vector3(x, VAULT_Y, -SIZE + 0.05), 0.0))
		_queue(VAULT_END, _xform(Vector3(x, VAULT_Y, -0.05), 180.0))
	# A torch bracket on the west wall too, opposite the barred niche.
	_queue(WALL_TORCH, _xform(Vector3(-SIZE, FLOOR_Y, -4.0), 90.0))


func _build_trench() -> void:
	var centre_x := TRENCH.position.x + TRENCH.size.x * 0.5
	# Concrete walls line the cut; the stone chamber starts at the arch.
	_queue(CONCRETE_WALL, _xform(Vector3(TRENCH.position.x, FLOOR_Y, -11.99), 90.0))
	_queue(CONCRETE_WALL, _xform(Vector3(TRENCH.end.x, FLOOR_Y, -11.99), -90.0))
	_queue(CONCRETE_FLOOR, Transform3D(
		Basis.from_scale(Vector3(0.675, 1.0, 1.0)), Vector3(centre_x, FLOOR_Y, -12.0)
	))
	# The stair mesh descends south into the chamber; its top runs into the lip
	# of the cut. Collision for it is the ramp below, not the mesh.
	_queue(STAIR_GEOMETRY, _xform(STAIR_TOP, 90.0))


# --- Dressing ---------------------------------------------------------------

func _build_dressing() -> void:
	_queue(CHEST, _xform(Vector3(-8.4, FLOOR_Y, -8.6), 24.0))
	_queue(SKULL, _xform(Vector3(-7.9, FLOOR_Y, -7.9), 40.0))
	_queue(SKULL, _xform(Vector3(-3.2, FLOOR_Y, -8.8), 120.0))
	_queue(SKULL, _xform(Vector3(-1.4, FLOOR_Y, -2.6), 200.0))
	_queue(SKULL, _xform(Vector3(-7.1, FLOOR_Y, -4.2), 300.0))
	_queue(RUBBLE, _xform(Vector3(-8.9, FLOOR_Y, -2.2), 15.0))
	_queue(RUBBLE, _xform(Vector3(-1.6, FLOOR_Y, -8.9), 95.0))
	_queue(RUBBLE, _xform(Vector3(-4.9, FLOOR_Y, -5.3), 210.0))
	_queue(RUBBLE, _xform(Vector3(-3.9, FLOOR_Y, -9.4), 275.0))
	# Webs hang in the two corners without a torch.
	_queue(WEB, _xform(Vector3(-9.6, WALL_TOP - 0.5, -0.4), 0.0))
	_queue(WEB, _xform(Vector3(-0.4, WALL_TOP - 0.5, -9.6), 90.0))
	_queue(WEB, _xform(Vector3(-9.6, WALL_TOP - 0.5, -9.6), 45.0))
	# The old stair that used to come down through the ceiling, now fallen.
	_queue(STAIR, Transform3D(
		Basis.from_euler(Vector3(0.0, deg_to_rad(58.0), deg_to_rad(-12.0))),
		Vector3(-8.6, FLOOR_Y, -1.5)
	))
	_queue(CELL_DOOR, Transform3D(
		Basis.from_euler(Vector3(deg_to_rad(-9.0), deg_to_rad(14.0), 0.0)),
		Vector3(-2.2, FLOOR_Y, -0.4)
	))
	_queue(FLAME, _xform(Vector3(-8.4, FLOOR_Y + 0.72, -8.6), 0.0))


func _build_lights() -> void:
	# Torch brackets on the west wall and the east wall, plus one at the stair
	# foot so the descent is legible. Shadowless, matching the rest of the kit.
	for spot: Array in [
		[Vector3(-9.4, -1.3, -4.0), 1.5],
		[Vector3(-0.6, -1.3, -3.0), 1.35],
		[Vector3(-6.8, -1.9, -9.2), 1.0],
	]:
		var light := OmniLight3D.new()
		light.position = spot[0] as Vector3
		light.light_color = Color(1.0, 0.62, 0.32)
		light.light_energy = float(spot[1])
		light.omni_range = 8.0
		light.shadow_enabled = false
		add_child(light)


func _build_zone() -> void:
	var zone := InteriorZone.new()
	zone.name = "CisternZone"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE + 3.0, 3.0, SIZE + 7.0)
	shape_node.shape = shape
	shape_node.position = Vector3(-SIZE * 0.5, FLOOR_Y + 1.5, -5.0)
	zone.add_child(shape_node)
	add_child(zone)


func _build_terminal() -> void:
	var terminal := TERMINAL_SCENE.instantiate() as DataTerminal
	if terminal == null:
		return
	terminal.transform = _xform(Vector3(-4.6, FLOOR_Y, -0.62), 0.0)
	terminal.terminal_id = TERMINAL_ID
	terminal.log_title = "CISTERN LOG"
	terminal.log_body = "The cistern predates the annex by a century. Stone vault, spring feed, one iron hatch where the stair comes down.\n\nWhen the pumps were electrified they walled the old hatch and cut this trench instead. The water table has been climbing since the district lost power: the lower sump is gone. Whatever was stored down here, the district thought it was safer under three metres of rock than in the armoury.\n\nThe last entry is not in the maintenance hand. It reads: DO NOT PUMP THE CISTERN. WE ARE NOT THE ONLY THING DOWN HERE."
	terminal.sets_flags = PackedStringArray([LOG_FLAG])
	terminal.hold_seconds = 1.2
	terminal.prompt_text = "READ CISTERN LOG"
	add_child(terminal)


func _build_medkit() -> void:
	var medkit := MEDKIT_SCENE.instantiate() as Node3D
	if medkit == null:
		return
	medkit.transform = _xform(Vector3(-2.0, FLOOR_Y, -7.4), 0.0)
	add_child(medkit)


# --- Collision --------------------------------------------------------------

## Six slabs around the room, the trench sides, and one ramp for the descent.
## The slabs are 0.5 m thick and sit on the visible faces, so a player pressed
## against a wall is pressed against stone, not against an offset box.
func _build_blockers() -> void:
	var floor_top := FLOOR_Y + 0.05
	_block(Vector3(SIZE, 0.4, SIZE), Vector3(-SIZE * 0.5, floor_top - 0.2, -SIZE * 0.5))
	# South wall along z = 0, west and east walls along x = -10 and x = 0.
	_block(Vector3(SIZE, 3.2, 0.5), Vector3(-SIZE * 0.5, -1.5, -0.15))
	_block(Vector3(0.5, 3.2, SIZE), Vector3(-SIZE - 0.15, -1.5, -SIZE * 0.5))
	_block(Vector3(0.5, 3.2, SIZE), Vector3(0.15, -1.5, -SIZE * 0.5))
	# North wall, split around the arch opening at x -8..-6.
	_block(Vector3(2.0, 3.2, 0.5), Vector3(-9.0, -1.5, -SIZE + 0.15))
	_block(Vector3(6.0, 3.2, 0.5), Vector3(-3.0, -1.5, -SIZE + 0.15))
	# Trench: two concrete sides, a floor, and a flat lip at the top edge.
	_block(Vector3(0.3, 3.4, 4.2), Vector3(TRENCH.position.x + 0.1, -1.45, -12.0))
	_block(Vector3(0.3, 3.4, 4.2), Vector3(TRENCH.end.x - 0.1, -1.45, -12.0))
	_block(Vector3(TRENCH.size.x, 0.4, 4.2), Vector3(TRENCH.get_center().x, floor_top - 0.2, -12.0))
	# The stair collision is a single ramp: the mesh has 0.37 m risers and this
	# project's capsule has no step-up logic, so a stair-shaped collider would
	# be a wall. Slope is 33 degrees, well inside the controller's floor angle.
	_block(
		Vector3(TRENCH.size.x - 0.1, 0.3, 5.353),
		Vector3(-6.99, -1.611, -11.842),
		Vector3(33.2, 0.0, 0.0)
	)
	# Props that would otherwise be walked through.
	_block(Vector3(2.0, 1.0, 1.2), Vector3(-8.6, -2.5, -1.9), Vector3(0.0, 58.0, 0.0))
	_block(Vector3(0.9, 0.7, 0.7), Vector3(-8.4, -2.65, -8.6), Vector3(0.0, 24.0, 0.0))


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Collider"
	body.collision_layer = 1  # World
	body.collision_mask = 0
	body.add_to_group(GROUP_COLLISION)
	add_child(body)
	for spec: Dictionary in _shapes:
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["size"] as Vector3
		shape_node.shape = box
		shape_node.position = spec["pos"] as Vector3
		shape_node.rotation_degrees = spec["rot"] as Vector3
		body.add_child(shape_node)


func _block(size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	_shapes.append({"size": size, "pos": pos, "rot": rot})


# --- Batching ---------------------------------------------------------------

func _queue(scene: PackedScene, xform: Transform3D) -> void:
	var key := scene.resource_path
	if not _batch.has(key):
		_batch[key] = {"scene": scene, "transforms": []}
	(_batch[key]["transforms"] as Array).append(xform)


## One MultiMeshInstance3D per source mesh: the whole chamber is ~16 draw nodes
## instead of ninety, which matters because the annex above is already dense.
func _flush_batches() -> void:
	for key: String in _batch:
		var job: Dictionary = _batch[key]
		var transforms: Array = job["transforms"]
		var source := (job["scene"] as PackedScene).instantiate() as Node3D
		if source == null:
			continue
		for node: Node in source.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			var local := _relative_xf(mesh_instance, source)
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = mesh_instance.mesh
			multimesh.instance_count = transforms.size()
			multimesh.visible_instance_count = transforms.size()
			for i in transforms.size():
				multimesh.set_instance_transform(i, local * (transforms[i] as Transform3D))
			var batch := MultiMeshInstance3D.new()
			batch.name = String(key.get_file().get_basename())
			batch.multimesh = multimesh
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(batch)
		source.free()
	_batch.clear()


func _relative_xf(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf


func _xform(pos: Vector3, yaw_deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
