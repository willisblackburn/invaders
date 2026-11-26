# Tasks

## 1. Platform Joystick Input & Active-Player Routing

- [x] 1.1 Add VC83 joystick GPIO register equates (`JOY1_GPIO_IN = $DA11`, `JOY2_GPIO_IN = $DB11`, and Atari active-low bit masks `JOY_BIT_UP`..`JOY_BIT_FIRE`) to `src/vc83/os.inc`, add `num_players`, `active_player`, `hiscore_player_idx`, and `turn_banner_mode` to `src/state.inc`, and verify `make vc83` and `make ac6502` assemble cleanly.
- [x] 1.2 Update `hal_read_input` in `src/vc83/io.s` to read `JOY1_GPIO_IN` when `active_player == 0` and `JOY2_GPIO_IN` when `active_player == 1` (active-low bits 2/3/4 -> `INPUT_LEFT`/`INPUT_RIGHT`/`INPUT_FIRE`) OR'd with the keyboard matrix, and verify `make vc83` builds cleanly.
- [x] 1.3 Update `hal_read_input` in `src/ac6502/io.s` to select only Port B (Joystick 1) when `active_player == 0` or `ac_base_pa` (Port A, Joystick 2) when `active_player == 1` while preserving `ac_base_pa` for keyboard matrix scanning, and verify `make ac6502` builds cleanly.

## 2. Two-Player State Isolation & Turn Switching

- [x] 2.1 Add the inactive-player BSS snapshot buffer (scalars, 4×55 invader arrays, 384-byte compact bunker buffer), `p1_score`/`p2_score` mirror, and `shields_save_bunkers` / `shields_restore_bunkers` / `shields_swap_bunkers` helpers in `src/shields.s` and `invaders_redraw_all` in `src/invaders_engine.s`, and verify `make all` builds cleanly.
- [x] 2.2 Implement 2-player initialization (`game_start_new` initializing both active P1 and inactive P2 snapshots), turn-switching logic in `game_step_playing` after the 70-tick tank explosion completes (switching to the other player if they have lives, or respawning solo if the opponent has 0 lives), and dual-score syncing in `src/game.s` and `src/collisions.s`. Add C unit tests (exposing `num_players`, `active_player`, `p1_score`, `p2_score` in `tests/c_wrappers.s` and `tests/test.h`) verifying per-player state isolation (score, lives, wave, invader grid, shields) and turn switching, and verify `make test` passes.

## 3. Title Screen Selector, Dual-Player HUD, Turn Banners & High Scores

- [x] 3.1 Update `src/title.s` to render the `1 PLAYER` / `2 PLAYERS` selector on Row 18, toggle `num_players` via Left/Right (keyboard or Joystick 1) or `1`/`2` keys, update `hud_redraw_gameplay` and `hud_update_score` to display both `SCORE<1>` and `SCORE<2>` in 2-player mode, widen `str_level_banner` and format `"PLAYER {p} - LEVEL {n}"` / `"PLAYER {p}"` in 2-player mode (keeping `"LEVEL {n}"` in 1-player mode), and verify `make all` and `make test` pass.
- [x] 3.2 Update end-of-game high-score qualification and `initials_screen_init` / `initials_screen_update` in `src/game.s` and `src/title.s` to sequentially check Player 1 and Player 2 when both players reach 0 lives, set `active_player` to the qualifying player (enabling their joystick + keyboard), display `"PLAYER 1"` / `"PLAYER 2"` on the initials screen in 2-player mode, and transition to Game Over if neither qualifies. Add unit tests covering 2-player dual qualification, single-player qualification, and neither-qualifies flows, and verify `make test` passes.

## 4. Cross-Platform Build & End-to-End Verification

- [x] 4.1 Build both platforms (`make clean && make all`) and confirm AC6502 Cartridge ROM usage stays under 16,378 bytes and all unit tests pass (`make test`).
- [x] 4.2 Run `make ac6502-test` and `make sim-test` (confirming `vc83_sim` idles active-low joystick GPIO inputs high at `0xFFFF` as noted in `design.md`) to verify Title Screen, Gameplay, and input flows end-to-end on both platforms.
