class_name DistrictBuilder
extends Node3D
## Builds a district from a JSON layout at runtime.
##
## Why data instead of one giant .tscn: the layout is the level-design source of
## truth, it diffs cleanly, and placements can be validated by tools/tests. Each
## entry is either a single model or a repeated line (roads, fences). Collision
## is generated from the model's bounding box unless the entry opts out, which
## keeps handwritten collision hulls out of the loop for the blockout phase.

const GROUP_GEOMETRY := &"world_geometry"
const GROUP_COLLISION := &"world_collision"
const GROUP_BATCHED := &"batched_geometry"

## Assets under these folders bend in the wind via shaders/vegetation.gdshader.
## Entries can opt in or out explicitly with `"sway": true|false`.
const SWAY_PREFIXES: Array[String] = ["res://assets/vegetation/", "res://assets/trees/"]
const SWAY_SHADER: Shader = preload("res://shaders/vegetation.gdshader")

## Ring and disc scatters are seeded, so adding a hand-built interior later can
## leave a tree growing through its floor. These are the enterable footprints of
## the library zones plus a canopy margin; scattered props are skipped inside.
const KEEP_OUT: Array[Rect2] = [
	Rect2(-118.0, -106.5, 26.0, 23.0),  # armoury
	Rect2(-43.0, -126.5, 26.0, 23.0),   # field clinic
	Rect2(-60.0, 8.0, 16.0, 17.0),      # cistern yard and stair cut
	Rect2(-122.0, 6.0, 30.0, 24.0),     # fuel depot camp
	Rect2(-112.0, 84.0, 36.0, 32.0),    # Korean village
]

@export_file("*.json") var layout_path: String = ""
@export var build_on_ready: bool = true

var placed_count: int = 0

var _scene_cache: Dictionary = {}
var _batch_jobs: Dictionary = {}
var _sway_cache: Dictionary = {}
var _time_ms: int = 0


func _ready() -> void:
	if build_on_ready:
		build()


func build() -> void:
	clear()
	var layout := load_layout()
	_time_ms = Time.get_ticks_msec()
	_batch_jobs.clear()
	for entry: Dictionary in layout:
		var kind := String(entry.get("kind", "model"))
		match kind:
			"model":
				_place_model(entry)
			"line":
				_place_line(entry)
			"ring":
				_place_ring(entry)
			"scatter":
				_place_scatter(entry)
			"patch":
				_place_patch(entry)
			"blocker":
				_place_blocker(entry)
			_:
				push_warning("DistrictBuilder: unknown entry kind '%s'." % kind)
	var batch_nodes := _flush_batches()
	print("DistrictBuilder: placed %d instances (%d batched draw nodes) from %s in %d ms." % [
		placed_count, batch_nodes, layout_path, Time.get_ticks_msec() - _time_ms,
	])


func clear() -> void:
	for child in get_children():
		child.free()
	placed_count = 0
	_batch_jobs.clear()
	_sway_cache.clear()


