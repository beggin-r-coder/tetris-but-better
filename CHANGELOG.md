# Changelog

All notable changes to this project. Format: [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Added
- Android export preset (signed APK, arm64 and armv7, portrait, immersive,
  vibrate) and adaptive launcher icons generated from the SVG.
- Web export preset (single-threaded, works on GitHub Pages) with a portrait
  letterbox in landscape browser windows.
- GitHub Actions workflow: tests, then Web build to Pages and APK to the
  `test-build` pre-release.

- Landscape layout for wide web and desktop windows (gameplay, home, menus,
  overlays), switching live when the window is resized.

### Changed: optical glass visual overhaul
- New default theme OPTICAL with a 7-crystal palette (aquamarine, amethyst,
  rose quartz, amber, sapphire, emerald, ruby). The arena and UI colour tokens
  were redesigned to match.
- Block shader rewritten as SDF optical glass:
  - body, optical depth, bevel highlights, Fresnel and softbox specular;
  - iridescence, contact shadow and controlled emission;
  - light piping and internal caustics.
  It uses one shared shader with per-layer roles (locked, active, ghost,
  dying, preview), and theme parameters are mapped to uniforms.
- Motion and events:
  - hard-drop streak, compression, ripple and dust;
  - soft-drop trail;
  - rotation compression; the active piece's highlights follow its rotation;
  - holographic ghost with corner brackets and a contact indicator;
  - staged line clear (sweep, fracture, glass shards) with tiers up to
    perfect clear;
  - landing dust after gravity shifts.
- Arena: machined two-tone frame, quieter grid, inset shadow, floor light,
  and a light wave along the next gravity edge.
- Background: soft studio lighting instead of the neon grid and sweeps.
- UI: procedural glass buttons and panels; press feedback scales to 96 %,
  brightens and shifts the highlight.
- Main-menu sculpture: glass-shaded cubes that split apart and reassemble.
  They cast a shadow, and a drag spins them.
- Dev-only material playground (`scenes/dev/`, not exported).
- docs/VISUALS.md describes the whole system.

### Fixed (tests)
- The test runner now counts a test file that fails to compile as a failure.
  Before, it was skipped silently.

### Fixed
- The Android back button no longer quits the app mid-game. It pauses or
  resumes in game and navigates back in menus.

## [0.1.0] - 2026-12-07

### Added
- Deterministic simulation core: gravity coordinate frames, 12×12 board,
  11 data-driven pieces, seeded weighted bag, rotation with wall and ceiling
  kicks, lock delay with reset cap, hold, 3-piece preview, fixed 4 ms ticks,
  command log replay.
- Gravity shifts every N pieces (CW, CCW, pendulum, chaos), per-cell and
  cluster settling, cascade chains, scoring with combos, cascade multipliers
  and perfect clears.
- Modes: SHIFT, ZEN, TIME ATTACK, DAILY SHIFT (UTC-date seed), CHAOS.
- Presentation: glass block shader with colorblind glyph atlas, rotating
  arena, settle and clear animations, pooled particles, screen shake, popups,
  shift meter and chevrons.
- 8 themes unlocked by player level. XP, levels, 12 achievements, stats screen.
- Procedural SFX and a 5-layer adaptive music loop. Haptic patterns.
- Touch pad, gesture controls, keyboard and gamepad. DAS/ARR settings.
- Accessibility: colorblind modes, high contrast, reduced motion, shake scale,
  control size, left-handed layout.
- Versioned atomic save with backup and corruption recovery. Debounced
  settings save.
- Monetization mock interface and ad frequency policy (not wired to the UI).
- Runtime performance governor for the auto quality preset.
- Debug overlay (debug builds, F3, F4–F12 scenario keys).
- Headless test suite (65 tests), lint, capture, and benchmark tools.
- Documentation set.
