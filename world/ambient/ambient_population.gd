class_name AmbientPopulation
extends Node3D
## Places the non-combat cast for the district: the survivor roster, the looter
## faction and the wildlife. Every shipped character model outside the player and
## the infected roster appears here exactly once, at a hand-picked spot that does
## not block a route.
##
## Keeping the table in code (rather than 16 near-identical .tscn files) means a
## new ambient model is one dictionary entry.

const ACTORS: Array[Dictionary] = [
	# --- Survivors ----------------------------------------------------------
	{
		"model": "res://assets/characters/survivors/DS_NPC_Medic.glb",
		"pos": [-7.0, 0.0, 55.0], "yaw": 28.0, "kind": "survivor",
		"name": "SANYA  //  MEDIC", "wander": 1.6, "walk": 0.9,
	},
	{
		"model": "res://assets/characters/survivors/DS_NPC_Engineer.glb",
		"pos": [34.0, 0.0, 40.0], "yaw": -118.0, "kind": "survivor",
		"name": "ROOK  //  ENGINEER", "wander": 2.4, "walk": 1.0,
	},
	{
		"model": "res://assets/characters/survivors/DS_NPC_RadioOperator.glb",
		"pos": [16.0, 0.0, -56.5], "yaw": 190.0, "kind": "survivor",
		"name": "MIRA  //  RADIO", "wander": 0.0, "walk": 0.9,
	},
	{
		"model": "res://assets/characters/survivors/DS_NPC_Scavenger.glb",
		"pos": [36.0, 0.0, 23.0], "yaw": -70.0, "kind": "survivor",
		"name": "KADE  //  SCAVENGER", "wander": 3.2, "walk": 1.1,
	},
	{
		"model": "res://assets/characters/survivors/DS_NPC_Scientist.glb",
		"pos": [-37.5, 0.0, 19.5], "yaw": 96.0, "kind": "survivor",
		"name": "DR. OKAFOR  //  SCIENCE", "wander": 1.2, "walk": 0.85,
	},
	{
		"model": "res://assets/characters/survivors/DS_NPC_VeteranSurvivor.glb",
		"pos": [62.0, 0.0, 104.0], "yaw": 150.0, "kind": "survivor",
		"name": "SGT. HALE  //  VETERAN", "wander": 1.8, "walk": 1.0,
	},
	{
		"model": "res://assets/characters/player/female/DS_Player_Female.glb",
		"pos": [30.0, 0.0, 58.0], "yaw": -140.0, "kind": "survivor",
		"name": "NADIA  //  LOOKOUT", "wander": 2.2, "walk": 1.05,
	},
	# Kenney packs the rig and its clips in separate files, so the actor copies
	# `Root|Idle`/`Root|Run` onto a runtime AnimationPlayer and paints the atlas.
	{
		"model": "res://assets/characters/kenney/characterMedium.fbx",
		"pos": [-9.5, 0.0, 34.0], "yaw": 24.0, "kind": "survivor",
		"name": "BRAM  //  RUNNER", "wander": 2.6, "walk": 1.15,
		"scale": 0.45, "model_yaw": 0.0, "label_height": 1.95,
		"albedo": "res://assets/characters/kenney/survivorMaleB.png",
		"clips": [
			"res://assets/characters/kenney/animations/idle.fbx",
			"res://assets/characters/kenney/animations/run.fbx",
			"res://assets/characters/kenney/animations/jump.fbx",
		],
	},
	# --- Looters (faction models) ------------------------------------------
	{
		"model": "res://assets/characters/factions/DS_Faction_Patrol.glb",
		"pos": [32.0, 0.0, 72.0], "yaw": -95.0, "kind": "looter",
		"name": "LOOTER PATROL", "wander": 5.0, "walk": 1.25,
	},
	{
		"model": "res://assets/characters/factions/DS_Faction_Scout.glb",
		"pos": [-58.0, 0.0, 66.0], "yaw": 55.0, "kind": "looter",
		"name": "LOOTER SCOUT", "wander": 6.0, "walk": 1.4,
	},
	{
		"model": "res://assets/characters/factions/DS_Faction_Heavy.glb",
		"pos": [78.0, 0.0, 132.0], "yaw": -20.0, "kind": "looter",
		"name": "LOOTER HEAVY", "wander": 2.6, "walk": 1.05,
	},
	{
		"model": "res://assets/characters/factions/DS_Faction_Leader.glb",
		"pos": [90.0, 0.0, 112.0], "yaw": 128.0, "kind": "looter",
		"name": "LOOTER LEADER", "wander": 1.4, "walk": 1.1,
	},
	# --- Wildlife -----------------------------------------------------------
	{
		"model": "res://assets/characters/animals/DS_Animal_Deer.glb",
		"pos": [-92.0, 0.0, 88.0], "yaw": 40.0, "kind": "animal",
		"name": "", "wander": 10.0, "walk": 1.1, "label_height": 2.0,
	},
	{
		"model": "res://assets/characters/animals/DS_Animal_Dog.glb",
		"pos": [18.0, 0.0, 38.0], "yaw": 205.0, "kind": "animal",
		"name": "", "wander": 8.0, "walk": 1.5, "label_height": 1.0,
	},
	{
		"model": "res://assets/characters/animals/DS_Animal_Fox.glb",
		"pos": [-34.0, 0.0, -48.0], "yaw": -60.0, "kind": "animal",
		"name": "", "wander": 7.0, "walk": 1.5, "label_height": 0.9,
	},
	{
		"model": "res://assets/characters/animals/DS_Animal_Rat.glb",
		"pos": [48.0, 0.0, 22.0], "yaw": 90.0, "kind": "animal",
		"name": "", "wander": 3.0, "walk": 0.9, "scale": 2.4, "label_height": 0.4,
	},
	{
		"model": "res://assets/characters/animals/DS_Animal_Crow.glb",
		"pos": [84.0, 0.0, 116.0], "yaw": 0.0, "kind": "animal",
		"name": "", "wander": 6.0, "walk": 1.0, "hover": 6.0, "label_height": 1.0,
	},
]


func _ready() -> void:
	add_to_group(&"ambient_population")
	for entry: Dictionary in ACTORS:
		_spawn(entry)


func _spawn(entry: Dictionary) -> void:
	var actor := AmbientActor.new()
	actor.name = String(entry.get("model", "actor")).get_file().get_basename()
	actor.model_path = String(entry.get("model", ""))
	actor.display_name = String(entry.get("name", ""))
	actor.kind = String(entry.get("kind", "survivor"))
	actor.wander_radius = float(entry.get("wander", 0.0))
	actor.walk_speed = float(entry.get("walk", 1.1))
	actor.model_scale = float(entry.get("scale", 1.0))
	actor.label_height = float(entry.get("label_height", 2.05))
	actor.hover_height = float(entry.get("hover", 0.0))
	actor.model_yaw = float(entry.get("model_yaw", 180.0))
	actor.albedo_texture = String(entry.get("albedo", ""))
	actor.animation_sources = PackedStringArray(entry.get("clips", []))
	var pos: Array = entry.get("pos", [0, 0, 0])
	actor.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	actor.rotation.y = deg_to_rad(float(entry.get("yaw", 0.0)))
	add_child(actor)


func actor_count() -> int:
	return get_child_count()


func actors() -> Array[Node]:
	return get_children()
