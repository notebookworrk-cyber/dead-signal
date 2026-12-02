class_name PlayerCombat
extends Node3D
## Ties the explorer to weapons, health and the HUD.
##
## Owns the two weapon nodes, the aim state, camera recoil and the bone-mounted
## sidearm viewmodel. It never moves the player and never decides enemy
## behaviour: it fires a weapon, tells the animation rig which action to play,
## and raises the signals the HUD listens to.
##
## Input is only read while `GameManager.control_mode` is ON_FOOT, so deploying
## the drone hands the mouse and the fire button over cleanly.

signal health_changed(current: float, maximum: float)
signal weapon_changed(weapon: Weapon)
signal ammo_changed(magazine: int, reserve: int)
signal aim_changed(aiming: bool)
signal hit_confirmed(amount: float)
signal damage_taken(amount: float, source_position: Vector3)
signal died

const PISTOL_MODEL := "res://assets/weapons/firearms/compact_polymer_pistol.glb"

@export_group("References")
@export var controller_path: NodePath
@export var camera_rig_path: NodePath
@export var model_path: NodePath
## Health child of the player body.
@export var health_path: NodePath

@export_group("Weapons")
## Bone the firearm viewmodel is parented to.
@export var weapon_bone: StringName = &"RightHand"
## Fallback scale for a catalog entry that does not declare one. Individual guns
## carry their own scale in `WeaponCatalog`, because a revolver and a rifle are
## not the same size.
@export var weapon_scale: float = 0.22
## Local rotation that turns the hand bone's frame into a gun frame: the source
## model's barrel runs along +X, and in the aim pose `RightHand` points its own
## +X across the body, so this maps the barrel to the character's forward and the
## grip upright. Measured in world space with `tests/combat_probe.tscn` (the
## Character node's 180 yaw is part of that measurement).
@export var weapon_rotation_degrees: Vector3 = Vector3(1.245, 87.32, 79.302)
## Offset in hand-bone space, applied after the calibration above.
@export var weapon_offset: Vector3 = Vector3(0.09, 0.06, 0.0)
@export var aim_recoil_pitch: float = 1.6
@export var aim_recoil_yaw: float = 0.4

@export_group("Actions")
@export var fire_clip: StringName = &"UAL_Pistol_Shoot"
@export var reload_clip: StringName = &"UAL_Pistol_Reload"
@export var melee_clip: StringName = &"UAL_Sword_Attack"
@export var death_clip: StringName = &"UAL_Death01"

var health: HealthComponent
var pistol: PistolWeapon
var melee: MeleeWeapon

var _controller: CharacterBody3D
var _rig: ThirdPersonCamera
var _model: Node3D
var _weapons: Array[Weapon] = []
## Weapon node -> catalog id, so the viewmodel and recoil can follow the slot.
var _weapon_ids: Dictionary = {}
var _slot: int = 0
var _aiming: bool = false
var _gun_root: Node3D
var _gun_base_basis: Basis = Basis()
var _viewmodel: Node3D
var _viewmodel_id: StringName = &""


func _ready() -> void:
	_controller = get_node_or_null(controller_path) as CharacterBody3D
	_rig = get_node_or_null(camera_rig_path) as ThirdPersonCamera
	_model = get_node_or_null(model_path) as Node3D
	health = get_node_or_null(health_path) as HealthComponent

	pistol = get_node_or_null("Pistol") as PistolWeapon
	melee = get_node_or_null("Melee") as MeleeWeapon
	if pistol != null:
		_weapons.append(pistol)
		_weapon_ids[pistol] = &"pistol"
	if melee != null:
		_weapons.append(melee)

	if health != null:
		health.changed.connect(_on_health_changed)
		health.damaged.connect(_on_damaged)
		health.died.connect(_on_died)
		health.changed.emit(health.current_health, health.max_health)

	for weapon: Weapon in _weapons:
		weapon.ammo_changed.connect(_on_ammo_changed)
		if weapon.has_signal("hit_confirmed"):
			weapon.connect("hit_confirmed", _on_hit_confirmed)
	if pistol != null:
		pistol.exclude = [_body_rid()]
	if melee != null:
		melee.exclude = [_body_rid()]

	_build_viewmodel()
	_equip(0)
	if _model != null and _model.has_method("set_armed"):
		_model.call("set_armed", true)


