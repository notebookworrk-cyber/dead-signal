class_name PumpHouse
extends Node3D
## The pump-house annex, a 12x12 m two-storey shell attached to the factory.
##
## Built procedurally for the same reason as the relay shed: the door gap, the
## catwalk and the ramp have to line up exactly with their collision. The annex
## opens only after the district feed is restored, and its interior lamps and
## wall terminal are the first look at the deeper pumping station.
##
## Additions beyond the shell: an InteriorZone (rain/audio/indoor state), dust
## motes, a dripping pipe and an occasional spark at the electric box.

const WALL_SCENE := preload("res://assets/architecture/MOD_WALL_STRAIGHT_01.glb")
const FLOOR_SCENE := preload("res://assets/architecture/MOD_FLOOR_4x4_01.glb")
const ROOF_SCENE := preload("res://assets/architecture/MOD_ROOF_01.glb")
const RAILING_SCENE := preload("res://assets/architecture/MOD_RAILING_01.glb")
const PIPE_SCENE := preload("res://assets/architecture/MOD_PIPE_01.glb")
const VENT_SCENE := preload("res://assets/architecture/MOD_VENT_DUCT_01.glb")
const ELECTRIC_BOX_SCENE := preload("res://assets/architecture/MOD_ELECTRIC_BOX_01.glb")
const PILLAR_SCENE := preload("res://assets/architecture/MOD_PILLAR_METAL_01.glb")
const DRAIN_SCENE := preload("res://assets/architecture/MOD_DRAIN_PIPE_01.glb")
const GENERATOR_SCENE := preload("res://assets/survival/SURV_GENERATOR_01.glb")
const CRATE_SCENE := preload("res://assets/survival/SURV_CRATE_01.glb")
const LOCKER_SCENE := preload("res://assets/survival/SURV_LOCKER_01.glb")
const DOOR_SCENE := preload("res://systems/interactions/hinged_door.tscn")
const TERMINAL_SCENE := preload("res://systems/interactions/data_terminal.tscn")
const LIGHT_SCENE := preload("res://systems/interactions/powered_light.tscn")

const HALF := 6.0
const WALL_HEIGHT := 3.0
const CEILING := 6.0
const DOOR_GAP := 1.7
const CATWALK_Y := 2.8
const CATWALK_DEPTH := 2.4

var door: HingedDoor
var terminal: DataTerminal
var zone: InteriorZone

var _audio: WorldAudio
var _drip_timer: Timer
var _spark_timer: Timer
var _spark_light: OmniLight3D
var _drip_point := Vector3(-5.1, 2.1, -0.6)
var _spark_point := Vector3(-5.55, 2.3, 2.1)
## Repeats of the same prop are merged into one MultiMesh per mesh surface. The
## annex uses a lot of modular wall/floor tiles, and every extra instance costs a
## draw call in both the colour and the shadow pass.
var _batch_jobs: Dictionary = {}


func _ready() -> void:
	add_to_group(&"pump_house")
	_audio = get_tree().get_first_node_in_group(&"world_audio") as WorldAudio
	_build_shell()
	_build_door()
	_build_catwalk()
	_build_interior()
	_build_zone()
	_build_dust()
	_build_ambience()
	_flush_batches()


