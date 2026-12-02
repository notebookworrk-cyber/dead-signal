# GAME DESIGN — DEAD SIGNAL

## 1. Identity

| | |
| --- | --- |
| Working title | DEAD SIGNAL |
| Genre | Third-person atmospheric exploration, sci-fi mystery, light stealth |
| Perspective | Third-person 3D, orbit camera with drone camera hand-off |
| Platform | Windows PC (single player) |
| Session shape | 20–30 minute vertical slice inside one industrial district |
| Tone | Quiet, industrial, elegiac. Dread comes from absence, not monsters. |

DEAD SIGNAL is not a shooter and not a walking simulator. It is an exploration
game where **information is the reward** and the drone is a tool with real costs.
The player should finish the slice able to describe what happened here from clues,
not from a cutscene.

## 2. Pillars

1. **Exploration rewards observation.** Every landmark, terminal and corpse tells
   part of one coherent story. Nothing is scattered only to fill space.
2. **The drone creates decisions.** It reaches what the player cannot, but it is
   noisy, fragile, short-ranged and battery-bound. Deploying it is a trade.
3. **The environment speaks.** Composition, lighting, decay and audio carry the
   narrative. Dialogue is rare and never explains what the player can see.
4. **A believable, connected place.** Roads lead somewhere. Buildings have
   loading bays, substations feed machinery, fences mark ownership.
5. **Every mechanic serves play.** No system exists only because it looks good in
   a screenshot.
6. **Responsive and performant.** Tight movement, stable frame time on 2015-era
   laptop hardware.
7. **One visual identity.** Weathered concrete, oxide steel, dry vegetation,
   cold overcast light, one warm accent (sodium/amber) reserved for human traces.

## 3. Core loop

```
observe landmark  ->  choose route (on foot / drone)  ->  reach a locked or
hazardous area  ->  gather a clue or restore power  ->  world state changes
->  new route or objective  ->  return / push deeper
```

The loop is intentionally short. The slice contains one full pass of it, plus
optional discoveries that change how the ending reads. Since M5 the district also
holds a standing threat: a gunshot turns an empty street into a chase, so the
route choice now includes "is it worth being heard".

## 4. Player rules

- Walk 3.1 m/s, sprint 5.4 m/s, crouch 1.6 m/s.
- Acceleration-based movement (14 m/s² accel, 18 m/s² decel) with full air control
  reduced to 28 %.
- Jump 6.0 m/s with 0.12 s coyote time and 0.12 s input buffer.
- Camera: orbit yaw + pitch on a collision spring arm, raw mouse look (no input
  smoothing), 4.0 m arm, 0.28 m shoulder offset.
- The character turns toward travel direction independently of the camera; the
  camera never inherits character rotation.
- Crouch is a real stance: lower capsule eye line, slower movement, quieter
  footsteps (audio in M7), used for stealth and low openings.
- The visible body is the rigged `DS_Player_Male` (16 authored clips plus 43
  retargeted Universal Animation Library clips). Idle, walk, jog, run, crouch,
  crouch-walk and fall are driven from speed and state, so the stride matches
  ground speed; the armed idle, aim, shoot, reload, melee swing and death clips are
  selected by the combat layer.
- Combat addition to the movement rules: while aiming, the body squares to the
  camera and ground speed drops to 55 %, so a player can strafe at a walk pace but
  cannot sprint-shoot.

**Design intent:** the controller must feel deliberate, not floaty. The player
should be able to stop within half a metre and never fight the camera.

## 5. Drone rules (Milestone 2)

The drone is a scout, not a second character.

| Property | Implemented value |
| --- | --- |
| Deploy / recall | Instant hand-off with a 0.3 s camera blend |
| Flight | Forward/strafe + vertical, 7 m/s cruise, 11 m/s boost, 13 m/s² accel |
| Altitude | 0.35–55 m, world collision, no fall damage (it is a drone) |
| Range | Link degrades beyond 40 m; auto-recall at 68 m |
| Battery | 100 units; 0.7/s flight, 1.5/s boost, 7 per scan; low warning at 25 % |
| Recharge | Only while the player stands within 5 m of the dock; 22/s |
| Scan | 18 m, 32° half-angle, 1.1 s pulse, 1.4 s cooldown, line-of-sight |
| Noise | The drone itself is silent for now; infected react to the player's gunfire and swings. Drone noise is an M6 perception item |
| Limits | Cannot open doors, carry items, or interact with anything |

Two flight modes:

- **Exploration** — free flight; the camera follows the drone.
- **Follow** — toggled with E; the drone holds roughly 3.2 m above the player and
  ignores flight input. Useful for moving through the district with an overhead
  view while the character walks.

Deploying freezes the character. The player is choosing to be blind and stationary
on the ground; that trade is the point.

Scanning is a pulse, not a held beam: the cone is sampled at activation, then the
drone can move. A scan reveals every eligible echo in the cone with clear line of
sight, turns its marker amber → cyan, and pushes a discovery card to the HUD. The
pulse costs battery even when nothing is found. The drone **never solves a puzzle
for the player**; it reveals information and the player still has to act on it.

HUD while piloting: battery, link quality, distance from the player, flight mode,
scan progress and cooldown state. Weak link adds a procedural static overlay; it
gets stronger toward 68 m, where the drone auto-recalls.

### The sealed transformer pen

The substation breaker is the first authored **drone-only space**. The breaker
sits inside a walled pen (16 × 8 m, 3 m solid walls, no gate, no ladder) on the
north side of the substation. The player can walk its outside but cannot see over
the wall or climb it; the drone flies over the top and drops inside to resolve
DS-07. The pen is the reference for later drone-only routes: the drone must be
physically somewhere the player cannot be, not just "the player looked at it with
a different camera".

The drone can also scan the breaker from a high hover outside the pen, because
the echo has clear line of sight from above. That is accepted: the point is the
drone reaches the vantage, not that the player is forced into one exact path.

Decisions this creates: spend battery scanning versus flying further; leave the
player exposed while piloting; recall before the signal cuts out; use the drone to
read a room before entering it; decide whether a sealed space is worth the flight
time and battery.

## 6. Interaction and puzzles (Milestone 3, implemented)

One reusable base class, `Interactable` (an `Area3D` on the Interactable physics
layer), with data flags rather than a script per object:

- `interaction_id`, `prompt_text`, `blocked_prompt`
- `hold_seconds` (0 = single press), `one_shot`
- `required_flag` / `deny_flag`
- `_can_interact()`, `_on_interact(actor)`, `_on_denied(actor)` overrides
- `interacted` / `interaction_denied` signals

The player carries an `InteractionSensor` at chest height. It raycasts 3.6 m along
the camera aim against world geometry and interactables, resolves the hit to an
`Interactable`, and shows its prompt in the HUD. Single presses are event-driven
(so a press is never lost between frames); holds poll the action state and drive
the HUD hold bar. The drone has **no** interaction capability by design.

Implemented chain in the vertical slice:

1. **Dock terminal.** Hold E on the terminal beside the drone dock. It logs the
   evacuation notice and sets `shed_code_known` (keypad code 4-4-1-7).
2. **Relay shed door.** A hinged door with a flag lock and a status lamp. Until
   `shed_code_known` is set it refuses with `SEALED — ACCESS CODE REQUIRED`; once
   unlocked it swings open and clears its collision blocker so the player can walk
   through. Prompt reads `OPEN RELAY SHED` / `CLOSE DOOR`.
3. **Maintenance terminal.** Inside the shed, a held read adds the maintenance log
   and sets `shed_terminal_read`. The log explains that the cabinet needs both the
   maintenance record and the feeder map.
4. **Substation breaker (drone).** The DS-07 scan writes the feeder map flag
   (`feeder_map`) and a field-log entry with the trip order. The drone only
   observes; the player still has to act.
5. **Breaker cabinet.** A sliding shutter interactable asks the `BreakerPanel`
   whether both records exist and names the missing one otherwise. Opening it
   enables four levers. The panel validates **3 · 1 · 4 · 2**: a wrong lever trips
   the panel, resets every lever and clears the sequence; the correct order sets
   `power_restored`, adds a log, moves the checkpoint to `relay_shed_power`, and
   switches the shed lamps on with a flicker.

Save restore is part of the design, not an afterthought: a reloaded world with
`power_restored` rebuilds the cabinet open, all four levers thrown and both lamps
lit, without replaying the interaction.

**Secondary interaction (Milestone 4, implemented):** the pump-house annex door
requires `power_restored` and shows `SEALED — ANNEX POWER REQUIRED` until then. Its
catwalk terminal holds a second log (`pump_house_terminal` → `pump_house_log`), so
restoring the feed both opens a space and lights a second one. The streetlight bank
uses the same flag, so the power restore is legible from the road.