func _body_rid() -> RID:
	if _controller != null:
		return _controller.get_rid()
	return RID()


func _build_viewmodel() -> void:
	if _model == null:
		return
	var skeleton := _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone(weapon_bone) < 0:
		push_warning("player_combat: no bone %s for the sidearm viewmodel" % weapon_bone)
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "WeaponBone"
	attachment.bone_name = weapon_bone
	skeleton.add_child(attachment)
	_gun_root = Node3D.new()
	_gun_root.name = "Sidearm"
	# The calibration lives on the root so `weapon_offset` can be expressed in a
	# gun-aligned frame (x forward along the barrel, y up, z to the right).
	_gun_root.rotation_degrees = weapon_rotation_degrees
	_gun_base_basis = _gun_root.basis
	attachment.add_child(_gun_root)
	_apply_viewmodel(&"pistol")


## Swaps the hand-held mesh for the given catalog entry. Every firearm shares the
## same hand calibration; only the source mesh, its scale and its authored axis
## differ, so the gun root never has to be rebuilt.
func _apply_viewmodel(id: StringName) -> void:
	if _gun_root == null or id == _viewmodel_id or id == &"":
		return
	var definition := WeaponCatalog.definition(id)
	if definition.is_empty():
		return
	var scene_path := String(definition.get("scene", ""))
	if not ResourceLoader.exists(scene_path):
		push_warning("player_combat: viewmodel missing at %s" % scene_path)
		return
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	if _viewmodel != null:
		_viewmodel.queue_free()
		_viewmodel = null
	_viewmodel = scene.instantiate() as Node3D
	if _viewmodel == null:
		return
	_viewmodel_id = id
	_gun_root.add_child(_viewmodel)
	_viewmodel.scale = Vector3.ONE * float(definition.get("scale", 1.0))
	_viewmodel.rotation_degrees = definition.get("rotation", Vector3.ZERO) as Vector3
	_viewmodel.position = weapon_offset
	for instance in _viewmodel.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := instance as MeshInstance3D
		if mesh_instance != null:
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.control_mode != GameManager.ControlMode.ON_FOOT:
		return
	if health != null and health.dead:
		return
	if InputGuard.event_is_phantom(event):
		return
	if event.is_action_pressed(&"fire"):
		_try_fire()
	elif event.is_action_pressed(&"reload"):
		_active_weapon().start_reload()
	elif event.is_action_pressed(&"melee"):
		_swing()
	elif event.is_action_pressed(&"weapon_1"):
		_equip(0)
	elif event.is_action_pressed(&"weapon_2"):
		_equip(1)
	elif event.is_action_pressed(&"weapon_next"):
		_equip((_slot + 1) % maxi(_weapons.size(), 1))


func _process(delta: float) -> void:
	var can_act := GameManager.control_mode == GameManager.ControlMode.ON_FOOT \
		and (health == null or not health.dead)
	_set_aiming(can_act and Input.is_action_pressed(&"aim"))
	var weapon := _active_weapon()
	if can_act and weapon != null and weapon.automatic and Input.is_action_pressed(&"fire"):
		_try_fire()
	_update_gun_pitch(delta)
	if _gun_root != null:
		_gun_root.visible = weapon is PistolWeapon


## Points the sidearm barrel at whatever the camera is looking at.
##
## The hand bone's frame drifts as the aim animation plays, so a fixed pitch
## offset only ever approximates the crosshair. Instead the barrel axis of the
## calibrated gun frame is rotated onto the view direction every frame, which
## keeps the muzzle on the crosshair through any aim pose, pitch or recoil.
func _update_gun_pitch(delta: float) -> void:
	if _gun_root == null:
		return
	var parent := _gun_root.get_parent() as Node3D
	if parent == null:
		return
	var base := (parent.global_transform.basis * _gun_base_basis).orthonormalized()
	var target := base
	var camera := _rig.get_camera() if _rig != null else null
	if _aiming and camera != null:
		var barrel := (base * Vector3.RIGHT).normalized()
		var aim := -camera.global_transform.basis.z
		var axis := barrel.cross(aim)
		if axis.length_squared() > 0.000001 and barrel.dot(aim) > -0.999:
			target = Basis(axis.normalized(), barrel.angle_to(aim)) * base
	# Slerp so the muzzle eases onto the crosshair instead of snapping with the
	# aim animation's per-frame pose changes.
	var current := _gun_root.global_basis.orthonormalized()
	var blend := current.get_rotation_quaternion().slerp(
		target.get_rotation_quaternion(), 1.0 - exp(-18.0 * delta)
	)
	_gun_root.global_basis = Basis(blend)


