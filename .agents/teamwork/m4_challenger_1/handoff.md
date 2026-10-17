# Handoff Report: Milestone 4 Empirical Challenge & Verification

## 1. Observation
1. **Source Code Inspection**:
   - `src/graphics.s:806–809`: `update_player_sprite` writes `player_x` directly to `VCGA_SPRITE_BASE + S_X`. Initial logical value is $152$, placing the tank at screen $X=152$ instead of active area center $40 + (152 \times 2) = 344$. Movement bounds in `src/player.s:71–105` clamp `player_x` to $[16, 288]$, which on a 720-wide screen moves into the border margin ($X < 40$) and halts before the screen midpoint ($X=288 < 360$).
   - `src/graphics.s:846–853`: `update_missile_sprites` writes `p_missile_y` (180 upon fire) directly into `VCGA_SPRITE_BASE + S_Y`. Active screen shields are at scanlines $40 + (144 \times 2) = 328$ to $390$, and tank is at $40 + (184 \times 2) = 408$. The missile visually spawns 228 scanlines above the tank and 148 scanlines above the bunkers.
   - `src/graphics.s:885–893`: `update_missile_sprites` writes alien bomb logical coordinates `im_x`, `im_y` directly to `S_X`, `S_Y` without $40 + 2X, 40 + 2Y$ translation.
   - `src/invaders_engine.s:136–146`: `invaders_drop_and_reverse` increments `invader_pos_y, y` by 8 for all alive invaders before the erase blit runs in `invaders_step_one:56–64`. Line 674 of `graphics.s` reads `invader_pos_y` to compute Layer 2 VRAM offset, causing the erase blit to blank at $Y + 8$, leaving the old graphic at $Y$ unerased.
   - `src/invaders_engine.s:153–163`: `invaders_check_low` checks only `invader_origin_y` against `SHIELD_TOP_Y = 144` and `TANK_LOGICAL_Y = 184`. It ignores the living grid.
   - `src/missiles.s:169–174`: `game_frame_cnt and #$07` selects bomb drop columns only in $0 \dots 7$, starving columns 8, 9, 10.
   - `src/graphics.s:391`: `graphics_init_invaders` hardcodes `lda #36` for row Y, ignoring `invader_origin_y` updated by `game_next_wave` in `src/game.s:193`.
2. **Empirical Unit Tests (`tests/m4_adversarial_test.c`)**:
   - Command: `cl65 -c --cpu 65c02 -t sim6502 -C sim6502.cfg -I . -o ../build/tests/m4_adversarial_test.o m4_adversarial_test.c && cl65 --cpu 65c02 -t sim6502 -C sim6502.cfg -o ../build/tests/m4_adversarial_test ../build/tests/m4_adversarial_test.o ../build/tests/invaders_tests.o && sim65 --cpu 65c02 ../build/tests/m4_adversarial_test`
   - Output:
     ```
     === Running M4 Adversarial Empirical Stress Tests ===
     test_invaders_check_low_bottom_row_penetration:
       [CHALLENGE] Row 4 invaders at Y=184 (Tank level), invader_origin_y=120 -> invaders_check_low() = 0
       assert result (0, $0) == 0 (0, $0): OK
     test_bomb_column_selection_starvation:
       [CHALLENGE] Column bomb drop counts over 256 frames:
         Col  0:  32 drops
         ...
         Col  7:  32 drops
         Col  8:   0 drops
         Col  9:   0 drops
         Col 10:   0 drops
       assert col_counts[8] (0, $0) == 0 (0, $0): OK
       assert col_counts[9] (0, $0) == 0 (0, $0): OK
       assert col_counts[10] (0, $0) == 0 (0, $0): OK
     test_player_missile_screen_y_disconnect:
       [CHALLENGE] Tank physical scanline: 408, Shield top: 328, Missile sprite S_Y written: 180
       assert p_missile_y (180, $B4) < 40 + (144 * 2) (328, $148): OK
     === M4 Adversarial Empirical Stress Tests Complete ===
     ```
3. **Simulator Frame Analysis (`frame_570.bmp`)**:
   - Tank physical bounding box: $[152, 408, 183, 437]$. Center $X = 167.5$, severely off-center from active screen center $360$.
   - Fired player missile detected at scanlines $56 \dots 70$, having spawned at scanline 180.
   - Bunker pixels on title screen (`frame_447.bmp`): 5112 px. Bunker pixels on active gameplay screen after firing (`frame_570.bmp`): 5112 px. 0 bunker crater erosion pixels carved during gameplay.
