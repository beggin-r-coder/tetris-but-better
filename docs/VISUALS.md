# Visual architecture: optical glass

GRAVITY//SHIFT draws its blocks as polished optical crystal: thick, beveled
glass under soft studio light. This document covers how that works and how to
tune it. Everything is 2D canvas rendering in the Compatibility renderer, with
no 3D scene, no screen-space refraction and no post-processing bloom.

## Files

| File | Role |
|---|---|
| `assets/shaders/block.gdshader` | The glass block material (all roles) |
| `assets/shaders/arena.gdshader` | The chamber: dark glass enclosure, grid, machined frame, gravity light |
| `assets/shaders/background.gdshader` | Studio atmosphere behind everything |
| `presentation/board/block_atlas.gd` | Material factory, render roles, theme → uniform mapping, quality scaling |
| `presentation/board/board_view.gd` | Animation state → per-cell vertex data and per-layer uniforms |
| `presentation/effects/effects_layer.gd` | Pooled particles, glass shards, dust, beams, rings, trails |
| `presentation/ui/ui_kit.gd` | `glass_box()`: procedural glass nine-patches for buttons and panels |
| `presentation/ui/glass_structure.gd` | Main-menu hero sculpture |
| `core/themes/theme_definition.gd` | The cosmetic material parameters a theme sets |
| `scenes/dev/material_playground.tscn` | Dev-only tuning scene (not exported) |

## The block shader, layer by layer

Each cell is one quad. The glass is built from a rounded-box **signed distance
field** (SDF). The SDF gives the silhouette with analytic antialiasing, the
bevel band, and an approximate surface normal: the SDF gradient, tilted by the
bevel slope.

1. **Body**: base colour with an internal gradient towards the light, plus a
   soft bright core.
2. **Optical depth**: the colour darkens towards an absorption tint
   (`base² · 0.6`) at the edges. The face is clearer and more transmissive:
   alpha goes from `glass_opacity` at the centre to nearly opaque at the bevel.
   The deep face then darkens slightly, as if you are looking into the crystal.
3. **Bevel highlights**: Blinn specular on the bevel slope, a polished rim
   bright on the light-facing edges, and a fine inset groove.
4. **Fresnel**: grazing-angle reflection of the two environment tints.
5. **Softbox specular** (MEDIUM and up): a rounded window reflection and a
   fainter second bar. They drift slowly with a world-space phase, so
   neighbouring blocks agree. Broad reflection bands sweep across the whole
   board.
6. **Iridescence** (MEDIUM and up): thin-film colour along the bevel, scaled
   by quality.
7. **Contact shadow**: a soft occlusion offset away from the light, outside
   the silhouette.
8. **Controlled emission**: low self-illumination, plus transient internal
   light for lock flash, landing, impacts and the active piece.

Also drawn:

- Light piping: total internal reflection glows inside the bevel.
- Internal caustic: light exits through the far inner bevel.
- Frost and metallic responses, used by some themes.
- Colorblind glyphs.

### Per-cell data: the vertex colour

A whole layer is one batch, so per-cell state travels in the vertex colour:

| Channel | Meaning |
|---|---|
| `rgb` | crystal base colour |
| `a ≤ 1` | fade (spawn, dissolve) |
| `a > 1` | fully opaque, plus **energy** = `a − 1` (0..2) |

In destruction mode, energy is the break-up progress (0..1).
`BlockAtlas.energize(color, energy)` encodes it.

### Render roles

All roles share **one `Shader` resource**. Each board layer owns one
`ShaderMaterial`, created when the theme or quality changes, never per frame.

| Role | Layer | Differences |
|---|---|---|
| `LOCKED` | settled cells | base material. Landing squash and lock flash via energy |
| `ACTIVE` | falling piece | `active_piece_intensity = 1` (stronger highlights), `motion` glow, `light_angle` follows rotation |
| `GHOST` | landing projection | holographic branch: thin rim, corner brackets, dashes, scanlines, ~15–25 % weight |
| `DYING` | clearing cells | `clear_intensity = 1`: energy = progress. Brightens, then Voronoi fracture lines, then shards |
| `PREVIEW` | hold / next | base material at preview size |

### Uniforms

Theme-driven (from `ThemeDefinition`, mapped in `BlockAtlas.apply_theme`):
`glass_opacity`, `bevel_width`, `corner_radius`, `glass_depth`,
`fresnel_strength`, `specular_strength`, `specular_softness`,
`iridescence_strength`, `emission_strength`, `frost_amount`, `metallic`,
`shadow_strength`, `environment_tint`, `environment_tint2`.

Per frame, per layer (set by `BoardView`): `time_s`, `board_px`,
`light_angle`, `motion`, `impact_intensity`.

Fixed per role: `ghost`, `clear_intensity`, `active_piece_intensity`.

Other: `light_direction`, `reflection_offset`, `quality`, `pad`, `tiles`,
`glyph_strength`.

The base, highlight and shadow colours derive from the vertex colour (the
highlight is `mix(base, white, 0.72)`, the shadow is the absorption tint). One
material therefore serves all seven crystal colours.

### Light

There is one shared studio light direction. `light_angle` counter-rotates it
into each layer's frame:

- During a gravity shift, the arena rotates, but highlights stay
  screen-relative with a little lag: reflection inertia.
- The active piece's highlights turn with its rotation.

## Palette (theme OPTICAL, the default)