func load_layout() -> Array:
	if layout_path.is_empty():
		push_error("DistrictBuilder: layout_path is empty.")
		return []
	if not FileAccess.file_exists(layout_path):
		push_error("DistrictBuilder: layout not found: %s" % layout_path)
		return []
	var text := FileAccess.get_file_as_string(layout_path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is not Array:
		push_error("DistrictBuilder: layout root must be an array (%s)." % layout_path)
		return []
	return parsed as Array


func _place_model(entry: Dictionary) -> void:
	var scene_path := String(entry.get("scene", ""))
	var instance := _instantiate(scene_path)
	if instance == null:
		return
	var pos := _to_vec3(entry.get("pos", [0, 0, 0]))
	var rot_y := deg_to_rad(float(entry.get("rot", 0.0)))
	var scale_factor := float(entry.get("scale", 1.0))
	instance.position = pos
	instance.rotation.y = rot_y
	if not is_equal_approx(scale_factor, 1.0):
		instance.scale = Vector3.ONE * scale_factor
	add_child(instance)
	placed_count += 1
	instance.add_to_group(GROUP_GEOMETRY)
	instance.set_meta(&"layout_entry", entry)
	if scene_path.ends_with(".glb"):
		_align_authored_collision(instance)
	if bool(entry.get("collide", false)):
		_add_box_collision(instance, entry)
	_apply_tint(instance, entry)
	if _wants_sway(entry) and not entry.has("tint"):
		_apply_sway(instance, scene_path)


func _place_line(entry: Dictionary) -> void:
	var scene_path := String(entry.get("scene", ""))
	var from := _to_vec3(entry.get("from", [0, 0, 0]))
	var to := _to_vec3(entry.get("to", [0, 0, 0]))
	var step := maxf(float(entry.get("step", 8.0)), 0.1)
	var rot_y := deg_to_rad(float(entry.get("rot", 0.0)))
	var offset_y := float(entry.get("offset_y", 0.0))
	var collide := bool(entry.get("collide", false))
	var scale_factor := float(entry.get("scale", 1.0))
	var delta := to - from
	var distance := delta.length()
	var count := int(floor(distance / step)) + 1
	var direction := delta.normalized() if distance > 0.001 else Vector3.FORWARD
	var batch := _wants_batch(entry)
	var base_basis := Basis(Vector3.UP, rot_y)
	if not is_equal_approx(scale_factor, 1.0):
		base_basis = base_basis.scaled(Vector3.ONE * scale_factor)
	for i in count:
		var pos := from + direction * (step * i) + Vector3.UP * offset_y
		if batch:
			_queue_batch(entry, Transform3D(base_basis, pos))
			placed_count += 1
			continue
		var instance := _instantiate(scene_path)
		if instance == null:
			return
		instance.transform = Transform3D(base_basis, pos)
		add_child(instance)
		placed_count += 1
		instance.add_to_group(GROUP_GEOMETRY)
		if collide:
			_add_box_collision(instance, {})


func _place_ring(entry: Dictionary) -> void:
	var scene_path := String(entry.get("scene", ""))
	var center := _to_vec3(entry.get("center", [0, 0, 0]))
	var radius := maxf(float(entry.get("radius", 10.0)), 0.1)
	var count := maxi(int(entry.get("count", 8)), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(entry.get("seed", 1))
	var scale_min := float(entry.get("scale_min", 1.0))
	var scale_max := float(entry.get("scale_max", scale_min))
	var radius_jitter := float(entry.get("radius_jitter", 0.0))
	var random_rot := bool(entry.get("random_rot", true))
	var collide := bool(entry.get("collide", false))
	var batch := _wants_batch(entry)
	for i in count:
		var angle := TAU * float(i) / float(count) + rng.randf_range(-0.06, 0.06)
		var r := radius + rng.randf_range(-radius_jitter, radius_jitter)
		var pos := center + Vector3(cos(angle) * r, 0.0, sin(angle) * r)
		if _blocked_by_keep_out(pos):
			continue
		var yaw := rng.randf_range(0.0, TAU) if random_rot else 0.0
		var scale_factor := rng.randf_range(scale_min, scale_max)
		var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_factor), pos)
		if batch:
			_queue_batch(entry, xform)
			placed_count += 1
			continue
		var instance := _instantiate(scene_path)
		if instance == null:
			return
		instance.transform = xform
		add_child(instance)
		placed_count += 1
		instance.add_to_group(GROUP_GEOMETRY)
		if collide:
			_add_box_collision(instance, {})
		if _wants_sway(entry):
			_apply_sway(instance, scene_path)


func _place_scatter(entry: Dictionary) -> void:
	var scene_path := String(entry.get("scene", ""))
	var center := _to_vec3(entry.get("center", [0, 0, 0]))
	var radius := maxf(float(entry.get("radius", 10.0)), 0.1)
	var count := maxi(int(entry.get("count", 8)), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(entry.get("seed", 1))
	var scale_min := float(entry.get("scale_min", 1.0))
	var scale_max := float(entry.get("scale_max", scale_min))
	var collide := bool(entry.get("collide", false))
	var avoid_center := float(entry.get("avoid_center", 0.0))
	var batch := _wants_batch(entry)
	for i in count:
		var placement := _random_point_in_disc(rng, radius, avoid_center)
		var pos := center + Vector3(placement.x, 0.0, placement.y)
		if _blocked_by_keep_out(pos):
			continue
		var yaw := rng.randf_range(0.0, TAU)
		var scale_factor := rng.randf_range(scale_min, scale_max)
		var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_factor), pos)
		if batch:
			_queue_batch(entry, xform)
			placed_count += 1
			continue
		var instance := _instantiate(scene_path)
		if instance == null:
			return
		instance.transform = xform
		add_child(instance)
		placed_count += 1
		instance.add_to_group(GROUP_GEOMETRY)
		if collide:
			_add_box_collision(instance, {})
		if _wants_sway(entry):
			_apply_sway(instance, scene_path)


