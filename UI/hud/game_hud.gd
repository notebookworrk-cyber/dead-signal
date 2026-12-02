class_name GameHUD
extends CanvasLayer
## Always-on gameplay HUD.
##
## Owns everything the player reads during play: pause overlay, drone telemetry
## (battery, link quality, range, flight mode), scan progress and results, the
## interaction prompt and hold bar, the field log, the current objective and
## event toasts. It never drives gameplay; it polls DroneSystem and the
## InteractionSensor through read-only accessors and listens to ProgressState.
##
## The shader overlay is a single full-screen ColorRect, so the whole HUD costs
## one extra draw call and no textures.

const BATTERY_BAR_WIDTH := 250.0
const SIGNAL_BAR_WIDTH := 250.0
const SCAN_BAR_WIDTH := 200.0
const INTERACT_BAR_WIDTH := 200.0
const HEALTH_BAR_WIDTH := 300.0
const SIGNAL_FADE_SPEED := 2.8
const HIT_MARKER_SECONDS := 0.22

const COLOR_OK := Color(0.36, 0.88, 0.8, 1.0)
const COLOR_WARN := Color(0.94, 0.72, 0.3, 1.0)
const COLOR_BAD := Color(0.92, 0.36, 0.28, 1.0)

@onready var _status: Label = $Root/Status
@onready var _objective: Label = $Root/Objective
@onready var _ops: Label = $Root/Ops
@onready var _hint: Label = $Root/Hint
@onready var _toast: Label = $Root/Toast
@onready var _charge_badge: Label = $Root/ChargeBadge
@onready var _reticle: Control = $Root/Reticle
@onready var _drone_card: ColorRect = $Root/DroneCard
@onready var _battery_label: Label = $Root/DroneCard/BatteryLabel
@onready var _battery_track: ColorRect = $Root/DroneCard/BatteryTrack
@onready var _battery_fill: ColorRect = $Root/DroneCard/BatteryFill
@onready var _link_label: Label = $Root/DroneCard/LinkLabel
@onready var _signal_track: ColorRect = $Root/DroneCard/SignalTrack
@onready var _signal_fill: ColorRect = $Root/DroneCard/SignalFill
@onready var _mode_label: Label = $Root/DroneCard/ModeLabel
@onready var _scan_panel: Control = $Root/ScanPanel
@onready var _scan_prompt: Label = $Root/ScanPanel/Prompt
@onready var _scan_bar: ColorRect = $Root/ScanPanel/Bar
@onready var _scan_fill: ColorRect = $Root/ScanPanel/Bar/Fill
@onready var _interact_panel: Control = $Root/InteractPanel
@onready var _interact_prompt: Label = $Root/InteractPanel/Prompt
@onready var _interact_bar: ColorRect = $Root/InteractPanel/Bar
@onready var _interact_fill: ColorRect = $Root/InteractPanel/Bar/Fill
@onready var _log_panel: Control = $Root/LogPanel
@onready var _log_text: RichTextLabel = $Root/LogPanel/Text
@onready var _discovery: ColorRect = $Root/Discovery
@onready var _discovery_title: Label = $Root/Discovery/Title
@onready var _discovery_detail: Label = $Root/Discovery/Detail
@onready var _pause_panel: Control = $Root/PausePanel
@onready var _static: ColorRect = $SignalOverlay
@onready var _crosshair: Control = $Root/Combat/Crosshair
@onready var _hit_marker: Label = $Root/Combat/HitMarker
@onready var _health_label: Label = $Root/Combat/HealthLabel
@onready var _health_fill: ColorRect = $Root/Combat/HealthTrack/HealthFill
@onready var _weapon_label: Label = $Root/Combat/WeaponLabel
@onready var _ammo_label: Label = $Root/Combat/AmmoLabel
@onready var _damage_flash: ColorRect = $Root/DamageFlash
@onready var _death_panel: Control = $Root/DeathPanel