| Crystal | Base | Highlight (shader-derived) |
|---|---|---|
| Aquamarine | `#39CDE0` | `#D4FFFF` |
| Amethyst | `#9165E8` | `#E5D7FF` |
| Rose Quartz | `#E779AE` | `#FFD8EC` |
| Amber | `#E8B65D` | `#FFF0C7` |
| Sapphire | `#5285ED` | `#C9DEFF` |
| Emerald | `#43CFA1` | `#C5FFEA` |
| Ruby | `#E85D78` | `#FFD1DC` |
| Moonstone (8th slot) | `#9FB4D8` | n/a |

Highlights are computed, not stored, so the listed values are the design
targets. The 8th slot exists because some modes use 8 piece colours.

Arena tokens:

| Token | Value |
|---|---|
| Background | `#050609` |
| Arena | `#0B0D13` |
| Surface | `#11141D` |
| Grid | `#1B202B` |
| Text | `#F1F4F8` |
| Secondary text | `#858C9C` |

## Motion and event choreography

These are implemented in `BoardView` and `EffectsLayer`. Durations scale with
the animation-speed setting, and reduced motion removes the streaks and
squash.

- **Move**: an ease of about 60 ms, plus a slight stretch (≤ 5 %) along the
  move.
- **Rotate**: about 100 ms with a small compression (`1 − 0.06·sin`).
  Highlights follow the rotation.
- **Soft drop**: a faint trail and motion glow.
- **Hard drop**: a streak of translucent copies. On landing:
  - compression (squash),
  - internal brightening (energy),
  - a ripple ring along the contact line,
  - dust at the contact edge,
  - a short shake.
- **Ghost**: a holographic projection, plus a contact indicator line under
  each column.
- **Line clear**: a light sweep runs across the row (staggered per cell). Each
  cell then brightens, fractures (Voronoi cracks) and breaks into faceted glass
  shards and fine dust. The rows above settle afterwards. Tiers:
  - single: sweep and shards;
  - double: plus a ring;
  - triple: plus an arena glow;
  - four or more: rings and two-colour sparks;
  - perfect clear: plus an optical wave across the arena (`wave` uniform).
- **Gravity shift**:
  - Perimeter illumination: the frame energy follows `charge`.
  - A light wave runs along the next floor edge (`warn`, `next_dir`) before
    the shift.
  - Reflection inertia via `light_angle`.
  - Landing ripples and dust as cells settle.

## Arena and atmosphere

- **Arena**:
  - a dark enclosure with a faint diagonal sheen and an inset shadow;
  - a thin grid with machined cross marks;
  - a two-tone machined frame lit from the upper left, with a minimal accent
    line and corner brackets;
  - floor illumination along the current gravity.
- **Background**:
  - a near-black gradient;
  - two very soft drifting area lights, cyan and violet;
  - faint light shafts and sparse dust (HIGH and up);
  - dithering against banding;
  - a vignette.

  No grids, neon sweeps or bloom.

## UI glass

`UIKit.glass_box(tint, radius, opacity, rim, pressed)` rasterises a small
nine-patch once and caches it by parameters. It has:

- a translucent body with a vertical light gradient;
- a soft sheen band;
- a 2 px rim lit from the upper left;
- an inner shadow on the lower right.

The pressed variant brightens and moves the sheen down: the highlight shift.
`_press_feedback` scales controls to 96 % and lifts `self_modulate` (internal
brightening), then springs back. The touch pad draws the same cached boxes and
shrinks a pressed key to 96 %. The primary button is cyan glass.

## Hero sculpture

`GlassStructure` software-projects 7 glass cubes, painter-sorted:

- shaded with the theme's crystal colours;
- absorption, specular sheen, Fresnel, rim and groove;
- floats and turns slowly, tumbles a quarter turn every 5 s (a gravity
  shift), splits apart and reassembles every 11 s;
- casts a soft floor shadow;
- responds to touch: drag spins it with inertia, a tap splits it.

## Quality presets

| | LOW | MEDIUM | HIGH | ULTRA |
|---|---|---|---|---|
| Softbox, reflection bands, drift | off | on | on | on |
| Iridescence scale | 0 | 0.7 | 1.0 | 1.15 |
| Frost sparkle | off | off | on | on |
| Destruction cracks | off (glow only) | on | on | on |
| Background | gradient only | area lights | + shafts and dust | + shafts and dust |
| Ambient motes | 0 | 10 | 18 | 28 |
| Particle budget | lowest | ↑ | ↑ | highest |

Battery saver forces LOW. The auto preset's PerformanceGovernor can step
quality down at runtime (see PERFORMANCE.md). No frame-time figures are
claimed for mobile GPUs: they have not been measured on devices.

## Adding a theme (cosmetic material)

Themes are data. Add an entry to `THEMES` in `tools/gen_resources.py` with
colours and any glass parameters, run the script, and add the id to
`ThemeManager.THEME_IDS`. Every glass parameter has a default in
`ThemeDefinition`, so a theme sets only what differs. Use the material
playground to tune values live before writing them down.

## Material playground (development only)

```bash
godot --path . res://scenes/dev/material_playground.tscn
```

The playground shows every crystal colour in the LOCKED, ACTIVE, GHOST and
DYING roles, with live sliders for every material uniform. It also has
IMPACT, DESTROY and LIGHT SPIN triggers. `scenes/dev/*` is excluded from both
export presets.
