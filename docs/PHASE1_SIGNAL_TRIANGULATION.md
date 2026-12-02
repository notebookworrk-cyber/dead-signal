# Phase 1 Specification: Signal Triangulation Core Loop

**Target**: Playable 20-minute loop — deploy → scan 3 terminals → narrow extract → extract wins
**Timeline**: 3 weeks
**Branch**: `phase1-signal-core`

---

## 1. Core Concept

The district went dark. A repeating broadcast pulses from somewhere in the ruins.
You have a **signal analyzer** (HUD meter) and a **drone** (remote scanner).
Each terminal you scan narrows the search radius. When the radius is small enough,
an **extraction point** spawns. Reach it before the storm/horde/blackout cuts you off.

---

## 2. New Systems

### 2.1 SignalAnalyzer (Autoload)
```gdscript
# res://core/signal_analyzer/signal_analyzer.gd
# Autoloaded as SignalAnalyzer

signal search_radius_changed(radius: float)
signal sector_cleared(sector_id: StringName)
signal extract_ready(extract_position: Vector3)
signal signal_strength_updated(strength: float, direction: Vector3)

# State
var _source_position: Vector3
var _search_radius: float = 500.0  # meters, starts district-wide
var _terminals_scanned: int = 0
var _required_terminals: int = 3
var _extract_spawned: bool = false
var _sector_states: Dictionary = {}  # sector_id -> {cleared: bool, noise_level: float}

func _ready() -> void:
    _pick_source_position()
    _calculate_initial_direction()

func scan_terminal(sector_id: StringName, terminal_position: Vector3) -> void:
    _terminals_scanned += 1
    _narrow_search_radius(terminal_position)
    _sector_states[sector_id].cleared = true
    sector_cleared.emit(sector_id)
    if _terminals_scanned >= _required_terminals and not _extract_spawned:
        _spawn_extract_point()

func _narrow_search_radius(terminal_pos: Vector3) -> void:
    # Each terminal reduces radius by ~60%, centered on source
    var to_source := (_source_position - terminal_pos).length()
    _search_radius = maxf(_search_radius * 0.4, to_source * 0.5)
    search_radius_changed.emit(_search_radius)

func get_signal_strength_at(position: Vector3) -> float:
    # Inverse square falloff, clamped 0-1
    var dist := (position - _source_position).length()
    return clampf(1.0 - dist / _search_radius, 0.0, 1.0)

func get_signal_direction_at(position: Vector3) -> Vector3:
    return (_source_position - position).normalized()
```

### 2.2 Terminal (Interactable)
```gdscript
# res://systems/interactions/signal_terminal.gd
# Extends InteractionBase

@export var sector_id: StringName
@export var scan_duration: float = 3.0
@export var noise_radius: float = 15.0  # scanning makes noise

signal scan_complete(sector_id: StringName, position: Vector3)

func _on_interact_start(player: Node3D) -> void:
    # Start scan progress bar, emit noise event
    NoiseSystem.emit_noise(global_position, noise_radius)
    _scan_tween = create_tween()
    _scan_tween.tween_property(_progress_bar, "value", 1.0, scan_duration)
    _scan_tween.finished.connect(_on_scan_finished.bind(player))

func _on_scan_finished(player: Node3D) -> void:
    scan_complete.emit(sector_id, global_position)
    SignalAnalyzer.scan_terminal(sector_id, global_position)
    # Reveal log entry, play audio log
    FieldLog.add_entry(sector_id)
```

### 2.3 ExtractPoint (Spawnable)
```gdscript
# res://world/extract_point.gd
# Spawned by SignalAnalyzer when 3 terminals scanned

@export var activation_radius: float = 3.0
@export var hold_duration: float = 5.0  # seconds in zone to extract

signal extraction_started
signal extraction_progress(progress: float)
signal extraction_complete

func _on_body_entered(body: Node3D) -> void:
    if body.is_in_group("player"):
        _player_in_zone = true
        _start_extraction()

func _start_extraction() -> void:
    extraction_started.emit()
    _extract_tween = create_tween()
    _extract_tween.tween_property(_progress_ring, "progress", 1.0, hold_duration)
    _extract_tween.finished.connect(_on_extraction_complete)

func _on_extraction_complete() -> void:
    extraction_complete.emit()
    GameManager.set_state(GameManager.State.MENU)  # Return to menu with run summary
```

