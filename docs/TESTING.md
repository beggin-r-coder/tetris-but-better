# Testing

## Automated suite

A custom headless runner with no plugin dependencies:

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Filter by file or test name:

```bash
godot --headless --path . -s res://tests/run_tests.gd -- --filter=cascade
```

The exit code is non-zero if anything fails.

**Last executed result (2026-12-07, Godot 4.3 headless):
65 tests, 2,938 assertions, 0 failed.**

| Suite | Covers |
|---|---|
| `test_gravity.gd` | Frame transforms are inverse; gravity vectors; screen rotation; sequence names; quarter deltas |
| `test_board.gd` | Relative access maps to the right logical cell, `fits`, full rows per orientation, string fixture round-trip, clone independence |
| `test_pieces.gd` | Library validity, rotation states keep their shape and stay in a compact box, bag determinism and weights, peek doesn't consume |
| `test_line_clear.gd` | Single and non-adjacent clears compress correctly, clears in every orientation conserve cells, no-op case, clear without compression |
| `test_cascade.gd` | Per-cell settle conserves cells and keeps lane order, cluster settle keeps shapes, cluster multi-stage chain, cascade loop always terminates |
| `test_session.gd` | Spawn, movement and walls, every piece rotates through all states, wall kicks, beam rotating right after spawn, hard drop clear, soft drop, perfect clear, combo, lock delay timing and reset cap, hold rules, game over and sideways spawn validation, pause and resume, large-delta clamp, shift after the interval, settle into the new floor, shift-induced cascades (cell and cluster), seeded chaos sequence, time attack completion, buffered rotation, ZEN reset, **replay determinism**, **randomized invariant fuzzing** (`validate()` after every step) |
| `test_services.gd` | Profile migration from garbage and old data, atomic write and backup recovery, level curve, achievements, XP, AdPolicy caps, no rewarded continue in competitive modes, monetization mock failing gracefully offline or without consent, PerformanceGovernor, all mode and theme resources loading, daily seed stability |

Autoloads are not instantiated in the `-s` runner, so tests use pure static
functions or `preload` autoload scripts for their static helpers.

## Lint

```bash
godot --headless --path . -s res://tools/lint.gd
```

This compiles every `.gd` file. Last result: 58 scripts, 0 failed.

## Visual checks: `tools/capture.gd`

Renders scenes under Xvfb and saves PNGs:

```bash
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -s res://tools/capture.gd -- --scene=gameplay --autoplay --shots=120,240 --out=/tmp/shot
```

Options:

- `--scene=gameplay|menu|res://path/to/scene.tscn`
- `--screen=home|modes|themes|stats|settings`
- `--autoplay`, `--drop_rate=X`, `--shift_at=N`, `--topout_at=N`
- `--ui=pause`, `--ui_frame=N`
- `--settings=key:value,...`, `--xp=N`

Captures write to the user data dir. Delete
`~/.local/share/godot/app_userdata/GRAVITY*` afterwards.

Screens checked this way during development: gameplay mid-game and through a
whole gravity shift (rotation, settle, cascade), pause overlay, game over and
results (with a new best and achievement toasts), home, modes, themes, stats,
settings, the 20:9 layout, gesture mode, the INFERNO theme, colorblind glyphs.

Glass overhaul (2026-12-08), checked under Xvfb (llvmpipe) and in headless
Chromium (SwiftShader):

- OPTICAL gameplay in portrait and landscape;
- a hard drop on LOW quality (streak, ring, internal brightening);
- a line clear frame by frame (sweep, then white fracture, then shards);
- the ghost hologram;
- the main menu with glass buttons;
- the hero sculpture assembled and split apart;
- the material playground (`--scene=res://scenes/dev/material_playground.tscn`).

These are software renderers. Colour and alpha are representative, but speed
is not, and no device GPU has rendered this yet.

## Not verified

- **Audio was never heard.** The container has no sound device (dummy driver).
  The WAVs were generated and load, but mix levels and music layering need a
  listen on a device.
- **Haptics** were never felt (desktop no-op).
- **Touch input** was only exercised through code paths and mouse emulation,
  not on a touchscreen.
- **The Android APK was built but never installed or run.** Verified only
  statically: `apksigner verify` (v1, v2 and v3 signatures) and
  `aapt dump badging` (package, portrait orientation, VIBRATE permission,
  target SDK 34, arm64 and armv7).

## Web build check (2026-12-08)

The release Web export was served locally and driven with Playwright in
headless Chromium (SwiftShader WebGL2). It boots to the menu, PLAY starts
SHIFT, and keyboard play works through a gravity shift. No console errors.
Software rendering gave about 50 FPS (not a performance claim).
A follow-up check of the landscape layout at 1440×810 covered home and
keyboard play. It then resized to 540×900 mid-game (switching to portrait)
and back to landscape. State was kept and there were no console errors.

## Manual test checklist (device)

- [ ] Start every mode and play past at least 2 gravity shifts.
- [ ] Top out in SHIFT. ZEN resets instead of ending.
- [ ] TIME ATTACK ends at 0:00 with results.
- [ ] DAILY gives the same first pieces on two devices on the same UTC day.
- [ ] Pause via button and via app backgrounding. Resume keeps state.
- [ ] Kill the app mid-game. The profile and settings survive. Corrupt
      `profile.json` and confirm the backup is used.
- [ ] Gestures: drag, tap rotate (left third = CCW), flick down/up.
- [ ] Left-handed layout, control size, safe areas on a notched phone.
- [ ] Reduced motion removes shake and shortens rotation.
- [ ] Each colorblind mode shows glyphs. High contrast.
- [ ] Audio: layers fade in with intensity, muffle on pause, no clipping on a
      4-line clear plus combo.
