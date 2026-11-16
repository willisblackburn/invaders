# Proposal

## Why

Hitting the Mystery UFO currently hides its sprite on the same frame and produces an unintended high-pitched "bonk" on VC83 (caused by `sfx_stop_ufo` overwriting Timbre 1 while Voice 6 is still in ADSR release) instead of a rewarding explosion, and the awarded mystery point value is never shown on screen. Separately, when an invader missile hits the player's tank (or invaders reach tank altitude), the tank sprite simply vanishes while the rest of the playfield keeps running rather than stopping to play out a visible tank destruction sequence.

## What Changes

- Introduce a shared 4-sprite (`16x16`) particle-burst explosion subsystem in the core engine (`src/`) that animates both sprite position (`8.8` fixed-point velocity + gravity) and multi-fragment `16x16` sprite frames across both VC83 (VCGA melded sprite groups 3..6) and AC6502 (PICOVDP sprite slots `61..63` plus the destroyed entity's `16x16` slot).
- Add `16x16` Palette 3 explosion sprite-sheet frames to the asset pipeline (`assets/sprites.png` and `tools/generate_assets.py`) for both the UFO burst (shockwave flash, outward/downward multi-color sparks, fading embers) and the player tank burst (hull-rupture flash, upward-arcing green armor shards, fire, and smoke).
- Display the Mystery UFO point popup (`50`, `100`, `150`, or `300`) briefly on Layer 0 Row 2 near the UFO impact site until `ufo_score_timer` expires, fixing the 8-bit truncation of `300` in `ufo_last_score`.
- Fix the VC83 `sfx_stop_ufo` timbre-swap transient by muting Voice 6 output levels before restoring Timbre 1 to the invader march patch, and add a new `sfx_play_ufo_explosion` HAL entry point on both VC83 (VCSS Voices 6 + 7) and AC6502 (SID Voices 2 + 3) combining a descending UFO warble spiral with a sustained explosion blast.
- Freeze active gameplay (`invaders_step_one`, invader march audio, missile spawning/movement, and UFO flight) while the player's tank explosion plays out (`player_die_timer > 0`), clearing in-flight projectiles, silencing/despawning any active UFO, updating HUD lives immediately upon tank hit, and triggering the same tank destruction sequence before Game Over when invaders infiltrate tank altitude (`Y = 184`).

## Capabilities

### New Capabilities
- `explosion-effects`: Cross-platform 4-sprite (`16x16`) particle-burst visual effects, mystery UFO score popup rendering, and explosion audio synthesis (including dedicated UFO destruction audio and clean UFO warble termination) across VC83 and AC6502.
- `player-destruction-flow`: Player tank destruction lifecycle, including playfield/audio freeze during `player_die_timer`, active projectile and UFO cleanup on hit, immediate HUD life decrement, infiltration destruction sequence, and post-explosion respawn or Game Over transition.

### Modified Capabilities

## Impact

- **Core Engine (`src/`)**: `state.inc`, `config.inc`, `hal.inc`, `game.s`, `ufo.s`, `player.s`, `collisions.s`, plus shared particle-burst logic (e.g. `explosions.s` included by both platform builds and `tests/invaders_tests.s`).
- **Assets & Tooling**: `assets/sprites.png` and `tools/generate_assets.py` (adds 8 `16x16` Palette 3 explosion frames = 32 `8x8` tiles in VC83 Bank `$A3` and 1,024 bytes in AC6502 Cartridge `RODATA` / PICOVDP `$C000` sprite VRAM).
- **VC83 HAL (`src/vc83/`)**: `vcga.inc`, `graphics.s` (melded sprite groups 3..6), `sound.s` (`sfx_stop_ufo` mute fix, `sfx_play_ufo_explosion`, march pause while `player_die_timer > 0`).
- **AC6502 HAL (`src/ac6502/`)**: `ac6502.inc`, `graphics.s` (`VDP_REG_SPRCOUNT = 64`, slots `61..63` + slot `0`/`1`, unsigned 9-bit X bounds guard), `sound.s` (`sfx_play_ufo_explosion`, march pause while `player_die_timer > 0`).
- **Tests (`tests/`)**: `invaders_tests.s`, `c_wrappers.s`, `test.h`, unit tests (`collisions_test.c`, `sound_test.c`, plus explosion/freeze tests), and simulator E2E tests (`sim_e2e_test.py`, `ac6502_e2e_test.py`).