### 2.4 SignalHUD (UI)
```gdscript
# res://UI/hud/signal_hud.gd
# Part of GameHUD

@onready var _strength_meter: ProgressBar = $SignalMeter/Strength
@onready var _direction_arrow: TextureRect = $SignalMeter/Direction
@onready var _radius_label: Label = $SignalMeter/Radius
@onready var _terminals_label: Label = $SignalMeter/Terminals

func _ready() -> void:
    SignalAnalyzer.search_radius_changed.connect(_on_radius_changed)
    SignalAnalyzer.signal_strength_updated.connect(_on_strength_updated)
    SignalAnalyzer.sector_cleared.connect(_on_sector_cleared)
    SignalAnalyzer.extract_ready.connect(_on_extract_ready)

func _process(delta: float) -> void:
    if GameManager.has_player():
        var player := GameManager.get_player()
        var strength := SignalAnalyzer.get_signal_strength_at(player.global_position)
        var direction := SignalAnalyzer.get_signal_direction_at(player.global_position)
        _update_meter(strength, direction)

func _update_meter(strength: float, direction: Vector3) -> void:
    _strength_meter.value = strength * 100
    # Rotate arrow to point toward source (project to horizontal)
    var yaw := atan2(direction.x, direction.z)
    _direction_arrow.rotation = yaw
```

---

## 3. District Setup

### 3.1 Terminal Placement (3 per seed)
| Sector | Terminal Location | Narrative Hook |
|--------|-------------------|----------------|
| Armoury | Comms room, 2nd floor | "Relay damaged — manual alignment needed" |
| Clinic | Basement server rack | "Patient zero's vitals still transmitting" |
| Cistern | Pump control station | "Water flow modulates carrier wave" |
| Village | Church bell tower | "Bell rings at signal frequency" |
| Fuel Depot | Tanker manifest terminal | "Manifest lists 'Signal Amplifier' cargo" |

**Daily seed** picks 3 of 5, positions fixed per seed.

### 3.2 Extract Spawn Logic
- Spawns at nearest valid navmesh point to `_source_position`
- Must be >50m from any terminal
- Must have clear line of sight to sky (helicopter extract)
- Marked on map + HUD when ready

---

## 4. Daily Seed Format

```json
// res://saves/daily_seed_20261112.tres
{
  "date": "2026-11-12",
  "seed": 3487219,
  "terminals": ["armoury_comms", "clinic_basement", "village_bell"],
  "source_position": [142.3, 12.0, -87.6],
  "extract_position": [138.0, 15.0, -92.0],
  "weather_seed": 0.73,
  "infected_seed": 0.41
}
```

Loaded by `DailyRunManager` (new autoload) on NEW EXPEDITION.

---

## 5. Tests (Headless, Added to Smoke Suite)

```gdscript
# res://tests/smoke_test.gd additions

func _test_signal_triangulation_core() -> void:
    # 1. Boot menu -> NEW EXPEDITION -> world loads
    await _boot_world()
    
    # 2. Verify SignalAnalyzer autoload exists and has source
    _check(SignalAnalyzer != null, "SignalAnalyzer autoload exists")
    _check(SignalAnalyzer._search_radius > 0, "Initial search radius set")
    
    # 3. Find and scan terminal 1
    var term1 := _find_terminal("armoury_comms")
    _interact_with(term1)
    await _wait_for_signal(sector_cleared)
    _check(SignalAnalyzer._terminals_scanned == 1, "Terminal 1 scanned")
    _check(SignalAnalyzer._search_radius < 500.0, "Radius narrowed after scan 1")
    
    # 4. Scan terminal 2
    var term2 := _find_terminal("clinic_basement")
    _interact_with(term2)
    await _wait_for_signal(sector_cleared)
    _check(SignalAnalyzer._terminals_scanned == 2, "Terminal 2 scanned")
    
    # 5. Scan terminal 3 -> extract spawns
    var term3 := _find_terminal("village_bell")
    _interact_with(term3)
    await _wait_for_signal(extract_ready)
    _check(SignalAnalyzer._extract_spawned == true, "Extract point spawned")
    
    # 6. Move to extract, hold -> win
    var extract := _find_extract_point()
    _player.global_position = extract.global_position
    await _wait_for_signal(extraction_complete)
    _check(GameManager.state == GameManager.State.MENU, "Returned to menu on extract")
    
    print("CORE_LOOP_PASS: Full triangulation -> extract completed")

func _test_daily_seed_deterministic() -> void:
    var seed1 := DailyRunManager.generate_seed("2026-11-12")
    var seed2 := DailyRunManager.generate_seed("2026-11-12")
    _check(seed1 == seed2, "Daily seed deterministic for same date")
    
    var seed3 := DailyRunManager.generate_seed("2026-11-13")
    _check(seed1 != seed3, "Daily seed differs per date")
```