var _system: DroneSystem = null
var _interaction: InteractionSensor = null
var _static_material: ShaderMaterial = null
var _signal_intensity: float = 0.0
var _toast_tween: Tween = null
var _discovery_tween: Tween = null
var _scan_status: String = ""
var _scan_status_timer: float = 0.0
var _log_visible: bool = false
var _combat: PlayerCombat = null
var _hit_marker_left: float = 0.0
var _damage_flash_left: float = 0.0
var _flash_strength: float = 0.0
var _health_ratio: float = 1.0
var _signal_hud = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"game_hud")
	_pause_panel.visible = false
	_drone_card.visible = false
	_scan_panel.visible = false
	_reticle.visible = false
	_charge_badge.visible = false
	_interact_panel.visible = false
	_log_panel.visible = false
	_toast.modulate.a = 0.0
	_discovery.modulate.a = 0.0
	_battery_fill.size = Vector2(BATTERY_BAR_WIDTH, _battery_fill.size.y)
	_signal_fill.size = Vector2(SIGNAL_BAR_WIDTH, _signal_fill.size.y)
	_scan_fill.size = Vector2(0.0, _scan_fill.size.y)
	_interact_fill.size = Vector2(0.0, _interact_fill.size.y)
	_health_fill.size = Vector2(HEALTH_BAR_WIDTH, _health_fill.size.y)
	_crosshair.visible = false
	_hit_marker.visible = false
	_death_panel.visible = false
	_damage_flash.color.a = 0.0
	_ammo_label.text = ""
	_weapon_label.text = ""
	var material := _static.material
	if material != null:
		_static_material = material.duplicate() as ShaderMaterial
		_static.material = _static_material
		_static_material.set_shader_parameter("intensity", 0.0)
	GameManager.state_changed.connect(_on_state_changed)
	ProgressState.flag_changed.connect(_on_flag_changed)
	ProgressState.log_read.connect(_on_log_read)
	ProgressState.notice.connect(_on_notice)
	call_deferred(&"_bind_interaction")
	call_deferred(&"_bind_combat")
	_refresh_log()
	_update_objective()
	
	# Instantiate SignalHUD
	var signal_hud_scene := load("res://UI/hud/signal_hud/signal_hud.tscn") as PackedScene
	if signal_hud_scene != null:
		_signal_hud = signal_hud_scene.instantiate()
		add_child(_signal_hud)


func _bind_combat() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node
	if player == null:
		return
	var combat := player.get_node_or_null("Combat") as PlayerCombat
	if combat != null:
		bind_combat(combat)


func _bind_interaction() -> void:
	_interaction = get_tree().get_first_node_in_group(&"interaction_sensors") as InteractionSensor


## DroneSystem calls this once on boot.
func bind_drone(system: DroneSystem) -> void:
	_system = system


## PlayerCombat calls this once on boot. Everything combat-related in the HUD is
## driven from these signals, so the HUD never polls the player.
func bind_combat(combat: PlayerCombat) -> void:
	_combat = combat
	combat.health_changed.connect(_on_health_changed)
	combat.weapon_changed.connect(_on_weapon_changed)
	combat.ammo_changed.connect(_on_ammo_changed)
	combat.hit_confirmed.connect(_on_hit_confirmed)
	combat.damage_taken.connect(_on_damage_taken)
	combat.died.connect(_on_player_died)
	if combat.health != null:
		_on_health_changed(combat.health.current_health, combat.health.max_health)
	_on_weapon_changed(combat.pistol if combat.pistol != null else combat.melee)


func _process(delta: float) -> void:
	_update_combat_feedback(delta)
	_update_interaction()
	if _system == null:
		return
	_update_static(delta)
	var deployed := _system.is_deployed()
	if not deployed:
		_update_charge_badge()
		return
	_charge_badge.visible = false
	_update_telemetry()
	_update_scan_feedback(delta)


func _update_interaction() -> void:
	var show := _interaction != null \
		and GameManager.state == GameManager.State.PLAYING \
		and GameManager.control_mode == GameManager.ControlMode.ON_FOOT \
		and _interaction.has_focus()
	_interact_panel.visible = show
	if not show:
		return
	var blocked := _interaction.focus_blocked()
	_interact_prompt.text = "E   " + _interaction.focus_prompt()
	_interact_prompt.modulate = COLOR_WARN if blocked else Color(0.82, 0.97, 0.93, 1.0)
	var needs_hold := _interaction.focus_hold_seconds() > 0.0 and not blocked
	_interact_bar.visible = needs_hold
	_interact_fill.size = Vector2(INTERACT_BAR_WIDTH * _interaction.hold_ratio(), _interact_fill.size.y)


func _update_static(delta: float) -> void:
	if _static_material == null:
		return
	var target := _system.signal_quality() * 0.95 if _system.is_deployed() else 0.0
	_signal_intensity = lerp(_signal_intensity, target, 1.0 - exp(-SIGNAL_FADE_SPEED * delta))
	_static_material.set_shader_parameter("intensity", clampf(_signal_intensity, 0.0, 0.95))