func _build_shell() -> void:
	for x: float in [-4.0, 0.0, 4.0]:
		for z: float in [-4.0, 0.0, 4.0]:
			# Floors and roofs are flat slabs against the ground/deck: they can
			# never cast a shadow anyone sees, so skip their shadow pass too.
			_queue_batch(FLOOR_SCENE, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)), false)
			_queue_batch(
				ROOF_SCENE,
				Transform3D(Basis.IDENTITY, Vector3(x, CEILING + 0.36, z)),
				false
			)
	# North and side walls, two stacked courses each.
	for y: float in [0.0, WALL_HEIGHT]:
		_wall(Vector3(-4.0, y, -HALF), 0.0, 4.0)
		_wall(Vector3(0.0, y, -HALF), 0.0, 4.0)
		_wall(Vector3(4.0, y, -HALF), 0.0, 4.0)
		_wall(Vector3(-HALF, y, -4.0), 90.0, 4.0)
		_wall(Vector3(-HALF, y, 0.0), 90.0, 4.0)
		_wall(Vector3(-HALF, y, 4.0), 90.0, 4.0)
		_wall(Vector3(HALF, y, -4.0), 90.0, 4.0)
		_wall(Vector3(HALF, y, 0.0), 90.0, 4.0)
		_wall(Vector3(HALF, y, 4.0), 90.0, 4.0)
	# South front: lower course splits around the doorway, upper course is solid.
	var side_length := HALF - DOOR_GAP * 0.5
	var side_center := DOOR_GAP * 0.5 + side_length * 0.5
	_wall(Vector3(-side_center, 0.0, HALF), 0.0, side_length)
	_wall(Vector3(side_center, 0.0, HALF), 0.0, side_length)
	_wall(Vector3(-4.0, WALL_HEIGHT, HALF), 0.0, 4.0)
	_wall(Vector3(0.0, WALL_HEIGHT, HALF), 0.0, 4.0)
	_wall(Vector3(4.0, WALL_HEIGHT, HALF), 0.0, 4.0)
	# Lintel over the doorway.
	var lintel_height := WALL_HEIGHT - 2.3
	var lintel := _place_mesh(Vector3(DOOR_GAP + 0.2, lintel_height, 0.32), Color(0.34, 0.35, 0.33))
	lintel.position = Vector3(0.0, 2.3 + lintel_height * 0.5, HALF)
	_add_blocker(Vector3(0.0, 2.3, HALF), Vector3(DOOR_GAP + 0.2, lintel_height, 0.32), 0.0)
	var sign_label := Label3D.new()
	sign_label.text = "PUMP HOUSE  03"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.0042
	sign_label.modulate = Color(0.86, 0.62, 0.28, 1.0)
	sign_label.position = Vector3(0.0, 3.55, HALF + 0.3)
	add_child(sign_label)


func _build_door() -> void:
	door = DOOR_SCENE.instantiate() as HingedDoor
	# Sit slightly proud of the wall so the frame lamp is not swallowed by the
	# lintel block above the opening.
	door.position = Vector3(0.0, 0.0, HALF + 0.12)
	door.required_flag = &"power_restored"
	door.locked_prompt = "SEALED — ANNEX POWER REQUIRED"
	door.open_prompt = "OPEN PUMP ANNEX"
	door.open_message = "PUMP ANNEX UNLOCKED"
	door.closed_message = "PUMP ANNEX SEALED"
	add_child(door)


func _build_catwalk() -> void:
	var platform := _place_mesh(
		Vector3(10.6, 0.16, CATWALK_DEPTH), Color(0.3, 0.31, 0.3)
	)
	platform.position = Vector3(0.0, CATWALK_Y - 0.08, -HALF + CATWALK_DEPTH * 0.5)
	_add_blocker(
		Vector3(0.0, CATWALK_Y - 0.16, -HALF + CATWALK_DEPTH * 0.5),
		Vector3(10.6, 0.16, CATWALK_DEPTH),
		0.0
	)
	# Railings along the catwalk edge, leaving the ramp mouth open on the west.
	for x: float in [-1.0, 3.0]:
		_queue_batch(
			RAILING_SCENE,
			Transform3D(Basis(Vector3.UP, PI), Vector3(x, CATWALK_Y, -HALF + CATWALK_DEPTH)),
			true
		)
		_add_blocker(
			Vector3(x, CATWALK_Y, -HALF + CATWALK_DEPTH),
			Vector3(4.0, 1.1, 0.12),
			180.0
		)
	# Support pillars under the catwalk's free edge.
	for x: float in [-4.6, 4.6]:
		var pillar := _place(PILLAR_SCENE, Vector3(x, 0.0, -HALF + CATWALK_DEPTH), 0.0)
		pillar.scale.y = CATWALK_Y / 3.0
		_add_blocker(Vector3(x, 0.0, -HALF + CATWALK_DEPTH), Vector3(0.4, CATWALK_Y, 0.4), 0.0)
	_build_ramp()


