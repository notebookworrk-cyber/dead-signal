# TASKS — DEAD SIGNAL

Updated: 2026-11-10 (Milestone 5.1 content pass complete at `0.7.1-m5`; Milestone 6 next).

## Completed

### Milestone 1 — Foundation
- [x] Audit previous project, hardware and Godot installation.
- [x] Create new project scaffold and folder architecture.
- [x] Configure renderer, input map, physics/render layers, autoloads.
- [x] Implement GameManager, SaveSystem, AudioManager, SceneManager.
- [x] Implement third-person controller (walk/sprint/crouch/jump).
- [x] Implement orbit camera with spring-arm collision and settings sync.
- [x] Build procedural player model and locomotion animation.
- [x] Implement data-driven DistrictBuilder and collision generation.
- [x] Replace the placeholder box rig with the generated rigged explorer
      (`0.6.0-m4`) and stop wrapping authored-collision models in AABBs.
- [x] Author district layout (398 placements, 71 collision bodies).
- [x] Build ground shader, road tiles, sky/fog/lighting/grade.
- [x] Add spawn handling, map bounds, pause overlay, developer HUD.
- [x] Write 35-check headless smoke test (35/35 pass).
- [x] Add screenshot capture and performance probe.
- [x] Generate asset catalog (400 imported scenes).
- [x] Write README, GAME_DESIGN, TECHNICAL_ARCHITECTURE, ROADMAP, CHANGELOG,
      BUGS, ASSET_CREDITS, PROJECT_AUDIT, TASKS.

### Milestone 2 — Drone gameplay
- [x] Drone actor scene + controller (hover, yaw, vertical, collision).
- [x] Rotor animation, tilt, hover bob, deploy scale pop.
- [x] Deploy/recall and a 0.3 s camera hand-off.
- [x] Follow and exploration modes.
- [x] Control-mode gating; player frozen while piloting.
- [x] Battery drain, scan cost, low warning, dock-only recharge.
- [x] Range limit, signal degradation, auto-recall at 68 m / empty battery.
- [x] Scan cone with LOS, pulse VFX, cooldown and clear success/failure feedback.
- [x] Four scan targets (pad relay, substation, tower, container roof).
- [x] Sealed transformer pen around the substation breaker (3 m walls, no gate)
      as the authored drone-only space; drone flies in and scans from inside.
- [x] Drone audio: motor loop with speed-reactive pitch/volume + UI cues.
- [x] Always-on GameHUD with telemetry, scan prompt, discovery, toast, static.
- [x] Move pause overlay from DevHUD to GameHUD; make DevHUD F3-only.
- [x] Extend smoke test with 39 drone checks (74/74 pass).
- [x] Drone-mode screenshot captures and drone-mode perf probe.
- [x] Capture and review the pen (`drone_pen.png`, `player_pen.png`,
      `zone_pen.png`).
- [x] Fix player model/camera path bug that disabled locomotion and
      camera-relative movement.
- [x] Update all project documentation for M2.

### Milestone 3 — Interaction and puzzles
- [x] `Interactable` base class (prompts, blocked prompts, hold, flag gates,
      one-shot, signals).
- [x] `InteractionSensor` chest ray with focus, event-driven presses and holds.
- [x] HUD interaction prompt, hold bar, Tab field log and chain-aware objective.
- [x] Hinged relay-shed door with flag lock, status lamp and collision blocker.
- [x] `DataTerminal` with log payloads, flag payloads and archived prompts.
- [x] Procedural relay shed (8 × 8 m shell, doorway, terminal, cabinet, lamps,
      props, box blockers) placed from the district JSON.
- [x] Gated breaker cabinet, four levers and the 3-1-4-2 trip/reset/power chain.
- [x] Power restore flag, field log, checkpoint `relay_shed_power`, powered lights.
- [x] `ProgressState` autoload with flags/logs/signals and SaveSystem `world`
      persistence.
- [x] DS-07 scan payload sets `feeder_map` and writes the feeder-map log.
- [x] Save restore: open cabinet, all levers on, both lamps lit.
- [x] Convert capture/perf tools from `--script` to scenes.
- [x] Extend smoke test to 131 checks (progress isolation, full chain, trip,
      lights, field log, cold/solved restore).
- [x] Capture and review six M3 screenshots; re-measure on-foot and drone perf.
- [x] Update all project documentation for M3 and bump to `0.3.0-m3`.

### Milestone 4 — World and atmosphere
- [x] MultiMesh batching for rings/scatter/patch entries in `district_builder.gd`
      (417 instances, 13 batched draw nodes).
- [x] LOD variant wiring (`lod_scene`, `lod_distance`) and far cull
      (`visibility_end`) per layout entry.
