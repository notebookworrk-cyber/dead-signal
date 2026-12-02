# ASSET CREDITS — DEAD SIGNAL

All third-party assets used by this project are listed here. Assets were reused
from the previous DEAD SIGNAL build (`D:\dead signel\assets`), re-imported into
this project. No asset is described as present unless it actually exists in
`res://assets`.

## Third-party / licensed

### Universal Animation Library (UAL1 Standard) — CC0
- **Files:** `assets/animation/universal/UAL1_Standard.glb`,
  `assets/animation/universal/LICENSE.txt`.
- **Author:** Quaternius (Universal Animation Library).
- **License:** Creative Commons Zero (public domain).
- **Use:** 43 body clips (idle, walk, jog, sprint, crouch, jump, roll, punches,
  sword swing, hit reactions, death, pistol aim/idle/shoot/reload) retargeted onto
  the project's 22-bone humanoid rig and baked to
  `assets/animation/retargeted/UAL_Retargeted.tres` by `tools/retarget_ual.gd`.
  Used for the explorer's aim/shoot/melee/death actions and the infected's
  punch, hit reaction and death.

### PSX Horror Monsters — free licence
- **Files:** `assets/characters/infected/psx_monsters/`
  (`shambler_patient.glb`, `shambler_worker.glb`, `hound_black.glb`,
  `hound_flayed.glb`), `LICENSE.txt`.
- **Author:** bitkiln.
- **License:** free to use, credit appreciated, **no redistribution** of the
  source assets as an asset pack.
- **Use:** imported and shipped as four infected variants — `shambler_patient`,
  `shambler_worker`, `hound_black` and `hound_flayed` in
  `enemies/infected/variants/`. They use their own skeletons, so `InfectedModel`
  resolves each clip by name with fallbacks instead of the retargeted UAL set. Both
  encounters mix them with the DS bodies.
- **Note:** because the licence forbids redistribution, these files must not be
  published as a standalone asset pack or repository.

### Polyy weapon models — CC0
- **Files:** `assets/weapons/firearms/compact_polymer_pistol.glb`, `LICENSE.txt`.
- **Author:** Polyy.
- **License:** Creative Commons Zero (public domain).
- **Use:** the explorer's sidearm viewmodel and the hitscan pistol's visual
  anchor. It is a dense mesh (56,840 tris), so its shadow casting is disabled and
  it is only mounted in the right hand.

### Kenney low-poly kits — CC0
- **Files:** `assets/models/industrial/*`, `assets/models/roads/*`,
  `assets/models/nature/*` (and their `Textures/colormap.png`), plus various kit
  props under `assets/environment`, `assets/props`, `assets/architecture`,
  `assets/trees`, `assets/rocks`, `assets/vegetation`.
- **Files (characters):** `assets/characters/kenney/characterMedium.fbx`,
  `assets/characters/kenney/animations/idle.fbx`,
  `assets/characters/kenney/animations/run.fbx`,
  `assets/characters/kenney/animations/jump.fbx`,
  `assets/characters/kenney/survivorMaleB.png`,
  `assets/characters/kenney/survivorFemaleA.png`.
