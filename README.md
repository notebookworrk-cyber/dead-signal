# DEAD SIGNAL

Atmospheric third-person exploration in an abandoned industrial district. You are the signal, not the source.

> **Status:** 0.8.0-m6 — active development. Headless smoke suite: **399 checks, 0 failures** (verified 2026-12-02, Godot 4.7.2, GeForce 940M, 1280×720).

## What it does

- Connected industrial districts with enterable interiors (armoury, clinic, cistern, village, fuel depot).
- Rigged third-person explorer with jump, sprint, crouch, aim, hitscan pistol, shotgun spread, melee and reload.
- Deployable scout drone with scan pulse, battery and chase camera.
- Weather, wind, lighting states, ambient population and an audio/noise system with a 26 m gunshot hearing radius.
- Main menu, loading screen, save/restore, day/night presentation and a headless test harness.

## Stack

Godot 4.7 · GL Compatibility renderer · GDScript · glTF assets · custom shaders.

## Controls

| Action | Keyboard / gamepad |
|---|---|
| Move | WASD / Left stick |
| Sprint | LShift / L3 |
| Crouch | LCtrl / Circle |
| Jump | Space / Cross |
| Aim / Fire | RMB / LMB · LT / RT |
| Melee | V / R1 |
| Reload | R / Square |
| Drone deploy | F / DPad Up |
| Pause | Escape / Start |

## Run and test

Set `GODOT` to your Godot 4.7 console executable, then from the project root:

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'

& $godot --headless --path . res://tests/smoke_test.tscn
& $godot --headless --path . res://tests/ui_flow_test.tscn
& $godot --path . res://tests/capture.tscn --resolution 1280x720 --fixed-fps 60 --disable-vsync
```

`--fixed-fps 60 --disable-vsync` matters for captures: without it, window throttling can stall the run between screenshots.

Measured frame time on the target laptop: on-foot ~28 ms, drone ~22 ms, powered district ~38 ms.

## Structure

```
player/  drone/  enemies/  world/  systems/  core/  UI/  tests/  assets/  shaders/  tools/
```

`docs/` contains phase notes and an asset catalogue; `documentation/` contains design notes.

## Tests

`tests/smoke_test.tscn` runs 399 scene-based checks covering movement, collision, interiors, combat, animation, weather and content. `tests/ui_flow_test.tscn`, `look_flow_test.tscn` and `capture.tscn` cover the menu flow, camera input and screenshot generation.

## Known limitations

- Requires Godot 4.7 with the GL Compatibility renderer; some effects differ on other renderers.
- Large asset tree (~423 MB); exported builds are not included.
- Several assets originate from separate model libraries; attribution is in `ASSET_CREDITS.md`.
- Frame times were measured on one low-end laptop, not a benchmark matrix.

## Roadmap

1. Export preset and packaged Windows build.
2. Additional district and mission content.
3. Accessibility options for camera sensitivity and audio cues.
4. Consolidate documentation into a single docs tree.

## Licence and assets

Personal/proprietary project — not for redistribution. Third-party assets carry their own licences: see `ASSET_CREDITS.md` (including CC0 animation library, Kenney packs and SIL OFL font). **No MIT licence is applied to this repository.**
