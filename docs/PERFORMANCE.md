# Performance

> **Android performance has not been measured.** No Android device, emulator,
> SDK or export templates were available in the development environment. Every
> number below comes from a Linux x86-64 cloud container. Treat these as
> regression baselines, not device claims.

## Targets (from the brief)

- 60 FPS on mid-range Android, with 30/90/120 options.
- No GC spikes or per-frame allocations in the hot paths.
- Responsive input: commands apply on the next 4 ms simulation tick.

## Measured (dev container, Godot 4.3, 2026-12)

### Simulation: `tools/bench.gd` (headless)

20 sessions of random play (alternating cell and cluster settle), commands
queued at random:

| Metric | Value |
|---|---|
| Steps measured | 138,232 |
| Average cost per 4 ms tick | **6.9 µs** (≈27 µs per 60 Hz frame of 4 ticks) |
| Worst single tick | 1.2 ms (a lock + clear + shift + settle + cascade resolving in one tick) |

An earlier run measured 8.8 µs on average and 2.3 ms worst, so the variance
between container runs is noticeable. Either way, the simulation uses well
under 1% of a 16.7 ms frame. Even the worst tick fits in a frame, but it is
the first thing to profile on low-end ARM.

### Whole game, CPU only: `tools/frame_stats.gd` (headless, FPS uncapped)

SHIFT mode, autoplay with forced gravity shifts, 1,200 frames:

| p50 | p95 | p99 | max |
|---|---|---|---|
| 6.90 ms | 7.00 ms | 7.11 ms | 10.2 ms |

An **empty Godot project** shows the same ~6.9 ms floor under headless in this
container (the headless main loop's idle pacing). So the game's own per-frame
CPU cost is below what this method can resolve. The max came from a gravity
shift frame. An earlier run saw 14.4 ms.

### Rendering

Rendering was checked only under Xvfb with **llvmpipe software GL**, where
frames average about 30 ms. That says nothing about a mobile GPU, so no
rendering number is claimed.

## Design choices made for mobile

- One draw call per layer: blocks are batched quads in one canvas item per
  layer. Particles go into one `canvas_item_add_triangle_array`, and glass
  shards into a second.
- One block `Shader` shared by every layer. Materials are created on
  theme or quality change, never per frame. Per-cell animation state goes in
  vertex colours, so it never breaks batching.
- The glass shader has no texture lookups beyond the glyph atlas. Its only
  loop is the Voronoi crack (3×3, twice), and that runs only for clearing
  cells on MEDIUM and up. Softbox, bands and iridescence are off on LOW. The
  fragment cost of the glass shader on mobile GPUs **has not been measured**.
- Pooled particles and SFX players. No node creation during play.
- A fixed particle budget per quality preset (LOW, MEDIUM, HIGH, ULTRA).
  Battery saver forces LOW and 30 FPS.
- Precomputed relative→logical index maps. The board is a `PackedByteArray`.
- Shaders are simple (no loops over lights, one texture fetch for blocks).
  Background effects are disabled on LOW.
- **PerformanceGovernor** (auto preset only): averages frame time over 2 s
  windows after a 3 s warm-up and lowers quality one step after 2 consecutive
  windows over 1.2× budget. Runtime only. It never raises quality again within
  a session.

## To do on real hardware

1. Export a release APK. Profile on a low-end (4 GB, Mali-G52 class) and a
   mid-range device.
2. Capture frame times during a gravity shift with maximum particles (theme
   COSMOS or CHROMIUM, quality ULTRA).
3. Check the worst-case tick (lock + cascade) on ARM.
4. Verify thermal behaviour over 15 minutes, and battery saver.
5. Tune the auto-quality heuristic (`SettingsManager._auto_quality`, currently
   based on core count) from real data.

## Reproducing

```bash
godot --headless --path . -s res://tools/bench.gd
```

```bash
godot --headless --path . -s res://tools/frame_stats.gd
```