func _wants_batch(entry: Dictionary) -> bool:
	# Batching only makes sense for visual-only repeats: a single MultiMesh shares
	# one collision shape, so anything that needs per-instance collision stays
	# instanced.
	if not bool(entry.get("batch", false)):
		return false
	if bool(entry.get("collide", false)):
		push_warning("DistrictBuilder: 'batch' ignored on a colliding entry (%s)." % String(entry.get("scene", "")))
		return false
	return true


## True inside a hand-built interior (plus canopy margin), where a seeded
## scatter would put a tree through the floor or the roof.
func _blocked_by_keep_out(pos: Vector3) -> bool:
	var point := Vector2(pos.x, pos.z)
	for zone: Rect2 in KEEP_OUT:
		if zone.has_point(point):
			return true
	return false


## Vegetation sways by default (folder-based), and any entry can override the
## decision with an explicit `"sway": true|false` flag.
func _wants_sway(entry: Dictionary) -> bool:
	if entry.has("sway"):
		return bool(entry.get("sway"))
	var scene_path := String(entry.get("scene", ""))
	for prefix: String in SWAY_PREFIXES:
		if scene_path.begins_with(prefix):
			return true
	return false


## Swaps every surface of an instantiated vegetation model to the wind shader
## while keeping the asset's albedo, roughness, metallic and vertex colours.
func _apply_sway(instance: Node3D, scene_path: String) -> void:
	var mesh_instances := instance.find_children("*", "MeshInstance3D", true, false)
	for node_index in mesh_instances.size():
		var mesh_instance := mesh_instances[node_index] as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var bounds := mesh_instance.mesh.get_aabb()
		for surface in mesh_instance.mesh.get_surface_count():
			var key := "%s|%d|%d" % [scene_path, node_index, surface]
			var material := _sway_material(
				mesh_instance.mesh.surface_get_material(surface), key, bounds
			)
			mesh_instance.set_surface_override_material(surface, material)


## Returns a duplicate of `mesh` whose surfaces use the wind shader. MultiMesh
## instances have no per-surface override, so the copy carries the materials and
## is shared by every instance in the batch.
func _sway_mesh(mesh: Mesh, scene_path: String, node_index: int, lod: bool) -> Mesh:
	var mesh_key := "%s|%d|%s" % [scene_path, node_index, "lod" if lod else "base"]
	if _sway_cache.has(mesh_key):
		return _sway_cache[mesh_key] as Mesh
	var copy := mesh.duplicate() as Mesh
	var bounds := mesh.get_aabb()
	if copy is ArrayMesh:
		var array_mesh := copy as ArrayMesh
		for surface in array_mesh.get_surface_count():
			array_mesh.surface_set_material(surface, _sway_material(
				mesh.surface_get_material(surface),
				"%s|%d" % [mesh_key, surface],
				bounds,
			))
	else:
		push_warning("DistrictBuilder: sway needs an ArrayMesh (%s)." % scene_path)
	_sway_cache[mesh_key] = copy
	return copy


## Builds (once per scene/surface/size) the shader material used for sway.
func _sway_material(source: Material, key: String, bounds: AABB) -> ShaderMaterial:
	if _sway_cache.has(key):
		return _sway_cache[key] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = SWAY_SHADER
	var albedo := Color.WHITE
	var roughness := 0.9
	var metallic := 0.0
	var use_vertex_color := false
	if source is StandardMaterial3D:
		var standard := source as StandardMaterial3D
		albedo = standard.albedo_color
		roughness = standard.roughness
		metallic = standard.metallic
		use_vertex_color = standard.vertex_color_use_as_albedo
	var height := maxf(bounds.size.y, 0.05)
	material.set_shader_parameter(&"albedo", albedo)
	material.set_shader_parameter(&"roughness", roughness)
	material.set_shader_parameter(&"metallic", metallic)
	material.set_shader_parameter(&"use_vertex_color", use_vertex_color)
	material.set_shader_parameter(&"sway_height", height)
	material.set_shader_parameter(&"sway_amount", clampf(height * 0.07, 0.03, 0.45))
	_sway_cache[key] = material
	return material


