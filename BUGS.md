# BUGS AND KNOWN LIMITATIONS — DEAD SIGNAL

Milestone 5 status: the combat loop works end to end and the smoke test is clean.
Everything below is a known gap, limitation or deferred item, kept honest rather
than hidden.

## Open limitations

### B-000 — Infected use direct steering, not a navmesh
**Severity:** gameplay (deferred by decision)
**Detail:** The eleven infected across the two encounters chase the player with direct
steering: flat direction to the target, a 1.4 m forward whisker ray that slides
them along a wall, and a soft separation push from other infected. They do not
path around buildings, so a chase that starts on the far side of the relay shed
sends them into the wall and they slide along it instead of routing around. The
district is an open road grid, so this reads acceptably in the current encounters,
but it is not general navigation.
**Plan:** bake a `NavigationRegion3D` over the district and swap `_move_toward()`
for `NavigationAgent3D` paths as the first M6 task. Until then, do not describe
the infected as "pathfinding".

### B-001 — Ambient cast is scenery, not simulation
**Severity:** scope (no gameplay attached yet)
**Detail:** Seventeen characters (six survivors, the female explorer as a lookout, the
Kenney `characterMedium` rig as BRAM // RUNNER, four looter faction models, deer,
dog, fox, rat and crow) now stand in the district as `AmbientActor`s. They idle,
look around and wander a short leash, but they have no health, collision, dialogue,
routines or reaction to the player or the infected. They exist to fill the world
and to exercise every character model, not to be interacted with. The Kenney rig
uses a 58-bone control rig with FK toes and IK controllers; retargeted UAL clips
are not yet hooked to it — it plays its own copied `Idle`/`Walking` clips.
**Plan:** give them the M6 mission/NPC layer: routines, barks, a trading or rescue
role, and a reaction to gunfire and infected contact.

### B-001a — Character LOD1/LOD2 meshes unused
**Severity:** performance
**Detail:** Every character ships `_LOD1` and `_LOD2` copies, and none are swapped in.
The player and the eleven infected run the full base mesh at all distances, and the
ambient cast only pauses animation beyond 48 m (the mesh still draws).
**Plan:** add a distance-based LOD swap on the character adapters, then cull or park
ambient actors past their leash.

### B-001c — No armed locomotion, so the sidearm is carried through unarmed gaits
**Severity:** visual
**Detail:** The Universal Animation Library has pistol aim/idle/shoot/reload
clips but no armed walk, jog or sprint cycles, so while the explorer moves the
existing DS locomotion clips play and the pistol stays parented to the right hand
without being gripped. Standing still or aiming looks correct (the armed idle and
aim clips hold the weapon properly); walking with the weapon out reads as "gun
held low", with the hand near but not wrapped around the grip.
**Plan:** either author armed locomotion clips for the shared rig or, cheaply,
blend a right-arm "carry" pose over the walk/run cycles when armed. Both are an
animation task, not a systems one.

### B-001d — The sidearm viewmodel is a dense mesh
**Severity:** performance
**Detail:** `compact_polymer_pistol.glb` is 56,840 triangles for an object that is
22 cm long on screen. It is mounted once, in the right hand, with shadow casting
off, so the cost is bounded, but it is the single densest object in the scene and
is visible in every shot.
**Plan:** keep it for now; if the pistol ever needs to appear on several bodies,
generate an LOD or decimate it to a few thousand triangles first.

### B-001b — Character library is authored in an A-pose
**Severity:** visual (worked around)
**Detail:** The pipeline models and skins every character with the arms 52° out and
its clips only key small upper-arm offsets, so as imported the explorer stands and
walks with his arms out. `player_model.gd` bakes a -28°/+28° shoulder drop into a
copy of each clip at load, which reads correctly for idle, walk, jog, run and
crouch. It also lowers the arms in clips such as Falling where a raised arm would
look better. Retargeted UAL clips are merged *after* the patch, so they keep the
pose they were authored with.
**Plan:** bake the drop into the generator (`tools/lib/anim.mjs`) and regenerate the
library; then the runtime correction can be removed and the other characters get
the fix too.

### B-002 — Flat/untextured hero building materials
**Severity:** visual
**Detail:** Hero GLBs (warehouse, factory, concrete plant, substation) use plain
per-material albedo colours with no textures. They read as pale slabs under the
overcast light.
**Plan:** M4 material pass — procedural grunge/streak shader with world-space UVs,
decals, and tinted variants. Do not add 2K textures on the baseline.