func _build_ramp() -> void:
	# Surface line: ground at z = 0.9 rises to the catwalk edge at z = -HALF + depth.
	# The box is placed a half-thickness below this line and shifted half the
	# end overhang toward the bottom, so the walking surface meets the deck flush
	# instead of leaving a lip the character controller would snag on.
	var ramp_x := -4.2
	var bottom := Vector3(ramp_x, 0.02, 0.9)
	var top := Vector3(ramp_x, CATWALK_Y, -HALF + CATWALK_DEPTH)
	var run := bottom.z - top.z
	var rise := top.y - bottom.y
	var surface_len := sqrt(run * run + rise * rise)
	var angle := atan2(rise, run)
	var mid := (bottom + top) * 0.5
	var normal := Vector3(0.0, cos(angle), sin(angle))
	var tangent := Vector3(0.0, rise / surface_len, -run / surface_len)
	var center := mid - normal * 0.09 - tangent * 0.1
	var length := surface_len + 0.2
	var ramp := _place_mesh(Vector3(1.9, 0.18, length), Color(0.27, 0.28, 0.27))
	ramp.position = center
	ramp.rotation.x = angle
	# Grip strips so the slope reads as a walkway.
	for step in 5:
		var t := (float(step) + 0.5) / 5.0
		var strip := _place_mesh(Vector3(1.8, 0.02, 0.12), Color(0.52, 0.5, 0.44))
		strip.position = bottom.lerp(top, t) + normal * 0.01
		strip.rotation.x = angle
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation.x = angle
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.18, length)
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)


func _build_interior() -> void:
	terminal = TERMINAL_SCENE.instantiate() as DataTerminal
	terminal.position = Vector3(2.2, CATWALK_Y, -HALF + 0.55)
	terminal.terminal_id = "pump_house_terminal"
	terminal.log_title = "ANNEX PUMP LOG"
	terminal.log_body = (
		"The annex kept the east sump dry for eleven years. When the district feed "
		+ "dropped, the standby bus held the pumps for six hours and then let go.\n\n"
		+ "Standing order: once the relay shed closes the loop, bring the annex back "
		+ "online before anyone walks the lower gallery. The water is still rising "
		+ "under the plant."
	)
	terminal.sets_flags = PackedStringArray(["pump_house_log"])
	terminal.hold_seconds = 1.2
	terminal.prompt_text = "READ ANNEX LOG"
	add_child(terminal)

	_place(GENERATOR_SCENE, Vector3(4.2, 0.0, 4.4), -25.0, false)
	_add_blocker(Vector3(4.2, 0.0, 4.4), Vector3(1.4, 1.5, 1.0), -25.0)
	_place(LOCKER_SCENE, Vector3(-5.45, 0.0, 4.75), 90.0, false)
	_add_blocker(Vector3(-5.45, 0.0, 4.75), Vector3(0.8, 1.95, 0.9), 90.0)
	_queue_batch(CRATE_SCENE, _xform(Vector3(2.9, 0.0, 0.4), 18.0), false)
	_add_blocker(Vector3(2.9, 0.0, 0.4), Vector3(0.9, 0.9, 0.9), 18.0)
	_queue_batch(CRATE_SCENE, _xform(Vector3(3.55, 0.0, 1.05), -12.0), false)
	_place(DRAIN_SCENE, Vector3(-5.4, 0.0, -0.6), 0.0, false)
	# Pipes climbing the east wall.
	for z: float in [-3.0, -1.4, 0.2, 1.8]:
		_queue_batch(PIPE_SCENE, Transform3D(Basis.IDENTITY, Vector3(HALF - 0.35, 0.0, z)), false)
	_place(VENT_SCENE, Vector3(0.0, CEILING - 2.6, -1.0), 0.0, false)
	_place(ELECTRIC_BOX_SCENE, Vector3(-HALF + 0.35, 2.0, 2.1), 90.0, false)
	_spark_point = Vector3(-HALF + 0.55, 2.3, 2.1)

	var ceiling_light := LIGHT_SCENE.instantiate() as PoweredLight
	ceiling_light.position = Vector3(0.0, CEILING - 0.5, 2.4)
	ceiling_light.omni_range = 12.0
	ceiling_light.on_energy = 1.45
	add_child(ceiling_light)

	var catwalk_light := LIGHT_SCENE.instantiate() as PoweredLight
	catwalk_light.position = Vector3(0.0, CEILING - 0.5, -4.4)
	catwalk_light.omni_range = 10.0
	catwalk_light.on_energy = 1.7
	add_child(catwalk_light)

	var door_light := LIGHT_SCENE.instantiate() as PoweredLight
	door_light.position = Vector3(0.0, 3.02, HALF + 0.34)
	door_light.omni_range = 8.0
	door_light.on_energy = 1.25
	add_child(door_light)

	_spark_light = OmniLight3D.new()
	_spark_light.light_color = Color(1.0, 0.66, 0.3, 1.0)
	_spark_light.light_energy = 0.0
	_spark_light.omni_range = 4.5
	_spark_light.position = _spark_point
	add_child(_spark_light)