- [x] Weather state machine (`WeatherSystem`): overcast → rain → storm, 50–95 s
      auto cycle, pinned for tests/captures, F4 debug cycle.
- [x] Rain volume via `CPUParticles3D`, lightning flashes, thunder signal.
- [x] Global `wetness` shader parameter and wet ground response.
- [x] `InteriorZone` (rain suppression, indoor state, audio ducking) and the
      pump-house zone.
- [x] `WorldAudio`: wind/rain/interior hum beds, thunder, drip and spark one-shots.
- [x] Re-runnable procedural audio generator (`tools/audio_gen.tscn`).
- [x] Procedural pump-house annex (`world/props/pump_house.gd`): gated door,
      catwalk, ramp, terminal log, powered lamps, dust/drip/spark ambience.
- [x] `StreetLightBank`: sodium lenses and gated OmniLights on all 13 layout posts.
- [x] Door status lamp rebalanced so locked/unlocked reads red/green.
- [x] Annex repeats batched into MultiMeshes; no shadow casting from floors, roofs
      or sealed interior props.
- [x] Extend smoke test to **182 checks** (annex, weather, streetlights).
- [x] Extend capture set to **32 PNGs** and review the M4 shots.
- [x] Perf probe isolation flags (`--drone`, `--powered`, `--no-rain`,
      `--no-streetlights`, `--no-pump`) and per-frame draw-call median.
- [x] Update all project documentation for M4 and bump to `0.4.0-m4`.

### Milestone 4 — catch-up pass (0.5.0-m4)
- [x] Investigate player drift: a broken vJoy HID device streams phantom axes with
      no connected joypad reported. Add `InputGuard` and wire it into movement,
      camera, drone, interaction and pause input.
- [x] Verify the fix across ten boots; player and camera stay pinned at spawn.
- [x] Uncapped perf mode (`-- --uncapped`) and real frame-time measurement.
- [x] Wind-reactive vegetation: `vegetation.gdshader`, builder auto-application,
      batch-safe sway mesh, weather wind presets and globals.
- [x] `industrial_hall.gd` with a parameterised shell, gated door, terminal,
      interior zone, lamps, facade detail and batching.
- [x] Factory floor hall (24 × 16 m) and warehouse bay 3 (20 × 16 m) scenes plus
      layout entries.
- [x] Extend smoke test to **232 checks** (both halls, sway, wind).
- [x] Extend capture set to **40 PNGs** (halls, vegetation).
- [x] Re-measure perf with vsync off: 10.0 ms on foot, 8.4 ms powered drone.
- [x] Update all project documentation and bump to `0.5.0-m4`.

### Rigged explorer and open-structure collision (0.6.0-m4)
- [x] Locate the generated character library (`C:\Users\hp\dead-signal\assets\characters`,
      23 rigged GLBs) and copy it into `assets/characters` without `.import` files
      or duplicated texture copies (215 files, 114.6 MB).
- [x] Replace the procedural box rig with `DS_Player_Male.glb` (18,638 tris,
      22 bones, 16 clips) in `player_model.tscn`.
- [x] Rewrite `player_model.gd` to select clips from speed/ground/crouch/sprint,
      crossfade, set loop modes and scale playback; keep `update_locomotion()`.
- [x] Fix model facing (GLB is +Z; `Character` node carries a 180° yaw).
- [x] Bake the library's A-pose correction (shoulder drop) into the clips at load,
      so idle/walk/run do not play with the arms out.
- [x] Diagnose the invisible walls at the water and radio towers: the builder
      wrapped models with authored collision in a merged AABB.
- [x] Skip the generated box when an instance already has a `CollisionShape3D`;
      keep it as a fallback for models without authored collision.
- [x] Add `_test_open_structures()` tower rays and two player-model checks; extend
      smoke test to **238 checks**.
- [x] Re-import, re-run the smoke test (238/238), regenerate all **40 captures** and
      inspect the player shots.
- [x] Re-measure perf with vsync off (10.40 ms on foot, 7.51 ms powered drone).
- [x] Update all project documentation and bump to `0.6.0-m4`.

### Infected, weapons and combat (0.7.0-m5)
- [x] Import the Universal Animation Library (`UAL1_Standard.glb`, 43 clips, CC0),
      the PSX Horror Monsters infected variants and the Polyy pistol, each with its
      licence file and an ASSET_CREDITS entry.
- [x] Write `tools/retarget_ual.gd` and bake the UAL clips onto the 22-bone rig
      (`UAL_Retargeted.tres`, 43 clips named `UAL_<clip>`).
