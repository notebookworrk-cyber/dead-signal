class_name WeaponPickup
extends Area3D
## Walk-over firearm. The mesh, scale and stats come from `WeaponCatalog`, so the
## four 0.8.0-m5 pickups share this one scene.
##
## It never consumes itself for a player who already carries the gun: that player
## gets "ALREADY CARRIED" and can walk away, so a return visit is not punished.

const AUDIO_PICKUP := preload("res://assets/audio/boost.wav")

@export var weapon_id: StringName = &"pump_shotgun"
@export var bob_height: float = 0.1
@export var bob_speed: float = 1.8
@export var spin_speed: float = 32.0

var collected: bool = false

var _time: float = 0.0
var _base_y: float = 0.0

@onready var _visual: Node3D = $Visual
@onready var _collision: CollisionShape3D = $Collision
@onready var _glow: OmniLight3D = get_node_or_null("Visual/Glow") as OmniLight3D
@onready var _tag: Label3D = get_node_or_null("Visual/Tag") as Label3D


func _ready() -> void:
	add_to_group(&"weapon_pickups")
	_build_visual()
	if _visual != null:
		_base_y = _visual.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _visual == null or collected:
		return
	_time += delta * bob_speed
	_visual.position.y = _base_y + sin(_time) * bob_height
	_visual.rotation.y += deg_to_rad(spin_speed) * delta


func _build_visual() -> void:
	var definition := WeaponCatalog.definition(weapon_id)
	if definition.is_empty() or _visual == null:
		push_warning("WeaponPickup: unknown weapon id '%s'" % weapon_id)
		return
	var scene_path := String(definition.get("scene", ""))
	if not ResourceLoader.exists(scene_path):
		push_warning("WeaponPickup: missing model %s" % scene_path)
		return
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	var model := scene.instantiate() as Node3D
	if model == null:
		return
	_visual.add_child(model)
	model.scale = Vector3.ONE * float(definition.get("scale", 1.0))
	# Lay the gun flat so a barrel pointing along X reads along the bench, and
	# lift it clear of the pedestal.
	model.rotation_degrees = Vector3(0.0, float(definition.get("rotation", Vector3.ZERO).y), 90.0)
	model.position = Vector3(0.0, 0.06, 0.0)
	for instance in model.find_children("*", "MeshInstance3D", true, false):
		(instance as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _tag != null:
		_tag.text = WeaponCatalog.display_name(weapon_id)


func _on_body_entered(body: Node3D) -> void:
	if collected:
		return
	var combat := _find_combat(body)
	if combat == null:
		return
	if not combat.acquire_weapon(weapon_id):
		ProgressState.emit_notice("ALREADY CARRIED", 1.4)
		return
	collected = true
	ProgressState.emit_notice("%s ACQUIRED" % WeaponCatalog.display_name(weapon_id), 2.4)
	AudioManager.play_at(AUDIO_PICKUP, global_position, -4.0, 1.15)
	_consume()


func _consume() -> void:
	if _collision != null:
		_collision.set_deferred(&"disabled", true)
	if _glow != null:
		_glow.visible = false
	if _tag != null:
		_tag.visible = false
	if _visual != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(_visual, "scale", Vector3.ZERO, 0.2)
		tween.tween_callback(_visual.hide)


## Finds the player's combat rig without hard-coding the scene path.
func _find_combat(body: Node3D) -> PlayerCombat:
	var combat := body as PlayerCombat
	if combat != null:
		return combat
	return body.find_child("Combat", true, false) as PlayerCombat


## The imported gun ships no collision body (the GLBs are visual only), but a
## future model might, and a physics hull inside a pickup trigger would stop the
## player short of it.
func _remove_authored_body() -> void:
	for node: Node in find_children("*", "StaticBody3D", true, false):
		node.queue_free()