func _update_telemetry() -> void:
	var ratio := _system.battery_ratio()
	_battery_fill.size = Vector2(BATTERY_BAR_WIDTH * ratio, _battery_fill.size.y)
	_battery_fill.color = _quality_color(ratio, 0.5, 0.22)
	_battery_track.color = Color(0.08, 0.13, 0.13, 0.9)
	_battery_label.text = "BATTERY  %d%%" % roundi(ratio * 100.0)

	var link := clampf(1.0 - _system.signal_quality(), 0.0, 1.0)
	_signal_fill.size = Vector2(SIGNAL_BAR_WIDTH * link, _signal_fill.size.y)
	_signal_fill.color = _quality_color(link, 0.45, 0.2)
	_link_label.text = "LINK  %d%%   ·   %.1f m" % [roundi(link * 100.0), _system.current_range()]
	_mode_label.text = "FOLLOW MODE" if _system.is_following() else "EXPLORATION MODE"


func _update_scan_feedback(delta: float) -> void:
	if _system.is_scanning():
		_scan_status_timer = 0.0
		_scan_prompt.text = "SCANNING"
		_scan_prompt.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_scan_bar.visible = true
		_scan_fill.size = Vector2(SCAN_BAR_WIDTH * _system.scan_progress(), _scan_fill.size.y)
		return

	_scan_bar.visible = false
	if _scan_status_timer > 0.0:
		_scan_status_timer -= delta
		_scan_prompt.text = _scan_status
		_scan_prompt.modulate = Color(1.0, 0.78, 0.42, 0.95)
	elif _system.is_scan_ready():
		_scan_prompt.text = "R  ·  SCAN FOR SIGNALS"
		_scan_prompt.modulate = Color(0.62, 0.95, 0.89, 0.9)
	else:
		_scan_prompt.text = "SCANNER RECHARGING"
		_scan_prompt.modulate = Color(0.55, 0.65, 0.63, 0.8)


func _update_charge_badge() -> void:
	var charging := _system.is_charging()
	_charge_badge.visible = charging
	if charging:
		_charge_badge.text = "DRONE RECHARGING  ·  %d%%" % roundi(_system.battery_ratio() * 100.0)


func _quality_color(value: float, warn: float, bad: float) -> Color:
	if value <= bad:
		return COLOR_BAD
	if value <= warn:
		return COLOR_WARN
	return COLOR_OK


# --- Mode + feedback API ----------------------------------------------------

func set_drone_mode(active: bool) -> void:
	_drone_card.visible = active
	_scan_panel.visible = active
	_reticle.visible = active
	_status.text = "DEAD SIGNAL\n" + ("SCOUT DRONE LINK" if active else "ON FOOT")
	if active:
		_ops.text = "F  recall drone\nR  scan\nE  follow / explore\nShift  boost\nSpace / Ctrl  altitude"
		_hint.text = "WASD fly  ·  Space / Ctrl altitude  ·  Shift boost  ·  R scan  ·  E follow  ·  F recall"
	else:
		_ops.text = "F  deploy drone\nE  interact\nTab  field log\nEsc  pause\nF3  debug overlay"
		_hint.text = "WASD move  ·  Shift run  ·  Space jump  ·  E interact  ·  Tab log  ·  F drone  ·  Esc pause"
	if not active:
		_scan_status = ""
		_scan_status_timer = 0.0


func set_scan_state(text: String, scanning: bool) -> void:
	_scan_status = text
	_scan_status_timer = 0.0 if scanning else 3.0


func show_toast(text: String, seconds: float = 3.0) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(maxf(seconds - 0.6, 0.1))
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func show_discovery(title: String, detail: String) -> void:
	_discovery_title.text = title
	_discovery_detail.text = detail
	if _discovery_tween != null and _discovery_tween.is_valid():
		_discovery_tween.kill()
	_discovery.modulate.a = 0.0
	_discovery_tween = create_tween()
	_discovery_tween.tween_property(_discovery, "modulate:a", 1.0, 0.18)
	_discovery_tween.tween_interval(6.0)
	_discovery_tween.tween_property(_discovery, "modulate:a", 0.0, 0.8)


func is_log_visible() -> bool:
	return _log_visible


# --- Progress feedback ------------------------------------------------------

func _on_flag_changed(_flag: StringName, _value: bool) -> void:
	_update_objective()


func _on_log_read(log: Dictionary) -> void:
	_refresh_log()
	var title := String(log.get("title", "LOG"))
	show_toast("LOG RECOVERED  ·  %s" % title, 3.2)


func _on_notice(text: String, seconds: float) -> void:
	show_toast(text, seconds)


