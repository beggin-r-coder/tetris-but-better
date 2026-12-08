# GRAVITY//SHIFT

*A DashPanda Games production.*

A neon, glass-block falling-piece puzzle game for Android (portrait), built in
**Godot 4.3** with typed GDScript and the Compatibility (GLES3) renderer.

The game revolves around one rule: **every 6 locked pieces, gravity rotates 90°.**
The arena turns so that "down" is always down on screen. Loose blocks then settle
in the new direction and can trigger cascade clears. A stack you built up to
survive becomes a wall, and the gap you left becomes a floor.

## What's in the box

| Area | Status |
|---|---|
| Deterministic simulation (fixed 4 ms ticks, seeded bag, replayable command log) | Done, tested |
| 12×12 arena, 11 original pieces (3–5 cells), rotation with wall/ceiling kicks | Done, tested |
| Ghost, hold, 3-piece preview, 450 ms lock delay with reset cap, DAS 140 / ARR 40 | Done |
| Gravity shifts (CW, CCW, pendulum, chaos sequences), arena rotation animation, settle and cascade | Done, tested |
| Scoring (lines, combos, cascade multiplier, perfect clear, drop points, levels) | Done, tested |
| Modes: SHIFT, ZEN, TIME ATTACK (2:00), DAILY SHIFT, CHAOS | Done |
| PUZZLE LAB | Not started (planned) |
| 8 themes: AURORA, OBSIDIAN, CRYO, INFERNO, MATRIX, SAKURA, COSMOS, CHROMIUM (unlocked by player level) | Done |
| Procedural SFX and an adaptive 5-layer music loop | Done (never heard on a real device, see below) |
| Haptics, touch buttons, gesture controls, keyboard and gamepad | Done |
| Accessibility: colorblind palettes and glyphs, high contrast, reduced motion, shake scale, control size, left-handed layout | Done |
| Versioned atomic save with backup and corruption recovery | Done, tested |
| Achievements (12), XP, player level, stats screen | Done |
| Monetization | Mock interface and frequency-cap policy only. No SDK, no ads or purchase UI in the game |
| Runtime quality governor (auto preset) | Done, unit tested |
| Debug overlay (debug builds only, F3) | Done |
| Android APK | Builds and signs (arm64 and armv7, portrait). **Not yet run on a phone** |
| Web build (GitHub Pages) | Builds, and plays in desktop Chromium |

## Play / install (test builds)

- **Browser (desktop):** https://beggin-r-coder.github.io/tetris-but-better/
  (keyboard controls below, or click the on-screen buttons)
- **Android:** download `gravity-shift.apk` from the
  [`test-build` release](https://github.com/beggin-r-coder/tetris-but-better/releases/tag/test-build)
  and open it on the phone (allow "install unknown apps" for your browser).

Both are rebuilt by GitHub Actions on every push. See
[docs/BUILDING.md](docs/BUILDING.md) for the one-time setup (enable Pages)
and for building locally.

## Running from source

```bash
godot --path .
```

Run the tests headless (import once first):

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Lint all scripts by compiling them:

```bash
godot --headless --path . -s res://tools/lint.gd
```

### Controls (desktop)

| Action | Keys |
|---|---|
| Move | ← → / A D |
| Soft drop | ↓ / S |
| Hard drop | Space / W |
| Rotate CW / CCW | ↑ X K / Z Ctrl J |
| Hold | C / Shift / L |
| Pause | Esc / P |

On touch you get an on-screen pad by default. You can switch to gestures in
Settings: drag to move, tap to rotate (tapping the left third rotates
counter-clockwise), flick down to hard drop, flick up to hold.

## Documentation

- [docs/BUILDING.md](docs/BUILDING.md): web and Android builds, CI, signing
- [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md): rules, modes, scoring, design decisions
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): code structure, coordinate frames, data flow
- [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md): phases and their status
- [docs/PERFORMANCE.md](docs/PERFORMANCE.md): measured numbers and what has *not* been measured
- [docs/TESTING.md](docs/TESTING.md): test suite, tools, manual checks
- [docs/PROGRESS.md](docs/PROGRESS.md): handoff notes and known issues
- [CHANGELOG.md](CHANGELOG.md)

## Credits and licenses

- Fonts: Orbitron and Rajdhani, SIL Open Font License (texts in `assets/fonts/`).
- All audio is synthesized by `tools/synth_audio.py`. All art is shaders, SVG
  and code made for this project.
