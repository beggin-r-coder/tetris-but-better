# Progress and Handoff

_Last updated: 2026-12-07 (v0.1.0)_

## State in one paragraph

GRAVITY//SHIFT is a complete, playable game on desktop: five modes, menus,
progression, themes, audio, settings and saves, all running on a
deterministic, tested core. It exports to Android (signed APK) and to the web
(GitHub Pages via CI), but the APK has **not been run on a phone** yet. Audio and
haptics were never experienced on hardware. PUZZLE LAB is not implemented and
is not shown in the UI.

## Verified

- 65 automated tests pass headless (Godot 4.3), and all 58 scripts compile
  (lint).
- Screenshots under Xvfb: gameplay through a full gravity shift, pause,
  results, every menu screen, 20:9 layout, gesture mode, a non-default theme,
  colorblind glyphs.
- Simulation cost about 7–9 µs per tick (see PERFORMANCE.md for exactly what
  was and wasn't measured).

## Not verified / known gaps

| Item | Notes |
|---|---|
| Android on-device run and performance | APK builds and verifies (signature, manifest). Never installed on a device or emulator |
| GitHub Pages | Needs a one-time *Source: GitHub Actions* switch in repo settings (docs/BUILDING.md) |
| Audio mix | Generated procedurally, never listened to. Levels may need tuning |
| Haptics | Patterns exist (`HapticsManager.PATTERNS`), untested on a device |
| Touch feel | Gesture thresholds and DAS on a real touchscreen |
| Balance | Per-cell settling is forgiving. See the GAME_DESIGN balancing notes |
| PUZZLE LAB | Not started (design sketched in DEVELOPMENT_PLAN) |
| Monetization | Interface and policy only. Intentionally no UI |
| Auto quality heuristic | Core count only. Needs device data |

## Where things are

- Rules: `core/simulation/game_session.gd` (start here)
- Gameplay wiring: `scenes/gameplay/gameplay.gd`
- Rendering: `presentation/board/board_view.gd`, `assets/shaders/block.gdshader`
- Menus: `scenes/main_menu/main_menu.gd` (all screens built in code via `UIKit`)
- Content generators: `tools/gen_pieces.py`, `tools/gen_resources.py`,
  `tools/synth_audio.py` (needs numpy). Re-run them after editing their tables.

## Debug overlay (debug builds)

`F3` toggles the overlay. With it visible:

| Key | Action |
|---|---|
| F4 | Set up a 4-wide well and force a Beam |
| F5 | Force a gravity shift now |
| F6 | Cycle the forced next piece |
| F7 | Fill 6 garbage rows |
| F8 | Clear the board |
| F9 | Scatter floating cells, then shift (cascade test) |
| F10 | Simulation speed ×0.25 → ×2 |
| F11 | Toggle forced LOW quality |
| F12 | Add a 3-row checker pattern at the top |

## Gotchas learned

- Use `set_anchors_and_offsets_preset` for code-built UI. `set_anchors_preset`
  alone left zero-size controls.
- In canvas shaders, fragment `COLOR` is pre-multiplied by the texture. Pass
  vertex color through a varying.
- A `ShaderMaterial` on a container also affects its stylebox and text. Put
  block drawing in a child control.
- Autoloads aren't available in `-s` script runners (tests). Preload the
  script for its static functions instead.
- Per-cell settling makes cascades end after one iteration. That is by design
  (see GAME_DESIGN). Use cluster mode for chains.

## Suggested next steps

1. Install the `test-build` APK on a phone and profile it. Tune the auto quality
   heuristic.
2. Listen to the audio mix on a phone and adjust `tools/synth_audio.py` gains.
3. Playtest balance: the SHIFT interval and settle-clear scoring.
4. PUZZLE LAB.
5. Real monetization adapters behind `MonetizationService` (consent first).
