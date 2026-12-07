# GRAVITY//SHIFT: Game Design

## Pillars

1. **One twist, fully committed.** Gravity rotates. Everything else (scoring,
   UI, audio, animation) exists to make that rotation readable and exciting.
2. **Readable at a glance.** A square arena, high-contrast glass blocks, a
   ghost piece, a shift meter that counts down, and chevrons that show where
   gravity will point next.
3. **Fair and deterministic.** A fixed-tick, seeded simulation. The same seed
   plus the same inputs always gives the same game. Animations never change the
   rules.
4. **Respect the player.** Never interrupt play. No pay-to-win. Calm modes stay
   calm.

## Arena and pieces

- Square **12×12** board. Square is required because the arena rotates.
- 11 original pieces, defined as data in `resources/pieces/*.tres` (generated
  by `tools/gen_pieces.py`):

| Piece | Cells | Weight | Notes |
|---|---|---|---|
| Beam | 4 (line) | 2 | Needs ceiling kicks to rotate at spawn |
| Core | 4 (square) | 2 | No-op rotation |
| Prism, Hook, Latch, Step, Stair | 4 | 2 | |
| Shard | 3 (corner) | 1 | Small filler |
| Rail | 3 (line) | 1 | |
| Nova | 5 (plus) | 1 | Awkward on purpose; good for cascades |
| Vertex | 5 (big corner) | 1 | |

  The 4-cell shapes are the seven geometrically possible tetrominoes, which no
  four-cell game can avoid. The game sets itself apart with the 3- and 5-cell
  pieces, the weighted bag, the square arena and, above all, rotating gravity.
- **Randomizer:** a seeded weighted bag. Each bag contains every piece
  `weight` times, shuffled, so droughts are bounded.
- **Rotation:** a pivot-based rotation with a kick table (mirrored for CCW),
  plus ceiling kicks that apply only when the rotated piece would poke above
  the spawn ceiling.
- **Lock delay:** 450 ms, reset on a successful move or rotate, up to 15 resets.
  ZEN uses 700 ms.
- **Handling:** DAS 140 ms and ARR 40 ms by default. Both are adjustable in
  Settings.
- **Hold:** once per piece. **Preview:** 3 pieces.

## Gravity shifts

- A shift meter counts locked pieces. At 0 (every 6 pieces in SHIFT), gravity
  rotates 90°.
- **Ordering is strict:** piece locks → line clears resolve → shift starts →
  board settles → cascades resolve → next piece spawns. A shift never happens
  with a falling piece in play.
- The *arena* rotates on screen (with anticipation and an overshoot ease), so
  gravity always points down for the player. Controls stay screen-relative.
- **Warnings:** the meter pulses on the last 2 pieces, chevrons show the next
  direction, and a warning SFX and haptic fire.
- **Sequences** (per mode): clockwise, counter-clockwise, pendulum
  (alternating CW and CCW, so the arena swings between two orientations), and chaos (seeded random
  ±90°/180°).

### Settle modes: why there are two

After a shift, loose cells fall toward the new floor. We implemented two rules:

- **CELLS** (SHIFT, ZEN, TIME ATTACK, DAILY): every cell falls independently
  until it hits something, column by column.
- **CLUSTERS** (CHAOS): orthogonally connected groups of cells fall as rigid
  bodies until one of their cells lands.

The reason is a property we found while building the cascade resolver: **with
per-cell settling, cascades always end after one iteration.** Once every column
is compacted, any full rows form a contiguous band at the bottom. Clearing that
band and compacting again cannot form a new full row. Per-cell mode therefore
gives "one big settle clear" per shift, which reads clearly and is very
forgiving. Cluster settling leaves overhangs in place, so a clear can drop a
cluster into a new full row. That gives genuine multi-stage chains (×2, ×3…),
and it is what CHAOS is about.

The cascade phase clears full rows *without* compressing the board, then runs
the settle pass, so both modes share one loop: `clear → settle → check →
repeat`.

## Scoring

All values are data in `resources/rules/default_rules.tres` (`ScoreRules`).

