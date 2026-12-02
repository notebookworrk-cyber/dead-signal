class_name HealthPickup
extends Area3D
## Walk-over medical pickup.
##
## The district is dangerous enough that the player needs a way back from the
## brink, so a medkit tops up `HealthComponent` the moment the body enters the
## trigger. It never heals the dead, never consumes itself at full health and
## reports the result through `ProgressState.notice` (the HUD toast). A pickup
## can optionally respawn so a route stays survivable on repeat runs.

const AUDIO_PICKUP := preload("res://assets/audio/boost.wav")

@export var heal_amount: float = 45.0
@export var notice_text: String = "MEDKIT USED  +%d HP"
@export var full_health_text: String = "HEALTH FULL"
## Seconds before the kit comes back. 0 means it is a one-shot.
@export var respawn_seconds: float = 0.0
@export var bob_height: float = 0.16
@export var bob_speed: float = 2.2
@export var spin_speed: float = 55.0

var collected: bool = false

var _time: float = 0.0
var _base_y: float = 0.0
var _cooldown: float = 0.0
var _warned_full: bool = false

@onready var _visual: Node3D = $Visual
@onready var _collision: CollisionShape3D = $Collision
@onready var _glow: OmniLight3D = get_node_or_null("Visual/Glow") as OmniLight3D


func _ready() -> void:
	add_to_group(&"health_pickups")
	body_entered.connect(_on_body_entered)
	_remove_authored_body()
	if _visual != null:
		_base_y = _visual.position.y


func _process(delta: float) -> void:
	if _visual == null or collected:
		return
	_time += delta * bob_speed
	_visual.position.y = _base_y + sin(_time) * bob_height
	_visual.rotation.y += deg_to_rad(spin_speed) * delta


func _on_body_entered(body: Node3D) -> void:
	if collected or _cooldown > 0.0:
		return
	var health := _find_health(body)
	if health == null:
		return
	if health.current_health >= health.max_health - 0.01:
		if not _warned_full:
			_warned_full = true
			ProgressState.emit_notice(full_health_text, 1.6)
		return
	var restored := health.heal(heal_amount)
	if restored <= 0.0:
		return
	collected = true
	_warned_full = false
	ProgressState.emit_notice(notice_text % int(restored), 2.4)
	AudioManager.play_at(AUDIO_PICKUP, global_position, -4.0, 1.05)
	_consume()


func _consume() -> void:
	if _collision != null:
		_collision.set_deferred(&"disabled", true)
	if _glow != null:
		_glow.visible = false
	if _visual != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(_visual, "scale", Vector3.ZERO, 0.22)
		tween.tween_callback(_visual.hide)
	if respawn_seconds > 0.0:
		_cooldown = respawn_seconds
		get_tree().create_timer(respawn_seconds, false).timeout.connect(_respawn)


func _respawn() -> void:
	collected = false
	_cooldown = 0.0
	_warned_full = false
	if _visual != null:
		_visual.show()
		_visual.scale = Vector3.ONE
	if _glow != null:
		_glow.visible = true
	if _collision != null:
		_collision.set_deferred(&"disabled", false)


## Finds the player's health without hard-coding the scene path, so the pickup
## also works on NPCs that carry a `Health` child.
func _find_health(body: Node3D) -> HealthComponent:
	var health := body.get_node_or_null("Health") as HealthComponent
	if health != null:
		return health
	var found := body.find_child("Health", true, false)
	return found as HealthComponent


## The imported medkit ships a concave StaticBody. It would be a tiny step the
## player can trip on, so the trigger drops it and keeps only the visible mesh.
func _remove_authored_body() -> void:
	for node: Node in find_children("*", "StaticBody3D", true, false):
		node.queue_free()
