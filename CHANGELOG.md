# CHANGELOG — DEAD SIGNAL

All dates are local development dates. Version tags follow `0.x.y-mN`.

## Unreleased — main menu and loading screen

Boot flow moves to a proper front end: `project.godot` now starts at
`UI/main_menu/main_menu.tscn`, which loads the district behind a loading screen.

### Added

- **Main menu** (`UI/main_menu/`): DEAD SIGNAL title screen with NEW
  EXPEDITION, CONTINUE (enabled only when `user://dead_signal.cfg` exists) and
  QUIT; keyboard/gamepad focus with the play button focused on boot. New
  Expedition clears `ProgressState` and the save before loading.
- **Loading screen** (`UI/loading/`): full-screen overlay with a live progress
  bar, percentage and rotating gameplay tips, shown while the world scene
  loads.
- **UI theme** (`UI/theme.tres`): dark industrial panels, buttons (normal /
  hover / pressed / focus / disabled), sliders, progress bars and scrollbars
  built from `StyleBoxFlat` resources — no textures, one font
  (`ChakraPetch-Regular`).
- **Flow tests**: `tests/ui_flow_test.tscn` (headless menu -> world) and
  `tests/look_flow_test.tscn` (real window: menu -> world, then synthetic
  160 px horizontal / 120 px vertical mouse drags must move yaw and pitch and
  the body must follow).
- **Jump animation**: the player rig now plays `UAL_Jump_Start` on take-off and
  `UAL_Jump_Land` on landing through the existing one-shot action path, and a
  finished airborne clip falls back to `Falling` instead of snapping to a
  grounded pose.

### Changed

- The menu loads the world **synchronously** behind the overlay. Threaded
  loading (`ResourceLoader.load_threaded_request`) intermittently failed to
  resolve the district's dependencies on this machine (random "Could not
  preload resource" / "Parse Error" for a different `.glb` or `.tscn` on every
  run) and could hang, which left the game stuck on the menu or a black screen.
  The blocking load takes about one second.

### Fixed

- **Vertical mouse look**: camera pitch is stored in degrees but the mouse and
  stick deltas were converted to radians before being added, so up/down aim
  moved about 57x too slowly (a 120 px drag turned the view 0.5 degrees).
  Both the character camera and the drone camera now add degrees. Verified in a
  real window: a 120 px vertical drag pitches the camera 30 degrees and a
  160 px horizontal drag yaws it 40 degrees at 0.25 sensitivity.
- **Horizontal mouse look**: the camera now re-captures the cursor every frame
  while the run is live and on the first mouse motion, so a released cursor
  (alt-tab, overlay, load hand-off) can no longer leave the view frozen. The
  world also re-captures on the first click. Verified end-to-end: a 160 px drag
  at 0.25 sensitivity turns the camera 40 degrees and the body follows within
  0.01 degree.
- A first attempt wired a `PackedScene` preload of the menu into `GameManager`
  and used non-existent `SaveSystem.has_save()` / `request_state()` APIs plus
  static nested classes, which failed to parse and left the project unable to
  boot. The menu now uses the real APIs (`ProgressState.reset/save`,
  `SaveSystem.save_to_disk`, `GameManager.set_state`) and all state lives on
  the menu node, so nothing breaks if the overlay is missing.

## 0.8.0-m5 — 2026-11-11 — Model library

The M5 milestone ships every unique model from `D:\all models` as display or
functional content. Four weapon pickups are playable; 21 firearms mount as
display pieces in the armoury. The Korean village and the dungeon cistern are
real enterable zones, not horizon scenery.

### Added

- **Weapon pickups (4 functional)**: pump shotgun, compact SMG, six-shot
  revolver, bolt-action rifle. Each installs into the loadout, swaps the
  hand-held viewmodel, and brings its own damage/pellets/spread/recoil/noise
  stats from `WeaponCatalog`. 21 other guns from the Polyy pack remain
  display-only on the armoury racks.
- **Armoury** (`world/props/armoury.tscn`): an `IndustrialHall` at (-105,0,-95)
  with 21 wall-mounted display guns, 4 weapon pickups on the racks, interior
  lights at 2.2 energy, and a door that starts closed but unlocks without a
  flag (captures open it programmatically).
- **Field clinic** (`world/props/field_clinic.tscn`): an `IndustrialHall` at
  (-30,0,-115) with hospital beds, cupboards, medical machines, trays,
  bottles, test tubes and overhead lights at 2.2 energy.
- **Fuel depot / camp** (`district_library.json`): cargo containers, water
  tanks, road barriers, jerry cans, sleeping bags, storage rack, bush at
  (-110,20).
- **Korean village** (`district_library.json`): 21 `.gltf` structures (mud
  walls, slate roofs, paper doors, pavilion, bus shelter, outhouse, folk
  objects, yard items, stone street, wood pole) at (-95,100) with 17
  `blocker` colliders for pavilion posts, roof, bus shelter, jangseung,
  sotdae, dangsan tree, persimmon tree, scarecrow, and wood pole.
- **Dungeon cistern** (`world/props/cistern.gd/tscn`): a 10×10 m stone chamber
  at y=-3 with vaulted crown, north trench, `MOD_STAIR_01` descent (single
  33.2° ramp collider because the controller has no step-up), `mdvl_dungeon_arch_01`
  opening, terminal, medkit, 3 torch lights, and 4 `blocker` colliders. The
  ground plane splits into 4 strips with a hole (`thickness = 0.4`) so the
  cistern headroom is not clipped.
- **Ground hole** (`world/props/ground_plane.gd`): splits the ground mesh and
  its collision into 4 strips around the cistern stair cut.
- **Scatter keep-out** (`DistrictBuilder.KEEP_OUT` + `_blocked_by_keep_out`):
  five `Rect2` zones (armoury, clinic, cistern yard, fuel camp, village) that
  ring and disc scatters skip, fixing the dead tree growing through the
  armoury wall.