func _batch_key(entry: Dictionary) -> String:
	return "%s|%s|%.2f|%.2f|%s" % [
		String(entry.get("scene", "")),
		String(entry.get("lod_scene", "")),
		float(entry.get("lod_distance", 0.0)),
		float(entry.get("visibility_end", 0.0)),
		str(entry.get("tint", null)),
	]


func _queue_batch(entry: Dictionary, xform: Transform3D) -> void:
	var key := _batch_key(entry)
	if not _batch_jobs.has(key):
		_batch_jobs[key] = {
			"scene": String(entry.get("scene", "")),
			"lod_scene": String(entry.get("lod_scene", "")),
			"lod_distance": float(entry.get("lod_distance", 0.0)),
			"visibility_end": float(entry.get("visibility_end", 0.0)),
			"shadows": bool(entry.get("batch_shadows", false)),
			"fade": float(entry.get("batch_fade", 8.0)),
			"tint": entry.get("tint", null),
			"tint_roughness": float(entry.get("tint_roughness", 0.88)),
			"tint_metallic": float(entry.get("tint_metallic", 0.0)),
			"sway": _wants_sway(entry),
			"transforms": [],
		}
	var job: Dictionary = _batch_jobs[key]
	(job["transforms"] as Array).append(xform)


func _flush_batches() -> int:
	if _batch_jobs.is_empty():
		return 0
	var built := 0
	var keys := _batch_jobs.keys()
	keys.sort()
	for key: String in keys:
		built += _build_multimesh(_batch_jobs[key])
	_batch_jobs.clear()
	return built


## Turns one batch job into MultiMeshInstance3D nodes: one per MeshInstance3D in
## the source scene, plus a matching set for the optional LOD scene. Draw calls
## collapse from one per instance to one per source mesh.
func _build_multimesh(job: Dictionary) -> int:
	var transforms: Array = job["transforms"]
	if transforms.is_empty():
		return 0
	var lod_distance := float(job["lod_distance"])
	var visibility_end := float(job["visibility_end"])
	var fade := maxf(float(job["fade"]), 0.0)
	var built := 0
	built += _spawn_batch_layer(
		String(job["scene"]), transforms, job,
		0.0,
		lod_distance if lod_distance > 0.0 else visibility_end,
		lod_distance > 0.0 and fade > 0.0,
		false
	)
	if lod_distance > 0.0:
		var lod_scene := String(job["lod_scene"])
		if lod_scene.is_empty():
			push_warning("DistrictBuilder: lod_distance set without lod_scene (%s)." % String(job["scene"]))
		else:
			built += _spawn_batch_layer(
				lod_scene, transforms, job,
				lod_distance,
				visibility_end,
				true,
				true
			)
	return built


func _spawn_batch_layer(
	scene_path: String,
	transforms: Array,
	job: Dictionary,
	range_begin: float,
	range_end: float,
	fade_boundary: bool,
	suffix_lod: bool
) -> int:
	var packed := _load_packed(scene_path)
	if packed == null:
		return 0
	var source := packed.instantiate() as Node3D
	if source == null:
		return 0
	var mesh_instances := source.find_children("*", "MeshInstance3D", true, false)
	if mesh_instances.is_empty():
		source.free()
		return 0
	var tint_value: Variant = job["tint"]
	var override_material: StandardMaterial3D = null
	if tint_value != null:
		override_material = _tint_material(tint_value, {
			"tint_roughness": job["tint_roughness"],
			"tint_metallic": job["tint_metallic"],
		})
	var shadows := bool(job["shadows"])
	var built := 0
	for node_index in mesh_instances.size():
		var mesh_instance := mesh_instances[node_index] as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		var sway := bool(job.get("sway", false)) and override_material == null
		multimesh.mesh = (
			_sway_mesh(mesh_instance.mesh, scene_path, node_index, suffix_lod)
			if sway
			else mesh_instance.mesh
		)
		multimesh.instance_count = transforms.size()
		multimesh.visible_instance_count = transforms.size()
		var local_xf := _relative_transform(mesh_instance, source)
		for i in transforms.size():
			multimesh.set_instance_transform(i, local_xf * (transforms[i] as Transform3D))
		var batch_node := MultiMeshInstance3D.new()
		batch_node.multimesh = multimesh
		batch_node.name = "%s_%d%s" % [
			scene_path.get_file().get_basename(),
			node_index,
			"_lod" if suffix_lod else "",
		]
		batch_node.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shadows
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		if override_material != null:
			batch_node.material_override = override_material
		if range_begin > 0.0:
			batch_node.visibility_range_begin = range_begin
		if range_end > 0.0:
			batch_node.visibility_range_end = range_end
		if fade_boundary:
			batch_node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			batch_node.visibility_range_begin_margin = float(job["fade"])
			batch_node.visibility_range_end_margin = float(job["fade"])
		add_child(batch_node)
		batch_node.add_to_group(GROUP_BATCHED)
		built += 1
	source.free()
	return built


