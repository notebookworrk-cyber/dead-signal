# TECHNICAL ARCHITECTURE — DEAD SIGNAL

## 1. Constraints

| | |
| --- | --- |
| Engine | Godot 4.7.2 stable |
| Renderer | GL Compatibility (`gl_compatibility`) |
| CPU | Intel i7-6500U, 2 cores / 4 threads |
| GPU | GeForce 940M 4 GB (Optimus), Intel HD 520 fallback |
| RAM | 8 GB |
| Display | 1920×1080 panel, game renders at 1280×720 |
| Input | Keyboard/mouse primary, gamepad mapped from day one |

Everything below is chosen for that hardware first. Vulkan/Forward+ features
(SSAO, SDFGI, volumetric fog, high-quality shadows) are deliberately off. Quality
presets raise shadow resolution and MSAA only.

## 2. Module map

```
core/
  game_manager/    run state, checkpoint, quality presets      (autoload)
  save_system/     ConfigFile settings + progress records      (autoload)
  progress_state/  flags, logs and signal records, persisted   (autoload)
  audio_manager/   bus layout, UI pool, positional one-shots   (autoload)
  scene_manager/   fade transitions, known-scene registry      (autoload)
  input_guard/     phantom-joypad filter for gameplay input     (static helper)
player/
  controller/      CharacterBody3D movement, sprint/crouch/jump, aim stance
  camera/          top-level orbit rig, SpringArm3D collision, aim rig, recoil
  animation/       clip selection for the rigged DS_Player_Male, UAL merge
  combat/          Weapon base, hitscan pistol, melee swing, PlayerCombat
  player.tscn      player assembly; hosts InteractionSensor, Health, Combat
enemies/
  infected/        Infected CharacterBody3D FSM + InfectedModel clip adapter
  infected/variants/  nine per-model variant scenes (DS bodies + PSX monsters)
drone/
  drone_system.gd  deploy/recall, battery, range, camera hand-off, HUD wiring
  controller/      CharacterBody3D flight, rotors, follow mode
  camera/          top-level chase rig, SpringArm3D collision
  scanning/        cone scan, line of sight, pulse VFX, scan targets
  battery/         charge, drain, low warning
world/
  main.tscn        environment, lighting, ground, bounds, spawn, drones, HUD,
                   both encounters, ambient cast, medkits, South Yard sign
  environments/    DistrictBuilder + JSON layouts (+ MultiMesh batching, LOD,
                   authored-collider alignment)
  enemies/         Encounter: ring spawn, ground snap, variant pool, death tracking
  ambient/         AmbientActor + AmbientPopulation table (16 non-combat roles)
  props/           relay_shed, pump_house, industrial_hall (procedural interiors),
                   factory_hall, warehouse_bay, streetlight_bank, road tile,
                   medkit pickup
  lighting/        environment/sun/fill wiring for the weather system
  weather/         WeatherSystem presets, rain/lightning, InteriorZone
  audio/           WorldAudio ambience beds, thunder, drip/spark one-shots
systems/
  combat/          HealthComponent shared by player and infected, HealthPickup
  interactions/    Interactable, sensor, door, terminal, breaker panel/lever,
                   cabinet shutter, powered light
UI/hud/            GameHUD (always on, includes the combat subtree) + DevHUD (F3)
shaders/           ground.gdshader, vegetation.gdshader, signal_static.gdshader
assets/            imported models, font, generated audio, characters,
                   universal + retargeted animation libraries
tests/             smoke_test, capture, perf_probe, combat_probe, anim probes
tools/             retarget_ual, dump_clip, dump_source_clip, asset_audit,
                   inspect_model, audio_gen
documentation/     asset_catalog.json and design docs
```

Five autoloads only. Each has a single responsibility and no gameplay logic that
belongs to a scene. Additional singletons are not planned without a concrete
need.

## 3. Runtime flow

```
Boot
 └─ GameManager(autoload) state=BOOT
 └─ SaveSystem loads user://dead_signal.cfg
 └─ ProgressState loads the `world` progress record (flags/logs/signals)
 └─ AudioManager builds Music/SFX/UI buses and a 6-player UI pool
 └─ SceneManager creates the fade CanvasLayer
Main scene
 └─ World._ready: place player at PlayerSpawn, register checkpoint,
                  apply saved quality preset, capture mouse
 └─ DistrictBuilder._ready: read district_01.json, instantiate geometry,
                            keep authored collision, AABB only as fallback
 └─ RelayShed._ready: build the 8x8 m shell, door, terminal, cabinet and lamps;
                     restore the open/powered state if already solved
 └─ Player._ready: register with GameManager, bind camera rig
 └─ CameraRig._ready: read settings, bind player, set current camera
 └─ GameHUD._ready: bind DroneSystem + InteractionSensor, hide drone-only
                   panels, refresh the field log and objective
 └─ DroneSystem._ready: bind player/drone/dock/HUD, build blend camera,
                        connect scanner signals, force ON_FOOT
```

