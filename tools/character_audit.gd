extends SceneTree
## Prints skeleton and clip facts for the shipped character library so placement
## work can tell which models share the 22-bone humanoid rig.
##   godot --headless --path . --script res://tools/character_audit.gd

const ROOT := "res://assets/characters"

const TARGETS := [
	"player/male/DS_Player_Male.glb",
	"player/female/DS_Player_Female.glb",
	"survivors/DS_NPC_Engineer.glb",
	"survivors/DS_NPC_Medic.glb",
	"survivors/DS_NPC_RadioOperator.glb",
	"survivors/DS_NPC_Scavenger.glb",
	"survivors/DS_NPC_Scientist.glb",
	"survivors/DS_NPC_VeteranSurvivor.glb",
	"infected/DS_Infected_Drifter.glb",
	"infected/DS_Infected_Runner.glb",
	"infected/DS_Infected_Brute.glb",
	"infected/DS_Infected_Crawler.glb",
	"infected/DS_Infected_Stalker.glb",
	"infected/DS_Infected_Overgrown.glb",
	"infected/psx_monsters/shambler_patient.glb",
	"infected/psx_monsters/shambler_worker.glb",
	"infected/psx_monsters/hound_black.glb",
	"infected/psx_monsters/hound_flayed.glb",
	"factions/DS_Faction_Patrol.glb",
	"factions/DS_Faction_Scout.glb",
	"factions/DS_Faction_Heavy.glb",
	"factions/DS_Faction_Leader.glb",
	"animals/DS_Animal_Dog.glb",
	"animals/DS_Animal_Deer.glb",
	"animals/DS_Animal_Fox.glb",
	"animals/DS_Animal_Rat.glb",
	"animals/DS_Animal_Crow.glb",
]


func _initialize() -> void:
	for rel: String in TARGETS:
		var path: String = ROOT + "/" + rel
		var packed := load(path) as PackedScene
		if packed == null:
			print("%-46s LOAD FAILED" % rel)
			continue
		var inst := packed.instantiate()
		var skeleton := _find_skeleton(inst)
		var player := _find_player(inst)
		var bones := 0
		var root_bone := ""
		if skeleton != null:
			bones = skeleton.get_bone_count()
			if bones > 0:
				root_bone = skeleton.get_bone_name(0)
		var clips: Array[String] = []
		if player != null:
			for name in player.get_animation_list():
				clips.append(String(name))
		print("%-46s bones=%-3d root=%-10s clips=%d %s" % [
			rel, bones, root_bone, clips.size(), ", ".join(clips),
		])
		inst.free()
	quit()


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null