func _build_zone() -> void:
	zone = InteriorZone.new()
	zone.name = "InteriorZone"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(11.2, CEILING - 0.6, 11.2)
	shape_node.shape = shape
	shape_node.position = Vector3(0.0, (CEILING - 0.6) * 0.5, 0.0)
	zone.add_child(shape_node)
	add_child(zone)


func _build_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = 100
	dust.lifetime = 7.0
	dust.preprocess = 5.0
	dust.local_coords = true
	dust.position = Vector3(0.0, 3.2, 0.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(5.0, 2.4, 5.0)
	dust.direction = Vector3(0.2, 1.0, 0.1)
	dust.spread = 30.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.08
	dust.gravity = Vector3(0.0, 0.004, 0.0)
	dust.scale_amount_min = 0.4
	dust.scale_amount_max = 1.0
	dust.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mote := QuadMesh.new()
	mote.size = Vector2(0.022, 0.022)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.85, 0.82, 0.7, 0.16)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.disable_receive_shadows = true
	mote.material = material
	dust.mesh = mote
	add_child(dust)


func _build_ambience() -> void:
	_drip_timer = Timer.new()
	_drip_timer.one_shot = true
	_drip_timer.timeout.connect(_on_drip)
	add_child(_drip_timer)
	_drip_timer.start(randf_range(2.0, 5.0))

	_spark_timer = Timer.new()
	_spark_timer.one_shot = true
	_spark_timer.timeout.connect(_on_spark)
	add_child(_spark_timer)
	_spark_timer.start(randf_range(6.0, 12.0))


func _on_drip() -> void:
	var audio := _resolve_audio()
	if audio != null and zone != null and zone.is_occupied():
		audio.play_drip(_drip_point + Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2)))
	_drip_timer.start(randf_range(3.5, 8.5))


func _on_spark() -> void:
	var powered := ProgressState.has_flag(&"power_restored")
	var audio := _resolve_audio()
	if powered and audio != null and zone != null and zone.is_occupied():
		audio.play_spark(_spark_point)
		if _spark_light != null:
			var tween := create_tween()
			tween.tween_property(_spark_light, "light_energy", 2.6, 0.04)
			tween.tween_property(_spark_light, "light_energy", 0.0, 0.18)
	_spark_timer.start(randf_range(9.0, 20.0))


func _resolve_audio() -> WorldAudio:
	if _audio == null or not is_instance_valid(_audio):
		_audio = get_tree().get_first_node_in_group(&"world_audio") as WorldAudio
	return _audio


func _wall(position: Vector3, rotation_deg: float, length: float) -> void:
	var xform := _xform(position, rotation_deg)
	if not is_equal_approx(length, 4.0):
		# Walls are modular 4 m pieces; a shorter run just scales the mesh.
		xform.basis = xform.basis * Basis.from_scale(Vector3(length / 4.0, 1.0, 1.0))
	_queue_batch(WALL_SCENE, xform, true)
	_add_blocker(position, Vector3(length, WALL_HEIGHT, 0.26), rotation_deg)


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


## Merges every queued repeat into one MultiMeshInstance3D per mesh surface of
## the prop, exactly like the district batcher does for layout repeats.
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


## Turns shadow casting off for a whole prop, including the mesh children a GLB
## scene brings with it.
func _set_cast_shadow(node: Node) -> void:
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