**Interior pass (Milestone 4, implemented):** two more halls answer the same flag.
The **factory floor** (24 × 16 m) is attached to the factory's south facade and
holds a floor log (`factory_floor_terminal` → `factory_floor_log`) that points at
the annex and the bay. **Warehouse bay 3** (20 × 16 m) closes the warehouse's north
end with a manifest log (`warehouse_bay_terminal` → `warehouse_bay_log`) naming the
tower as the next destination. Both are walkable, lit and batched; their doors stay
sealed until the district feed returns.

Future milestones still own: pickups, sliding factory doors, the terminal chain
across multiple interiors, the optional drone-only discovery, and mission-owned
objective text (currently the HUD objective is wired to this one chain).

## 7. World and district

One compact district, roughly 300 × 300 m of playable space inside a 2 km ground
plane and a tree ring for horizon depth.

Landmarks, each with a reason to exist:

| Landmark | Role |
| --- | --- |
| Warehouse (east) | Loading bay; container yard; bay 3 hall interior |
| Factory (west) | Power feeder; catwalks; factory floor hall interior |
| Concrete plant (south-west) | Verticality; silo climb; sightline anchor |
| Substation (south) | Power puzzle control; hazard fencing |
| Radio tower (south-east) | Signal source; final objective; night beacon |
| Storage depot (north) | Start hub, drone dock, first terminal |
| Pump-house annex (west, behind the factory) | Power-gated door, catwalk, annex log |
| Water tower | Orientation landmark visible from most of the map |
| Container yard | Cover, stealth route, optional cache |
| South Yard (south-east) | Fenced expansion zone: stacked containers, a second workshop hall, generator/locker/terminal, floodlights, a second encounter and a medkit cache |
| **Armoury (west, near storage depot)** | **Display rack (21 guns) + 4 functional weapon pickups (pump shotgun, compact SMG, six-shot revolver, bolt-action rifle); door starts closed but unlocks without a flag** |
| **Field clinic (north-west)** | **Field hospital interior (beds, machines, trays, bottles, test tubes); power-gated, registers interior zone** |
| **Fuel depot (west, near pump house)** | **Cargo containers, water tanks, road barriers, jerry cans, sleeping bags, storage rack; exterior zone** |
| **Korean village (north-east)** | **21 structures (mud walls, slate roofs, paper doors, pavilion, bus shelter, outhouse, folk objects, nature, yard, street); 17 blocker colliders; enterable exterior zone** |
| **Dungeon cistern (west, courtyard of pump house)** | **10×10 m stone chamber at y=-3, vaulted crown, stair descent (33.2° ramp), arch opening, terminal, medkit, torch lights; infected_cistern_woman variant spawns here** |

Routes: a main road loop for orientation, a rail/yard route with cover, a
service alley behind the factory, a road spur into the South Yard, and a
rooftop/catwalk route unlocked by the power puzzle. At least two routes reach every
objective.

## 8. Atmosphere

- Overcast late afternoon; directional sun at a low angle, cool ambient.
- Distance fog tied to the grey horizon; no volumetric fog in the baseline.
- Wet patches and puddles catch the sky; dry grass and dead trees break silhouettes.
- Sodium lamps and terminal glow are the only warm light; they mark human use, and
  the sodium street lighting switches on only when the district feed is restored.
- Weather states: quiet overcast, light rain and storm cycle every 50–95 s
  (implemented). Rain is a particle volume, storms add lightning and delayed
  thunder, and a global `wetness` value darkens and glosses the ground.
- Interiors suppress rain and duck the wind/rain beds to a low hum, so a roofed
  room reads as shelter.
- Mirror puddles are not available in the GL Compatibility baseline (no reflection
  probes); puddles are shading-only.
- Wind-reactive vegetation (implemented): grass, bushes and trees bend through
  `shaders/vegetation.gdshader`, driven by the weather's `wind_strength` and
  `wind_direction` globals. Loose debris is still static; audio carries that part.
- Ambient beds: wind, rain, interior hum; positional drips and electrical sparks in
  the pump house. Footsteps remain an M7 item.

## 9. Threats and combat (Milestone 5, implemented)

Combat is deliberately small: one sidearm, one melee swing, and a small family of
infected that share one state machine but differ in speed, mass and bite.

**Infected roster.** All ten looks run the same IDLE → WANDER → ALERT → CHASE →
ATTACK → HIT → DEAD machine with per-body tuning:

