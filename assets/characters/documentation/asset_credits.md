# DEAD SIGNAL — Asset Credits

## Production

All 23 characters, their meshes, UV atlases, PBR maps, skeletons and animation clips in
this library were generated procedurally for DEAD SIGNAL by the project's character
pipeline (`tools/`) as original works. No scanned humans, licensed character meshes,
or copied designs from existing games or films are included.

- Design direction, character briefs and roster: DEAD SIGNAL art direction.
- Modelling, rigging, skinning, texturing, animation baking: `dead-signal/tools`.
- Export format: glTF 2.0 binary (GLB), embedded PBR atlases for LOD0.

## Tooling

- Node.js 24 procedural geometry / skinning / glTF writer (this repository).
- sharp for PNG encoding and preview compositing.
- Khronos glTF-Validator for spec validation (QA only, no asset data).
- @gltf-transform/core for independent structural QA (QA only).

## Fonts / UI

Preview cards use system fonts (Segoe UI / Arial) rendered at build time; no font files
are redistributed.

## Usage

These assets are produced for the DEAD SIGNAL project. If the library is reused
elsewhere, keep this credit file with the assets.
