class_name Infected
extends CharacterBody3D
## A single infected drifter.
##
## Finite state machine: it idles and wanders until it hears or sees the player,
## then runs the target down, swings when it is in reach, flinches when shot and
## collapses when its health runs out. Movement is direct steering with a short
## forward whisker for walls and a soft separation push from other infected; the
## district is open road, so a baked navmesh is deferred (see BUGS.md).
##
## The body never touches the HUD or the save system. `Encounter` listens to the
## `died` signal, and damage always arrives through `HealthComponent`.

signal died(infected: Infected)
signal attacked(target: Node3D)
signal alerted

enum State { IDLE, WANDER, ALERT, CHASE, ATTACK, HIT, DEAD }

@export_group("Identity")
## Free-form tag used by the encounter for logging and future variants.
@export var archetype: String = "drifter"

@export_group("Movement")
@export var walk_speed: float = 1.15
@export var chase_speed: float = 3.0
@export var acceleration: float = 9.0
@export var turn_speed: float = 9.0
## Starting point for the wander loop; the encounter overwrites it on spawn.
@export var home_position: Vector3 = Vector3.ZERO
@export var wander_radius: float = 8.0

@export_group("Senses")
@export var sight_range: float = 24.0
## Total horizontal field of view in degrees.
@export var sight_angle: float = 115.0
## A gunshot this close wakes the body even without line of sight.
@export var hearing_range: float = 30.0
## Seconds of no contact before it gives up and goes back to wandering.
@export var lose_target_seconds: float = 7.0

@export_group("Combat")
@export var attack_range: float = 1.95
@export var attack_damage: float = 9.0
## Seconds between the swing starting and the blow landing, as a fraction of
## the attack clip. 0.42 puts it just past the wind-up of the jab.
@export var attack_hit_fraction: float = 0.42
@export var attack_cooldown: float = 1.35

@export_group("Idling")
@export var idle_seconds_min: float = 2.5
@export var idle_seconds_max: float = 6.0

@onready var _model: InfectedModel = $Model
@onready var _health: HealthComponent = $Health
@onready var _collision: CollisionShape3D = $Collision

var state: State = State.IDLE
var target: Node3D = null

var _rng := RandomNumberGenerator.new()
var _state_time: float = 0.0
var _idle_for: float = 3.0
var _wander_point: Vector3 = Vector3.ZERO
var _last_seen: Vector3 = Vector3.ZERO
var _since_seen: float = 999.0
var _sense_accum: float = 0.0
var _attack_elapsed: float = 0.0
var _attack_length: float = 0.6
var _attack_landed: bool = false
var _attack_cooldown_left: float = 0.0
var _hit_left: float = 0.0
var _dead: bool = false


func _ready() -> void:
	_rng.randomize()
	home_position = global_position if home_position == Vector3.ZERO else home_position
	add_to_group(&"infected")
	_idle_for = _rng.randf_range(idle_seconds_min, idle_seconds_max)
	if _health != null:
		_health.damaged.connect(_on_damaged)
		_health.died.connect(_on_died)
	GameManager.noise_made.connect(_on_noise)
	_enter(State.IDLE)


func is_dead() -> bool:
	return _dead


func state_name() -> String:
	return State.keys()[state]