func _random_point_in_disc(rng: RandomNumberGenerator, radius: float, inner_radius: float = 0.0) -> Vector2:
	var angle := rng.randf_range(0.0, TAU)
	var min_t := clampf((inner_radius * inner_radius) / (radius * radius), 0.0, 0.95)
	var r := sqrt(rng.randf_range(min_t, 1.0)) * radius
	return Vector2(cos(angle) * r, sin(angle) * r)


func _place_patch(entry: Dictionary) -> void:
	var size := _to_vec2(entry.get("size", [10, 10]))
	var pos := _to_vec3(entry.get("pos", [0, 0, 0]))
	var color_value: Variant = entry.get("color", [0.2, 0.2, 0.2])
	var color := Color(0.2, 0.2, 0.2)
	if color_value is Array and (color_value as Array).size() >= 3:
		var arr := color_value as Array
		color = Color(float(arr[0]), float(arr[1]), float(arr[2]))
	var mesh_instance := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.97
	material.metallic = 0.0
	plane.material = material
	mesh_instance.mesh = plane
	mesh_instance.position = pos
	mesh_instance.rotation.y = deg_to_rad(float(entry.get("rot", 0.0)))
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	placed_count += 1
	mesh_instance.add_to_group(GROUP_GEOMETRY)


## Mesh-free box collider, for models whose visible shape is a bad collision
## proxy. A tree's authored hull is a thin trunk, but auto-colliding the whole
## GLB would wrap the canopy in an invisible box; a pavilion roof and a bus
## shelter have the same problem. `pos` is the centre of the box and `size` is
## its full extent, both in world space, with `rot` turning it around Y.
func _place_blocker(entry: Dictionary) -> void:
	var size := _to_vec3(entry.get("size", [1, 1, 1]))
	if size.x < 0.02 or size.y < 0.02 or size.z < 0.02:
		push_warning("DistrictBuilder: blocker at %s has a degenerate size." % str(entry.get("pos", [])))
		return
	var body := StaticBody3D.new()
	body.name = String(entry.get("label", "Blocker"))
	body.collision_layer = 1 << 0  # World
	body.collision_mask = 0
	body.position = _to_vec3(entry.get("pos", [0, 0, 0]))
	body.rotation.y = deg_to_rad(float(entry.get("rot", 0.0)))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)
	body.add_to_group(GROUP_COLLISION)
	body.set_meta(&"layout_entry", entry)
	placed_count += 1


func _apply_tint(instance: Node3D, entry: Dictionary) -> void:
	var tint_value: Variant = entry.get("tint", null)
	if tint_value == null:
		return
	var material := _tint_material(tint_value, entry)
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = material


func _tint_material(tint_value: Variant, entry: Dictionary) -> StandardMaterial3D:
	var color := Color.WHITE
	if tint_value is Array and (tint_value as Array).size() >= 3:
		var arr := tint_value as Array
		color = Color(float(arr[0]), float(arr[1]), float(arr[2]))
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = float(entry.get("tint_roughness", 0.88))
	material.metallic = float(entry.get("tint_metallic", 0.0))
	return material


func _instantiate(scene_path: String) -> Node3D:
	var packed := _load_packed(scene_path)
	if packed == null:
		return null
	return packed.instantiate() as Node3D


func _load_packed(scene_path: String) -> PackedScene:
	if scene_path.is_empty():
		push_error("DistrictBuilder: entry without a scene path.")
		return null
	if not _scene_cache.has(scene_path):
		if not ResourceLoader.exists(scene_path):
			push_error("DistrictBuilder: missing scene %s" % scene_path)
			_scene_cache[scene_path] = null
			return null
		_scene_cache[scene_path] = load(scene_path)
	return _scene_cache[scene_path] as PackedScene


