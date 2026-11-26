# Design

## Context

See `proposal.md` for motivation and scope.

Current architecture constraints:
- **Shared Core Engine (`src/*.s`)**: Runs identically on VC83 (65C02 RAM `$0800–$9FFF`, Zero Page `$80–$FF` available to app) and AC6502 (65C02 16 KB Cartridge ROM `$C000–$FFF9`, Zero Page `$80–$FF`, RAM `$0800–$3FFF`).
- **Zero Page Budget (`src/state.inc`)**: Currently used through `$F0` (`level_intro_timer`), leaving 15 free bytes (`$F1–$FF`).
- **VC83 I/O Bank (`src/vc83/io.s`)**: `hal_read_input` switches Window D (`$D000–$DFFF`) to `BANK_KEYBOARD = $E0` (physical `$E0000–$E0FFF`) to read the hardware keyboard matrix (`$D086–$D08F`), then restores `BANK_VCGA = $B0`. Joystick 1 (`$E0A00`) and Joystick 2 (`$E0B00`) reside in the exact same bank `$E0`, so their `GPIO_DATA_IN` registers (`+$11`) map directly to `$DA11` and `$DB11` with no additional bank switch.
- **AC6502 I/O (`src/ac6502/io.s`)**: `hal_read_input` currently reads Port A (`GPIO_ORA`, Joystick 2) into `ac_base_pa` (also used as the baseline for 8×8 keyboard matrix scanning) and immediately ANDs it with Port B (`GPIO_PORTB`, Joystick 1), combining both joysticks unconditionally.
- **Shield Buffer (`src/shields.s`)**: `SHIELD_BUF_BASE` is 2,560 bytes (32 rows × 80 bytes), but all 4 destructible bunkers occupy only 16 rows (rows 8..23) × 4 bunkers × 6 bytes = **384 bytes** (at byte columns `10..15`, `28..33`, `46..51`, `64..69`).

## Goals / Non-Goals

**Goals:**
- Support active-low Atari joystick input on VC83 (`$E0A00` / `$E0B00`, `GPIO_DATA_IN` offset `+$11`, bits 0..4 = Up/Down/Left/Right/Fire).
- Route `hal_read_input` to combine keyboard + only the active player's joystick on both VC83 and AC6502.
- Support alternating 2-player mode with full per-player state isolation (score, lives, bonus life, level/wave, invader formation, shields) while keeping existing single-player engine hot paths untouched.
- Fit comfortably within AC6502's 16 KB ROM and 14 KB RAM budgets and preserve all existing unit and E2E tests.

**Non-Goals:**
- Simultaneous 2-player co-op gameplay.
- Paddle (`j_*_pad_a` / `j_*_pad_b`) or analog joystick support.
- Changes to `vc83computer` RTL or simulator code (tracked separately as an external dependency; see Risks).

## Decisions

### 1. Active-Player Context + Single Inactive-Player Snapshot in BSS
**Choice:** Keep all existing Zero Page and BSS gameplay variables (`player_score`, `player_lives`, `current_wave`, `current_level`, `invader_alive_grid`, etc.) as the **active player's** live state, and store the **inactive player's** state in a single contiguous BSS snapshot buffer (~628 bytes), swapped in-place on turn transitions.

**Rationale:**
- Zero changes to collision detection, invader stepping, missile updates, or unit test symbols (`_player_score`, `_invader_alive_grid`, etc.).
- Compact memory footprint:
  - Scalar state: ~24 bytes (`current_wave`, `current_level[2]`, `player_lives`, `player_score[2]`, `bonus_life_awarded`, `invaders_alive_cnt`, `invader_cursor`, `invader_dir`, `invader_edge_hit`, `invader_origin_x[2]`, `invader_origin_y[2]`, `invader_anim_frame`, `invader_min_x[2]`, `invader_max_x[2]`, `invader_drop_request`, `invader_step_timer`, `sound_march_tempo`, `sound_march_idx`, plus a `p_started` flag indicating whether the player has already started their current level so the first turn shows `"PLAYER 2 - LEVEL 1"` and later mid-wave resumes show `"PLAYER 2"`).
  - Invader grid arrays: `4 × 55 = 220 bytes` (`invader_alive_grid`, `invader_pos_x`, `invader_pos_x_hi`, `invader_pos_y`).
  - Compact shield bunkers: `16 rows × 4 bunkers × 6 bytes = 384 bytes`, copied to/from `SHIELD_BUF_BASE` via `hal_select_shields` and synced to hardware via `hal_sync_shields`.