func _physics_process(delta: float) -> void:
	if _dead:
		_apply_gravity(delta)
		move_and_slide()
		return
	_sense_accum += delta
	if _sense_accum >= 0.1:
		_sense_accum = 0.0
		_update_senses()
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_state_time += delta
	_apply_gravity(delta)
	match state:
		State.IDLE:
			_tick_idle(delta)
		State.WANDER:
			_tick_wander(delta)
		State.ALERT:
			_tick_alert(delta)
		State.CHASE:
			_tick_chase(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.HIT:
			_tick_hit(delta)
	move_and_slide()
	# Never let a knockback or a slope launch the body.
	if global_position.y < -20.0:
		queue_free()


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 18.0 * delta


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	match next:
		State.IDLE:
			_idle_for = _rng.randf_range(idle_seconds_min, idle_seconds_max)
			if _model != null:
				_model.play_idle()
		State.WANDER:
			_wander_point = _pick_wander_point()
			if _model != null:
				_model.play_walk()
		State.ALERT:
			if _model != null:
				_model.play_alert()
		State.CHASE:
			if _model != null:
				_model.play_run()
		State.ATTACK:
			_begin_attack()
		State.HIT:
			_begin_hit()
		State.DEAD:
			_dead = true
			velocity = Vector3.ZERO
			if _model != null:
				_model.play_death()
			if _collision != null:
				_collision.set_deferred("disabled", true)
			if GameManager.noise_made.is_connected(_on_noise):
				GameManager.noise_made.disconnect(_on_noise)
			died.emit(self)


func _tick_idle(delta: float) -> void:
	_slow_to_stop(delta)
	if _state_time >= _idle_for:
		_enter(State.WANDER)


func _tick_wander(delta: float) -> void:
	if _state_time > 14.0 or global_position.distance_to(_wander_point) < 0.9:
		_enter(State.IDLE)
		return
	_move_toward(_wander_point, walk_speed, delta)


func _tick_alert(delta: float) -> void:
	_slow_to_stop(delta)
	if target != null:
		_face_direction(_flat(target.global_position - global_position), delta)
	if _state_time >= 0.85:
		_enter(State.CHASE)


func _tick_chase(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		target = _find_player()
		if target == null:
			_enter(State.IDLE)
			return
	var to := target.global_position - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var distance := flat.length()
	if distance <= attack_range and _attack_cooldown_left <= 0.0 and _has_line_of_sight():
		_enter(State.ATTACK)
		return
	_move_toward(_last_seen, chase_speed, delta)
	if _since_seen > lose_target_seconds:
		_enter(State.WANDER)


func _tick_attack(delta: float) -> void:
	_slow_to_stop(delta)
	if target != null:
		_face_direction(_flat(target.global_position - global_position), delta)
	_attack_elapsed += delta
	if not _attack_landed and _attack_elapsed >= _attack_length * attack_hit_fraction:
		_attack_landed = true
		_resolve_attack()
	if _attack_elapsed >= _attack_length:
		_attack_cooldown_left = attack_cooldown
		_enter(State.CHASE)


func _tick_hit(delta: float) -> void:
	_slow_to_stop(delta)
	_hit_left -= delta
	if _hit_left <= 0.0:
		if target != null:
			_enter(State.CHASE)
		else:
			_enter(State.IDLE)


func _begin_attack() -> void:
	_attack_elapsed = 0.0
	_attack_landed = false
	var length := _model.play_attack(_rng) if _model != null else 0.0
	_attack_length = maxf(length, 0.4)


func _begin_hit() -> void:
	var length := _model.play_hit() if _model != null else 0.0
	_hit_left = maxf(length, 0.35)


func _resolve_attack() -> void:
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > attack_range * 1.35:
		return
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return
	if rad_to_deg(forward.normalized().angle_to(to.normalized())) > 70.0:
		return
	var health := target.get_node_or_null("Health") as HealthComponent
	if health == null:
		health = target.find_child("Health", true, false) as HealthComponent
	if health != null:
		health.take_damage(attack_damage, global_position)
	attacked.emit(target)


func _update_senses() -> void:
	if target == null or not is_instance_valid(target):
		target = _find_player()
	if target == null:
		return
	var to := target.global_position - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var distance := flat.length()
	if distance > sight_range:
		_since_seen += 0.1
		return
	var forward := -global_transform.basis.z
	forward.y = 0.0
	var angle := rad_to_deg(forward.normalized().angle_to(flat.normalized()))
	if distance > 3.0 and angle > sight_angle * 0.5:
		_since_seen += 0.1
		return
	if not _has_line_of_sight():
		_since_seen += 0.1
		return
	_last_seen = target.global_position
	_since_seen = 0.0
	if state == State.IDLE or state == State.WANDER:
		_enter(State.ALERT)
		alerted.emit()


func _has_line_of_sight() -> bool:
	if target == null:
		return false
	var from := global_position + Vector3.UP * 1.5
	var to := target.global_position + Vector3.UP * 1.2
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _on_noise(world_position: Vector3, radius: float) -> void:
	if _dead:
		return
	var distance := global_position.distance_to(world_position)
	# A noise reaches as far as the emitter says, capped by how well this body
	# hears: a 26 m gunshot stays 26 m, a 9 m swing stays 9 m.
	if distance > minf(radius, hearing_range):
		return
	if state == State.CHASE or state == State.ATTACK:
		return
	_last_seen = world_position
	_since_seen = 0.0
	_enter(State.ALERT)
	alerted.emit()


func _find_player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _pick_wander_point() -> Vector3:
	var angle := _rng.randf_range(0.0, TAU)
	var radius := _rng.randf_range(2.0, wander_radius)
	return home_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


func _move_toward(point: Vector3, speed: float, delta: float) -> void:
	var direction := _flat(point - global_position)
	if direction.length_squared() < 0.04:
		_slow_to_stop(delta)
		return
	direction = direction.normalized()
	direction = (direction + _avoid_walls(direction) + _separation()).normalized()
	var goal := direction * speed
	velocity.x = move_toward(velocity.x, goal.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, goal.z, acceleration * delta)
	_face_direction(direction, delta)


func _slow_to_stop(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, acceleration * 1.5 * delta)
	velocity.z = move_toward(velocity.z, 0.0, acceleration * 1.5 * delta)


func _avoid_walls(direction: Vector3) -> Vector3:
	var from := global_position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 1.4, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.ZERO
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	# Slide along the wall by removing the component pointing into it.
	var slide := direction.slide(normal)
	if slide.length_squared() < 0.01:
		slide = direction.rotated(Vector3.UP, 0.9)
	return slide.normalized() * 1.2


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other in get_tree().get_nodes_in_group(&"infected"):
		if other == self or not is_instance_valid(other):
			continue
		var offset := global_position - (other as Node3D).global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.001 and distance < 1.1:
			push += offset.normalized() * (1.1 - distance) * 0.9
	return push


func _face_direction(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _on_damaged(_amount: float, _source_position: Vector3) -> void:
	if _dead:
		return
	if target == null:
		target = _find_player()
	if target != null:
		_last_seen = target.global_position
		_since_seen = 0.0
	if state != State.DEAD:
		_enter(State.HIT)


func _on_died(_source_position: Vector3) -> void:
	if not _dead:
		_enter(State.DEAD)