func _update_objective() -> void:
	if ProgressState.has_flag(&"power_restored"):
		_objective.text = "OBJECTIVE  ·  DISTRICT FEED RESTORED"
		_objective.modulate = Color(0.45, 0.95, 0.78, 0.95)
	elif not ProgressState.has_flag(&"shed_code_known"):
		_objective.text = "OBJECTIVE  ·  SEARCH THE DOCK TERMINAL"
		_objective.modulate = Color(0.9, 0.76, 0.45, 0.92)
	elif not ProgressState.has_flag(&"shed_terminal_read"):
		_objective.text = "OBJECTIVE  ·  READ THE RELAY SHED TERMINAL"
		_objective.modulate = Color(0.9, 0.76, 0.45, 0.92)
	elif not ProgressState.has_flag(&"feeder_map"):
		_objective.text = "OBJECTIVE  ·  SCAN THE SUBSTATION BREAKER"
		_objective.modulate = Color(0.9, 0.76, 0.45, 0.92)
	else:
		_objective.text = "OBJECTIVE  ·  THROW BREAKERS 3 · 1 · 4 · 2"
		_objective.modulate = Color(0.9, 0.76, 0.45, 0.92)


func _refresh_log() -> void:
	var entries := ProgressState.logs()
	if entries.is_empty():
		_log_text.text = "[i]No logs recovered yet. Search terminals and scan signals.[/i]"
		return
	var text := ""
	for entry: Dictionary in entries:
		text += "[color=#6fe3d6]%s[/color]\n%s\n\n" % [
			String(entry.get("title", "LOG")),
			String(entry.get("body", "")),
		]
	_log_text.text = text


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if InputGuard.event_is_phantom(event):
		return
	if event.is_action_pressed(&"objectives") and GameManager.state == GameManager.State.PLAYING:
		_set_log_visible(not _log_visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause_game") and _log_visible:
		_set_log_visible(false)
		get_viewport().set_input_as_handled()


func _set_log_visible(value: bool) -> void:
	_log_visible = value
	_log_panel.visible = value
	if value:
		_refresh_log()


func _on_state_changed(new_state: int) -> void:
	_pause_panel.visible = new_state == GameManager.State.PAUSED
	if new_state != GameManager.State.PLAYING and _log_visible:
		_set_log_visible(false)


# --- Combat ------------------------------------------------------------------

func _update_combat_feedback(delta: float) -> void:
	if _hit_marker_left > 0.0:
		_hit_marker_left -= delta
		_hit_marker.visible = _hit_marker_left > 0.0
	if _damage_flash_left > 0.0:
		_damage_flash_left = maxf(_damage_flash_left - delta, 0.0)
		_damage_flash.color.a = _flash_strength * (_damage_flash_left / 0.45)
	else:
		_damage_flash.color.a = 0.0
	if _combat != null:
		var on_foot := GameManager.control_mode == GameManager.ControlMode.ON_FOOT
		var alive := _combat.health == null or not _combat.health.dead
		_crosshair.visible = on_foot and alive
		_crosshair.scale = Vector2.ONE * (0.78 if _combat.pistol != null and _combat.pistol.is_reloading() else 1.0)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_ratio = 0.0 if maximum <= 0.0 else clampf(current / maximum, 0.0, 1.0)
	_health_fill.size = Vector2(HEALTH_BAR_WIDTH * _health_ratio, _health_fill.size.y)
	_health_fill.color = COLOR_OK if _health_ratio > 0.5 \
		else (COLOR_WARN if _health_ratio > 0.25 else COLOR_BAD)
	_health_label.text = "CONDITION %d" % roundi(current)


func _on_weapon_changed(weapon: Weapon) -> void:
	if weapon == null:
		_weapon_label.text = ""
		_ammo_label.text = ""
		return
	_weapon_label.text = weapon.display_name.to_upper()
	if weapon.uses_ammo:
		_ammo_label.text = "%d / %d" % [weapon.magazine, weapon.reserve]
	else:
		_ammo_label.text = "READY"


func _on_ammo_changed(magazine: int, reserve: int) -> void:
	var weapon := _combat.pistol if _combat != null else null
	if weapon == null or not weapon.uses_ammo:
		_ammo_label.text = "READY"
		return
	_ammo_label.text = "%d / %d" % [magazine, reserve]
	_ammo_label.modulate = Color(1.0, 0.55, 0.42) if magazine == 0 else Color.WHITE


func _on_hit_confirmed(_amount: float) -> void:
	_hit_marker_left = HIT_MARKER_SECONDS
	_hit_marker.visible = true


func _on_damage_taken(amount: float, _source_position: Vector3) -> void:
	_flash_strength = clampf(0.16 + amount / 90.0, 0.16, 0.5)
	_damage_flash_left = 0.45


func _on_player_died() -> void:
	_death_panel.visible = true
	_crosshair.visible = false
