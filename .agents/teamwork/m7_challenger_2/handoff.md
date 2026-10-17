# Handoff Report: m7_challenger_2

**Subsystem**: UI, State Machine, and Persistence (Milestone 7 Tier 5 Adversarial Coverage Hardening)  
**Status**: Task Complete  
**Assessment**: **GAPS IDENTIFIED**

---

## 1. Observation

Direct code observations and empirical test results:

1. **`src/title.s` lines 376–395 vs `src/game.s` lines 55–68**:
   In `src/game.s`:
   ```6502
   lda $D086
   and #$02
   beq @no_esc_game
   stz game_state
   jsr title_screen_init
   ```
   In `src/title.s`:
   ```6502
   @check_esc:
   lda $D086
   and #$02
   beq @no_key
   ; ESC pressed on Title: reload BASIC
   jmp API_EXEC
   ```
   Observation: Matrix register `$D086` bit 1 is polled via level-triggering in both states. A human keypress (100–200 ms) spans multiple frames. On frame $N$, gameplay detects ESC and sets `game_state = 0`. On frame $N+1$, `title_screen_update` polls `$D086` bit 1 with `key_debounce == 0`, immediately invoking `API_EXEC` and exiting to BASIC.

2. **`src/ufo.s` lines 7–21, 50–53**:
   `ufo_init` zeroes `ufo_active`, sets `ufo_timer = 600`, but omits `ufo_dir`. On spawn (line 50):
   ```6502
   lda ufo_dir
   eor #1
   sta ufo_dir
   bne @spawn_right_side
   ```
   Observation: If `ufo_dir` begins with non-zero upper bits (e.g. `$FE` or `$FF` from uninitialized RAM), `eor #1` flips only bit 0 ($FE \leftrightarrow $FF). Both values are non-zero, so `bne @spawn_right_side` is permanently taken. `@spawn_left_side` is unreachable.

3. **`src/graphics.s` line 19 & `src/title.s` lines 931–938**:
   In `src/graphics.s`:
   ```6502
   str_lives: .byte "3 ", TILE_MINI_TANK, " ", TILE_MINI_TANK, 0
   ```
   In `src/title.s`:
   ```6502
   lda #<str_lives
   sta ptr1
   lda #>str_lives
   sta ptr1+1
   lda #1
   ldx #24
   jsr draw_string_l0
   ```
   Observation: `str_lives` is a static constant string hardcoded with `'3'`. When `player_lives` changes (decrements on player destruction or increments on 1,500-point bonus life), Row 24 HUD is redrawn from `str_lives`, always displaying "3".

4. **`src/ufo.s` lines 19, 112 vs `src/game.s` lines 62–67, 118–138**:
   When UFO is flying, `sfx_start_ufo` triggers continuous LFO1 modulation on Voice 6 (`velocity = 110`). If the game transitions to Title (via ESC) or Game Over (via tank death), `sfx_stop_ufo` is not called, leaving Voice 6 sound active.

5. **`src/player.s` lines 67–84**:
   `player_move_left` subtracts `TANK_SPEED` (2). If `player_x == 0` and `player_x+1 == 0`, `player_x` underflows to `$FFFE`. Line 76: `lda player_x+1; bne @left_done` branches without clamping to `TANK_MIN_X`.

6. **`src/ufo.s` lines 103–109**:
   Flying left checks: `lda ufo_x; ora ufo_x+1; bne @flight_ok; jmp @despawn`. It despawns when `ufo_x == 0` (screen $X = 40$), causing the 16px wide saucer to disappear abruptly inside the active playfield margin.

7. **`tests/m7_challenger_2_test.c` Execution**:
   Command `make test` executed all test suites, including `m7_challenger_2_test` with 13 comprehensive assertions. All 13 tests passed, verifying the findings above.
   Command `python3 tests/sim_e2e_test.py` executed full simulator visual automation, passing Title Screen and Gameplay BMP verification.

---

## 2. Logic Chain

1. From **Observation 1**, hardware keyboard registers at `$D086` reflect instantaneous key state rather than press events. Because `title_screen_init` does not debounce ESC, a continuous keypress initiated in gameplay persists into the first frame of Title mode, triggering an unwanted `API_EXEC` exit to BASIC.
2. From **Observation 2**, `eor #1` changes only bit 0. Any initial state where `ufo_dir & $FE != 0` leaves the value non-zero under all subsequent iterations. Therefore, the UFO is trapped into spawning only at the right edge.
3. From **Observation 3**, the HUD rendering code directly passes static ROM pointer `str_lives` to `draw_string_l0` without formatting `player_lives`. Therefore, visual lives feedback is decoupled from true game state.
4. From **Observation 4**, `sfx_stop_ufo` is only called on saucer despawn (`ufo.s:112`) or missile hit (`collisions.s:158`). State machine transitions bypass these calls, leaking audio and sprites into attract screens.
5. From **Observation 5**, the clamping branch in `player_move_left` assumes `player_x+1 != 0` implies $X > 255$, neglecting negative numbers represented in two's complement ($FF).
6. Combining Steps 1–5 yields the conclusion that while core persistence and high-score table operations are robust, critical state machine and UI edge cases require remediation.

---

## 3. Caveats

- OS file I/O operations in `src/highscore.s` (`API_OPEN`, `API_READ`, `API_WRITE`) are stubbed out under `__TEST__` in `sim65` unit testing, but were verified end-to-end via `sim_e2e_test.py` running in `vc83_sim` against `build/sd.img`.
- Hardware raster effects (such as starfield twinkle on Layer 3) were validated via visual automation pixel color diversity checks rather than instruction-level unit tests.

---

## 4. Conclusion

**Assessment**: **GAPS IDENTIFIED**

The following concrete gaps must be remediated by a remediation worker agent:
1. Fix ESC polling in `src/title.s` with edge-triggering or enter debounce (`key_debounce = 30`).
2. Add `stz ufo_dir` in `src/ufo.s:ufo_init`.
3. Format dynamic remaining lives in `src/title.s:hud_redraw_gameplay` instead of drawing static `str_lives`.
4. Call `sfx_stop_ufo` and disable UFO sprites on transition out of `STATE_PLAY` (`src/game.s`).
5. Fix negative underflow bounds clamping in `src/player.s:player_move_left`.
6. Fix premature left-despawn cutoff in `src/ufo.s:fly_left` (allow $X \le -16$ before despawn).
7. Deduplicate `player_kill` in `src/player.s` and add `dec player_lives`.

---

## 5. Verification Method

To independently verify the implementation and findings:

1. **Build Verification**:
   ```bash
   make clean && make
   ```
   Must compile `build/INVADERS.PRG` and build `build/sd.img` with 0 errors.

2. **Unit & Adversarial Verification**:
   ```bash
   make test
   ```
   Compiles and runs all 10 test suites under `sim65`. Assert `m7_challenger_2_test` and `m7_adversarial_test` output `PASSED`.

3. **End-to-End Visual Automation**:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   Boots the game in `vc83_sim`, tests Title Screen, space bar start, tank movement, missile firing, and screenshot BMP verification. Must exit with code 0.

4. **Code Inspection**:
   - `src/title.s`: inspect lines 376–395 (`@check_esc`) and lines 931–938 (`hud_redraw_gameplay`).
   - `src/ufo.s`: inspect lines 7–21 (`ufo_init`) and lines 49–54 (spawn direction toggle).
   - `src/player.s`: inspect lines 67–84 (`player_move_left`).
   - `tests/m7_challenger_2_test.c`: inspect empirical test harness.
