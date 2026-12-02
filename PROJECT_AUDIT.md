# PROJECT AUDIT — DEAD SIGNAL

Date: 2026-11-08
Scope: `D:\dead signel` (previous build), `D:\3d modles`, available hardware and
the Godot installation. This audit drove the decision to build a new project
instead of extending the old one.

## 1. What existed

`D:\dead signel` — 6,143 files, 181 MB, Godot 4.7 project.

- **Genre mismatch:** a drone-only arcade game (free-roam time trials + a five
  operation tactical photography campaign). No third-person character, no
  interaction framework, no missions in the requested sense.
- **Rendering:** GL Compatibility, 1,280 m map, day/night cycle, stylized sky
  panoramas, 181/181 self-reported smoke checks.
- **Assets:** 637 GLB (28.1 MB), 9 WAV (0.3 MB), one font family. Kenney kits
  (CC0), a "DS hero" building/prop kit, a survival kit, a drone kit, and one
  skinned zombie mesh with **no animation clips**.
- **Documentation:** README, status notes and integration summaries, but no
  architecture or design documents matching the requested structure.
- **No version control** in the new location; the old project had `.git` but it
  was not reused.

## 2. Functionality assessment

| Area | Old project | Reusable? |
| --- | --- | --- |
| Drone flight | Complete arcade flight with tricks, boost, camera | Partly — flight feel can inform M2, code is coupled to arcade modes |
| Player character | None | No |
| Third-person camera | Drone-only FPV/orbit | No — rebuilt for a character |
| Interaction | None | No |
| Missions | Courier-tag campaign, not objective tracking | No |
| AI | None | No |
| UI | Arcade HUD, minimap, menu | No — different game |
| Save | Best-score persistence | Concept only |
| Audio | Drone motor/boost loops, UI blips | Yes — files copied |
| Environment art | Large city, roads, props | Yes — assets copied |
| Tests | 181 checks tied to arcade modes | No |

**Conclusion:** the old project is a useful asset library, not a foundation.
Reusing its architecture would fight the requested game. A new project was
created and assets were copied selectively.

## 3. Technical limitations found

1. **No rigged humanoid.** The only skinned mesh (`zombie_drifter.glb`) has no
   clips. A third-person character must be procedural (M1) or newly sourced.
2. **Kenney road GLBs are unusable as-is.** They depend on
   `KHR_texture_transform` UVs that Godot's importer ignores, producing white or
   mis-textured roads. Replaced with a custom shader tile.
3. **Hero buildings are large and pivot-offset.** Warehouse AABB is
   83.6 × 12.0 × 38.6 m with origin at (-41.8, 0, -19.3). Naive placement and
   AABB collision need care; collision boxes can be loose.
4. **Flat materials.** Most kit models use per-material albedo colours, no
   textures. The district reads pale under a bright sky; lighting and grade must
   compensate until the M4 material pass.
5. **Asset folder nesting.** Copied folders were double-nested
   (`assets/environment/environment/...`), and `.import` files referenced the old
   project. All `.import` files were deleted and assets re-imported after
   flattening.
6. **No audio integration.** WAVs exist; nothing plays them.
7. **Documentation drift.** Old status files claim 145 FPS and 181/181 tests on a
   different map; those numbers do not apply to this project.

## 4. Hardware assessment

| Component | Value | Implication |
| --- | --- | --- |
| CPU | i7-6500U, 2C/4T, 2.5 GHz | Keep per-frame scripts lean; avoid many AI agents |
| RAM | 8 GB | No large textures; streaming not needed for this scope |
| GPU | GeForce 940M 4 GB + Intel HD 520 | GL Compatibility; no SSAO/SSGI/volumetric fog |
| Display | 1920×1080 | Render at 1280×720, `canvas_items` stretch |
| Storage | SSD | Re-import is slow but acceptable |

Godot: `4.7.2.stable.official.ed1daf0bf`, executable at
`D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.

## 5. Rendering decision

GL Compatibility was kept. It is the only renderer that reliably holds 60 FPS on
the 940M at this scene complexity, and it matches the previous project's proven
configuration. Forward+ effects were rejected as unaffordable on the baseline.
Quality presets only scale shadow atlas size and MSAA.

Measured baseline after M1: 60 FPS locked, p95 17.39 ms, 1,017 draw calls.

## 6. Recommended architecture (adopted)

The requested folder structure was adopted with small adaptations:

- `core/` holds exactly four autoloads (state, save, audio, scene transitions).
- Gameplay lives in scenes under `player/`, `drone/`, `world/`, `systems/`.
- The district is **data-driven JSON** interpreted by `DistrictBuilder` rather
  than a monolithic `.tscn`.
- Systems expose signals instead of reaching into each other.
- `UI/` is split by screen; only the HUD is always on.
- Tests and tools are first-class folders, not ad-hoc scripts in the root.

See TECHNICAL_ARCHITECTURE.md for the full module map and decisions.

## 7. Risks and mitigations

| Risk | Severity | Mitigation |
| --- | --- | --- |
| Temporary character art | Medium (visual) | Procedural rig now; source a rigged character later |
| Draw calls with interiors | High (performance) | MultiMesh, LOD, cull distances, profile each change |
| AABB collision quality | Medium (gameplay) | Authored collision for interiors; collider debug view |
| Drone scope creep | High (schedule) | Battery/range/scan limits fixed in GAME_DESIGN §5 |
| Missing audio identity | Medium (atmosphere) | Generated WAVs available; ambient beds in M4 |
| Asset licensing ambiguity for bundled kits | Low | Documented in ASSET_CREDITS.md; treated as project-internal |

## 8. Prioritized plan

1. **M1 Foundation** — controller, camera, district blockout, core systems, tests.
2. **M2 Drone** — deploy/recall, flight, scan, battery, range, feedback.
3. **M3 Interaction** — interface, doors, terminals, power puzzle, discovery.
4. **M4 World** — interiors, materials, weather, audio, batching.
5. **M5 AI + mission** — patrol threat, mission framework, one full objective.
6. **M6 UI** — menu, settings, pause, HUD, save/load.
7. **M7 Polish** — bugs, animation, mix, performance, export.

Milestone 1 is complete. See DEVELOPMENT_ROADMAP.md for acceptance criteria.