Frame loop: input → `PlayerController._physics_process` (input, gravity,
horizontal accel, jump, `move_and_slide`, landing, animation, state signal) →
`InteractionSensor._process` (chest ray, focus, single-press/hold routing) →
`DroneSystem._process` (battery, range, auto-recall, dock recharge) → the active
camera `_process` (gamepad look, eased follow; mouse look is event-driven) →
`GameHUD._process` (telemetry, scan prompt, interaction prompt, static overlay) →
DevHUD `_process` when enabled.

Input routing: `GameManager.control_mode` decides who reads movement/look. The
player controller, third-person camera and drone camera all check it, so both
actors can stay alive without fighting over the mouse or WASD. `DroneSystem` owns
deploy/recall and scan/follow input because it is the only node that knows whether
the drone is actually deployed.

## 4. Key decisions

### 4.1 Data-driven district layout
`district_01.json` is the level-design source of truth. `DistrictBuilder`
interprets entry kinds:

| kind | meaning |
| --- | --- |
| `model` | one instance at `pos`, `rot`, `scale`, optional `collide`, `tint` |
| `line` | repeated instance from `from` to `to` at `step` (roads, fences, poles) |
| `ring` | instances on a circle (`center`, `radius`, `count`, jitter, seed) |
| `scatter` | seeded points in a disc with an optional empty centre |
| `patch` | flat coloured plane for ground variation |

Why: a 400-instance hand-authored `.tscn` is unreadable and painful to diff.
JSON keeps placements reviewable, lets tests validate every referenced scene, and
allows the level to be tuned without the editor. Cost: no editor gizmos for
placement (mitigated by capture screenshots) and runtime build (~200 ms once).

Deterministic seeds mean the ring/scatter vegetation is identical every run.

### 4.2 Collision: authored shapes first, AABB only as fallback
Entries with `"collide": true` need a physical body. Almost every project GLB already
ships authored collision, authored as `-col` / `-convcol` / `-convcolonly` meshes,
which Godot's importer turns into a `StaticBody3D` with one shape per source mesh.
`DistrictBuilder._add_box_collision()` therefore checks for an existing
`CollisionShape3D` (`_has_authored_collision`) and returns without adding anything,
so the real footprints survive. Only models without authored collision get the
merged-AABB `BoxShape3D` fallback, sized from the local AABB with the instance's yaw
and scale.

Why: the merged box is a blockout approximation. On a lattice tower, a gantry or an
L-shaped building it fills the gaps the player is supposed to walk through — that
was the invisible wall around the water tower and radio tower, and the same
over-collision applied to trees, crates, containers, barriers and cars. The relay
shed, pump-house annex and industrial halls are still assembled at runtime from
modular pieces and use generated boxes per wall/prop; that geometry is box-shaped by
design.

Authored collision is not always centred on the mesh: several hero GLBs were
exported with a pivot that is a metre or two off the visible footprint, so the body
blocked empty air beside the building and the player could walk into the wall. On
every `.glb` instance, `_align_authored_collision()` compares the merged collider
AABB against the merged mesh AABB in instance-local space and shifts the collider
**bodies** horizontally by the difference when it exceeds 0.75 m. It never moves Y
(tree colliders deliberately cover only the trunk) and never moves the shared model
root, because the mesh is a sibling of the body in the imported scene. Four hero
buildings needed it (warehouse, workshop, storage depot, utility building); their
residual offset is now under 0.45 m and the smoke test asserts it.

### 4.3 Rigged player character
The player model is `assets/characters/player/male/DS_Player_Male.glb`: 18,638
triangles, 9 materials, 22 bones and 16 named clips (idle, breathing, walk, jog, run,
turn left/right, look around, crouch, crouch-walk, stand up, interact, inspect,
stagger, fall, get up). Godot's importer exposes it as a `Skeleton3D` with a skinned
`MeshInstance3D` and an `AnimationPlayer`, so no runtime retargeting is needed.

`player_model.gd` is an adapter, not an animator: it maps ground speed, grounded,
crouched and sprinting to a clip, crossfades with `blend_seconds`, marks the looping
clips (`Idle`, `Breathing`, `Walking`, `Jogging`, `Running`, `CrouchWalking`,
`LookingAround`, `InspectingObject`), and scales `speed_scale` so stride length
tracks actual movement speed. `update_locomotion()` and `current_clip()` keep the
controller's contract unchanged.

The `Character` node carries a 180° yaw in `player_model.tscn` because the GLB is
authored facing +Z while Godot's forward is -Z. The controller still turns the whole
model root toward travel direction and the capsule owns collision, so the visual and
physical bodies stay independent.

The library is modelled and skinned in a **52° A-pose** and its clips only key small
upper-arm offsets (the idle clip adds about 2°). Played as imported, the explorer
stands and walks with his arms out. `player_model.gd` therefore bakes a constant
shoulder drop (`left_arm_drop` -28°, `right_arm_drop` +28° about each upper arm's
local Z) into a duplicated copy of every clip on load. Existing arm rotation tracks
get the offset appended to every key; clips without an arm track get a constant
track so the arms cannot snap back to the bind pose. This is done once at load, not
per frame, so it costs nothing at runtime. Setting both exports to 0 disables it.