func _set_aiming(value: bool) -> void:
	if _aiming == value:
		return
	_aiming = value
	if _rig != null:
		_rig.set_aiming(value)
	if _controller != null:
		_controller.set("combat_aiming", value)
	if _model != null and _model.has_method("set_aiming"):
		_model.call("set_aiming", value)
	aim_changed.emit(value)


func _active_weapon() -> Weapon:
	if _weapons.is_empty():
		return null
	_slot = clampi(_slot, 0, _weapons.size() - 1)
	return _weapons[_slot]


func _equip(slot: int) -> void:
	if _weapons.is_empty():
		return
	_slot = clampi(slot, 0, _weapons.size() - 1)
	var weapon := _active_weapon()
	_apply_viewmodel(_weapon_ids.get(weapon, &"") as StringName)
	weapon_changed.emit(weapon)
	weapon.ammo_changed.emit(weapon.magazine, weapon.reserve)


## Adds a catalog weapon to the loadout and equips it. Pickup weapons sit between
## the sidearm and the melee, so `weapon_1` stays the pistol and `weapon_next`
## walks the whole kit before the blade.
func acquire_weapon(id: StringName) -> bool:
	if has_weapon(id):
		return false
	var weapon := PistolWeapon.new()
	weapon.name = String(id).to_pascal_case()
	if not WeaponCatalog.configure(weapon, id):
		weapon.free()
		return false
	add_child(weapon)
	weapon.exclude = [_body_rid()]
	weapon.ammo_changed.connect(_on_ammo_changed)
	weapon.hit_confirmed.connect(_on_hit_confirmed)
	_weapon_ids[weapon] = id
	var insert_at := _weapons.size()
	if melee != null and _weapons.has(melee):
		insert_at = _weapons.find(melee)
	_weapons.insert(insert_at, weapon)
	_equip(_weapons.find(weapon))
	return true


func has_weapon(id: StringName) -> bool:
	for weapon: Weapon in _weapons:
		if _weapon_ids.get(weapon, &"") == id:
			return true
	return false


func _try_fire() -> void:
	var weapon := _active_weapon()
	if weapon == null:
		return
	var camera := _rig.get_camera() if _rig != null else null
	var origin: Vector3
	var direction: Vector3
	if camera != null:
		origin = camera.global_position
		direction = -camera.global_transform.basis.z
	else:
		origin = global_position + Vector3.UP * 1.4
		direction = -global_transform.basis.z
	if not weapon.trigger(origin, direction):
		return
	if weapon is PistolWeapon and _rig != null:
		var def := WeaponCatalog.definition(_weapon_ids.get(weapon, &"pistol") as StringName)
		var kick := float(def.get("recoil_pitch", aim_recoil_pitch))
		var sway := float(def.get("recoil_yaw", aim_recoil_yaw))
		_rig.kick(kick, randf_range(-sway, sway))
	_play_action(fire_clip)


func _swing() -> void:
	if melee == null:
		return
	var direction := -global_transform.basis.z
	var camera := _rig.get_camera() if _rig != null else null
	if camera != null:
		direction = -camera.global_transform.basis.z
	var origin := global_position + Vector3.UP * 1.25
	if melee.trigger(origin, direction):
		_play_action(melee_clip)


func _play_action(clip: StringName) -> void:
	if _model != null and _model.has_method("play_action"):
		_model.call("play_action", clip)


func _on_health_changed(current: float, maximum: float) -> void:
	health_changed.emit(current, maximum)


func _on_damaged(amount: float, source_position: Vector3) -> void:
	damage_taken.emit(amount, source_position)


func _on_died(_source_position: Vector3) -> void:
	_set_aiming(false)
	if _controller != null:
		_controller.set_control_enabled(false)
	_play_action(death_clip)
	GameManager.player_died.emit()
	died.emit()


func _on_ammo_changed(magazine: int, reserve: int) -> void:
	ammo_changed.emit(magazine, reserve)


func _on_hit_confirmed(amount: float) -> void:
	hit_confirmed.emit(amount)