- [x] Verify the bake numerically (`tests/anim_direction_check.tscn`: every mapped
      bone under 8° direction error for `Idle`, `Walk`, `A_TPose`) and visually
      (`tests/anim_probe.tscn` contact sheet).
- [x] Fix the bake's hips translation (rest-frame residual → world-space
      displacement); the death clip now settles the corpse on the ground.
- [x] `HealthComponent` shared by player and infected.
- [x] Weapon base + hitscan pistol (spread, tracer, impact, noise) + melee swing.
- [x] `PlayerCombat`: slots, aim, fire, reload, melee, switching, recoil, death.
- [x] Bone-attached sidearm with a measured local calibration and a smoke-test
      direction check.
- [x] Camera aim rig (FOV/spring/shoulder easing) and view kick.
- [x] Aim stance: body squares to the camera, movement drops to 55 %.
- [x] Infected FSM with sight cone, LOS ray, hearing, direct steering with wall
      whisker and separation, attack hit window, hit reaction and death.
- [x] `Encounter` ring spawn (4 infected, 14 m radius) with ground snap and
      death tracking.
- [x] Combat HUD: crosshair, hit marker, condition bar, weapon/ammo, damage flash,
      death panel.
- [x] Input actions and physics layer 8; `GameManager.noise_made` / `player_died`.
- [x] Extend the smoke test to **274 checks** (combat, reload, noise, melee,
      player damage/death, aimed barrel, settled death pose).
- [x] Regenerate all **40 world captures** and add 19 M5 combat captures in
      `screenshots/m5/`.
- [x] Re-measure perf with vsync off (12.00 ms on foot, 9.43 ms drone).
- [x] Update all project documentation and bump to `0.7.0-m5`.

### Content and fix pass (0.7.1-m5)
- [x] Diagnose the invisible wall: hero GLBs ship authored collision offset from
      the visible mesh. Add `_align_authored_collision()` for `.glb` instances
      (horizontal shift, Y untouched, model root untouched).
- [x] Make the sidearm track the crosshair: map the barrel axis onto the camera
      forward every frame instead of a fixed pitch offset.
- [x] Aim stance keeps the body square to the camera while strafing.
- [x] Add `HealthPickup` + `medkit_pickup.tscn`; place four medkits (dock, relay
      shed, factory floor, South Yard). Refuse at full health; announce the heal.
- [x] Generalize `InfectedModel` to per-model clip exports with fallbacks.
- [x] Create nine infected variant scenes (runner, brute, stalker, crawler,
      overgrown, shambler patient/worker, hound black/flayed).
- [x] Add `Encounter.variant_scenes` and mix variants into both waves.
- [x] Build `AmbientActor` + `AmbientPopulation` and place sixteen survivors,
      looters, the female explorer and five animals.
- [x] Add the South Yard expansion: apron, road spur, barrier perimeter, stacked
      containers, second workshop, generator/locker/terminal, floodlights,
      encounter, medkit and gate sign (25 new layout entries).
- [x] Fix the barrier gaps (step 5 → 2) so the perimeter is continuous.
- [x] Extend the smoke test to **307 checks** (collider alignment, aim tracking,
      medkits, ambient cast, variants, South Yard, hearing radius).
- [x] Fix the `_test_infected_variants` freed-instance error (park variant bodies
      with processing disabled).
- [x] Regenerate **46 world captures** including the South Yard, ambient cast and
      medkit heal; add a `--yard` perf viewpoint.
- [x] Re-measure perf with vsync off (13.52 ms on foot, 11.43 ms drone, 13.29 ms
      in the South Yard).
- [x] Update all project documentation and bump to `0.7.1-m5`.

### Model library (0.8.0-m5)
- [x] Import all unique models from `D:\all models` (GLB only): hospital 17, guns 25,
      dungeon 17, survival 17, office 2, village 21 gltf+bin+atlas, zombie_woman,
      Kenney FBX set.
- [x] Add 4 functional weapon pickups to `WeaponCatalog` + `PlayerCombat`:
      pump shotgun, compact SMG, six-shot revolver, bolt-action rifle.
- [x] Build `weapon_pickup.gd` + `weapon_pickup.tscn` (Area3D, label, glow).
- [x] Armoury (`armoury.tscn`): IndustrialHall at (-105,0,-95) with 21 display guns
      on racks + 4 pickups, interior lights at 2.2, door unlocked but starts closed.
- [x] Field clinic (`field_clinic.tscn`): IndustrialHall at (-30,0,-115) with
      hospital beds, machines, trays, bottles, test tubes, overhead lights at 2.2.
- [x] Fuel depot in `district_library.json`: cargo containers, water tanks, barriers,
      jerry cans, sleeping bags, storage rack, bush at (-110,20).