func _add_box_collision(instance: Node3D, entry: Dictionary) -> void:
	# Imported GLBs can ship their own collision (`-col` / `-convcol` / `-convcolonly`
	# mesh suffixes). Never wrap those in a merged AABB: a solid box around a
	# lattice tower, an open gantry or an L-shaped building fills gaps the player
	# should be able to walk through.
	if _has_authored_collision(instance):
		return
	var bounds := _local_aabb(instance)
	if bounds.size.x < 0.01 or bounds.size.y < 0.01 or bounds.size.z < 0.01:
		return
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 0  # World
	body.collision_mask = 0
	body.position = instance.position
	body.rotation.y = instance.rotation.y
	body.scale = instance.scale
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	shape_node.shape = shape
	shape_node.position = bounds.get_center()
	body.add_child(shape_node)
	add_child(body)
	body.add_to_group(GROUP_COLLISION)
	var vertical_pad := float(entry.get("collision_pad_y", 0.0))
	if not is_zero_approx(vertical_pad):
		shape.size.y += vertical_pad


func _has_authored_collision(instance: Node3D) -> bool:
	for node: Node in instance.find_children("*", "CollisionShape3D", true, false):
		return true
	return false


## Several hero buildings ship authored collision whose origin is horizontally
## offset from the visible mesh (the GLB pivot is not the model centre). Walking
## into the empty gap looks like an invisible wall, so the collision body under
## each model is nudged horizontally until its bounds line up with the mesh.
## Y is never touched: tree colliders deliberately cover only the trunk.
##
## Only the physics body (or bare shape) is moved, never the shared model root,
## because the mesh is a sibling of the body in the imported scene.
func _align_authored_collision(instance: Node3D, threshold: float = 0.75) -> void:
	var shapes: Array[CollisionShape3D] = []
	for node: Node in instance.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		if shape != null and shape.shape != null:
			shapes.append(shape)
	if shapes.is_empty():
		return
	var mesh_box := _local_aabb(instance)
	if mesh_box.size.x < 0.01 or mesh_box.size.z < 0.01:
		return
	var body_box := AABB()
	var have := false
	for shape: CollisionShape3D in shapes:
		var box := _collision_box(shape, instance)
		if box.size.x < 0.01:
			continue
		if have:
			body_box = body_box.merge(box)
		else:
			body_box = box
			have = true
	if not have:
		return
	var delta := mesh_box.get_center() - body_box.get_center()
	delta.y = 0.0
	if Vector2(delta.x, delta.z).length() <= threshold:
		return
	# Shift every collider body by the same offset so their relative layout is
	# preserved and only the whole hull moves onto the mesh.
	var moved: Dictionary = {}
	for shape: CollisionShape3D in shapes:
		var owner_node := _collision_owner(shape, instance)
		if owner_node == null or moved.has(owner_node):
			continue
		moved[owner_node] = true
		var parent := owner_node.get_parent() as Node3D
		var local_delta := delta
		if parent != null:
			local_delta = parent.global_transform.basis.inverse() * (instance.global_transform.basis * delta)
		owner_node.position += local_delta
		owner_node.set_meta(&"collision_aligned", local_delta)


## AABB of one collision shape in instance-local space.
func _collision_box(shape_node: CollisionShape3D, instance: Node3D) -> AABB:
	var debug_mesh := shape_node.shape.get_debug_mesh()
	if debug_mesh == null:
		return AABB()
	return _relative_transform(shape_node, instance) * debug_mesh.get_aabb()


## Nearest physics body above the shape (or the shape itself), never the model
## root, so moving the collider does not drag the visible mesh with it.
func _collision_owner(shape_node: CollisionShape3D, instance: Node3D) -> Node3D:
	var current: Node = shape_node
	while current != null and current != instance:
		if current is PhysicsBody3D:
			return current as Node3D
		current = current.get_parent()
	return shape_node


func _local_aabb(root: Node) -> AABB:
	var merged := AABB()
	var has_bounds := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var xf := _relative_transform(mesh_instance, root)
		var box: AABB = xf * mesh_instance.get_aabb()
		if has_bounds:
			merged = merged.merge(box)
		else:
			merged = box
			has_bounds = true
	return merged


func _relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf


func _to_vec3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr := value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _to_vec2(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		var arr := value as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return Vector2.ONE * 10.0
