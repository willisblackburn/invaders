# Tasks

## 1. State, Configuration, and Credit Counter Removal

- [x] 1.1 Add `LEVEL_INTRO_FRAMES = 90`, `MAX_WAVE_DROPS = 5`, and post-clamp firing rate constants in `src/config.inc`, allocate 16-bit `current_level` and 8-bit `level_intro_timer` in `src/state.inc`, and expose them in `tests/test.h` and `tests/c_wrappers.s`; verify `make all` builds both VC83 and AC6502 targets cleanly.
- [x] 1.2 Remove `str_credit` (`"CREDIT 00"`) and its three `graphics_draw_text` call sites from `src/title.s` (`title_screen_init`, `hud_redraw_gameplay`) and `src/vc83/graphics.s` (`graphics_init`), and update `tests/test_m2_graphics_challenger.py` to expect no credit label; verify `grep -rn "CREDIT" src/` returns no matches and `make all` succeeds.

## 2. Monotonic Level Numbering and Clamped Wave Descent

- [x] 2.1 Update `game_start_new` and `game_next_wave` in `src/game.s` to initialize `current_level = 1` and `current_wave = 0`, increment `current_level` (saturating at `$FFFF`) and `current_wave` (saturating at `$FF`) without wrapping, reset the player tank to centered starting X via `player_init`, and clamp `invader_origin_y` at `36 + min(current_wave, 5) * 8` (`76` on Level 6+); verify `make all` succeeds.
- [x] 2.2 Update outdated 5-wave wrap assertions in `tests/scoring_test.c`, `tests/m4_stress_test.c`, and `tests/m7_adversarial_test.c`, and add `sim65` unit tests verifying monotonic `current_level` increments, `invader_origin_y` descent (`36, 44, 52, 60, 68, 76`) across Levels 1–6, clamping at `76` on Levels 7+, and `invaders_check_low() == 0` at Level 6+ spawn; verify `make test` passes.

## 3. Pre-Level `"LEVEL {n}"` Banner and 90-Frame Intro Countdown

- [x] 3.1 Implement `level_banner_show` and `level_banner_clear` in `src/title.s` (formatting `"LEVEL {n}"` from `current_level` horizontally centered on Row 12) along with AC6502 Layer 1 foreground priority handling (`VRAM_L1_ATTR` bit 6 = `$40` on Row 12 cells when displayed, reset to `$00` when cleared or entering Title in `src/ac6502/graphics.s`) and test stubs in `tests/invaders_tests.s` if needed; verify `make all` succeeds.
- [x] 3.2 Arm `level_intro_timer = 90` and show the level banner in `game_start_playing` and `game_next_wave`, freeze gameplay during the 90-frame countdown and clear the banner upon expiry (or on `KEY_ESC` exit to Title) in `src/game.s`, and suppress invader march triggers while `level_intro_timer != 0` in `src/vc83/sound.s` and `src/ac6502/sound.s`; verify `make all` succeeds.
- [x] 3.3 Add `sim65` unit tests covering the 90-frame pre-level countdown on Level 1 (`game_start_playing`) and wave transitions (`game_next_wave`), verifying centered player tank reset, frozen tank/invader/missile/UFO state across frames 1–90, active gameplay resumption on frame 91, and clean `KEY_ESC` abort during the countdown; verify `make test` passes.

## 4. Post-Clamp Invader Firing Rate Progression

- [x] 4.1 Update `missiles_init` and `missiles_update` in `src/missiles.s` to compute `fire_tier = clamp(current_wave - 5, 0, 14)` and apply saturating reload reductions (`fire_tier * 8` off initial `40`, post-shot `max(30, alive * 2)`, and slot-full `30` delays; `fire_tier * 2` off empty-column `15` retry delay) down to `0` while keeping the 3-slot hardware missile cap; verify `make all` succeeds.
- [x] 4.2 Add `sim65` unit tests verifying unchanged baseline reload intervals on Levels 1–6 (`current_wave = 0..5`), monotonically decreasing reload intervals across Levels 7–20 (`current_wave = 6..19`), and continuous 3-missile saturation on high levels without exceeding 3 concurrent invader missiles; verify `make test` passes.

## 5. Cross-Platform End-to-End Integration

- [x] 5.1 Update `tests/sim_e2e_test.py` and `tests/ac6502_e2e_test.py` to assert `"CREDIT 00"` is absent on Title and Gameplay screens, `"LEVEL 1"` renders centered on Row 12 (with `VRAM_L1_ATTR` priority `$40` on AC6502) while gameplay stays frozen during the 1500 ms (90-frame) intro, and `"LEVEL 1"` clears and active tank/missile/invader play proceeds once the 90 frames expire; verify `make test`, `make sim-test`, and `make ac6502-test` all pass.

## Workflow follow-up

- Archive the change with `openspec-archive-change` once implementation and verification are complete.
