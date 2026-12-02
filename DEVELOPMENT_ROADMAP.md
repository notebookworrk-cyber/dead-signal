# DEVELOPMENT ROADMAP — DEAD SIGNAL

Milestones are sequential. A milestone is only marked complete when its acceptance
criteria are met, the smoke test passes, and screenshots have been reviewed.

## M1 — Project foundation ✅ COMPLETE

Delivered:

- Project audit of the previous DEAD SIGNAL build; reusable asset extraction.
- New Godot 4.7 project with compatibility renderer, input map, physics layers.
- Four core autoloads (GameManager, SaveSystem, AudioManager, SceneManager).
- Third-person player controller + collision-aware orbit camera.
- Procedural temporary character rig with locomotion animation (replaced by the
  rigged `DS_Player_Male` in `0.6.0-m4`).
- Data-driven industrial district (398 placements, 71 collision bodies).
- Ground shader, road tiles, overcast lighting, fog, spawn and bounds.
- Pause overlay and developer overlay (F3).
- 35-check headless smoke test, screenshot capture, performance probe.

Acceptance: **met.** Game launches with no script errors; player explores the
district; 35/35 checks pass; 60 FPS locked at 1280×720 on the target laptop.

## M2 — Drone gameplay ✅ COMPLETE

Delivered:

- Scout drone actor with its own flight controller, rotor animation, hover bob,
  tilt and a speed-reactive motor loop.
- Deploy/recall with a 0.3 s camera blend; the character freezes while piloting.
- Follow mode and exploration mode; vertical control and world collision.
- Scan pulse (18 m, 32° cone, 1.1 s, LOS) with four revealable signal echoes,
  amber → cyan markers and a discovery card.
- Battery: flight/boost/scan drain, low warning, dock-only recharge.
- Range limit: link degradation beyond 40 m, static overlay, auto-recall at 68 m
  and on an empty battery.
- Always-on HUD: battery, link, range, flight mode, scan progress, toast,
  discovery panel, pause overlay.
- Sealed transformer pen (16 × 8 m, 3 m walls, no gate) around the substation
  breaker: a real drone-only space the player cannot enter.
- Smoke test extended to 74 checks; drone-mode performance probe.

Acceptance: **met.** The drone can be deployed, flown into the sealed transformer
pen, scanned there, and recalled through the full loop; the container-manifest
echo requires flying above a container; battery and range force a return; player
control returns cleanly. 74/74 checks pass (including a raycast proving the pen
wall blocks the player and the drone can occupy the pen) and the capture set was
reviewed.

## M3 — Interaction and puzzles ✅ COMPLETE

Delivered:

- `Interactable` base (Area3D on the Interactable layer) with prompts, blocked
  prompts, hold durations, one-shot use and `required_flag` / `deny_flag` gating.
- `InteractionSensor` on the player: 3.6 m chest ray along the camera aim,
  event-driven single presses (queued in `_unhandled_input`) and polled holds.
- HUD interaction prompt with warning colour, hold bar, field log on **Tab**, and a
  chain-aware objective line.
- Hinged relay-shed door with a flag lock, status lamp and a collision blocker that
  clears when open; `DataTerminal` with archived prompts and flag/log payloads.
- Procedural relay shed (`world/props/relay_shed.gd`): 8 × 8 m shell, doorway,
  maintenance terminal, breaker cabinet, two powered lamps, decorative props and
  per-piece box blockers; placed once from `district_01.json`.
- Breaker puzzle: shutter gated on the maintenance log and the scanned feeder map,
  four levers, wrong-sequence trip/reset, **3-1-4-2** success, power flag, field
  log entry, checkpoint `relay_shed_power` and powered lights.
- `ProgressState` autoload (flags/logs/signals, persisted under SaveSystem's
  `world` key) with save restore of the open/powered cabinet and lit lamps.
- Scan payload wiring: DS-07 on the sealed substation breaker sets `feeder_map`
  and writes the feeder-map log.