| Event | Points |
|---|---|
| Soft drop | 1 per cell |
| Hard drop | 2 per cell |
| 1 / 2 / 3 / 4 lines | 100 / 300 / 600 / 1000 × level |
| Each line beyond 4 (possible with 5-cell pieces and cascades) | +500 × level |
| Combo (consecutive clearing placements) | +50 × (combo−1) × level |
| Cascade clear, chain *c* | base × (1.5 + 0.5·(c−1)), capped at ×5 |
| Perfect clear (empty board) | +2500 × level |
| Surviving a gravity shift | +50 |

- A mode's `score_multiplier` applies last (ZEN ×0.5, CHAOS ×1.5).
- A level-up happens every 10 lines. Fall interval = 1000 ms · 0.85^(level−1) /
  speed_factor, floored at 25 ms.
- XP earned = score/100 + 2·lines + 3·shifts, plus achievement XP. Reaching
  player level *n* takes a total of 125·n·(n−1) XP.

## Modes

| Mode | Unlock | Shift every | Sequence | Settle | Notes |
|---|---|---|---|---|---|
| **SHIFT** | – | 6 | CW | cells | Flagship endless mode |
| **ZEN** | – | 8 | CW | cells | Slow (×0.55), level cap 10, lock 700 ms. Top-out clears the board instead of ending the game. Gravity can be turned off in Settings. Calm presentation, not competitive |
| **TIME ATTACK** | – | 5 | CW | cells | 2:00 countdown, starts at level 3 |
| **DAILY SHIFT** | Lv 2 | 6 | pendulum | cells | Seed derived from the UTC date. 3 garbage rows. Best result stored per day. Share text copies to the clipboard |
| **CHAOS** | Lv 3 | 4 | chaos | clusters | Starts at level 3, ×1.15 speed, ×1.5 score |
| PUZZLE LAB | – | – | – | – | Not implemented (see DEVELOPMENT_PLAN.md). Not shown in the menu |

## Progression and themes

Themes are cosmetic only. They unlock by player level: AURORA 0, OBSIDIAN 2,
CRYO 4, INFERNO 6, MATRIX 8, SAKURA 10, COSMOS 13, CHROMIUM 16. Each theme
defines its palette, glass, gloss and edge glow, its shatter style, its ambient
background effect and its particle behaviour.

12 achievements (see `services/achievements/achievements.gd`) grant XP.

## Feedback

- **Audio:** pooled SFX with voice limits. Five music layers (ambient, percussion,
  bass, arp, intensity lead) crossfade in with intensity, which rises with
  level, combo and stack height. Calm modes cap the intensity. A low-pass muffle on pause, and a sweep during
  shifts.
- **Haptics:** distinct patterns for rotate, land, hard drop, line,
  combo, gravity shift (a three-beat build), perfect clear and game over.
  Movement haptics are off. Intensity is adjustable, and haptics can be disabled.
- **Visuals:** per-cell settle animations, shatter particles, contact sparks, a
  spring-based screen shake (scaled by the setting and disabled by reduced
  motion), score popups, and an arena "charge" glow before shifts.

## Accessibility

Colorblind palettes (deuteranopia, protanopia, tritanopia, using Okabe-Ito
colors) with per-color glyphs on blocks. High contrast. Reduced motion (no
shake, shorter rotation, no breathing). Screen shake scale. Control size and a
left-handed layout. Ghost toggle. DAS/ARR adjustment. Gesture sensitivity.

## Monetization rules (design constraints; not integrated)

- Ads never interrupt gameplay. Interstitials are only considered after a game
  ends: after at least 3 games and 4 minutes since the last one, at least 3
  minutes after launch, and never after a game shorter than 45 s.
- Rewarded continues are never offered in competitive modes.
- A "remove ads" purchase disables interstitials. Nothing purchasable affects
  gameplay.
- These rules are encoded and tested in `AdPolicy`. No ad or billing UI exists
  yet.

## Balancing notes (needs playtesting)

- Per-cell settling is **very forgiving**: shifts often compact the stack and
  clear rows for free. In automated random play, a bot that drops at random
  reached about 11k points. Candidates if playtests agree: shorten the interval
  to 5, use cluster settling in SHIFT, or reduce the settle-clear score.
- CHAOS 180° flips can feel unfair. Consider a warning or removing 180° from
  the sequence.
- The speed curve has not been tuned against human play.
