extends SceneTree
## Asset audit tool.
##
## Loads every imported GLB under res://assets and writes their bounding-box
## sizes to documentation/asset_catalog.json. Level layout uses these numbers
## instead of guessed scale, so props sit on the ground correctly.
##
## Run: godot --headless --path . --script res://tools/asset_audit.gd

const SCAN_ROOT := "res://assets"
const OUTPUT := "res://documentation/asset_catalog.json"


func _initialize() -> void:
	var files := _collect_scenes(SCAN_ROOT)
	var catalog := {}
	for path in files:
		var packed := load(path) as PackedScene
		if packed == null:
			printerr("Could not load %s" % path)
			continue
		var instance := packed.instantiate()
		if instance == null:
			continue
		var bounds := _aabb_of(instance)
		instance.free()
		catalog[path] = {
			"size": [bounds.size.x, bounds.size.y, bounds.size.z],
			"origin": [bounds.position.x, bounds.position.y, bounds.position.z],
		}
	var out := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if out == null:
		printerr("Cannot write %s" % OUTPUT)
		quit(1)
		return
	out.store_string(JSON.stringify(catalog, "  "))
	out.close()
	print("Audited %d scenes -> %s" % [catalog.size(), OUTPUT])
	quit(0)


func _collect_scenes(dir_path: String) -> PackedStringArray:
	var result := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			result.append_array(_collect_scenes(full))
		elif entry.to_lower().ends_with(".glb"):
			result.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	return result


func _aabb_of(node: Node) -> AABB:
	var merged := AABB()
	var has_bounds := false
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var transform := _relative_transform(mesh_instance, node)
		var box := transform * mesh_instance.get_aabb()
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