- **Kenney ambient character**: the 58-bone `characterMedium.fbx` rig with
  `Root|Idle` and `Root|Run` clips copied to a runtime `AnimationPlayer`
  (renamed `Idle`/`Walking`), atlas texture painted via `albedo_texture`, added
  as the 17th entry in `AmbientPopulation.ACTORS`.
- **Weapon pickup label fix**: removed `Label3D.no_depth_test` so pickup tags
  are occluded by walls.

### Changed

- `weapon_rotation_degrees`/`weapon_offset` calibration kept; sidearm barrel
  tracks the crosshair within ~9° (improved from the 11° regression in 0.7.1).
- `industrial_hall.gd` `light_energy` overridden to 2.2 in armoury/clinic for
  readable interiors.
- Capture framing revised: `field_clinic_interior`, `field_clinic_ward`,
  `fuel_depot` (aerial from (-122,6.5,34)), `village_house_interior`,
  `armoury_pickups` (from (-112.2,1.95,-88.9) looking (-106.2,0.75,-97.2)).
- `district_library.json` adds `tray_1` (existing) + `small_bottle_1` as a
  second clinic tray prop.

### Fixed

- Scatter keep-out prevents seeded rings from placing trees inside hand-built
  interiors (armoury, clinic, cistern, fuel, village).
- Pickup labels no longer bleed through walls (`no_depth_test` removed).
- Cistern stair is a single ramp collider (no step-up logic in controller).
- Ground `thickness` reduced from 1.0 to 0.4 so the cistern ceiling is not
  clipped.
- Cistern moved to courtyard west of pump house to avoid factory/pump-house
  AABB overlap.

### Known limitations

- Windows `.exe` export deferred (missing Godot 4.7.2 export templates).
- 21 guns are display-only; only 4 are functional pickups.
- Kenney `characterMedium` uses the 58-bone control rig (FK toes, IK
  controllers); the retargeted UAL clips are not yet hooked to it.
- `tray_2.glb` does not exist in the hospital pack; used `small_bottle_1.glb`
  as a second tray prop instead.
- Sidearm barrel tracks crosshair within ~9°; a fixed pitch offset only ever
  approximates the crosshair because the hand bone's frame drifts with the
  aim animation.

## 0.7.1-m5 — 2026-11-10 — Content and fix pass

A short pass driven by playtest feedback on the M5 build: the invisible wall, the
sidearm that would not follow the crosshair, nothing to heal with, unused character
models, and an expansion that could not be seen. No new milestone work — navmesh,
missions and menus are still M6.

### Added

- `systems/combat/health_pickup.gd` (`HealthPickup`): an `Area3D` (layer 32, mask 2)
  that finds the crossing body's `Health` child, calls `heal()`, emits a
  `ProgressState` notice and hides itself with a tween. It refuses at full health
  with a one-shot "HEALTH FULL" notice, removes the imported medkit's concave
  `StaticBody3D`, and has `respawn_seconds = 0` so a consumed kit stays gone.
- `world/props/medkit_pickup.tscn`: the pickup scene built on
  `SURV_MEDKIT_01.glb`, with a soft glow and a slow bob so it reads on the ground.
- Four medkits in `world/main.tscn`: the drone dock, the relay shed, the factory
  floor and the South Yard. Each heals 45 condition.
- `world/ambient/ambient_actor.gd` (`AmbientActor`): resolves idle/look/walk/fly/rest
  clips from a model's `AnimationPlayer` with fallbacks and runs a small
  idle → look → optional wander loop. No health, no collision, no combat; animation
  pauses beyond 48 m.
- `world/ambient/ambient_population.gd` (`AmbientPopulation`): a 16-entry data table
  (model, position, yaw, kind, leash, label) that instantiates one `AmbientActor` per
  entry — six survivors, the female explorer as a lookout, four looter faction
  models, and deer, dog, fox, rat and crow.
- Nine infected variant scenes under `enemies/infected/variants/`: runner, brute,
  stalker, crawler and overgrown on DS bodies, plus the four PSX Horror Monsters
  (shambler patient, shambler worker, black hound, flayed hound). Each exports only
  clip names, tuning and its own collider.
- The **South Yard** zone in `world/environments/layouts/district_01.json` and
  `world/main.tscn`: a 57 × 37 m fenced apron in the south-east (x 57–116,
  z 99–136) reached by a road spur, with stacked 20- and 40-foot containers, a
  second workshop hall clone, generator, locker, terminal and radio, gravel and
  rubble, a wrecked van, floodlights, its own five-body encounter, a medkit and a
  quarantine gate sign. 25 new layout entries; the district now builds 139 entries
  into 522 placed instances.
- `tests/perf_probe.gd`: `-- --yard` viewpoint that drops the player onto the South
  Yard apron for a second hot-spot measurement.
- Smoke-test section `_test_content_pass()` covering collider alignment, aim
  tracking while strafing, medkit healing and refusal, all sixteen ambient actors,
  all nine variant scenes and both encounter pools, and the South Yard apron,
  workshop, barrier, gate and ground.

### Changed

- `player/combat/player_combat.gd`: `_update_gun_pitch()` now derives the gun basis
  every frame. It takes the calibrated hand basis, computes the shortest-arc
  rotation that maps the barrel axis (`+X`) onto the camera forward vector, and
  slerps the result at 18/s. The old `_gun_pitch` accumulator is gone.
- `enemies/infected/infected_model.gd`: generalized from one hard-coded retargeted
  clip set to per-model clip exports (`idle_clip`, `walk_clip`, `attack_clips`, …)
  resolved by name with automatic fallbacks, so a DS body and a PSX monster share
  the same adapter.
- `world/enemies/encounter.gd`: added `variant_scenes` and `_scene_for()`; the ring
  spawn now picks a different body per slot instead of cloning one scene.
- `world/environments/district_builder.gd`: `_align_authored_collision()` compares
  the merged collider AABB against the merged mesh AABB in instance-local space and
  shifts the collider **bodies** horizontally when the offset exceeds 0.75 m. Only
  `.glb` instances run it; Y and the shared model root are never touched.