The rest of the library is now placed. Six survivors, the four looter faction
models, the female explorer body and five animals run as non-combat
`AmbientActor`s (§4.27); the six DS infected bodies and four PSX monsters run as
combat variants (§4.25). The DS bodies all share the same 16-clip animation set;
the PSX monsters use their own skeletons and resolve their clip names with
fallbacks.

### 4.4 Camera outside the character transform
`CameraRig` is marked `top_level = true`. The character can snap its facing
instantly; the camera eases toward the player position and is never rotated by the
character. Pitch lives on the `SpringArm3D`, so wall collision shortens the arm on
the pitched axis. Mouse input is applied raw; smoothing is only positional.

### 4.5 Autoloads vs. scene nodes
Autoloads own state that must survive scene changes (settings, checkpoints, audio
buses, transitions). Anything with a world position (player, drone, interactables,
AI) is a scene node. Systems communicate through signals exposed by their owner
(`footstep`, `jumped`, `state_changed`, `checkpoint_reached`, `settings_changed`).

### 4.6 Quality presets
`GameManager.set_quality_preset("low"|"medium"|"high")` is the single place that
touches renderer settings. Low: 1024 shadow atlas, no MSAA. Medium: 2048, no MSAA.
High: 4096, 2× MSAA. The settings screen (M6) will call this and persist the
choice through SaveSystem. Presets do not enable expensive effects that the
baseline cannot afford.

### 4.7 Drone as a gated CharacterBody3D
`ScoutDrone` is a `CharacterBody3D`, not a rigid body. Hovering needs direct,
predictable velocity control; a custom `move_toward` accel model gives that without
tuning mass, damping and angular drag. The drone reads input only while
`active`; `DroneSystem` freezes it on recall. Rotor nodes are discovered by name
(`Rotor_*`) from the imported GLB, so swapping the model does not require code
changes as long as the names survive.

Follow mode bypasses input: the controller steers toward
`player.position + 3.2 m` with a speed cap and lets the shared tilt/hover code run.
Exploration mode is free flight. Both modes share altitude clamps and world
collision, so there is no special-case physics.

### 4.8 Camera hand-off with a blend camera
Both cameras exist permanently but only one is `current`. Deploy/recall snapshots
the outgoing camera into a temporary `Camera3D` (`DroneBlendCamera`), tweens its
transform and FOV to the incoming camera over 0.3 s, then makes the real camera
current. `_blending` blocks deploy/recall/scan input for the duration. This avoids
a hard cut and avoids reparenting or disabling either rig.

The player character is frozen with `set_control_enabled(false)` while the drone
owns control; gravity and landing still run so the body cannot float if it was
mid-air.

### 4.9 Scan sampling and line of sight
A scan is a 1.1 s pulse, not a continuous beam. On activation the scanner samples
the `scan_targets` group once:

1. reject already-revealed targets;
2. reject targets beyond 18 m;
3. reject targets outside a 32° half-angle cone around the drone camera forward;
4. raycast to the target on the world mask and reject occluded hits.

Accepted targets are stored and revealed together when the pulse completes, even
if the drone has moved. That makes positioning the decision and avoids per-target
partial-progress bookkeeping. The VFX is a ground torus plus an unshadowed omni
flash; both free themselves.

### 4.10 Authored drone-only space
The sealed transformer pen is built from the same data-driven path as the rest of
the district: four `line` entries place 12 kit wall segments (16 × 8 m footprint,
3 m tall, `collide: true`), plus a concrete `patch` and two props. No bespoke level
script exists. The player's jump apex is ~1.0 m (6.0 m/s at 18 m/s²), so a 3 m wall
is a hard stop; the drone's altitude clamp (0.35–55 m) and 0.3 m sphere let it fly
over and descend inside. The smoke test proves both halves with physics raycasts
and by placing the drone inside the pen before scanning.

### 4.11 HUD polling vs. event signals
`GameHUD` polls read-only accessors on `DroneSystem` once per frame for continuous
values (battery, link, range, scan progress). Discrete events (scan complete,
discovery, toast) arrive through signals. This keeps the HUD out of gameplay code
and avoids a signal per battery tick. The weak-link static is a single full-screen
`ColorRect` with a procedural canvas shader and one uniform; it adds one draw call
and does not read the screen texture.

### 4.12 Interaction as data, not per-object scripts
`Interactable` is the only interaction contract: an `Area3D` on the Interactable
physics layer with a prompt pair (`prompt_text` / `blocked_prompt`), an optional
hold duration, `required_flag` / `deny_flag`, one-shot use, and three overridable
hooks (`_can_interact`, `_on_interact`, `_on_denied`). Doors, terminals, the
cabinet shutter and each breaker lever are small subclasses; scene instances only
set exported values. This keeps prompt text, gating and audio consistent and makes
every interactable testable through the same `can_interact()` / `interact()`
surface. Flag checks live in the base class, so a new prop usually needs no code.

### 4.13 Event-driven presses, polled holds
Early M3 tests exposed a real input bug: a synthetic action press released before
the next `_process` was never observed as `is_action_just_pressed`, and a real
single press could similarly fall between frames. Single presses are now queued in
`InteractionSensor._unhandled_input()` and OR'd with the polled just-pressed state;
the queue is consumed once per frame and cleared when focus is lost. Holds still
poll `Input.is_action_pressed` because they need continuous state, and the hold bar
reads `hold_ratio()`. The sensor only runs with `state == PLAYING` and
`control_mode == ON_FOOT`, so the drone's `interact` binding cannot double-fire.
Tests push `InputEventAction` through the viewport for presses and use
`Input.action_press` for holds.