---

## 6. File Structure (New Files)

```
core/
  signal_analyzer/
    signal_analyzer.gd          # Autoload
    signal_analyzer.tscn        # (empty, just for autoload registration)
  daily_run/
    daily_run_manager.gd        # Autoload
    daily_seed.tres             # Resource format

systems/
  interactions/
    signal_terminal.gd          # Terminal interaction
    signal_terminal.tscn        # Terminal scene (interactable + log trigger)

world/
  extract_point.gd              # Extract zone
  extract_point.tscn            # Visual: smoke flare + progress ring

UI/
  hud/
    signal_hud.gd               # Signal meter component
    signal_hud.tscn             # UI scene (ProgressBar + arrow + labels)

tests/
  core_loop_test.tscn           # Headless full-loop test
  core_loop_test.gd             # Test script
```

---

## 7. Integration Points (Existing Code)

| Existing System | Hook |
|-----------------|------|
| `ProgressState` | Save `_terminals_scanned`, `_search_radius`, `_source_position` |
| `SaveSystem` | Persist daily seed + run state |
| `GameManager` | `register_player` → SignalAnalyzer gets player ref for HUD |
| `NoiseSystem` | Terminal scan emits noise (already exists) |
| `FieldLog` | Terminal scan adds entry (already exists) |
| `InteractionSensor` | Terminal uses existing interaction system |
| `GameHUD` | SignalHUD added as child |

---

## 8. Acceptance Criteria

- [ ] `core_loop_test.tscn` passes headless (FULL_LOOP_PASS)
- [ ] Menu → NEW EXPEDITION → 3 terminals → extract → menu with summary
- [ ] Signal HUD shows strength + direction, updates in real-time
- [ ] Daily seed deterministic per date, different per date
- [ ] Smoke suite still 399+ passing (new tests add ~5 checks)
- [ ] No regressions: movement, combat, drone, menu all work

---

## 9. Implementation Order

| Step | Task | Est. Time |
|------|------|-----------|
| 1 | SignalAnalyzer autoload + resource | 2h |
| 2 | DailyRunManager + seed resource | 1h |
| 3 | SignalTerminal scene + interaction | 3h |
| 4 | ExtractPoint scene | 2h |
| 5 | SignalHUD + GameHUD integration | 2h |
| 6 | Place 5 terminals in district (Armoury, Clinic, Cistern, Village, Fuel) | 2h |
| 7 | Wire extract spawn logic in SignalAnalyzer | 1h |
| 8 | Save/load integration (ProgressState) | 2h |
| 9 | Core loop test + smoke test additions | 3h |
| 10 | Polish: audio logs, visual feedback, HUD animations | 3h |
| **Total** | | **~21h** |

---

## 10. Godot Skills to Read First

- `godot-gdscript` — autoload patterns, signals
- `godot-signals-groups` — cross-system communication
- `godot-ui-control` — ProgressBar, TextureRect rotation, HUD layout
- `godot-nodes-scenes` — scene instancing, spawn logic
- `godot-resources` — `.tres` seed format, Resource loading
- `godot-gdscript-headless-testing` — test patterns
- `level-design` — terminal placement, extract validation
- `game-ui-ux` — signal meter readability, direction arrow