- `world/main.tscn`: second encounter, ambient population node, four medkits, the
  South Yard gate sign and eleven new ext_resources.
- `tests/smoke_test.gd`, `tests/capture.gd`, `tests/perf_probe.gd` extended for the
  new content; `project.godot` version `0.7.0-m5` → `0.7.1-m5`.

### Fixed

- **Invisible wall beside buildings.** Several hero GLBs were exported with a pivot
  a metre or two off the visible footprint, so the authored collider blocked empty
  air beside the building. The alignment pass moves those four collider bodies
  (warehouse, workshop, storage depot, utility building) onto the mesh; residual
  offset is under 0.45 m and the smoke test asserts it.
- **The sidearm did not follow the crosshair.** A fixed pitch offset was applied to
  the hand basis, but the hand's frame drifts with the aim animation, so the muzzle
  only roughly followed the camera. Mapping the barrel onto the camera forward keeps
  the error under 10° while strafing and aiming (previously 22.5°).
- **South Yard perimeter gaps.** Barrier lines placed at 5 m spacing with a 1.9 m
  barrier left 3.1 m holes; all three lines now place at 2 m spacing, so the
  perimeter is continuous and a ray across it blocks.
- **Hearing amplified quiet noises.** `Infected._on_noise()` compared the distance
  against `maxf(noise_radius, hearing_range)`, so the 30 m hearing range made a 9 m
  melee swing audible at 30 m and stretched the 26 m gunshot. It is capped now
  (`minf`): the documented 26 m gunshot and 9 m swing radii hold, and two smoke
  checks pin a 28 m shot as silent while a 20 m shot alerts.
- `_test_infected_variants` freed the spawned bodies before the checks ran: gravity
  and the `y < -20` out-of-bounds cleanup removed them during the frame wait. The
  bodies are now parked with `PROCESS_MODE_DISABLED`, which also cleared the
  exit-time leak and the "previously freed instance" script error.

### Verified

- Smoke test: **307 / 307 pass**, no script errors and no leaked instances
  (was 274; the content pass added 31 checks and the hearing fix added 2 more).
- Capture set: **46 PNGs** written `ok`, including `south_yard_aerial`,
  `south_yard_entry`, `south_yard_containers`, `south_yard_player`,
  `ambient_survivors` and `medkit_heal`. All six were reviewed: the apron, road
  spur, containers and second workshop read as a real zone; the ambient survivors
  stand on the ground and animate; the heal notice renders.
- On foot, vsync off, 1280×720, 300 frames: **13.52 ms avg / 13.74 ms median
  (74 FPS)**, p95 15.49 ms; **1,289 draw calls**, 201,642 primitives, 1,830 objects.
- Drone at 18 m: **11.43 ms avg / 11.73 ms median (87 FPS)**, p95 13.63 ms;
  **781 draw calls**, 77,628 primitives.
- On foot in the South Yard: **13.29 ms avg / 12.29 ms median (75 FPS)**,
  p95 18.75 ms, worst 22.33 ms; **873 draw calls**, 232,620 primitives.
- District build: **522 instances** from 139 entries in 501 ms, 13 batched draws.

### Known limitations

- The ambient cast is scenery, not simulation: no routines, dialogue, health or
  reactions to the player or the infected.
- Only base meshes are used. Every character's LOD1/LOD2 copies are still unused,
  and the ambient actors are culled only by pausing animation at 48 m.
- The South Yard is one enclosed zone, not a full expansion: no new objective,
  interior log or interaction chain.
- Medkits do not respawn and there is no inventory; the four fixed kits are the
  whole healing economy.

## 0.7.0-m5 — 2026-11-09 — Infected, weapons and combat

### Added

- `systems/combat/health.gd` (`HealthComponent`): max/current health, damage
  with a source position, `changed` / `damaged` / `died` signals. Shared by the
  explorer and the infected; nothing damages a body except through this node.
- `player/combat/weapon.gd`: base weapon with display name, cooldown, magazine,
  reserve, reload timer, `automatic`, `trigger()`, `start_reload()` and an
  `ammo_changed` signal.
- `player/combat/pistol_weapon.gd`: hitscan sidearm. One ray per round from the
  camera-aimed muzzle, configurable spread, range and hit mask, damage through
  `HealthComponent`, a shared `BoxMesh` tracer and `SphereMesh` impact spark, and
  a `GameManager.noise_made` event so the infected hear the shot.
- `player/combat/melee_weapon.gd`: sphere-overlap swing (1.7 m reach, 0.95 m
  radius, up to 4 targets) with its own noise event.
- `player/combat/player_combat.gd`: weapon slots, aim state, fire/reload/melee,
  weapon switching, camera recoil, the bone-attached sidearm viewmodel and the
  player death wiring.
- `player/camera/third_person_camera.gd`: aim rig (FOV 72 → 54, spring 4.0 → 2.4,
  shoulder 0.28 → 0.46, smoothed), `set_aiming()`, `kick()` recoil and decay.
- `player/controller/player_controller.gd`: `combat_aiming` (body squares to the
  camera and movement drops to 55 %) and aim-facing yaw when standing still.
- `player/animation/player_model.gd`: merges the retargeted UAL library at load,
  `set_armed()`, `set_aiming()`, `play_action()` and an `animation_finished` hook
  so one-shot actions own the body until they end.
- `enemies/infected/infected.gd` + `infected_model.gd` + `infected.tscn`: a
  drifter with an IDLE/WANDER/ALERT/CHASE/ATTACK/HIT/DEAD state machine, sight
  cone plus line-of-sight ray, hearing via `GameManager.noise_made`, direct
  steering with a wall whisker and soft separation, and an attack hit window
  part-way through the punch clip.
- `world/enemies/encounter.gd`: ring spawn around `spawn_center`, ground snap by
  ray, player clearance, death tracking and a `wave_cleared` signal.