| Body | Condition | Walk / chase | Damage | Sight |
| --- | --- | --- | --- | --- |
| Drifter (DS rig) | 100 | 1.15 / 3.0 m/s | 9 | 24 m |
| Runner | 70 | 1.7 / 5.2 m/s | 7 | 26 m |
| Brute | 260 | 0.9 / 2.35 m/s | 22 | 22 m |
| Stalker | 85 | 1.3 / 4.4 m/s | 12 | 28 m |
| Crawler | 95 | 0.8 / 2.9 m/s | 8 | 18 m |
| Overgrown | 190 | 0.85 / 2.6 m/s | 17 | 24 m |
| Shambler (patient / worker) | 105 / 120 | 0.95 / 2.5, 0.9 / 2.35 m/s | 10 / 12 | 20 m |
| Hound (black / flayed) | 65 / 60 | 1.4 / 5.0, 1.45 / 5.3 m/s | 8 / 9 | 26 / 27 m |

The six DS bodies share the player's 22-bone rig and play the retargeted humanoid
library for punches, hit reactions and death; the four PSX monsters use their own
skeletons and resolve their clips by name with automatic fallbacks. Each variant
scene therefore only exports clip names, and the adapter picks the first clip the
body actually has.

**Behaviour.** A body idles, wanders an 8 m ring around its spawn point, and only
engages on a stimulus: sight (18–28 m, 115° cone, plus a line-of-sight ray) or a
gunshot heard within 26 m. On a stimulus it stops, turns, plays an alert beat,
then runs the player down and swings inside its reach. A single hit makes it
flinch; enough damage puts it down and the body stays where it falls. It never
knows where the player is without a stimulus, and it gives up after 7 s of lost
contact.

**Encounters.** The street wave (six bodies, 14 m ring at the district centre) and
the South Yard wave (five bodies, 11 m ring) each draw from a variant pool, so a
single wave fields one of each look instead of six clones.

**Field medicine.** Four medkits sit on the main routes. Walking over one restores
45 condition and prints a HUD notice; a full-health body leaves it on the ground.
There is no inventory or regeneration, so the kits are the only way back from the
brink and they do not respawn.

| Property | Implemented value |
| --- | --- |
| Condition | 100; no regeneration, no armour |
| Pistol | Hitscan, 24 damage, 12 rounds, 48 reserve, 0.22 s cooldown, 0.65° spread |
| Aim | 72° → 54° FOV, shoulder 0.28 → 0.46 m, movement × 0.55 |
| Melee | 34 damage, 1.7 m reach, 0.95 m sphere, one hit per swing per body |
| Noise | Gunshot 26 m, melee 9 m; the infected compare it against their hearing |
| Death | Condition 0 locks control, plays a death clip, shows SIGNAL LOST |

**Design intent:** the pistol is a problem-solver, not a power fantasy. A wave of
six at once should be genuinely dangerous, which is why the bodies are spawned on a
ring and mixed by type rather than packed into a corridor. Ammunition is finite per
life, so shooting is a choice about noise as much as about damage.

**Planned, not implemented:** roaming maintenance drones that patrol fixed routes,
react to noise and light, investigate, search and return. They are the reason the
drone's own noise matters; that perception layer is M6. They are avoidable,
distractible with thrown noise-makers, and must never teleport or know the player's
position without a stimulus.

**Deliberately not implemented:** the infected do not use a navmesh yet. They steer
directly and slide along walls, which is honest about the current state rather than
pretending at pathfinding (see BUGS.md, B-000).

## 10. Narrative (spoiler-light)

A research outpost went dark when its relay began broadcasting a repeating
maintenance tone instead of telemetry. The crew did not disappear in an instant;
logs show an evacuation that was cancelled, then a second evacuation that was not
logged. The final discovery is a choice of what to transmit: the truth, or the
tone that keeps the site forgotten.

Told through: terminal logs, a handwritten maintenance sheet, the state of the
evacuation road, and the drone's own corrupted memory of its last flight.

## 11. UI intent

Minimal, diegetic where possible. No permanent minimap, no glowing sci-fi frames.
Contextual prompt at the reticle, objective line in the top-left, drone telemetry
only while piloting, and a field log on **Tab**. Combat adds a thin crosshair, a hit
marker, a condition bar in the bottom-left and a quiet weapon/ammo readout in the
bottom-right; nothing else is on screen while exploring. Chakra Petch for UI, small
sizes, high contrast against the muted world.

## 12. Explicit non-goals for the slice

- No open world, vehicles, crafting or inventory management.
- No weapon progression, loot, upgrades or ammo types: one pistol and one swing.
- No procedural generation of the playable district (layouts are hand-authored
  data, even when placed by helpers).
- No online features.
- No fake systems: if a screen or mechanic is not implemented, it is absent from
  the build and listed in BUGS.md.