### 4.14 ProgressState as the single world record
Flags, recovered logs and resolved signal codes live in one autoload,
`ProgressState`. Gameplay systems write progress there instead of calling each
other; the HUD listens to `flag_changed` / `log_read` / `notice` and derives the
objective line, toasts and field log. The whole record is exported as one
dictionary and stored through `SaveSystem.set_progress("world", ...)`, so the file
format stays owned by SaveSystem. `persistence_enabled` lets tests and captures
work on a memory-only copy, and they snapshot/restore the record around a run.

### 4.15 Procedural relay shed
The puzzle room is built at runtime in `world/props/relay_shed.gd` from modular
kit pieces rather than a hand-placed scene: an 8 × 8 m shell with a 1.2 m doorway
on the +Z face, box blockers per wall segment, a lintel and sign, the cabinet on
the north wall, the maintenance terminal on the west wall, and two powered lamps.
Building it in code keeps the door gap, wall anchors and blocker sizes exact and
lets the whole shed remain one JSON placement at (12, 0, -60) in `district_01.json`.
The cost is that neither the editor nor a mesh-based collision pipeline can be used
to nudge individual pieces; captures are the review tool.

### 4.16 Save restore without replaying interactions
Solved state is derived from flags, not from stored node state. `BreakerPanel`
checks `power_restored` in `_ready()` and calls `_restore_powered_state()`:
cabinet open, shutter raised, every lever `force_on()` and disabled. `PoweredLight`
checks the same flag and sets its energy immediately (no flicker). `HingedDoor`
rebuilds its lamp colour from the required flag. This keeps the save file small and
means a mid-chain reload is consistent: flags decide what the world already knows.

### 4.17 Batching and LOD in the district builder
Layout entries opt into batching with `"batch": true`; the builder refuses to batch
colliding entries because one MultiMesh cannot carry per-instance collision. All
batched transforms of the same scene are grouped, then turned into one
`MultiMeshInstance3D` per `MeshInstance3D`/material surface of the source scene, so
a kit piece with three materials still costs three draws — not one per placement.
Per-entry `lod_scene` / `lod_distance` swaps in a lower-detail scene past a camera
distance, and `visibility_end` culls far repeats entirely. The whole batch shares
one instance AABB, so it is culled as a unit. The trade-off: a batched prop cannot
be moved, toggled or interacted with individually; anything that needs state stays
an ordinary node.

### 4.18 Weather as presets, not a simulation
`WeatherSystem` stores three dictionaries of target values (sky top/horizon, sun
energy/colour, fill, fog density/colour, exposure, rain amount/speed/slant) and
lerps the live scene toward one of them at 1.35 units/s. Rain is one
`CPUParticles3D` volume that follows the camera and is switched off entirely while
an `InteriorZone` reports the player indoors. Lightning is a directional flash plus
a signed `thunder(strength, delay)` signal, so audio can arrive late without the
weather node knowing about audio nodes. `wetness` is a project shader global, not
a per-material update: every material that wants wet response reads the same value.
This keeps the system a fixed few dozen values per frame, GL Compatibility-safe and
fully deterministic when pinned for tests (auto cycle off, `set_weather(..., true)`).

### 4.19 Interior zones and ambience
`InteriorZone` is an Area3D whose sole job is occupancy: it emits
`occupancy_changed` and exposes `is_occupied()`. `WeatherSystem` subscribes through
the `interior_zone` group to gate rain; `WorldAudio` subscribes to duck wind/rain
and raise the indoor hum. Adding a roofed room means adding a zone, nothing more.
Audio beds are non-positional `AudioStreamPlayer`s because a wind bed should not
have a location; only thunder, drips and sparks are positional. Beds are faded in
decibels per second rather than tweened, so weather changes cannot strand a stream
at an audible volume.

### 4.20 Procedural annex and street lighting
The pump house follows the relay-shed pattern (code-built shell, exact door gap and
collision) and adds three things the shed did not need: a catwalk with a ramp whose
surface line is computed once and shared by the mesh and the collision box, an
`InteriorZone`, and repeated geometry (walls, floors, roofs, railings, pipes,
crates) merged into MultiMeshes. Meshes that can never cast a visible shadow —
floors, roofs, and props sealed inside the lit room — are set to
`SHADOW_CASTING_SETTING_OFF`; this halved the annex's frame cost. The streetlight
bank is deliberately a separate node: the layout owns the posts, and the bank finds
them after the district builds, then attaches a sodium lens and a shadowless light
to each and gates the whole set on `power_restored`. Keeping lamps out of the level
data means the layout stays purely descriptive.