- `UI/hud/game_hud.tscn` / `game_hud.gd`: combat subtree (crosshair, hit marker,
  condition bar, weapon and ammo readout), damage flash and a death panel, driven
  entirely by `PlayerCombat` signals through `bind_combat()`.
- Input actions `fire`, `aim`, `reload`, `melee`, `weapon_1`, `weapon_2` and
  `weapon_next`, plus physics layer 8 `Infected`.
- `tools/retarget_ual.gd`: bakes the Universal Animation Library onto the project
  rig and writes `assets/animation/retargeted/UAL_Retargeted.tres` (43 clips,
  named `UAL_<clip>`).
- `tools/dump_clip.gd` and `tools/dump_source_clip.gd`: diagnostics that print a
  baked or source clip's first/last track keys, used to prove the death clip's
  hips ended on the floor.
- `tests/combat_probe.tscn`, `tests/ual_probe.tscn`, `tests/anim_probe.tscn` and
  `tests/anim_direction_check.tscn`: visual and numeric checks for the sidearm,
  the infected poses and the retarget itself.

### Changed

- `world/main.tscn`: `Encounter` node (4 infected, ring radius 14 m around the
  district centre) so the wave sits ~44 m from the player spawn and cannot
  interfere with the earlier smoke-test passes.
- `player/player.tscn`: `Health`, `Combat`, `Pistol` and `Melee` children, group
  `player`, collision mask 129 so the explorer collides with infected bodies.
- `core/game_manager/game_manager.gd`: `noise_made(world_position, radius)` and
  `player_died` signals.
- `tests/smoke_test.gd`: `_test_combat()` re-boots the world (the persistence test
  frees it) and covers reload, hitscan damage, noise, sustained fire, melee,
  player damage and death, the aimed barrel direction and the settled death pose.
  **274 checks, 0 failures.**
- `project.godot`: version `0.7.0-m5`.

### Fixed

- The retarget baker's hips translation used the translation part of
  `animated * rest⁻¹`, which is the residual *in the rest frame* and therefore
  ignores the rotation it is cancelling. Every clip whose hips rotate while
  dropping (the death fall) kept the body at standing height: `UAL_Death01` left
  the corpse lying flat 0.9 m in the air. The bake now applies the plain
  world-space displacement `animated.origin - rest.origin`; the death clip's last
  hips key went from y=1.106 to y=0.102 and the corpse settles on the ground.
- The sidearm viewmodel was attached to the right hand bone with an uncalibrated
  rotation, so the barrel pointed across the body. The calibration is now
  measured (`Basis` of the animated hand in world space against the character's
  forward), exposed as `weapon_rotation_degrees` and pinned by a smoke-test check
  that the aimed barrel is within 6° of the body's forward (currently 0.0°).
- `infected.gd` called `_model_play_once()` with a blend argument the helper never
  took, which aborted the death transition with a parse error.

## 0.6.0-m4 — 2026-11-09 — Rigged explorer and open-structure collision

### Added

- `assets/characters/`: the project's own generated character library (23 rigged
  GLBs with PBR atlases, LODs and clip sets — players, survivors, infected,
  factions, animals). Copied from the pipeline output at
  `C:\Users\hp\dead-signal\assets\characters`; `.import` files and the redundant
  `*_texN.png` copies of the embedded atlases were excluded, leaving 215 files
  (114.6 MB).
- `player/player_model.tscn` now instances
  `assets/characters/player/male/DS_Player_Male.glb` (18,638 tris, 9 materials,
  22 bones, 16 clips) under a `Character` node.
- `tests/smoke_test.gd`: `_test_open_structures()` ray-checks that the water tower
  and radio tower footprints are walkable between their legs while the legs and
  mast still block.

### Changed

- `player/animation/player_model.gd` rewritten: instead of driving a primitive
  box rig by trigonometry it now selects an imported clip (`Idle`, `Walking`,
  `Jogging`, `Running`, `Crouching`, `CrouchWalking`, `Falling`) from ground
  speed, air/crouch state and sprint, crossfades with `blend_seconds`, sets loop
  modes on the looping clips and scales playback so the stride tracks real
  movement speed. `update_locomotion(...)` and `current_clip()` are unchanged, so
  the controller needed no edit.
- `player/player_model.tscn`: the `Character` node is rotated 180° because the GLB
  faces +Z while Godot's forward is -Z.
- `player/animation/player_model.gd`: the library is modelled in a 52° A-pose and
  its clips barely key the upper arms, so the explorer stood and walked with his
  arms out. A constant shoulder drop (-28° / +28°) is baked into a duplicated copy
  of every clip on load, including a constant arm track for clips that do not key
  one. Exposed as `left_arm_drop` / `right_arm_drop` (0 disables it).
- `district_builder.gd`: `_add_box_collision()` now returns early when the
  instantiated model already contains a `CollisionShape3D`. The generated AABB is
  kept only as a fallback for models without authored collision.
- District collision check now counts `CollisionShape3D` nodes under `District`
  (405 authored shapes) instead of bodies in the `world_collision` group.
- Version `0.5.0-m4` → `0.6.0-m4`.

### Fixed

- **Invisible walls at the water tower and radio tower.** Almost every project
  GLB ships authored collision as `-col` / `-convcol` / `-convcolonly` meshes,
  which the importer turns into a `StaticBody3D` plus shapes. The builder added a
  merged AABB on top of that for every `"collide": true` entry, so the lattice
  towers got a solid box filling the space between their legs. Trees, crates,
  containers, barriers and cars were over-collided the same way.
- Pen wall ray in the smoke test moved from x=14 to x=15; x=14 ran exactly along
  the seam between two 4 m wall segments and could miss it.

### Verified

- Smoke test: **238 / 238 pass** (was 232: four open-structure checks and two
  player-model checks added).
- Capture set: **40 PNGs**, all written `ok` with the rigged explorer in
  `player_spawn.png`, `player_factory.png` and `player_pen.png`.