### B-003 — AABB collision is only a fallback now
**Severity:** gameplay (largely fixed in 0.6.0-m4)
**Detail:** `DistrictBuilder` used to generate one box per collidable model from the
merged mesh AABB even when the GLB shipped authored collision. That over-collided
trees, crates, containers, barriers, cars and — most visibly — the water and radio
towers, where a solid box filled the space between the legs. The builder now returns
early when the instance already contains a `CollisionShape3D`, so authored convex /
concave shapes are used. The box remains as a fallback for models without authored
collision, so an offset-pivot model can still get a loose box.
**Plan:** add a debug collider view and audit any remaining fallback entries; treat
`"collide": true` on a model with authored collision as a no-op.

### B-004 — Hero factory/warehouse shells are still solid; halls sit against them
**Severity:** scope (M4 carry-over)
**Detail:** Four interiors are finished with doors, terminals, props, lights and
generated collision: the relay shed (8 × 8 m), the pump-house annex (12 × 12 m),
the factory floor hall (24 × 16 m) and warehouse bay 3 (20 × 16 m). The factory and
warehouse hero GLBs are single imported shells whose generated collision is one
solid AABB, so the walkable halls are built flush against their facades rather than
carved out of them. The substation and other hero buildings remain solid exteriors.
**Plan:** if the hero shells are ever rebuilt as hollow kit interiors, move the
hall contents inside and delete the annex geometry; until then, document the
attachment honestly and keep the hero exteriors as landmarks.

### B-005 — Partial audio coverage
**Severity:** missing feature (M7)
**Detail:** Drone motor, scan ping, UI clicks, objective cue, signal-lost cue,
door/lever clanks, wind/rain/hum ambience, thunder, and the annex drips and sparks
play. Footsteps, landing sounds, a dedicated low-battery chirp, a deploy sound and
a scan-completion sound are still missing. There has been no loudness/mix pass.
**Plan:** footsteps and drone one-shots in the M7 audio pass; treat the current
ambience levels as provisional until that mix.

### B-006 — Draw calls at ~1,400 on foot
**Severity:** performance risk (measured headroom is healthy)
**Detail:** With vsync off at 1280×720 the target laptop runs the spawn view at
13.5 ms (74 FPS, p95 15.5 ms), the drone view at 11.4 ms (87 FPS) and the South Yard
at 13.3 ms (75 FPS). The on-foot view submits ~1,400 draw calls and ~230,000
primitives after batching, the rigged player, eleven infected bodies (each a skinned
mesh in the colour and shadow pass), seventeen ambient actors, four weapon pickups,
21 display guns, four medkits, the 56,840-tri sidearm, six procedural interiors (relay
shed, pump-house annex, factory floor, warehouse bay, armoury, clinic), 13
streetlights, the South Yard, and the library zones (village, fuel depot, cistern)
inside the horizon. M5.2 added about 1.8 ms and 180 draw calls over the M5.1
measurement (13.5 ms / 1,289 draws / 201,642 prims). The horizon tree ring,
non-batched props and most other repeats are still individual meshes, and no
character has an LOD swap.
**Plan:** continue using `MultiMesh` for repeats, opt geometry out of the shadow
pass when it cannot cast, add character LODs (B-001a) before any horde work, and
keep profiling with `tests/perf_probe.tscn` (including `-- --drone`, `-- --yard`,
`-- --uncapped`, `-- --powered` and the isolation flags).

### B-007 — Distant tree ring reads as cutouts
**Severity:** visual
**Detail:** Billboard-like tree shapes on the horizon lack fog integration at some
angles.
**Plan:** M4 — push the ring further out, reduce contrast, add a low-poly ridge
behind it.

### B-008 — No menu, settings screen or save slots
**Severity:** scope (M6)
**Detail:** The game boots straight into the world. Settings exist in SaveSystem
but can only be changed by editing `user://dead_signal.cfg`. Quality presets work
via code only. Puzzle progress is saved implicitly to one `world` record; there is
no continue/new-game flow and no slot management.
**Plan:** M6 delivers the full UI flow and save slots.

### B-009 — Missions and AI absent
**Severity:** scope (M6)
**Detail:** Interaction is implemented for the relay shed chain, but missions,
objective data, hostile drones and the wider terminal network are not. The HUD
objective is hard-wired to the one chain, and E/L do nothing outside an
interactable focus or drone follow mode. The infected are the only hostile bodies
and they live entirely inside their own encounter, with no mission context.
**Plan:** implemented in milestone order; no fake UI is shown for missing systems.