- Smoke test extended to **131 checks**; M3 capture set (shed exterior, prompts,
  open cabinet, powered interior/exterior); on-foot and drone perf re-measured.
- Tests and review tools converted from `--script` SceneTree scripts to scenes so
  autoload identifiers resolve for newly compiled M3 code.

Acceptance: **met in the delivered form.** A player can follow the dock terminal
to the relay shed, read the maintenance log, fly the drone into the sealed
transformer pen to scan DS-07, open the gated cabinet, recover from a wrong lever
order, restore district power and see the shed light up — with progress surviving a
reload. The factory door and multi-terminal chain moved to the M4 interior pass
because the first finished interior was rescoped to the relay shed.

## M4 — World and atmosphere ✅ COMPLETE

Delivered:

- `DistrictBuilder` batching: layout entries marked `"batch": true` merge into
  `MultiMeshInstance3D` per scene/mesh surface; optional `lod_scene` /
  `lod_distance` variants and `visibility_end` far culling. 417 instances,
  13 batched draw nodes.
- `WeatherSystem`: overcast → rain → storm presets blending sky, sun, fill, fog
  and exposure; 50–95 s auto cycle; `CPUParticles3D` rain volume tracking the
  camera; lightning flashes with delayed thunder; global `wetness` and
  `wind_strength` / `wind_direction` shader parameters; F4 review cycle.
- `InteriorZone`: occupancy, rain suppression under roofs, indoor audio state.
- `WorldAudio`: wind/rain/hum beds crossfading by weather and interior, a thunder
  pool, and positional drip/spark one-shots. All streams are produced by the
  re-runnable `tools/audio_gen.tscn`.
- Procedural pump-house annex: 12 × 12 m shell, `power_restored`-gated door, 2.8 m
  catwalk with flush ramp, maintenance terminal (`pump_house_log`), three powered
  lamps, dust/drip/spark ambience.
- Procedural factory floor (24 × 16 m) and warehouse bay 3 (20 × 16 m) halls built
  by `industrial_hall.gd`: power-gated doors, floor/manifest terminals, three
  powered lamps each, batched modular shells.
- `StreetLightBank`: sodium lens + shadowless OmniLight on every one of the 13
  layout posts, faded on in a staggered sequence by `power_restored`.
- Wind-reactive vegetation: `vegetation.gdshader` bends grass, bushes and trees
  from weather-driven globals, applied automatically to vegetation assets and
  batch-safe through a duplicated sway mesh.
- `InputGuard`: phantom-joypad filter that stops the broken vJoy device on the
  target laptop from walking the player and turning the camera.
- Second lighting pass: warm sodium lighting, terminal glow, colder unpowered
  interiors; status lamps rebalanced to read red/green.
- Smoke test extended to **232 checks**; capture set extended to **40 PNGs**;
  perf probe gained `--uncapped`, `--powered` and `--no-rain` /
  `--no-streetlights` / `--no-pump` isolation flags and a per-frame draw-call
  median.

Acceptance: **met in the delivered form.** From the spawn, the factory approach
and the road the district reads as one wet, overcast industrial site, rain and
storm visibly change the grade and ambience, vegetation moves with the wind, and
four interiors answer the power state (shed, annex, factory floor, warehouse bay).
Frame time has real headroom: **10.40 ms on foot (96 FPS)** and **7.51 ms in drone
mode (133 FPS)** with vsync off at 1280×720, 1,033 draws on foot. The hero factory
and warehouse shells themselves remain solid exterior landmarks; the walkable rooms
are built flush against their facades, which was the honest scope after the GLB
interiors proved to be single shells.

## M4 follow-up — rigged explorer and open structures (0.6.0-m4) — COMPLETE

Delivered:

- The generated character library (23 rigged GLBs with PBR atlases, LODs and clip
  sets) copied into `assets/characters`; the explorer is now `DS_Player_Male`
  (18,638 tris, 22 bones, 16 clips) instead of the placeholder box rig.
- `player_model.gd` rewritten as a clip-selection adapter: speed/ground/crouch/
  sprint map to imported clips, with crossfades, loop modes and speed-scaled
  playback.
