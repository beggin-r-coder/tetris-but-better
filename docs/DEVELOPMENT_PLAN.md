# Development Plan

Status key: ✅ done · 🟡 partial · ⬜ not started

## Phase 0: Foundation ✅
- ✅ Godot 4.3 project, Compatibility renderer, portrait 720×1280, autoload skeleton
- ✅ Folder layout (core / presentation / services / input / scenes / tests / tools)
- ✅ Headless test runner and lint tool
- ✅ Architecture and design docs

## Phase 1: Deterministic core ✅
- ✅ Gravity coordinate frames, orientation-aware board
- ✅ Data-driven piece library (11 pieces), seeded weighted bag
- ✅ Rotation with kicks (including ceiling kicks)
- ✅ Session state machine, fixed ticks, command log and replay
- ✅ Line clears, gravity shifts, per-cell and cluster settle, cascades
- ✅ Scoring and difficulty from resources
- ✅ Unit, integration, replay and fuzz tests

## Phase 2: Playable vertical slice ✅
- ✅ BoardView with glass block shader, ghost, active piece, lock flash
- ✅ Arena rotation animation tied to rule timing, settle animation
- ✅ HUD: score, best, level, lines, hold, next ×3, shift meter, combo label
- ✅ Touch pad, keyboard and gamepad, DAS/ARR

## Phase 3: Juice ✅
- ✅ Particles (shatter, sparks, rings, beams, trails), shake spring, popups
- ✅ Procedural SFX, 5-layer adaptive music, haptics
- ✅ Gravity shift warning (meter pulse, chevrons, SFX, haptic)

## Phase 4: Menus and meta ✅
- ✅ Boot intro, home, modes, themes, stats, settings
- ✅ Results screen, high scores, XP and levels, unlocks, 12 achievements
- ✅ Versioned atomic save with backup recovery

## Phase 5: Modes 🟡
- ✅ SHIFT, ZEN, TIME ATTACK, DAILY SHIFT, CHAOS
- ⬜ PUZZLE LAB: hand-authored boards with a target (e.g. "clear 4 lines using 2
  shifts"). Planned design: `PuzzleDefinition` resource = starting board
  (`load_rel_strings`), fixed `piece_sequence`, shift interval, a goal type and
  a par. `GameModeConfig` already has `piece_sequence` and `fixed_seed`, and
  `BoardModel` can load string fixtures, so the work is a board-preload hook in
  GameSession, a goal checker, content, and a level-select screen.

## Phase 6: Themes and accessibility ✅
- ✅ 8 themes with per-theme shatter and ambient styles
- ✅ Colorblind palettes and glyphs, high contrast, reduced motion, shake scale,
  control size, left-handed layout, gesture sensitivity

## Phase 7: Performance 🟡
- ✅ Batched rendering, pooling, quality presets, battery saver, FPS cap
- ✅ PerformanceGovernor for the auto preset
- ⬜ On-device profiling (see PERFORMANCE.md)

## Phase 8: Monetization 🟡 (by design: mocks only)
- ✅ `MonetizationService` interface, `MockProvider`, `AdPolicy` with tests
- ⬜ Real adapters (AdMob, Play Billing) behind the interface. A consent flow
  (UMP). A "Remove ads" store entry. Rewarded continue in ZEN only.

## Phase 9: Release 🟡
- ✅ `export_presets.cfg` for Android (template build, arm64 and armv7, portrait,
  immersive) and Web (no threads)
- ✅ Adaptive launcher icon. Signing via env vars and CI secrets, keystore kept
  out of git
- ✅ CI: tests, then Web to GitHub Pages and APK to the `test-build` pre-release
- ⬜ Run the APK on real devices
- ⬜ Device test matrix (see TESTING.md checklist)
- ⬜ Play Store listing assets, privacy policy (local-only data)
- ⬜ Optional cloud save and leaderboards for DAILY (needs a backend; not offline-first)