- On foot, powered, vsync off, 1280×720, 300 frames: **10.21 ms avg / 9.28 ms
  median (98 FPS)**, p95 16.37 ms; **1,033 draw calls**, 123,547 primitives.
- Drone at 18 m, powered, uncapped: **7.51 ms avg / 7.12 ms median (133 FPS)**,
  p95 11.51 ms; 708 draw calls, 57,978 primitives.

### Known limitations

- The player GLB's LOD1/LOD2 meshes are imported but unused; the character is a
  single skinned mesh with no distance LOD yet.
- The A-pose correction is a runtime workaround. The right fix is to bake the
  shoulder drop into the character generator so all 23 characters animate with
  their arms down.
- The other 22 characters (survivors, infected, factions, animals) are imported
  and previewable in the library project, but no NPC or AI system places them in
  the district.
- Player collision is still the 0.34 m × 1.75 m capsule from `player.tscn`; the
  character's hands and pack can clip through thin geometry.

## 0.5.0-m4 — 2026-11-09 — Milestone 4 catch-up: interiors, wind and input

### Added

- `world/props/industrial_hall.gd`: a parameterised modular hall shell (walls,
  floor/roof grid, door gap plus lintel, facade vents/pipes/meter box), with a
  `power_restored`-gated `HingedDoor`, a `DataTerminal`, an `InteriorZone`,
  three powered lamps and MultiMesh batching for every repeated piece.
- `world/props/factory_hall.tscn`: a 24 × 16 m factory floor at (-80, 0, 15.37),
  flush against the factory's south facade. Terminal `factory_floor_terminal` →
  log `factory_floor_log`; sign `FACTORY FLOOR`.
- `world/props/warehouse_bay.tscn`: a 20 × 16 m bay 3 at (70, 0, 44.8), flush
  against the warehouse's north facade. Terminal `warehouse_bay_terminal` → log
  `warehouse_bay_log`; sign `WAREHOUSE BAY 3`.
- Both halls are registered in `district_01.json` as model entries.
- `shaders/vegetation.gdshader`: GPU vertex sway driven by the global
  `wind_strength` / `wind_direction` parameters, with height-scaled bend and a
  gust term. `DistrictBuilder` applies it automatically under
  `res://assets/vegetation/` and `res://assets/trees/` (override with
  `"sway": true|false`), keeps albedo/roughness/metallic/vertex colour, and
  duplicates the mesh for MultiMesh batches (no per-surface override exists).
- `WeatherSystem` presets now carry `wind_strength` (0.4 / 0.75 / 1.0) and
  `wind_dir`, both pushed to the renderer globals; `get_wind_strength()` and
  `get_wind_direction()` expose them for tests.
- `core/input_guard/input_guard.gd`: drops joypad events and action strengths
  while `Input.get_connected_joypads()` is empty, which fixes phantom movement
  from a broken vJoy virtual device. Keyboard/mouse paths are unaffected;
  `accept_synthetic_input` is the headless-test hook.
- `tests/perf_probe.gd`: `-- --uncapped` disables vsync and `Engine.max_fps` so
  frame times reflect real headroom.
- `export_presets.cfg`: a Windows Desktop preset (x86_64, embedded PCK, tests,
  tools, screenshots and docs excluded) writing `build/DEAD_SIGNAL.exe`. The
  preset validates; the export itself still needs the 4.7.2 export templates.

### Changed

- Hall roofs cast shadows (floors and sealed props do not), so the sun no longer
  floods the interiors and the powered lamps read as the light source.
- The doors on both halls are lit and signposted from the outside, giving the long
  factory/warehouse facades a readable entrance.
- Version `0.4.0-m4` → `0.5.0-m4`.

### Fixed

- **Player drift:** the character walked off spawn and the camera turned on its
  own on the target laptop. The cause was a vJoy virtual HID device in an error
  state streaming stick axes while Godot listed no joypad. The in-game guard
  filters those axes instead of changing system drivers. Ten consecutive boots
  now hold the player at `(0, 0.000127, 58.0)`.
- Sway materials were initially assigned with `set_surface_override_material` on
  `MultiMeshInstance3D`, which does not support per-surface overrides; batches
  now use a duplicated `ArrayMesh` with the sway materials.

### Verified

- Smoke test: **232 / 232 pass** (21 checks per hall, plus sway and wind checks).
- Capture set: **40 PNGs** (factory floor exterior/interior/terminal, warehouse
  bay exterior/interior/terminal, grass and undergrowth close-ups).
- On foot, vsync off, 1280×720, 300 frames: **10.00 ms avg / 10.38 ms median
  (100 FPS)**, p95 13.19 ms; **1,041 draw calls**, 88,993 primitives.
- Powered on foot: 10.06 ms avg; drone at 18 m powered: **8.43 ms avg (119 FPS)**,
  708 draw calls.

### Known limitations

- **No Windows `.exe` yet.** `export_presets.cfg` is committed and valid, but the
  machine has no Godot 4.7.2 export templates, so the release export stops at
  `No export template found at the expected path`. Install
  `Godot_v4.7.2-stable_export_templates.tpz` (1.28 GB, official Godot release) and
  run `--export-release "Windows Desktop" "build/DEAD_SIGNAL.exe"`.
- The factory and warehouse hero GLBs are single shells with one solid AABB; the
  walkable halls sit flush against their facades instead of inside them.
- Mirror puddles remain impossible in GL Compatibility (no reflection probes).
- Loose debris still does not move with the wind; only vegetation sways.
- Hall interiors are functional rather than dressed: same modular kit, a handful
  of props and three lamps each.

## 0.4.0-m4 — 2026-11-08 — Milestone 4: World and Atmosphere

### Added

- Weather (`world/weather/weather_system.gd`): three presets (overcast, rain,
  storm) blending sky, sun, fill, fog and exposure; a 50–95 s auto cycle with a
  35 % storm chance; rain as a `CPUParticles3D` volume; lightning flashes with a
  delayed thunder signal; and a `wetness` global shader parameter for the ground.
  `F4` cycles the weather for review.