- Invisible walls at the water and radio towers removed. The district builder no
  longer wraps models that already ship authored collision in a merged AABB; the
  box is now only a fallback.
- Smoke test extended to **238 checks** with tower-footprint rays and two
  player-model checks; captures regenerated; perf re-measured.

Acceptance: **met.** The player walks between the water-tower legs and around the
radio mast, the legs and mast still block, the explorer renders with its own
skeleton and idle/walk/run clips, and 238/238 checks pass. Placing the remaining 21
characters was deferred until a layer existed to drive them; all of them are placed
as of `0.7.1-m5` (ambient cast and infected variants).

## M5 — Infected and combat ✅ COMPLETE

The milestone was rescoped during delivery. Its "AI" half became the infected combat
loop shipping in `0.7.0-m5`; the mission/navigation layer it also listed (navmesh,
mission resources, patrol drones, the radio-tower mission) moved to M6, because a
mission has nothing to run on until the district has a navmesh and the threat model
has a perception layer to hang objectives off.

Delivered:

- `tools/retarget_ual.gd`: the Universal Animation Library (Quaternius, CC0,
  43 clips) baked onto the project's 22-bone rig as `UAL_Retargeted.tres`, with
  absolute bone orientation and world-space hips displacement. Verified numerically
  (`tests/anim_direction_check.tscn`, all mapped bones under 8°) and visually
  (`tests/ual_probe.tscn` against the source model).
- `systems/combat/health.gd`: one `HealthComponent` shared by the explorer and the
  infected; all damage flows through it.
- `player/combat/`: weapon base, hitscan pistol (spread, tracer, impact spark,
  noise event), sphere-overlap melee, and `PlayerCombat` for slots, aim, fire,
  reload, melee, switching, recoil and player death.
- Bone-attached sidearm viewmodel with a measured local calibration, pinned by a
  smoke check that the aimed barrel stays within 6° of the body's forward.
- Camera aim rig (FOV/spring/shoulder easing) and view kick; the body squares to the
  camera while aiming and ground speed drops to 55 %.
- `enemies/infected/`: IDLE/WANDER/ALERT/CHASE/ATTACK/HIT/DEAD state machine, sight
  cone + LOS ray, hearing via `GameManager.noise_made`, direct steering with a wall
  whisker and soft separation, attack hit window, hit reaction and death.
- `world/enemies/encounter.gd`: ring spawn (4 bodies, 14 m around the district
  centre), ground snap, player clearance, death tracking, `wave_cleared`.
- Combat HUD subtree: crosshair, hit marker, condition bar, weapon/ammo readout,
  damage flash and a SIGNAL LOST death panel, all driven by `PlayerCombat` signals.
- Input actions (`fire`, `aim`, `reload`, `melee`, weapon slots/next) and physics
  layer 8 `Infected`.
- Smoke test extended to **274 checks**; 18 new combat captures in
  `screenshots/m5/`; all 40 world captures regenerated; perf re-measured.

Acceptance: **met in the delivered form.** A player can aim, fire, reload, melee and
kill infected that notice them by sight or by gunshot and go down where they fall,
take damage and see a death screen; the infected never track the player without a
stimulus. **274/274 checks pass** and the captures were reviewed. Frame time with
vsync off at 1280×720 is **12.00 ms on foot (83 FPS)** and **9.43 ms in drone mode
(106 FPS)**, 1,140 draws on foot. Not delivered here, and moved to M6: the navmesh,
mission resources, patrol/tracked maintenance drones and the spawn-to-radio-tower
mission.

## M5.1 — Content and fix pass ✅ COMPLETE (`0.7.1-m5`)

A short pass driven by playtest feedback on the M5 build, before starting M6.

Delivered:

- **Invisible wall fixed.** `DistrictBuilder._align_authored_collision()` slides the
  authored collider bodies of `.glb` instances horizontally onto the visible mesh
  when the pivot is more than 0.75 m off (four hero buildings needed it). The smoke
  test asserts every offset building is within 0.45 m.