### 4.21 Industrial halls (factory floor, warehouse bay)
Both halls use `world/props/industrial_hall.gd`, a parameterised shell rather than
two copies of the annex code. Exports choose width/depth/height, which face the
door sits on, the sign, the log id and the required flag; the two `.tscn` files are
thin wrappers (`factory_hall.tscn`, `warehouse_bay.tscn`). The shell is built as
modular 4 × 3 m walls over a 4 × 4 m floor and roof grid, with the door gap split
out of the lower wall course and a lintel filling the head. Every wall segment gets
a matching box blocker; the door is a `HingedDoor` instance gated on
`power_restored`, and the terminal is an ordinary `DataTerminal` with its own log
id and flag. Repeated pieces are merged into one MultiMesh per kit scene in the
same `_queue_batch`/`_flush_batches` pattern as the annex.

The halls are attached **flush against the hero facades** (factory south face at
z = 7.37, warehouse north face at z = 36.8), not carved into the imported GLBs:
those hero models are single shells whose generated collision is one solid AABB, so
making them walkable would mean rebuilding their interiors. The hero keeps its own
collision and remains the exterior landmark; the hall is the finished room on its
footprint edge. Floors skip the shadow pass; roofs keep it so the sun does not
flood the interior, which is what makes the powered lamps read inside.

### 4.22 Wind-reactive vegetation
`shaders/vegetation.gdshader` displaces vertices in `vertex()` using two project
globals: `wind_strength` and `wind_direction` (a `vec2` on the ground plane). The
district builder switches vegetation materials automatically for any scene under
`res://assets/vegetation/` or `res://assets/trees/`, or on an explicit
`"sway": true|false` layout flag; the asset's albedo, roughness, metallic and vertex
colour are copied into the `ShaderMaterial`. Sway is scaled by `(y / height)^2` so
the base stays planted and the crown moves, and `sway_amount` is derived from the
mesh AABB, letting a 0.7 m grass clump and a 16 m pine share one shader. Because
`MultiMeshInstance3D` has no per-surface material override, batched vegetation uses
a duplicated `ArrayMesh` whose surfaces carry the sway materials; the copy is shared
by the whole batch. Weather presets drive the strength (0.4 overcast, 0.75 rain,
1.0 storm) and the direction. There is no CPU animation and no per-instance work.

`InputGuard` (below `core/input_guard/`) filters phantom joypad input for the same
reason it is not a system setting: a broken vJoy device on the target laptop streams
stick axes while `Input.get_connected_joypads()` is empty. Gameplay code polls
`InputGuard.get_vector` / `is_pressed` and rejects `event_is_phantom()` events, so
keyboard and mouse still work and a real pad is used normally. `accept_synthetic_input`
exists only so the headless smoke test can drive `Input.action_press()`.

### 4.23 Retargeting the Universal Animation Library by baking
The project rig has 22 bones named `Hips`, `LeftUpperArm`, …; the Universal
Animation Library (Quaternius, CC0) is the Unreal mannequin with 65 bones named
`pelvis`, `upperarm_l`, …. The names differ, the hierarchies differ and the bind
orientations differ, so the clips cannot be played on the project skeleton and a
`RetargetModifier3D` still assumes a compatible rest pose. Rather than fight that at
runtime, `tools/retarget_ual.gd` **bakes** the clips onto the target rig once and
saves an `AnimationLibrary`.

For every sample of every source clip it rebuilds each source bone's world pose
from the animation's own keys, then writes the target bone as:

- **rotation:** the source bone's absolute world basis, orthonormalised. Copying
  absolute orientation keeps the silhouette the clip was authored for. A delta
  against each rig's own rest would stack UAL's T-pose base on top of the project
  A-pose base and fold the arms ~50° too far.
- **translation:** `rest_dst.origin + (animated.origin - rest_src.origin)`, the plain
  world-space displacement. This is only written for `Hips`; every other bone keeps
  its rest translation.

The displacement form matters: the earlier `animated * rest⁻¹` returned the
residual **in the rest frame**, which discards the rotation it cancels, so any clip
whose hips rotate while dropping (the death fall) left the body lying flat at
standing height. That was a real bug, caught by dumping the baked clip's last hips
key and fixed by the current formula (see BUGS.md F-022).

Sampling reads `Animation.rotation_track_interpolate` / `position_track_interpolate`
directly instead of playing the clip: playback in a headless one-shot script is
deferred to the process step, so a seek reads a stale pose. The output is
`assets/animation/retargeted/UAL_Retargeted.tres`, 43 clips named `UAL_<clip>`. The
bake is a build-time step (re-run it by hand when the source library changes), which
keeps 43 retargeted clips out of the frame budget entirely. `tests/anim_direction_check.tscn`
compares limb directions between the source rig and the baked clips (all mapped
bones under 8° for `Idle`, `Walk`, `A_TPose`), so a bad mapping fails numerically
before it reaches a capture.

### 4.24 Combat as three layers
Combat is split so that no single script owns damage, presentation and input:

1. **`HealthComponent`** (`systems/combat/health.gd`) — the only place a body can
   lose health. It holds max/current and emits `changed(current, maximum)`,
   `damaged(amount, source_position)` and `died(source_position)`; it is a plain
   `Node`, so the explorer and the infected use the same one.