- `world/weather/interior_zone.gd`: an Area3D that reports occupancy, suppresses
  rain under a roof and tells the audio system the player is indoors.
- Ambience (`world/audio/world_audio.gd`): looping wind, rain and interior hum
  beds that crossfade by weather and indoor state, a two-player thunder pool, and
  positional drip/spark one-shots.
- Procedural audio generator (`tools/audio_gen.gd` + `audio_gen.tscn`):
  re-runnable synthesis of `wind_loop`, `rain_loop`, `hum_loop`, `thunder`,
  `drip` and `spark` into `assets/audio/`.
- Pump-house annex (`world/props/pump_house.gd` + `.tscn`): a 12 × 12 m,
  6 m-tall procedural shell at (-46, 0, 14) with a `power_restored`-gated door, a
  north-wall catwalk at 2.8 m with a flush ramp, a maintenance terminal
  (`pump_house_terminal` → `pump_house_log`), three powered lamps, an interior
  zone, dust motes, a dripping pipe and an occasional spark.
- `world/props/streetlight_bank.gd`: finds every `ENV_STREETLIGHT_01` post in the
  built district (13), adds a sodium lens and a shadowless OmniLight3D to each,
  and fades the whole bank on when `power_restored` is set.
- Ground shader responds to the `wetness` global with darker, glossier shading.
- Capture additions: `weather_rain`, `weather_storm`, `weather_lightning`,
  `streetlights_powered`, and six pump-house shots (sealed, exterior, door,
  interior, catwalk, terminal prompt).
- Perf probe options: `--powered` (feed restored), and the isolation flags
  `--no-rain`, `--no-streetlights`, `--no-pump`. Draw calls are now reported as a
  median over the 300 sampled frames instead of one instantaneous read.

### Changed

- `DistrictBuilder` batches layout repeats into `MultiMeshInstance3D` per scene
  and mesh surface (`"batch": true`, non-colliding entries only), wires optional
  `lod_scene` / `lod_distance` variants and a `visibility_end` far cull.
- District counts: **415 instances**, 13 batched draw nodes.
- Door and shed status lamps were rebalanced (emission 2.4 → 1.1) so a locked
  door reads red and an unlocked one green instead of both clipping to white.
- Pump-house floors, roofs, walls, railings, pipes and crates are merged into
  MultiMeshes; floors, roofs and sealed interior props no longer cast shadows.
- `world/main.tscn` gains `Weather`, `WorldAudio` and `StreetLights`; the developer
  overlay shows the current weather.
- Version `0.3.0-m3` → `0.4.0-m4`.

### Fixed during the milestone

- The catwalk ramp met the deck with a ~10 cm lip that snagged the character
  controller; the ramp surface now lines up flush with the deck.
- The annex door light fixture occluded the painted sign; the fixture moved below
  the sign and the sign moved proud of the wall.
- The annex cost 358 draw calls on foot, mostly shadow-map draws for interior
  props nobody can see casting. Batching plus shadow staging brings it to ~90.
- Rain fell through the pump-house roof; the interior zone now suppresses it.
- Capture stalls: screenshot runs must pass `--fixed-fps 60 --disable-vsync`,
  otherwise window throttling can add minutes of idle frames between shots.

### Measured

- Smoke test: **182 / 182 pass** (27 pump-house checks, 6 streetlight checks,
  plus the existing weather, interaction, drone and save checks).
- On foot (940M, 1280×720, 300 frames): **60 FPS**, avg 16.63 ms, median 16.63 ms,
  p95 17.16 ms, worst 17.38 ms; **1,035 draw calls** (median), 86,497 primitives.
- Drone at 18 m: **60 FPS**, avg 16.64 ms, median 16.64 ms; **702 draw calls**,
  57,756 primitives.
- With the feed restored: the same 1,035 / 702 draws — the new lights are
  shadowless and add no geometry beyond the 13 lenses.
- Batching alone took the pre-M4 on-foot count from 1,275 to 939 and drone from
  897 to 698; the annex and its street lighting add about 96 draws back on foot.
- Capture set: **32 PNGs** reviewed, including the six annex shots and the
  sodium-lit road.

### Notes

- The factory and warehouse interiors were **not** opened in M4; the annex was
  built instead as the second finished interior. The factory/warehouse pass stays
  deferred rather than half-built.
- No mirror puddles: GL Compatibility has no reflection probes, so wetness is
  shading-only.
- Vegetation is static; weather does not move grass or trees.
- Streetlights and interior lamps cast no shadows by design (cost control on the
  940M target).

## 0.3.0-m3 — 2026-11-08 — Milestone 3: Interaction and Puzzles

### Added

- `ProgressState` autoload (`core/progress_state/progress_state.gd`): one in-memory
  record of boolean flags, recovered logs and resolved signal metadata, with
  `flag_changed` / `log_read` / `notice` / `state_changed` signals. Persisted
  through `SaveSystem.set_progress("world", ...)`; `persistence_enabled` allows
  memory-only test and capture runs.
- `systems/interactions/`:
  - `Interactable` (Area3D, Interactable layer): prompt/blocked prompt, hold
    seconds, one-shot use, `required_flag` / `deny_flag`, `interacted` /
    `interaction_denied` signals and overridable `_can_interact` / `_on_interact` /
    `_on_denied` hooks.
  - `InteractionSensor`: 3.6 m chest ray along the camera aim (world + interactable
    mask), focus resolution, HUD accessors, event-driven single presses and polled
    holds. Runs only while playing and on foot.
  - `HingedDoor`: flag lock, swinging leaf, status lamp, collision blocker cleared
    while open, open/close prompts and audio.
  - `DataTerminal`: held read, log download, flag payload, archived prompt and
    denied feedback.
  - `BreakerPanel`, `BreakerLever`, `CabinetShutter`: gated shutter, four levers,
    fixed **3-1-4-2** sequence, trip/reset on a mistake, power restore with flag,
    log, checkpoint and audio.
  - `PoweredLight`: dark fixture that flickers on when the feed is restored and
    restores lit after a reload.