- Total snapshot size = **628 bytes**, compared to 2,800+ bytes if storing the raw 2,560-byte shield buffer.

**Alternative Considered:** Indexing every gameplay variable by `active_player` (`player_lives, x`). Rejected because 55-byte invader arrays and 16-bit ZP variables would require rewriting most of `src/*.s` and breaking existing C unit test bindings.

### 2. Dual-Score Mirror for HUD Rendering
**Choice:** Maintain `p1_score` (2 bytes) and `p2_score` (2 bytes) in BSS (or keep `player_score` synced to the active player's slot in `hud_update_score` and on turn swap) so `hud_redraw_gameplay` and `hud_update_score` can always draw both `SCORE<1>` (Col 4, Row 1) and `SCORE<2>` (Col 32, Row 1) without touching the inactive snapshot.
- In 1-player mode, `SCORE<2>` continues to render `"0000"` as before.
- In 2-player mode, `SCORE<1>` renders Player 1's 5-digit score and `SCORE<2>` renders Player 2's 5-digit score.

### 3. Active-Player Joystick Selection in `hal_read_input`
**Choice:** Expose `active_player` (`0` = Player 1, `1` = Player 2) in Zero Page (`state.inc`). Both `vc83/io.s` and `ac6502/io.s` read `active_player` inside `hal_read_input` to choose which joystick port to poll:
- When `game_state == 0` (Title) or `game_state == 3` (Game Over), `active_player` is `0`, so Joystick 1 is always polled.
- During `game_state == 1` (Gameplay), `active_player` is `0` or `1` for the current turn.
- During `game_state == 2` (Initials Entry), `active_player` is set to the qualifying player (`0` or `1`), so that player's joystick controls letter cycling and confirmation.

**VC83 `hal_read_input` implementation:**
- While `BANK_SELECT_D = BANK_KEYBOARD` (`$E0`), read `JOY1_GPIO_IN` (`$DA11`) if `active_player == 0`, else `JOY2_GPIO_IN` (`$DB11`).
- Invert (`eor #$FF`) since Atari joystick switches are active-low (`0 = pressed`).
- Map:
  - Bit 2 (`$04`, Left) → `INPUT_LEFT`
  - Bit 3 (`$08`, Right) → `INPUT_RIGHT`
  - Bit 4 (`$10`, Fire) → `INPUT_FIRE`
- OR with the keyboard matrix bitmask in `Y`, then restore `BANK_VCGA`.

**AC6502 `hal_read_input` implementation:**
- Preserve `lda GPIO_ORA; sta ac_base_pa` unconditionally (required for live 8×8 keyboard matrix column scanning).
- Select joystick byte: if `active_player == 0`, `lda GPIO_PORTB` (Joystick 1); else `lda ac_base_pa` (Joystick 2).
- Invert (`eor #$FF`) and decode bits using the existing AC6502 mapping.

### 4. Playfield Re-Blit on Turn Switch
**Choice:** Add a helper `invaders_redraw_all` in `src/invaders_engine.s` that calls `graphics_clear_layer2` and loops `0..54`, calling `blit_invader` (with `X = invader_anim_frame`, `Y = 0`) for every slot where `invader_alive_grid[i] != 0`.
- On turn switch, after swapping the inactive snapshot into active state:
  1. Swap compact 384-byte shield bunkers with `SHIELD_BUF_BASE` (under `hal_select_shields`) and call `hal_sync_shields`.
  2. Call `invaders_redraw_all` to render the incoming player's living invaders at their saved coordinates.
  3. Reset transient entities: `player_init`, `missiles_init`, `explosions_init`, `ufo_init`, `ufo_clear_popup`.
  4. Redraw HUD (`hud_redraw_gameplay`) and trigger the 90-frame banner (`level_intro_timer = LEVEL_INTRO_FRAMES`, `level_banner_show`).

### 5. Title Screen Selector & Banner Formatting
**Choice:**
- **Title Screen**: Place the `1 PLAYER` / `2 PLAYERS` selector on **Row 18** (between Top-10 High Scores ending on Row 16 and `"PRESS SPACE TO PLAY"` on Row 19), leaving Row 21 (`"ESC TO EXIT TO BASIC"`) untouched so existing screenshot row assertions remain valid. Highlight the selected option with brackets (e.g., `[1 PLAYER]   2 PLAYERS` / ` 1 PLAYER   [2 PLAYERS]`).
  - Poll `hal_get_key` for `'1'` / `'2'` and `hal_read_input` (debounced) for `INPUT_LEFT` / `INPUT_RIGHT` to toggle `num_players` (`1` or `2`).
- **Pre-Level / Turn Banner**: Widen `str_level_banner` in BSS from 14 to 24 bytes to hold:
  - 1-player mode: `"LEVEL {n}"` (unchanged)
  - 2-player new level (`turn_banner_mode == 0`): `"PLAYER {p} - LEVEL {n}"` (up to 22 chars, centered on 40-col Row 12)
  - 2-player mid-wave turn resume (`turn_banner_mode == 1`): `"PLAYER {p}"` (8 chars, centered on Row 12)

### 6. Two-Player End-of-Game High-Score Sequencing
**Choice:** When both players have 0 lives remaining at the end of a 2-player game:
- Ensure both `p1_score` and `p2_score` hold each player's final score.
- Start a sequential check from `hiscore_player_idx = 0` (Player 1) through `num_players - 1`:
  - Copy that player's score into `player_score`, set `active_player = hiscore_player_idx`, and call `highscore_check`.
  - If qualified, transition to State 2 (`initials_screen_init`), displaying `"PLAYER 1"` or `"PLAYER 2"` above `"GREAT SCORE: XXXXX"` in 2-player mode.
  - When `@commit_entry` finishes inserting and saving that player's initials, increment `hiscore_player_idx`. If `< num_players`, check the next player; otherwise return to Title Screen (`game_state = 0`).
  - If no player qualified at all, transition to State 3 (`game_over_init`).

## Risks / Trade-offs

- **[VC83 Simulator Idle GPIO State]** `vc83computer/simulator/src/main.cpp` currently instantiates `joy1` and `joy2` as `IoPortDevice(0x08)` with default `gpio_in = 0x0000`. Because Atari joysticks are active-low (`0 = pressed`), reading `$DA11` in an unpatched `vc83_sim` will observe all 5 joystick bits asserted, immediately firing on the Title Screen and breaking `make sim-test`. → **Mitigation:** Do not add a broken-hardware workaround in `src/vc83/io.s` (per project fail-fast rules). Update `vc83_sim` (`joy1->set_gpio_in(0xFFFF)` / `joy2->set_gpio_in(0xFFFF)`) before running `make sim-test`, and verify joystick polling via unit tests and simulator tests once `vc83_sim` idles joystick lines high.
- **[AC6502 Cartridge ROM Budget]** AC6502 is constrained to 16,378 bytes of ROM (`CODE` + `RODATA`). Adding 2-player state swapping, banner formatting, and title selector adds ~600–900 bytes. → **Mitigation:** Keep swap loops compact using indexed loops and shared helpers; verify `AC6502 Cartridge ROM Used` in `make ac6502` output stays safely under 16,378 bytes.
- **[Existing Unit Tests Expecting Single-Player Defaults]** Existing C unit tests (`scoring_test.c`, `collisions_test.c`, `highscore_test.c`, `m7_adversarial_test.c`) call `game_start_new` / `game_step_playing` directly without touching `num_players`. → **Mitigation:** Default `num_players` to `1` and `active_player` to `0` in `game_boot` and when `num_players == 0` in `game_start_new` (or initialize `num_players = 1` before `game_start_new` and guard `num_players` in `game_start_playing`), so all existing 1-player tests behave identically without modification.