- **The sidearm tracks the crosshair.** `PlayerCombat` maps the gun barrel onto the
  camera forward every frame (shortest-arc rotation + slerp) instead of applying a
  pitch offset to the hand basis, so the muzzle stays on the crosshair while
  strafing, aiming and recoiling.
- **Healing.** `HealthPickup` + `medkit_pickup.tscn`: four walk-over kits that heal
  45, refuse at full health and announce the result in the HUD.
- **Every character model used.** `InfectedModel` generalized to per-model clip
  exports with fallbacks; nine infected variant scenes (five DS bodies + four PSX
  monsters) mixed by `Encounter.variant_scenes`; sixteen ambient survivors, looters
  and animals built at runtime from a data table.
- **Visible map expansion.** The South Yard (57 × 37 m, south-east) added to
  `district_01.json` and `main.tscn`: barrier perimeter, road spur, stacked
  containers, second workshop, generator/locker/terminal, floodlights, a five-body
  encounter, a medkit and a gate sign.
- Smoke test extended to **307 checks**; six new captures (`south_yard_aerial`,
  `south_yard_entry`, `south_yard_containers`, `south_yard_player`,
  `ambient_survivors`, `medkit_heal`) and all 46 world captures regenerated.

Acceptance: **met.** 307/307 checks pass with no script errors; the South Yard is
visible from the ground and the air; all 27 base character models are placed. Frame
time with vsync off at 1280×720 is **13.52 ms on foot (74 FPS)**, **11.43 ms in
drone mode (87 FPS)** and **13.29 ms from inside the South Yard (75 FPS)**. The
invisible-wall and aim defects are closed; navmesh, missions and menus remain M6.

## M5.2 — Model library (`0.8.0-m5`) ✅ COMPLETE

Every unique model from `D:\all models` is now placed in the district as display or
functional content.

Delivered:

- **Weapon pickups (4 functional):** pump shotgun, compact SMG, six-shot revolver,
  bolt-action rifle. Each installs into the loadout, swaps the hand-held viewmodel,
  and brings its own damage/pellets/spread/recoil/noise stats from `WeaponCatalog`.
  21 other guns from the Polyy pack remain display-only on the armoury racks.
- **Armoury** (`world/props/armoury.tscn`): an `IndustrialHall` at (-105,0,-95) with
  21 wall-mounted display guns, 4 weapon pickups on the racks, interior lights at
  2.2 energy, and a door that starts closed but unlocks without a flag (captures
  open it programmatically).
- **Field clinic** (`world/props/field_clinic.tscn`): an `IndustrialHall` at
  (-30,0,-115) with hospital beds, cupboards, medical machines, trays, bottles,
  test tubes and overhead lights at 2.2 energy.
- **Fuel depot / camp** (`district_library.json`): cargo containers, water tanks,
  road barriers, jerry cans, sleeping bags, storage rack, bush at (-110,20).
- **Korean village** (`district_library.json`): 21 `.gltf` structures (mud walls,
  slate roofs, paper doors, pavilion, bus shelter, outhouse, folk objects, yard
  items, stone street, wood pole) at (-95,100) with 17 `blocker` colliders.
- **Dungeon cistern** (`world/props/cistern.gd/tscn`): a 10×10 m stone chamber at
  y=-3 with vaulted crown, north trench, `MOD_STAIR_01` descent (single 33.2° ramp
  collider because the controller has no step-up), `mdvl_dungeon_arch_01` opening,
  terminal, medkit, 3 torch lights, and 4 `blocker` colliders. The ground plane
  splits into 4 strips with a hole (`thickness = 0.4`) so the cistern headroom is
  not clipped.
- **Ground hole** (`world/props/ground_plane.gd`): splits the ground mesh and its
  collision into 4 strips around the cistern stair cut.
- **Scatter keep-out** (`DistrictBuilder.KEEP_OUT` + `_blocked_by_keep_out`): five
  `Rect2` zones (armoury, clinic, cistern yard, fuel camp, village) that ring and
  disc scatters skip, fixing the dead tree growing through the armoury wall.