### B-010 — No controller rebinding or fullscreen toggle yet
**Severity:** scope (M6)
**Detail:** Inputs are mapped in `project.godot`; gamepad look and movement work,
but rebinding and display mode are not exposed in-game.

### B-011 — `documentation/asset_catalog.json` path keys are pre-flatten
**Severity:** tooling
**Detail:** The catalog was generated before the asset folders were flattened, so
some keys still read `res://assets/environment/environment/...`. Sizes are valid;
only the printed path keys are stale for those entries.
**Plan:** regenerate with `tools/asset_audit.gd` when convenient (requires a full
re-import).

### B-012 — Signal records persist, but only in one implicit save
**Severity:** scope (M6)
**Detail:** Revealed scan targets, flags and logs now survive a reload through
`ProgressState` / SaveSystem's `world` record, and a solved shed restores correctly.
However, everything shares one save: there is no named slot, no new-game reset in
the UI, and no way to keep two runs side by side.
**Plan:** save slots and continue/new game in M6.

### B-013 — Scan echoes are markers; only DS-07 carries progress
**Severity:** design limitation
**Detail:** `ScanTarget` nodes are non-colliding decorative echoes with a beam and
a billboard label. They do not represent physical objects the player can touch.
DS-07 now sets `feeder_map` and writes a log, but DS-01/DS-13/DS-04 remain
informational. The ground pulse ring also stays on the ground plane when spawned
under a roof or over a raised surface.
**Plan:** attach more scan payloads to real world state in M6; move the pulse to a
camera-facing billboard or emit it at the drone's altitude if roofs become common.

### B-014 — Drone has no physical risk
**Severity:** design gap (M6)
**Detail:** The drone collides with the world but takes no damage, makes no
simulated noise and cannot be destroyed. The "fragile" part of its design only
exists as battery and range pressure so far.
**Plan:** threat reactions and drone noise in M6, once the maintenance drones have
perception; collision damage only if it reads fairly.

### B-015 — Drone launch is a scale pop, not an animation
**Severity:** polish (M7)
**Detail:** Deploy starts with a 0.24 s scale-in on the model; there is no arm,
rotor spin-up, release from the backpack or landing sequence. Recall hides the
drone instantly after the camera blend starts.
**Plan:** M7 animation pass, or a short authored deploy clip if a rigged drone is
available.

### B-016 — Gamepad drone controls are mapped but untested
**Severity:** verification gap
**Detail:** Y deploys, R3 scans, X toggles follow, A/B control altitude. These
bindings were verified only as input-map entries in the headless test; no physical
controller was used for a full drone flight.
**Plan:** controller pass in M7 input testing.

### B-017 — Signal overlay tints the whole frame
**Severity:** cosmetic
**Detail:** The weak-link effect is a full-screen unshaded ColorRect. It adds a
teal grain over the world and slightly reduces contrast in the outer frame. It
sits behind the HUD, so text stays crisp, but it does tint the whole image.
**Plan:** tune with the M4 lighting pass; reduce vignette if interior contrast
suffers.

### B-018 — The transformer pen is unlit and can be scanned from above the wall
**Severity:** visual / design (M4)
**Detail:** The sealed pen has no fixture inside, so its interior is nearly black
until the drone's scan flash lights it. The echo also has clear line of sight from
a high hover outside the wall, so the drone can resolve DS-07 without descending
into the pen. Both are accepted (the point is that the player cannot get in or see
in), but they weaken the "enter the space" reading. The relay shed itself is now
lit after `power_restored`.
**Plan:** M4 — add a broken fixture and a roof over part of the pen so entry
matters, or accept it as a "drone vantage" rather than an interior.

### B-019 — HUD objective is hard-wired to the relay shed chain
**Severity:** scope (M6)
**Detail:** `GameHUD._update_objective()` checks the four shed flags directly. Any
new objective must edit the HUD script; there is no mission resource or objective
list.
**Plan:** mission resources in M6; the HUD should render mission data, not flags.

### B-020 — Interaction is one ray with no target cycling
**Severity:** design limitation
**Detail:** The sensor resolves a single hit at 3.6 m along the camera aim. Closely
packed interactables cannot be chosen between, there is no radius fallback, and
crouched or very low props can be hard to focus.
**Plan:** only add cycling if playtests show overlap problems; the shed layout does
not need it today.

