# DEAD SIGNAL — Godot 4 Compatibility Report

## Environment

- Godot binary: **not installed in this build environment**.
- Therefore the engine import test (mesh/material/skeleton/animation import, scale and
  orientation round-trip) **was not executed**. This is reported as a limitation, not a
  pass. Everything below is verified outside Godot.

## What was verified

1. **Khronos glTF 2.0 validation** on every LOD0 GLB.
   - Total errors across the 23 assets: **0**
   - Total warnings: **0**
2. **Structural QA** (pipeline side): accessors, index ranges, inverse bind matrices,
   joint indices, weight normalisation, material/image references, animation targets.
3. **Budgets**: every LOD0 is inside its category triangle budget
   (all pass).
4. **Scale / orientation**: Y-up, +Z forward, metres; feet on the ground plane
   (lowest vertex y = 0.000 ± 0.02 for every humanoid).
5. **Materials**: each character exposes separate material slots sharing one atlas set.

## Expected Godot 4 import settings

- Drop the `.glb` into the project; Godot 4's glTF importer creates a scene with
  `Skeleton3D`, `MeshInstance3D` and an `AnimationPlayer` per file.
- `Animation > Import`: clips are named (Idle, Walking, ...). Set loop mode per clip from
  the table in `animation_manifest.md` (glTF has no loop flag; it is also stored in
  `animation.extras.loop`).
- Materials import as `StandardMaterial3D` with albedo, normal and ORM (occlusion /
  roughness / metallic) maps. The atlas uses repeat wrapping inside each cell, so keep
  `Texture > Repeat` enabled.
- Skeleton rest pose is the A-pose; `Root` is the skeleton root node.
- For LODs use visibility ranges on three MeshInstance3D nodes sharing the skeleton, or
  import `_LOD1`/`_LOD2` as separate scenes.

## Known limitations

- No Godot import test could be run (no engine binary).
- Animations are procedurally authored loops and need an in-engine pass for foot
  planting and secondary motion.
- The character showcase is delivered as a rendered contact sheet
  (`documentation/character_showcase.png`); a 23-instance Godot showcase scene still
  needs to be assembled in the editor.
- Faces are built from parametric anatomy (skull loft, brow, lids, lips, ears, eyes) and
  read well at game distance, but they are not sculpted hero heads. Main characters
  would benefit from a sculpt pass if the camera ever gets very close.