2. **`Weapon`** (`player/combat/weapon.gd` and the pistol/melee subclasses) — owns
   cooldown, magazine, reserve, reload timing and the actual hit test. The pistol is
   a hitscan ray from the camera-aimed muzzle with configurable spread and range;
   the melee is a sphere overlap. Both apply damage only through `HealthComponent`
   and raise `GameManager.noise_made(position, radius)` so hearing is not a special
   case.
3. **`PlayerCombat`** (`player/combat/player_combat.gd`) — owns the slots, the aim
   state, fire/reload/melee input, weapon switching, camera recoil and death. It
   exposes signals (`health_changed`, `weapon_changed`, `ammo_changed`,
   `aim_changed`, `hit_confirmed`, `damage_taken`, `died`) that the HUD binds to
   with `bind_combat()`; the HUD never polls gameplay state for combat.

The sidearm viewmodel is a `BoneAttachment3D` on `RightHand` with a
`Node3D` intermediate (`Sidearm`) carrying a calibrated local rotation. The
calibration is measured in **world** space against the animated hand basis and the
character's forward — skeleton space is not world space here, because the `Character`
node carries a 180° yaw. Keeping the calibration on the intermediate node means
`weapon_offset` is expressed in gun-aligned axes (x down the barrel, y up, z right)
instead of the hand bone's axes.

A fixed calibration only approximates the crosshair, because the hand basis moves
with the aim animation. `PlayerCombat._update_gun_pitch()` therefore re-derives the
gun basis every frame: it takes the calibrated basis as a base, computes the
shortest-arc rotation that maps the barrel axis (`+X`) onto the camera's forward
vector, and slerps the result (18/s). Aiming, strafing, recoil and animation-pose
drift all converge on the crosshair; the smoke test asserts the barrel stays within
10° of the camera forward while aiming and strafing, and that a raised camera tips
the muzzle down.

The camera gets an **aim rig** (FOV 72°→54°, spring arm 4.0→2.4 m, shoulder
0.28→0.46 m, smoothed) and `kick()` applies recoil that decays; `PlayerController`
squares the body to the camera while aiming and scales ground speed to 55 %. None of
this changes the un-aimed feel, so the M1 controller rules still hold when the
weapon is down.

### 4.25 Infected: FSM with direct steering, no navmesh yet
`enemies/infected/infected.gd` is a `CharacterBody3D` with an explicit state machine
(`IDLE`, `WANDER`, `ALERT`, `CHASE`, `ATTACK`, `HIT`, `DEAD`). Perception is two
independent stimuli that both feed the same transition: a sight cone (24 m, 115°,
plus a line-of-sight ray on layer 1) and hearing, driven by
`GameManager.noise_made` — the gunshot uses 26 m, the melee 9 m. Without a stimulus
an infected never knows where the player is; it walks a wander ring around its spawn
and gives up after 7 s of lost contact.

Movement is **direct steering**, deliberately: a flat direction toward the target, a
1.4 m forward whisker ray that slides the body along a wall, and a soft separation
push from other infected. There is no `NavigationRegion3D` and no `NavigationAgent3D`,
so an infected does not route around a building — it slides. That is a known M5→M6
gap documented as B-000 rather than described as pathfinding; the district is an open
road grid, so it reads acceptably for the current eleven-body total.

The model is a separate adapter (`infected_model.gd`) so art can change without
touching AI. It exports the clip names (`idle_clip`, `walk_clip`, `attack_clips`, …)
and resolves each one against the `AnimationPlayer` with fallbacks, so a body can be
the 22-bone DS rig that also accepts the retargeted UAL combat library, or a PSX
monster with its own skeleton and differently named clips. `infected.gd` only calls
state helpers (`play_idle`, `play_run`, `play_attack`, `play_hit`, `play_death`);
the attack applies damage on a hit window part-way through the clip. The nine
variant scenes in `enemies/infected/variants/` differ only in model, collider,
health and tuning. `Encounter.variant_scenes` mixes them into the wave, so a spawn
ring of N bodies fields N different looks.

### 4.26 Field medicine as a trigger, not an inventory

`systems/combat/health_pickup.gd` is an `Area3D` on layer 32 with mask 2 (player).
On `body_entered` it finds the body's `Health` child, calls `heal()`, emits a
`ProgressState` notice and hides the mesh with a tween. It refuses when the body is
already at full health (with a one-shot "HEALTH FULL" notice) so a kit is never
wasted, and it removes the imported medkit's concave `StaticBody3D` so the kit is
not a step to trip over. `respawn_seconds = 0` by default: four fixed kits are the
whole healing economy.

### 4.27 Ambient cast built from a data table

`world/ambient/ambient_population.gd` holds a 16-entry table (model, position, yaw,
kind, leash, label) and instantiates one generic `AmbientActor` per entry. The actor
finds the model's `AnimationPlayer`, resolves idle/walk/look/fly/rest clips with
fallbacks, and runs a tiny idle → look → optional wander loop. It has no health, no
collision and no combat; animation pauses beyond 48 m so a distant crowd is cheap.
Why a table instead of 16 scenes: adding a character is one dictionary entry, and
every shipped character model is exercised without 16 near-identical `.tscn` files.

## 5. Rendering configuration

- `gl_compatibility` for desktop and mobile.
- Procedural sky with matching fog and ground horizon colours (haze reads as
  distance instead of a flat backdrop).
