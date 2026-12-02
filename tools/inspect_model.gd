extends SceneTree
## Prints material and UV facts for a set of imported models, used to diagnose
## why some assets render flat/untextured.
##   godot --headless --path . --script res://tools/inspect_model.gd

const TARGETS := [
	"res://assets/models/roads/road-straight.glb",
	"res://assets/props/cargo_container_20ft_01.glb",
	"res://assets/buildings_hero/warehouse_large_01.glb",
	"res://assets/models/industrial/building-a.glb",
]


func _initialize() -> void:
	for path in TARGETS:
		print("=== ", path)
		var packed := load(path) as PackedScene
		if packed == null:
			print("  load failed")
			continue
		var inst := packed.instantiate()
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			print("  mesh: ", mi.name, " surfaces=", mi.mesh.get_surface_count())
			for s in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var std := mat as StandardMaterial3D
					print("    surface %d material=%s albedo=%s texture=%s" % [
						s, std.resource_name, std.albedo_color, std.albedo_texture,
					])
				else:
					print("    surface %d material=" % s, mat)
				var arrays := mi.mesh.surface_get_arrays(s)
				var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
				if uvs.size() > 0:
					var mn := Vector2(1e9, 1e9)
					var mx := Vector2(-1e9, -1e9)
					for uv in uvs:
						mn = mn.min(uv)
						mx = mx.max(uv)
					print("    uv range ", mn, " .. ", mx)
				else:
					print("    no uvs")
		inst.free()
	quit(0)