- **Kenney ambient character**: the 58-bone `characterMedium.fbx` rig with
  `Root|Idle` and `Root|Run` clips copied to a runtime `AnimationPlayer` (renamed
  `Idle`/`Walking`), atlas texture painted via `albedo_texture`, added as the 17th
  entry in `AmbientPopulation.ACTORS`.
- **Weapon pickup label fix**: removed `Label3D.no_depth_test` so pickup tags are
  occluded by walls.

Smoke test extended to **395 checks** (88 new checks covering the library zones,
pickups, keep-out filter, Kenney actor, and the updated captures). Capture suite
extended to **56 PNGs** (new frames: `field_clinic_interior`, `field_clinic_ward`,
`fuel_depot` aerial from (-122,6.5,34), `village_house_interior`,
`armoury_pickups` from (-112.2,1.95,-88.9) looking (-106.2,0.75,-97.2), plus all
existing frames re-rendered). All 395/395 checks pass.

Acceptance: **met.** 395/395 checks pass with no script errors; all library zones
are enterable and visually verified; four weapon pickups are functional and
displayed in the armoury; the scatter keep-out filter works; the Kenney rig is
animated as an ambient actor. Frame time with vsync off at 1280×720 is measured
in the smoke test (the probe reports the median over 300 frames). Windows `.exe`
export remains deferred (missing Godot 4.7.2 export templates).

## M6 — Navigation, missions and game systems

- `NavigationRegion3D` baked for the district; move the infected off direct steering
  onto `NavigationAgent3D` paths and close BUGS.md B-000.
- Patrol/tracked maintenance drones with sight + hearing perception and
  suspicion → investigate → search → return, reacting to drone and gun noise now
  that `GameManager.noise_made` exists.
- Mission resource: objectives, optional objectives, checkpoints, rewards.
- Move the HUD objective line from hard-wired flags to mission data.
- One complete mission from spawn to the radio tower.
- Main menu with continue/new game; pause menu and settings (graphics preset,
  resolution, fullscreen, volumes, mouse sensitivity, key rebinding); loading screen.
- Save/load slots using SaveSystem; checkpoint autosave.
- Controller navigation for all menus.
- In-game credits screen populated from `ASSET_CREDITS.md`.

Acceptance: the mission can be completed end to end; AI reacts to noise/sight and
does not track through walls or without stimulus; a new player can launch, change
settings, play, save, quit and resume without touching files or the editor.

## M7 — Polish and testing

- Bug burn-down, collision cleanup, camera feel tuning.
- Animation improvement pass (footstep audio sync, landing, drone).
- Audio mix and loudness pass.
- Performance profiling and optimization to a stable 50+ FPS worst case.
- Input testing (keyboard/mouse/gamepad), window resize, alt-tab.
- Export build test and fresh-machine launch check.
- Final capture set and updated documentation.

Acceptance: a new player completes the slice without developer intervention, with
no blocking bugs and stable performance.

## Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| No rigged character asset | Animation feels stiff | Resolved in `0.6.0-m4`: 23-character generated library, `DS_Player_Male` in use |
| Draw calls grow with interiors | Frame time on 940M | MultiMesh batching, LOD, shadow staging and strict prop budgets (M4 delivered; keep profiling) |
| AABB collision on offset-pivot models | Invisible walls / gaps | Authored collision is preferred; the AABB is only a fallback. Add a collider debug view and audit remaining fallback entries |
| Infected slide along walls without a navmesh | Chases read as broken | Baked `NavigationRegion3D` + `NavigationAgent3D` is the first M6 task (BUGS.md B-000) |
| Skinned bodies dominate draw calls | Frame time on 940M | Eleven infected plus sixteen ambient actors already cost ~149 draw calls over M5; add character LODs (BUGS.md B-001a) before any horde work |
| Drone camera + scan on GL Compatibility | Visual feedback reads poorly | Test with capture early in M2; use simple unlit highlights |
| Scope creep | Slice never finishes | Non-goals list in GAME_DESIGN §12 is binding |
