class_name WeaponCatalog
extends RefCounted
## Definitions for every firearm the player can pick up in 0.8.0-m5.
##
## The starting sidearm is authored directly on the `Pistol` node in
## player.tscn, so only its viewmodel entry lives here. The four pickups are
## built from these dictionaries so a new gun is data, not code: the same
## `PistolWeapon` hitscan node covers all of them, with pellets for the shotgun.
##
## `scene` is the mesh shown in the hand and on the ground. The Polyy gun pack
## authors its barrels along +X at 1.0 m overall, except the revolver which runs
## along +Z, hence the per-weapon `rotation`.

const WEAPONS := {
	&"pistol": {
		"display_name": "COMPACT PISTOL",
		"scene": "res://assets/weapons/firearms/compact_polymer_pistol.glb",
		"scale": 0.22,
		"rotation": Vector3(0.0, 0.0, 0.0),
		"pickup_label": "",
	},
	&"pump_shotgun": {
		"display_name": "PUMP SHOTGUN",
		"scene": "res://assets/library/guns/pump_action_shotgun.glb",
		"scale": 0.72,
		"rotation": Vector3(0.0, 0.0, 0.0),
		"pickup_label": "PICK UP PUMP SHOTGUN",
		"damage": 9.0,
		"pellets": 8,
		"spread_degrees": 3.2,
		"max_range": 34.0,
		"magazine_size": 6,
		"reserve_ammo": 30,
		"reload_seconds": 2.8,
		"cooldown": 0.9,
		"automatic": false,
		"noise_radius": 34.0,
		"recoil_pitch": 4.2,
		"recoil_yaw": 1.4,
	},
	&"compact_smg": {
		"display_name": "COMPACT SMG",
		"scene": "res://assets/library/guns/compact_submachine_gun.glb",
		"scale": 0.52,
		"rotation": Vector3(0.0, 0.0, 0.0),
		"pickup_label": "PICK UP COMPACT SMG",
		"damage": 13.0,
		"pellets": 1,
		"spread_degrees": 1.9,
		"max_range": 45.0,
		"magazine_size": 32,
		"reserve_ammo": 128,
		"reload_seconds": 2.0,
		"cooldown": 0.09,
		"automatic": true,
		"noise_radius": 26.0,
		"recoil_pitch": 1.1,
		"recoil_yaw": 0.5,
	},
	&"revolver": {
		"display_name": "SIX-SHOT REVOLVER",
		"scene": "res://assets/library/guns/six_shot_revolver.glb",
		"scale": 0.28,
		"rotation": Vector3(0.0, -90.0, 0.0),
		"pickup_label": "PICK UP SIX-SHOT REVOLVER",
		"damage": 52.0,
		"pellets": 1,
		"spread_degrees": 0.45,
		"max_range": 60.0,
		"magazine_size": 6,
		"reserve_ammo": 36,
		"reload_seconds": 2.4,
		"cooldown": 0.55,
		"automatic": false,
		"noise_radius": 30.0,
		"recoil_pitch": 3.0,
		"recoil_yaw": 0.9,
	},
	&"bolt_rifle": {
		"display_name": "BOLT-ACTION RIFLE",
		"scene": "res://assets/library/guns/bolt_action_sniper_rifle.glb",
		"scale": 0.92,
		"rotation": Vector3(0.0, 0.0, 0.0),
		"pickup_label": "PICK UP BOLT-ACTION RIFLE",
		"damage": 95.0,
		"pellets": 1,
		"spread_degrees": 0.18,
		"max_range": 120.0,
		"magazine_size": 5,
		"reserve_ammo": 25,
		"reload_seconds": 2.9,
		"cooldown": 1.15,
		"automatic": false,
		"noise_radius": 40.0,
		"recoil_pitch": 5.5,
		"recoil_yaw": 1.1,
	},
}

## Pickups the district places, in the order the armoury presents them.
const PICKUP_ORDER: Array[StringName] = [
	&"pump_shotgun", &"compact_smg", &"revolver", &"bolt_rifle",
]


static func has(id: StringName) -> bool:
	return WEAPONS.has(id)


static func definition(id: StringName) -> Dictionary:
	return WEAPONS.get(id, {}) as Dictionary


static func display_name(id: StringName) -> String:
	return String(definition(id).get("display_name", "WEAPON"))


static func scene_path(id: StringName) -> String:
	return String(definition(id).get("scene", ""))


## Copies the catalog stats onto a freshly created weapon node.
static func configure(weapon: PistolWeapon, id: StringName) -> bool:
	var def := definition(id)
	if def.is_empty():
		push_error("WeaponCatalog: unknown weapon id '%s'." % id)
		return false
	weapon.display_name = String(def.get("display_name", "WEAPON"))
	weapon.automatic = bool(def.get("automatic", false))
	weapon.magazine_size = int(def.get("magazine_size", 12))
	weapon.reserve_ammo = int(def.get("reserve_ammo", 48))
	weapon.reload_seconds = float(def.get("reload_seconds", 1.5))
	weapon.cooldown = float(def.get("cooldown", 0.25))
	weapon.damage = float(def.get("damage", 24.0))
	weapon.pellets = maxi(int(def.get("pellets", 1)), 1)
	weapon.spread_degrees = float(def.get("spread_degrees", 0.65))
	weapon.max_range = float(def.get("max_range", 70.0))
	weapon.noise_radius = float(def.get("noise_radius", 26.0))
	return true