### B-021 — Breaker sequence is fixed and shown in the HUD
**Severity:** design limitation
**Detail:** The order 3 · 1 · 4 · 2 is a constant in `BreakerPanel` and is printed
in the objective line and the scan log. Every run is identical, and the field log
gives the answer away once DS-07 is scanned.
**Plan:** acceptable for a narrative puzzle; consider per-site variants in M5.

### B-022 — Relay shed uses generated box collision
**Severity:** cosmetic / gameplay
**Detail:** The shed walls, lintel and decorative props are blocked with hand-sized
`StaticBody3D` boxes created in code, not authored collision meshes. Corners and
the door threshold can feel slightly square, and the props use coarse boxes.
**Plan:** replace with authored collision only if the shed becomes a repeated
template; otherwise keep the cheap blocker approach.

### B-023 — Gamepad hold interactions untested
**Severity:** verification gap
**Detail:** The interact binding is mapped to gamepad X and single presses use the
same action path as the keyboard, but no physical controller was used to hold a
terminal read or the door prompt. Altitude/follow bindings share this gap.
**Plan:** controller pass in M7 input testing.

### B-024 — Test and capture tools require a real display for rendering
**Severity:** tooling
**Detail:** `capture.tscn` and `perf_probe.tscn` run the real renderer and need a
window; only the smoke test is headless. Capture also leaves `screenshots/*.png`
behind, which are documentation assets rather than build output.
**Plan:** keep as-is; capture review is a milestone gate.

### B-025 — No mirror puddles or volumetric weather
**Severity:** renderer limitation
**Detail:** GL Compatibility has no reflection probes and the baseline avoids
screen-space effects, so standing water cannot mirror the sky or silhouettes. Rain
is a camera-following particle volume; it is suppressed by `InteriorZone` volumes,
not by arbitrary roof geometry, and there is no splash, ripple or wet-surface
normal response.
**Plan:** keep wetness shading-only for the baseline; a forward+ variant could add
reflections later without changing gameplay.

### B-026 — Loose debris does not react to wind
**Severity:** visual
**Detail:** Vegetation (grass, bushes and trees) now sways through a vertex shader
driven by the weather's wind globals. Loose debris props, tarps and the rain volume
remain static or independent of wind direction; there is no CPU simulation.
**Plan:** add a light wind response to debris materials if playtests notice; keep it
GPU-side for the 940M target.

## Fixed

- **F-001** Map boundary walls were 300 m deep and covered the district, teleporting
  the player 2.34 m sideways at spawn. Fixed by correcting wall shapes.
- **F-002** Player spawned inside a survival crate; crates relocated.
- **F-003** Camera required an explicit bind call; now binds to its parent.
- **F-004** Crouch could cancel sprint on the same frame due to read order.
- **F-005** GDScript parse error: `_move_and_slide()` → `move_and_slide()`.
- **F-006** Smoke test ran as a SceneTree script and could not resolve autoloads;
  converted to a scene.
- **F-007** `player.tscn` used `../Model` and `../CameraRig`, which resolved outside
  the player scene. The walk animation, camera-relative movement and
  `get_camera_yaw()` were silently disabled since M1. Paths corrected.
- **F-008** Locomotion was looked up on `Model/Rig`, but `update_locomotion()` lives
  on the model root; the rig was a plain Node3D and every frame logged an invalid
  call. Bound to the model root.
- **F-009** Duplicate `_control_enabled` declaration broke the player script during
  M2 integration; removed.
- **F-010** Low-battery feedback was fired twice (battery signal and range check);
  the duplicate path was removed.
- **F-011** Single-press interactions were dropped when a press and release fell
  between `_process` calls. Presses are now queued in `_unhandled_input()` and OR'd
  with `Input.is_action_just_pressed`; holds still poll.
- **F-012** `--script` tool runs could not compile newly written M3 scripts
  (`Identifier not found: ProgressState` / `AudioManager`). Capture and perf tools
  were converted to scenes like the game and smoke test.
- **F-013** M3 captures showed the drone HUD over on-foot shots. Captures now recall
  the drone and rebind the player camera before framing the shed.
- **F-014** The pump-house ramp met the catwalk with a ~10 cm lip that snagged the
  character controller. The ramp surface line is now shared by mesh and collision
  and meets the deck flush.
- **F-015** The annex door lamp sat in front of the painted sign. The fixture moved
  below the sign and the sign sits proud of the wall.