- **License:** Creative Commons Zero (public domain).
- **Use:** industrial buildings, roads, poles, barriers, vegetation, rocks, the
  sealed transformer pen (utility walls, generator, electrical cabinet), the relay
  shed shell and the two industrial halls (modular `MOD_WALL/FLOOR/ROOF` pieces
  plus lockers, crates, generators, pipes, vents and meter boxes). The 58-bone
  `characterMedium` rig with `Idle`/`Run` clips is used as the 17th ambient actor
  (BRAM // RUNNER) with its atlas texture painted at runtime.
- **Note:** Kenney road GLBs rely on `KHR_texture_transform`, which the Godot
  importer does not apply; they render untinted/white. Roads therefore use the
  project's own `world/props/road_tile.tscn`.

### Avramania Dungeon & Ruins (Free edition) — CC0
- **Files:** `assets/library/dungeon/*.glb` (17 models: `mdvl_dungeon_arch_01`,
  `mdvl_dungeon_chamber_01`, `mdvl_dungeon_column_01`, `mdvl_dungeon_floor_01`,
  `mdvl_dungeon_stairs_01`, `mdvl_dungeon_wall_01`, `mdvl_dungeon_wall_02`,
  `mdvl_dungeon_wall_03`, `mdvl_dungeon_wall_corner_01`, `mdvl_dungeon_wall_corner_02`,
  `mdvl_dungeon_wall_end_01`, `mdvl_dungeon_wall_end_02`, `mdvl_dungeon_window_01`,
  `mdvl_dungeon_window_02`, `mdvl_dungeon_fence_01`, `mdvl_dungeon_gate_01`,
  `mdvl_dungeon_pillar_01`), `LICENSE.txt`.
- **Author:** Avramania.
- **License:** Creative Commons Zero (public domain).
- **Use:** the dungeon cistern zone — chamber, floor, walls, arch, stairs,
  column, pillar — built entirely from these models in `world/props/cistern.gd`.

### Polyy weapon models — CC0
- **Files:** `assets/weapons/firearms/compact_polymer_pistol.glb`,
  `assets/library/guns/*.glb` (25 models), `LICENSE.txt`.
- **Author:** Polyy.
- **License:** Creative Commons Zero (public domain).
- **Use:** the explorer's sidearm viewmodel (compact polymer pistol) and the four
  functional weapon pickups (pump-action shotgun, compact submachine gun,
  six-shot revolver, bolt-action sniper rifle) plus 21 display-only models on the
  armoury racks. All barrels are authored along +X at 1.0 m overall (except the
  revolver along +Z), so `WeaponCatalog` carries per-model scales (0.22–0.92)
  and the display rack uses 0.55.

### Korean Village (AbandonedVillage) — royalty-free, no redistribution, no ML training
- **Files:** `assets/library/village/GLTF/**/*.gltf` + `.bin` + atlas (21 files in
  `VillageStructure/`, `VillageInterior/`, `VillageBuildings/`, `VillageFolk/`,
  `VillageNature/`, `VillageYard/`, `VillageStreet/`), `CREDITS.txt`, `LICENSE.txt`.
- **Author:** AbandonedVillage.
- **License:** royalty-free for commercial use; **no redistribution** of the
  source assets; **no ML training** on the assets.
- **Use:** the Korean village zone at (-95,100) — mud walls, slate roofs,
  paper doors, pavilion (Jeongja), bus shelter, outhouse, seonangdang,
  jangseung pair, sotdae, dangsan tree, persimmon tree, scarecrow, jangdokdae,
  tiller, stone street, wood pole, with 17 `blocker` colliders for posts,
  roofs, signs and tree trunks. The `.gltf` + `.bin` + atlas files are kept
  together; duplicate FBX/OBJ/DAE copies were dropped.

### Atomic Realm packs (survival, office) — free commercial, no redistribution
- **Files:** `assets/library/survival/*.glb` (17 models), `assets/library/office/*.glb`
  (2 models: `Bookshelf_1.glb`, `Monitor_1.glb`), `LICENSE.txt`.
- **Author:** Atomic Realm.
- **License:** free for commercial use; **no redistribution** of the source assets.
- **Use:** survival props (shelves, pallets, jerry cans, medkits, sleeping bags,
  road barriers, bottles, test tubes, scissors, sharpened stick, bush) used in
  the armoury, clinic, fuel depot and village dressing; office bookshelf and
  monitor used in the armoury interior.

### PSX Creatures Free — CC BY 4.0
- **Files:** `assets/characters/psx/psx-creatures-free/**` (3 models:
  `zombieA.glb`, `zombieB.glb`, `zombieC.glb`), `LICENSE.txt`.
- **Author:** heyheythere.
- **License:** Creative Commons Attribution 4.0 International (CC BY 4.0).
- **Use:** the `infected_cistern_woman` variant (renamed from `zombie_woman.glb`,
  16-bone PSX rig, health 90, `merge_combat_library = false`, lowercase clip
  names) spawned in the cistern encounter.

### Chakra Petch — SIL Open Font License 1.1
- **Files:** `assets/fonts/ChakraPetch-Regular.ttf`,
  `assets/fonts/ChakraPetch-Bold.ttf`
- **License text:** `assets/fonts/ChakraPetch-OFL.txt`
- **Author:** Cadson Demak.
- **Use:** UI type. Not yet applied to HUD labels (theme work lands in M6).

### Generated audio — project-owned
- **Files:** `assets/audio/*.wav` — `boost`, `checkpoint`, `drip`, `hum_loop`,
  `impact_clank`, `motor_loop`, `objective`, `radar_ping`, `rain_loop`,
  `signal_lost`, `spark`, `tag`, `thunder`, `ui_click`, `wind_loop`.
- **Origin:** generated for this project. The M4 beds and detail sounds
  (`wind_loop`, `rain_loop`, `hum_loop`, `thunder`, `drip`, `spark`) are produced
  by the re-runnable `tools/audio_gen.tscn`; the earlier cues came from the
  previous DEAD SIGNAL project's generated set.
- **Use:** drone motor loop, scan ping, UI clicks, objective and signal-lost cues,
  door/shed cues (`impact_clank`, `tag`, `checkpoint`, `ui_click`), weather beds
  and thunder, and the pump-house drips and sparks. Footsteps are still missing.
- **License:** project-owned, no third-party samples.

### Project-generated shaders — project-owned
- **Files:** `shaders/ground.gdshader`, `shaders/vegetation.gdshader`,
  `shaders/signal_static.gdshader`.
- **Origin:** written for this project; no third-party shader code or textures.
- **Use:** procedural wet ground, wind-reactive vegetation (vertex sway driven by
  weather globals), and the drone signal-static overlay.

### Character library — project-owned (generated pipeline)
- **Files:** `assets/characters/**` (215 files, 114.6 MB): `player/male`,
  `player/female`, `survivors/*` (6), `infected/*` (6), `factions/*` (4),
  `animals/*` (5), each with `DS_*.glb`, optional `_LOD1`/`_LOD2` GLBs, PBR
  textures and an atlas manifest, plus `documentation/` and the bitkiln PSX
  monsters under `infected/psx_monsters`.
- **Origin:** generated for this project by the local character pipeline in
  `C:\Users\hp\dead-signal` (`tools/generate.mjs`, `tools/lib/*`). The pipeline
  builds the meshes, skeletons, skin weights, PBR atlases and 24 fps clips from
  code, so the output is original work with no third-party licence attached.
- **Use:** every base model is placed as of `0.7.1-m5`, 27 in total:
  - `DS_Player_Male` is the playable explorer; `DS_Player_Female` is an ambient
    lookout.
  - The six survivor models, the four looter faction models, the female explorer
    and deer/dog/fox/rat/crow run as the 16-entry non-combat ambient cast
    (`world/ambient/ambient_population.gd`).
  - The six DS infected bodies are combat variants in
    `enemies/infected/variants/`, mixed into both encounters by
    `Encounter.variant_scenes`.
  - The PSX monster folder above supplies the other four variants.
- **LODs:** the `_LOD1` / `_LOD2` GLBs are imported but not swapped in yet; the
  ambient cast pauses animation beyond 48 m instead.
- **Note:** `.import` files and the redundant `*_texN.png` copies of the embedded
  atlases were excluded from the copy; Godot regenerates imports on first open.

### Scout drone model
- **File:** `assets/models/drone/drone.glb` (28 meshes, named `Rotor_FL/FR/RL/RR`).
- **Origin:** bundled with the previous project's asset set; no separate license
  file was found. Treated as a project-internal asset, not redistributed as a
  standalone asset pack.
- **Use:** the playable scout drone (Milestone 2).

## Bundled kit models (project asset set)

- **Files:** `assets/buildings_hero/*`, `assets/buildings/*`,
  `assets/infrastructure/*`, `assets/props/*`, `assets/rocks/*`, `assets/trees/*`,
  `assets/vegetation/*`, `assets/survival/*`, `assets/drone/*`,
  `assets/furniture/*`.
- **Origin:** the previous DEAD SIGNAL project's bundled "DS hero" and survival
  kit, documented there as project asset sets built for that game.
- **Use:** district landmarks, props, drone pad/dock, interior dressing, and the
  `SURV_MEDKIT_01.glb` field-medicine pickups.
- **Status:** treat as project-internal assets; do not redistribute the raw files
  as an asset pack.

## Not used

- **REEBOO Labs Stylized Skies** (previous project's `addons/stylized_skies`):
  **not copied and not used.** Its license allows use in games but not
  redistribution as source; the new project uses a procedural sky instead.
- **`zombie_drifter.glb`**: skinned mesh but has no animation clips; not imported
  into this project.

## Original work

Everything else is original to this project:

- All GDScript, scenes, JSON layouts and shaders.
- The procedural character pipeline output (models, skeletons, textures, clips) and
  the in-game clip-selection adapter that drives it.
- The interaction system, procedural relay shed assembly, breaker cabinet, levers,
  door and terminal visuals (assembled from primitive/kit meshes in code/scene).
- The ground/road shaders.
- Project icon (`icon.svg`).
- Documentation and test tools.

## Attribution in a shipped build

Kenney (CC0), Polyy (CC0) and Quaternius (CC0) do not require credit but it is
included here as good practice. Chakra Petch must keep its OFL notice with the
distributed font. bitkiln (PSX Horror Monsters) asks for credit and forbids
redistributing the raw assets. A short in-game credits screen will be added in M6
with these entries.