- `world/props/relay_shed.tscn` + `relay_shed.gd`: procedural 8 × 8 m relay shed
  assembled from modular kit pieces, with doorway, lintel/sign, maintenance
  terminal, breaker cabinet, two powered lamps and per-piece box blockers. Placed
  once from `district_01.json` at (12, 0, -60).
- `main.tscn`: `DockTerminal` (evacuation notice, keypad code 4-4-1-7, sets
  `shed_code_known`), `DockPowerLight`, and the DS-07 scan payload on
  `SubstationBreaker` (`feeder_map` flag + feeder-map log).
- `GameHUD`: interaction prompt with warning colour and hold bar, field log on
  **Tab**, chain-aware objective line, log/notice toasts.
- Input: `objectives` (Tab) for the field log; `interact` (E) is now active on foot.
- Six M3 captures: `shed_exterior`, `shed_terminal_prompt`,
  `shed_cabinet_prompt`, `shed_cabinet_open`, `shed_powered`,
  `shed_exterior_powered`.

### Changed

- `tests/capture.gd` and `tests/perf_probe.gd` became scene entry points
  (`capture.tscn`, `perf_probe.tscn`), matching the smoke test.
- Captures recall the drone before the on-foot M3 shots and compose prompt images
  with a free camera while `_aim_player()` positions the sensor.
- Capture and perf runs snapshot, disable, reset and restore `ProgressState`, so a
  review run never writes to the real save.
- Version `0.2.0-m2` → `0.3.0-m3`.

### Fixed during the milestone

- **Single-press interactions were lost.** A press released before the next
  `_process` was never seen as `is_action_just_pressed` (confirmed with a synthetic
  input probe). Presses are now queued in `_unhandled_input()` and OR'd with the
  polled state; holds still poll.
- **`--script` tool runs failed to compile M3 scripts** with `Identifier not found:
  ProgressState` / `AudioManager`. Capture and perf now run as scenes, like the
  game and the smoke test.
- **M3 captures showed drone HUD in on-foot shots.** The capture now recalls the
  drone first and rebinds the player camera before framing.

### Measured

- Smoke test: **131/131 pass**, including progress isolation, door locking/unlocking,
  terminal logs, cabinet gating, a wrong-sequence trip, the correct 3-1-4-2
  restore, checkpoint/objective/lights, field-log open/close, and cold/solved shed
  restore.
- District: 414 placements, 499 district children, 85 generated collision bodies.
- On foot (940M, 1280×720): 60 FPS, avg 16.64 ms, median 16.68 ms, p95 18.57 ms,
  worst 24.40 ms; 1,275 draw calls, 88,676 primitives.
- Drone at 18 m: 60 FPS, avg 16.64 ms, median 16.65 ms, p95 17.61 ms, worst
  20.44 ms; 897 draw calls, 57,490 primitives.
- Capture set: 23 PNGs reviewed, including the six new shed shots.

### Notes

- The milestone's first interior was rescoped to the relay shed; the factory door
  and multi-terminal chain move to the M4 interior pass.
- Progress is one implicit world save. There is no continue/new-game screen or
  slot UI yet (M6).
- Gamepad hold interactions are mapped but were not physically tested.
- Draw calls rose from 1,062–1,116 to 1,275 on foot; still 60 FPS, but batching is
  now the first M4 target.

## 0.2.0-m2 — 2026-11-08 — Milestone 2: Drone Gameplay

### Added

- Scout drone actor (`drone/scout_drone.tscn`, `drone/controller/scout_drone.gd`):
  - CharacterBody3D flight with 7.0 m/s cruise, 11.0 m/s boost, 3.6 m/s vertical,
    13 m/s² acceleration, 0.35–55 m altitude clamp and world collision.
  - Rotor nodes collected by name from the imported GLB and spun every frame;
    body pitches with forward speed, rolls with strafe, and bobs while hovering.
  - Scale-in "deploy pop", motor loop with speed-driven pitch/volume.
- Drone camera (`drone/camera/drone_camera.gd`): top-level chase rig, SpringArm3D
  collision, 2.5 m arm, 82° FOV, raw mouse look, gamepad look, C recenter.
  Input is gated to drone mode so it never fights the character camera.
- `DroneSystem` (`drone/drone_system.gd`): deploy/recall, follow and exploration
  modes, camera hand-off, battery, range, scan routing and HUD updates.
- `DroneBattery`: 100-unit charge, 0.7/s flight drain, 1.5/s boost drain, 7 per
  scan, 25 % low warning, 22/s recharge inside a 5 m dock radius.
- Scanning (`drone/scanning/`):
  - `DroneScanner`: 18 m range, 32° half-angle cone, 1.1 s pulse, 1.4 s cooldown,
    line-of-sight raycast, ground pulse ring and flash light.
  - `ScanTarget`: revealable signal echo with idle pulse, amber → cyan reveal,
    beam and billboard label.
  - Four hand-placed targets: pad relay, substation breaker, tower transmitter and
    container manifest (the last requires flying above the container).
- Sealed transformer pen (16 × 8 m, 3 m solid walls, no gate or ladder) built from
  12 kit wall segments around the substation breaker, with a concrete patch,
  generator and electrical cabinet inside. It is the authored drone-only space:
  the player is walled out, the drone flies over and drops in.
- Range rules: link degrades beyond 40 m, auto-recall at 68 m, auto-recall on an
  empty battery.
- `GameHUD` (`UI/hud/game_hud.tscn`): always-on HUD with drone telemetry (battery,
  link, range, flight mode), scan progress/prompt, event toasts, discovery panel,
  signal-static overlay driven by range, contextual control hints and the pause
  overlay. The developer overlay is now F3-only and no longer owns pause.
- `shaders/signal_static.gdshader`: cheap procedural grain, scanlines and vignette
  for weak-link feedback (no screen reads, GL Compatibility safe).
