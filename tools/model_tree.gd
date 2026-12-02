extends SceneTree
## Prints the node tree of imported models so placement and collision work can
## see their pivot, mesh bounds and collider layout.
##   godot --headless --path . --script res://tools/model_tree.gd

const TARGETS := [
	"res://assets/environment/ENV_BARRIER_01.glb",
	"res://assets/buildings_hero/workshop_small_01.glb",
]


func _initialize() -> void:
	for path in TARGETS:
		print("=== ", path)
		var packed := load(path) as PackedScene
		if packed == null:
			print("  load failed")
			continue
		var inst := packed.instantiate()
		_dump(inst, "")
		inst.free()
	quit()


func _dump(node: Node, indent: String) -> void:
	var extra := ""
	if node is MeshInstance3D:
		extra = " mesh=%s" % str((node as MeshInstance3D).get_aabb())
	elif node is CollisionShape3D:
		var cs := node as CollisionShape3D
		extra = " shape=%s" % (cs.shape.get_class() if cs.shape != null else "null")
	elif node is Node3D:
		var n3 := node as Node3D
		extra = " pos=%s" % str(n3.position.snapped(Vector3.ONE * 0.01))
	print(indent, node.name, " [", node.get_class(), "]", extra)
	for child in node.get_children():
		_dump(child, indent + "  ")