- One shadow-casting directional sun (max distance 85 m) + one non-shadow fill.
  Weather presets retune sun/fill energy and colour, fog density and exposure.
- Linear tonemap, glow at low intensity, mild contrast/saturation adjustment.
- Ground: custom shader with value-noise mixing gravel/dirt/moss. No textures.
  The shader reads the global `wetness` parameter and darkens/glosses when wet.
- Road tiles: same shader with tighter noise + painted dash plane.
- Rain: one `CPUParticles3D` volume (1100 drops) parented to the camera height;
  `local_coords = false` so drops stay in world space while the emitter follows.
- Lightning: a directional flash tween plus a delayed thunder signal; no
  screen-space post effect.
- Street and interior lights are OmniLight3D with shadows disabled, given the
  940M budget; the sun is the only shadow caster.
- Shader budget: no screen-space effects, no reflection probes, no forward+
  features. Puddles are shading-only in this renderer.

## 6. Save format

`user://dead_signal.cfg` (ConfigFile):

```
[settings]  master/music/sfx volume, mouse sensitivity, invert Y,
            quality preset, fullscreen, subtitles
[progress]  checkpoint id; `world` = { flags, logs, signals }
```

Settings are read at boot by the camera and World; volumes are applied by
AudioManager on `settings_changed`. Progress records are written only through
`SaveSystem.set_progress` so the file layout stays in one module. `ProgressState`
owns the `world` record: boolean flags (`shed_code_known`, `shed_terminal_read`,
`feeder_map`, `power_restored`, `signal_ds_07`, …), an ordered log list with
`id/title/body`, and resolved signal metadata. Checkpoints remain a separate key
because respawn position belongs to `GameManager`, not world knowledge.

## 7. Testing strategy

| Tool | What it proves | Runs headless |
| --- | --- | --- |
| `tests/smoke_test.tscn` | boot, settings, layout integrity, collision, open-structure (tower) collision, movement, sprint, jump, respawn, drone deploy/recall, flight, battery, scan reveal, follow, range recall, dock recharge, HUD, pause, save round-trip, phantom joypad guard, interaction focus/prompts, door lock/unlock/blocker, terminal logs, cabinet gating, wrong-sequence trip, 3-1-4-2 power restore, checkpoint, powered lights, field log, progress snapshot, cold/solved shed restore, annex door gating/catwalk/ramp/terminal/interior zone, factory floor and warehouse bay halls (door gating, terminal, zone, lamps, batching), vegetation sway, wind presets, weather states, streetlight bank, combat (reload, hitscan damage, gunshot noise and hearing radius, sustained fire, melee, player damage/death, aimed barrel direction, settled death pose), content pass (collider alignment, aim tracking while strafing, medkits, all sixteen ambient actors, all nine infected variants, both encounter pools, South Yard apron/workshop/barrier/gate/ground) (**307 checks**) | yes |
| `tests/capture.tscn` | real renderer output, composition and lighting (district, drone, relay shed, weather, pump house, both halls, vegetation, sodium streetlights, South Yard, ambient cast, medkit heal); **46 PNGs** | no |
| `tests/combat_probe.tscn` | real-renderer close-ups of the sidearm calibration, aim/shoot/armed-idle poses, infected idle/run/punch/hit/death and the settled corpse; **19 PNGs in `screenshots/m5/`**, plus printed barrel-angle and hips diagnostics | no |
| `tests/ual_probe.tscn` | the untouched UAL source model playing the same clips, for visual comparison against the bake (`screenshots/m5/ual/`) | no |
| `tests/anim_direction_check.tscn` | numeric retarget check: limb direction error per mapped bone for `Idle`, `Walk`, `A_TPose` (all under 8°) | yes |
| `tests/anim_probe.tscn` | contact sheet of the baked clips on the project rig | no |
| `tests/perf_probe.tscn` | frame-time distribution + per-frame draw-call median (`-- --drone`, `--yard`, `--powered`, `--uncapped`, `--no-rain`, `--no-streetlights`, `--no-pump`) | no |
| `tools/retarget_ual.gd` | re-bakes the UAL library onto the project rig | yes (writes files) |
| `tools/dump_clip.gd`, `tools/dump_source_clip.gd` | print a baked or source clip's first/last track keys; used to prove the death clip settles | yes |
| `tools/asset_audit.gd` | AABB catalog for every imported GLB | yes |
| `tools/inspect_model.gd` | material/UV diagnosis for flat or broken-looking assets | yes |
| `tools/audio_gen.tscn` | regenerates the procedural ambience WAVs | yes (writes files) |

Anything that touches autoload state runs as a **scene**, not a `--script` SceneTree
script: the smoke test, capture, the probes and the audio generator. Autoload
globals are not resolvable from a SceneTree script at compile time, and with newly
compiled scripts the failure is a hard `Identifier not found: ProgressState` /
`AudioManager` on load. The scene entry point compiles exactly as the game does.
Capture and perf also snapshot/disable/restore ProgressState so a review run never
writes to the real save.