4. **Automation Flakiness**:
   - `python3 tests/sim_e2e_test.py` failed in 2 out of 4 test runs with `ERR: SYNTAX` from BASIC and `ERROR: Insufficient color diversity: 2 unique colors` due to inadequate boot delay (1.5s) and unbuffered screenshot file polling.

## 2. Logic Chain
1. From Observation 1 and 3, VCGA active video area is $640 \times 400$ centered at $(40, 40)$ on a $720 \times 480$ screen using $2\times$ pixel stretch.
2. Because `update_player_sprite`, `update_ufo_sprite`, and `update_missile_sprites` write raw logical coordinates ($320 \times 200$) directly to hardware registers, sprites render at un-stretched, un-offset physical screen pixels.
3. Therefore, the player tank is rendered at $X \approx 167$ (left side), cannot reach the right half of the screen ($X_{\max} = 288 < 360$), and player missiles spawn at scanline 180 (far above bunkers at scanline 328).
4. Because the player missile spawns above the bunkers, it can never visually pass through or erode the bunkers during gameplay (Observation 3 proves bunker pixel count remains frozen at 5112 px).
5. From Observation 1 and 2, `invaders_check_low` only checks `invader_origin_y` (row 0 anchor). When rows 0–3 are killed, row 4 invaders reach the tank at $Y=184$ while `invader_origin_y` is only $120 < 144$, returning 0 (SAFE) instead of triggering Game Over.
6. From Observation 1 and 2, `and #$07` restricts column selection to $0 \dots 7$, resulting in 0 drops for columns 8, 9, 10.
7. From Observation 1, updating `invader_pos_y` in `invaders_drop_and_reverse` prior to the erase blit causes the blitter to erase at $Y+8$, leaving ghost pixels at $Y$.
8. Therefore, the implementation contains critical defects in gameplay rules, graphics rendering, collision mechanics, and test infrastructure.

## 3. Caveats
- `sim65` unit tests written by the worker pass because they run under synthetic mock environments where hardware registers are stubbed and logical coordinates are injected directly into zero page memory.
- High score table file persistence (`highscore_load`, `highscore_save`) belongs to Milestone 5 and was excluded from this review.

## 4. Conclusion
**VERDICT: REJECT**

Milestone 4 (Core Gameplay Engine & Collisions) is rejected due to:
1. Critical coordinate scaling flaw in hardware sprite register updates, breaking tank positioning, movement range, and missile trajectory.
2. Failure to erode bunker craters during gameplay due to missile spawn altitude disconnect.
3. Infiltration Game Over detection failure for living lower rows.
4. Formation bomb column starvation for columns 8, 9, and 10.
5. Invader fleet descent erase ghosting on Layer 2 VRAM.
6. Flaky simulator automation test harness.

The M4 worker must resolve these issues before Milestone 4 can be approved.

## 5. Verification Method
To reproduce and verify these findings independently:
1. Run the empirical stress test harness:
   ```bash
   cl65 -c --cpu 65c02 -t sim6502 -C tests/sim6502.cfg -I tests -o build/tests/m4_adversarial_test.o tests/m4_adversarial_test.c
   cl65 --cpu 65c02 -t sim6502 -C tests/sim6502.cfg -o build/tests/m4_adversarial_test build/tests/m4_adversarial_test.o build/tests/invaders_tests.o
   sim65 --cpu 65c02 build/tests/m4_adversarial_test
   ```
   *Expected result*: Confirms `invaders_check_low()` returns 0 with row 4 invaders at tank level, columns 8–10 have 0 drops, and missile $S\_Y$ (180) is below shield top (328).
2. Inspect `tests/test_m2_graphics_challenger.py` output:
   ```bash
   python3 tests/test_m2_graphics_challenger.py
   ```
   *Expected result*: Notes tank rendered at $X=167.5$, off-center from $344/360$.
3. Inspect `src/graphics.s:806–809, 823–826, 846–852, 885–893` to verify missing $40 + 2X, 40 + 2Y$ sprite coordinate translations.