- [x] Korean village in `district_library.json`: 21 .gltf structures at (-95,100)
      with 17 blocker colliders; .gltf + .bin + atlas kept together.
- [x] Dungeon cistern (`cistern.gd/tscn`): 10×10 m chamber at y=-3, vaulted crown,
      north trench, MOD_STAIR_01 descent (33.2° ramp), mdvl_dungeon_arch_01 opening,
      terminal, medkit, 3 torch lights, 4 blockers. Infected_cistern_woman variant
      (zombie_woman.glb, 16-bone PSX rig, health 90).
- [x] Ground hole (`ground_plane.gd`): splits ground mesh/collider into 4 strips
      around the cistern stair; thickness 0.4 so cistern ceiling is not clipped.
- [x] Cistern moved to courtyard west of pump house (hole_center = (-54.85, 12.05),
      hole_size = (2.7, 4.1)) to avoid factory/pump-house AABB overlap.
- [x] Scatter keep-out (`DistrictBuilder.KEEP_OUT` + `_blocked_by_keep_out`): 5
      Rect2 zones (armoury, clinic, cistern yard, fuel camp, village) that ring and
      disc scatters skip; fixes dead tree through armoury wall.
- [x] Kenney characterMedium binding: AnimationPlayer on FBX instance root, copy
      Root|Idle/Root|Run clips renamed Idle/Walking, albedo_texture override, added
      as 17th ambient cast entry.
- [x] Weapon pickup label depth-test fix: removed Label3D.no_depth_test.
- [x] tray_2 placement: used small_bottle_1.glb as second clinic tray prop.
- [x] Extend smoke test to **395 checks** (88 new: library zones, pickups, keep-out,
      Kenney actor, updated captures).
- [x] Extend capture suite to **56 PNGs** (field_clinic_interior, field_clinic_ward,
      fuel_depot aerial, village_house_interior, armoury_pickups + all existing).
- [x] Update all project documentation and bump to `0.8.0-m5`.

## Active

- [ ] Milestone 6 — navigation, missions and game systems.
  - [ ] `NavigationRegion3D` baked for the district; move the infected from direct
        steering onto `NavigationAgent3D` paths.
  - [ ] Mission resource: objectives, optional objectives, checkpoints, rewards.
  - [ ] Move HUD objective text from hard-wired flags to mission data.
  - [ ] One complete mission from spawn to the radio tower.
  - [ ] Patrol/tracked maintenance drones with sight and hearing perception, plus
        drone-noise reaction now that `GameManager.noise_made` exists.
  - [ ] Main menu (continue/new game), pause menu, settings, loading screen and
        save slots.
  - [ ] In-game credits screen fed from `ASSET_CREDITS.md`.

## Blocked

- None.

## Deferred / noted

- **Windows `.exe` export is the one remaining release step.** `export_presets.cfg`
  is ready, but Godot 4.7.2 export templates are not installed on this machine, so
  the export fails with `No export template found at the expected path`. Install
  `Godot_v4.7.2-stable_export_templates.tpz` (1.28 GB, official release) and run
  `--export-release "Windows Desktop" "build/DEAD_SIGNAL.exe"`.
- The factory and warehouse hero GLBs are single shells; the walkable halls are
  built flush against their facades, not carved inside them. The substation and
  other hero buildings remain solid exteriors.
- Loose debris props still ignore the wind; only vegetation sways.
- Mirror-like puddles are unavailable in GL Compatibility (no reflection probes);
  puddles are shading-only.
- Distant tree ring is still separate meshes (batching covers layout repeats set
  to `"batch": true`, not the horizon ring).
- Regenerate `documentation/asset_catalog.json` to fix stale nested path keys
  (requires full re-import; sizes are valid).
- Character library is imported and fully placed: the player uses `DS_Player_Male`,
  the nine infected variants cover six DS bodies plus four PSX monsters, and sixteen
  ambient actors cover the survivors, factions, female explorer and animals. As of
  `0.7.1-m5` all 27 base models are used; the LOD1/LOD2 copies of every character
  remain unused until a distance-based swap exists.
- The A-pose shoulder drop is baked at load in `player_model.gd`; the generator
  should bake it instead when the library is regenerated.
- Footsteps and dedicated drone one-shots (M7).
- Infected navigation is direct steering, not navmesh (documented in BUGS.md);
  the navmesh bake and `NavigationAgent3D` paths are the first M6 task.
- Threat reaction to drone noise (M6; `GameManager.noise_made` is ready for it).
- No armed locomotion clips: the sidearm stays in the hand through the unarmed
  walk/run cycles (BUGS.md).
- Save slots, continue/new game and settings UI (M6).
