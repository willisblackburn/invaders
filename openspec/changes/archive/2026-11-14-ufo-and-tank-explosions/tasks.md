# Tasks

## 1. Explosion Artwork & Asset Pipeline

- [x] 1.1 Extend `assets/sprites.png` from `16x32` to `16x160` using Palette 3 colors to add 4 `16x16` UFO burst frames (rows `32..95`) and 4 `16x16` Tank burst frames (rows `96..159`), and verify `tools/generate_assets.py` reads the updated dimensions without palette errors
- [x] 1.2 Update `tools/generate_assets.py` and tile/pattern equates in `src/config.inc`, `src/vc83/vcga.inc`, and `src/ac6502/ac6502.inc` to emit VC83 sprite tiles `146..177` into `tiles.bin` and AC6502 `16x16` explosion patterns into `ac6502_assets.inc`, verifying `python3 tools/generate_assets.py --outdir build/assets --assets-dir assets` generates all expected outputs

## 2. Audio HAL: UFO Warble Stop Fix, UFO Explosion SFX, & March Freeze

- [x] 2.1 Document `sfx_play_ufo_explosion` in `src/hal.inc`, add any needed UFO spiral timer state in `src/state.inc`, and update `src/vc83/sound.s` to zero Voice 6 `V_LEFT_LVL`/`V_RIGHT_LVL` before restoring Timbre 1 in `sfx_stop_ufo`, implement `sfx_play_ufo_explosion` (Voice 6 descending warble spiral + Voice 7 deeper explosion blast), and skip invader march triggers while `player_die_timer > 0`, verifying compilation in the test harness
- [x] 2.2 Implement `sfx_play_ufo_explosion` (Voice 2 descending warble spiral + Voice 3 sustained noise blast) and the `player_die_timer > 0` march pause in `src/ac6502/sound.s`, verifying `src/ac6502/` assembles cleanly
- [x] 2.3 Expose `sfx_play_ufo_explosion` in `tests/c_wrappers.s` and `tests/test.h`, and add unit tests in `tests/sound_test.c` covering clean Voice 6 mute on `sfx_stop_ufo`, UFO explosion Voice 6+7 state/spiral progression, and march pause during `player_die_timer > 0`, verifying `sound_test` passes in `sim65`

## 3. Core Particle-Burst Engine, Mystery Popup, & Tank Freeze

- [x] 3.1 Create `src/explosions.s` (with `BSS` state in `src/state.inc`) implementing `explosions_init`, `explosions_spawn_ufo`, `explosions_spawn_tank`, and `explosions_update` (`8.8` fixed-point velocity + gravity, ground clamping at `Y = 184` for tank shards, early termination for `X < 0` or `X > 304`, and staggered `16x16` frame progression), and include it in `src/vc83/invaders_vc83.s`, `src/ac6502/invaders_ac6502.s`, and `tests/invaders_tests.s`, verifying symbol exports link cleanly
- [x] 3.2 Update `src/ufo.s` and `src/collisions.s` so UFO hits trigger `explosions_spawn_ufo` and `sfx_play_ufo_explosion`, render `" 50"`, `"100"`, `"150"`, or `"300"` on Layer 0 Row 2 near the clamped hit column without 8-bit truncation, and erase the popup when `ufo_score_timer` expires or gameplay resets, verifying UFO score and popup state in unit tests
- [x] 3.3 Unify player tank destruction through `player_kill` in `src/player.s`, `src/collisions.s`, and `src/game.s` (including `@infiltration_game_over` with `player_lives = 0`) so tank destruction immediately updates HUD lives, clears active missiles, silences/despawns any active UFO and popup, spawns the 4-sprite tank burst, and freezes invader/missile/UFO updates in `game_main_loop` while `player_die_timer > 0`, verifying all unit tests in `tests/collisions_test.c` (plus new burst/freeze/popup assertions) pass via `make test`

## 4. Platform Graphics HAL for 4-Sprite (`16x16`) Explosions

- [x] 4.1 Implement `update_explosion_sprites` in `src/vc83/graphics.s` using melded VCGA Sprite Groups 3..6 (`VCGA_SPRITE_MELD = $7B`, hiding Groups 3..6 in `graphics_hide_gameplay`), and verify `make vc83` builds `build/vc83/INVADERS.PRG` and `build/vc83/invaders.img` cleanly
- [x] 4.2 Implement `update_explosion_sprites` in `src/ac6502/graphics.s` with `VDP_REG_SPRCOUNT = 64` (uploading the 8 new `16x16` patterns in `ac_init_sprite_patterns`, driving `Slots 61..63` + `Slot 1`/`Slot 0`, and preserving active explosion slots across `update_ufo_sprite`/`update_player_sprite`), and verify `make ac6502` builds `build/ac6502/Invaders.crt` within the 16,378-byte Cartridge ROM limit

## 5. End-to-End Integration Verification

- [x] 5.1 Run `make test`, `make sim-test`, and `make ac6502-test` (adding simulator assertions for UFO/Tank explosion sprite activation if needed) and verify all unit and end-to-end simulator suites pass with zero errors