- **F-016** Door and shed status lamps clipped to white at emission 2.4, so locked
  and unlocked looked the same. Emission is now 1.1 and reads red/green.
- **F-017** Rain fell through the pump-house roof; the annex `InteriorZone` now
  suppresses it and reports indoor audio state.
- **F-018** The annex cost 358 draw calls on foot. Batching its repeats and removing
  shadow passes for floors, roofs and sealed props brought it to ~90.
- **F-019** Capture runs stalled for minutes between screenshots when the window was
  throttled. Capture is documented and run with `--fixed-fps 60 --disable-vsync`.
- **F-020** The player walked off spawn and the camera turned by itself on the
  target laptop. A broken vJoy virtual HID device streamed stick axes while Godot
  listed no joypad. `InputGuard` now ignores joypad events and strengths until a
  real pad is reported; ten consecutive boots hold the spawn position.
- **F-021** Batched vegetation could not receive the sway materials through
  `MultiMeshInstance3D.set_surface_override_material` (the method does not exist
  there). Batches now share a duplicated `ArrayMesh` with the sway materials
  assigned per surface.
- **F-022** The retarget bake wrote the hips translation as the residual of
  `animated * rest⁻¹`, which is expressed in the *rest* frame and silently
  discards the rotation it cancels. Clips whose hips rotate while dropping kept
  the body at standing height: `UAL_Death01` left the corpse lying 0.9 m in the
  air. The bake now uses the plain world-space displacement
  `animated.origin - rest.origin`; the death clip's last hips key moved from
  y=1.106 to y=0.102 and `tests/combat_probe.tscn` shows the body on the ground.
- **F-023** The sidearm viewmodel was mounted on the right hand bone with an
  uncalibrated rotation, so the barrel pointed across the body instead of forward.
  The local rotation is now measured from the animated hand's world basis against
  the character's forward (`1.245°, 87.32°, 79.302°`), and a smoke check asserts
  the aimed barrel stays within 6° of forward (measured 0.0°).
- **F-024** `infected.gd` passed a blend argument to `_model_play_once()`, which
  takes one: the parse error aborted the death transition.
- **F-025** "Invisible wall" beside hero buildings in `0.7.1-m5`. Several imported
  GLBs ship authored collision whose body sits a metre or two off the visible mesh,
  so the player was blocked by empty air. `DistrictBuilder._align_authored_collision()`
  now slides the collider bodies horizontally onto the mesh when the offset exceeds
  0.75 m (Y and the model root untouched). Four buildings needed it; residual offset
  is under 0.45 m and the smoke test asserts it.
- **F-026** The sidearm did not track the crosshair in `0.7.1-m5`. A fixed pitch
  offset was applied to the hand basis, but the hand frame drifts with the aim
  animation, leaving the muzzle up to 22.5° off. `PlayerCombat._update_gun_pitch()`
  now maps the barrel axis onto the camera forward every frame (shortest-arc
  rotation, slerped at 18/s); the error is under 10° while strafing and aiming.
- **F-027** There was no healing in `0.7.1-m5`. Four walk-over `HealthPickup` medkits
  now restore 45 condition, refuse at full health and announce the result.
- **F-028** The character library was half-placed in `0.7.1-m5`. Nine infected
  variant scenes (six DS bodies, four PSX monsters) and sixteen ambient actors now
  use every one of the 27 base character models.
- **F-029** The South Yard barrier lines left 3.1 m gaps (5 m spacing for a 1.9 m
  barrier), so the new zone could be walked through at will. All three lines now
  place at 2 m spacing.
- **F-030** `_test_infected_variants` freed its spawned bodies before the checks
  could run (gravity plus the `y < -20` out-of-bounds cleanup), which produced a
  "previously freed instance" script error and leaked instances at exit. The bodies
  are parked with `PROCESS_MODE_DISABLED` instead.
- **F-031** `Infected._on_noise()` used `maxf(noise_radius, hearing_range)`, so the
  30 m hearing range amplified every noise: a 9 m melee swing alerted bodies 30 m
  away and the 26 m gunshot reached 30 m. The comparison is now `minf`, so the
  emitter's radius governs and hearing acts as a cap. Two smoke checks cover it
  (28 m shot silent, 20 m shot alerts).

## Reporting

When a new bug is found, add an entry with an ID, severity, reproduction steps,
expected/actual behaviour and the milestone it belongs to. Do not delete fixed
entries; move them to **Fixed** with the fix summary.