The exceptions are the three tools with no autoload dependency — `retarget_ual.gd`,
`dump_clip.gd` and `dump_source_clip.gd` — which are deliberately plain
`SceneTree` scripts so they can run headless with `--script` and exit when done.

Rule: a milestone is not reported complete until the matching tests pass and the
capture screenshots have been reviewed.

## 8. Performance notes (measured)

Baseline after the **M5.1 content pass**, district with **522 placed instances and
13 batched draw nodes** from 139 layout entries, 405+ authored collision shapes, 4
scan targets, the sealed pen, four procedural interiors (relay shed, pump-house
annex, factory floor, warehouse bay), 13 sodium streetlights, the weather system,
the skinned explorer with the sidearm, **eleven infected bodies across two
encounters**, **sixteen ambient actors**, four medkits and the drone parked.

Frame times are measured with **vsync off** (`-- --uncapped`): with vsync on every
view pins at 16.7 ms and says nothing about headroom.

- On foot at spawn: **13.52 ms avg, 13.74 ms median (74 FPS)**, p95 15.49 ms,
  worst 17.28 ms over 300 frames; **1,289 draw calls**, 201,642 primitives,
  1,830 objects.
- Drone at 18 m: **11.43 ms avg, 11.73 ms median (87 FPS)**, p95 13.63 ms;
  **781 draw calls**, 77,628 primitives.
- On foot in the South Yard: **13.29 ms avg, 12.29 ms median (75 FPS)**,
  p95 18.75 ms, worst 22.33 ms; **873 draw calls**, 232,620 primitives.

M5.1 added roughly **1.5 ms and 149 draw calls** to the spawn view over M5 (12.00 ms
/ 1,140 draws / 165,617 prims): seven more infected bodies, sixteen ambient actors,
four medkits and the South Yard's geometry inside the horizon. The ambient actors are
base meshes with no LOD swap and animate only within 48 m; their LOD1/LOD2 copies
and a distance-based cull are the next budget task, alongside player/infected LODs.

M5 added roughly **107 draw calls and 42,000 primitives** to the on-foot view over
the M4 measurement (10.40 ms / 1,033 draws / 123,553 prims): four infected bodies,
each a skinned 18k-tri mesh in both the colour and shadow pass, plus the 56,840-tri
sidearm in the hand. The infected have no LODs yet, so this is the cost that will
grow first with a larger horde; player/infected LODs are the next budget task.

The skinned explorer alone costs **18,638 triangles in both the colour and shadow
pass** plus the animation update. Median frame time moved 9.34 → 11.40 ms between M4
and M5 with the extra bodies on screen; the p95 rose from 16.62 to 19.29 ms.

The earlier vsync-capped baseline (9.09 ms uncapped on foot, 1,035 draws) is still
useful for comparison: the two halls add **6 visible draws and ~2,500 primitives**
from the spawn view. From inside a hall the shell costs 5 batched draw nodes plus
props and 3 shadowless lamps.

Batching took the on-foot count from **1,275** (end of M3) to **939**, and the
drone view from **897** to **698**, before M4 content was added. The pump-house
annex, streetlight bank and halls put about 102 draws back on foot.

The annex originally cost **358** draws: 18 floor/roof tiles, 23 wall segments and
the interior props, all individually drawn in both the colour and shadow passes.
Two fixes, both measured with the `--no-pump` isolation flag:

1. Floors, roofs and sealed interior props no longer cast shadows (they can only
   cast into a sealed room nobody sees): 358 → 243.
2. Walls, floors, roofs, railings, pipes and crates are merged into MultiMeshes:
   243 → ~90.

Budget rules that follow from this:

1. Anything placed repeatedly should be marked `"batch": true` in the layout, or
   merged into a MultiMesh by its builder.
2. Mesh parts that cannot cast a visible shadow must opt out of the shadow pass.
3. Lights stay shadowless and range-limited; the sun is the only shadow caster.
4. `visibility_end` culls distant repeats, but the horizon tree ring is still
   individual geometry.
5. Do not add interiors without profiling: run `perf_probe.tscn` with `--no-pump`
   (or a new isolation flag) to attribute new draw calls.

The probe now samples draw calls every frame and reports the median; the old
single-frame read varied by hundreds of draws depending on when it was taken.

## 9. Extension points for later milestones

- `systems/interactions/interactable.gd` — base class for new props. Export
  `required_flag` / `deny_flag` and a prompt pair first; write code only when the
  prop has real state. `DataTerminal` is the template for logs, `HingedDoor` for
  moving blockers.
- `core/progress_state/progress_state.gd` — add flags and logs here rather than
  new autoloads; mission systems in M5 should read this record.
- `drone/` — implemented in M2. `ScanTarget` carries optional `progress_flags` and
  a `progress_log_*` payload, which is how DS-07 hands the feeder map to the
  cabinet. Keep interaction capability (open/operate) out of the drone so it
  remains an information tool.
- `systems/ai/` — navigation, perception and state machine separated so detection
  can be tuned independently.
- `systems/missions/` — mission resources with objective arrays; no mission logic
  inside level scripts. The HUD objective is currently hard-wired to the relay shed
  chain and should move to mission data.
- UI screens are separate scenes under `UI/`; `GameHUD` is the only always-on layer.