- Input map: `drone_deploy` (F / gamepad Y), `drone_scan` (R / RMB / R3).

### Changed

- `GameManager` owns `ControlMode { ON_FOOT, DRONE }` and emits
  `control_mode_changed`; the player controller and both cameras gate input by it.
- `PlayerController` gains `set_control_enabled()`; the character freezes while the
  drone is piloted.
- `world/main.tscn` wires `GameHUD`, `DroneDockMarker`, `ScanTargets`, `Drone` and
  `DroneSystem`; the dock is at (2.6, 0.62, 53.2).
- Pause overlay moved from `DevHUD` to `GameHUD`.

### Fixed during the milestone

- `player.tscn` stored `../Model` and `../CameraRig`, which resolved outside the
  player scene. The procedural walk animation and camera-relative movement had
  been silently disabled since M1. Both paths are now local.
- The locomotion rig was looked up as `Model/Rig` instead of the model root that
  owns `update_locomotion`; animation now runs.
- Duplicate `_control_enabled` declaration (introduced and removed in this
  milestone) broke the player script.
- Duplicate low-battery toast path (battery signal + range check) removed.
- Smoke-test exit now waits for one-shot UI audio so quitting does not leak a live
  playback.

### Measured

- Smoke test: **74/74 pass** (35 M1 checks + 39 drone checks, including the sealed
  pen raycast and in-pen scan).
- District: 413 placements, 498 district children, 85 generated collision bodies.
- On foot (940M, 1280×720), two runs: 60 FPS locked, avg 16.64 ms, p95 17.12 /
  17.52 ms; 1,116 / 1,062 draw calls, 86,176 / 80,562 primitives. Two isolated
  single-frame hitches (21.6 ms, 26.1 ms) were recorded; p95 stayed under 18 ms.
- Drone mode at 18 m altitude: 60 FPS locked, avg 16.65 ms, p95 16.99 ms, worst
  17.32 ms; 711 draw calls, 55,012 primitives.
- Capture set extended with `drone_mode`, `drone_scan`, `drone_scan_pulse`,
  `drone_range`, `drone_pen`, `player_pen` and `zone_pen` screenshots; all
  reviewed.

### Notes

- The drone only informs: it reveals signal echoes, never opens doors, throws
  switches or carries items. Interaction remains M3.
- Discoveries are session-only; nothing is written to SaveSystem yet.
- No dedicated low-battery chirp or deploy/landing sound: the motor loop and UI
  cues are the only drone audio in this build.

## 0.1.0-m1 — 2026-11-08 — Milestone 1: Project Foundation

### Added

- New project at `D:\projects\dead-signal` (Godot 4.7.2, GL Compatibility,
  1280×720, input map for on-foot/drone/UI actions, named physics and render
  layers).
- Core autoloads:
  - `GameManager` — boot/playing/paused/menu state, checkpoint storage, respawn,
    quality presets.
  - `SaveSystem` — ConfigFile settings and progress records with change signal.
  - `AudioManager` — Music/SFX/UI buses, 6-player UI pool, positional one-shot
    helper, volume application from settings.
  - `SceneManager` — registered scene keys and fade transitions.
- Player:
  - `PlayerController` (CharacterBody3D): camera-relative acceleration movement,
    sprint, crouch, jump with coyote time and input buffer, landing signal.
  - `ThirdPersonCamera`: top-level orbit rig, SpringArm3D wall collision, raw
    mouse look, gamepad look, recenter, sensitivity from settings.
  - `player_model.tscn` + `player_model.gd`: procedural box rig with walk/run,
    crouch, air pose, lean, bob and idle breathing (temporary art).
- World:
  - `world/main.tscn`: overcast procedural sky, fog matching the horizon,
    low sun + fill light, linear tonemap with mild grade, 2 km ground plane with
    a procedural gravel/dirt/moss shader, map bounds, spawn marker, developer HUD.
  - `DistrictBuilder` interpreting JSON: `model`, `line`, `ring`, `scatter`,
    `patch`, tints, and generated AABB collision.
  - `district_01.json`: 7 hero buildings, radio and water towers, 4 road routes,
    streetlights, power poles, railings, containers, vehicles, barriers, puddles,
    debris, rocks, dead trees, bush/grass scatter, tree ring, drone pad and dock.
  - `world/props/road_tile.tscn`: asphalt shader tile with painted dash (Kenney
    road GLBs render untextured due to KHR_texture_transform).
- UI:
  - Developer HUD (F3): FPS, frame ms, draw calls, primitives, position, speed.
  - Pause overlay (Esc) with cursor release.
- Tooling:
  - `tools/asset_audit.gd` → `documentation/asset_catalog.json` (400 imported
    scenes with AABB sizes and origins).
  - `tools/inspect_model.gd` for material/UV diagnosis.
- Tests:
  - `tests/smoke_test.tscn` — 35 checks across settings, layout, collision,
    movement, sprint, jump, respawn, pause and save round-trip.
  - `tests/capture.gd` — 9 real-renderer screenshots.
  - `tests/perf_probe.gd` — frame-time distribution and draw-call counts.

### Fixed during the milestone

- South/north map bounds were 300 m deep and overlapped the whole district,
  silently pushing the player 2.34 m sideways at spawn. Wall shapes are now
  300×24×4 with correct orientation.
- Player was spawned inside a crate; crates moved away from the spawn pad.
- Camera no longer needs a manual bind: it binds to its parent on ready.
- Sprint input order made crouch able to cancel sprint incorrectly; order fixed.

### Measured

- Smoke test: **35/35 pass**.
- Performance (940M, 1280×720): 60 FPS locked, avg 16.64 ms, p95 17.39 ms,
  worst 17.86 ms over 300 frames; 1,017 draw calls, 83,386 primitives.

### Notes

- Assets copied from the previous project (306 GLB, 9 WAV, Chakra Petch) and
  re-imported; no `.import` files were carried over.
- Audio is wired but silent: no sounds are triggered yet.
