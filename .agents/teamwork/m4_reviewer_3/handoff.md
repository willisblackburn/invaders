# Milestone 4 Iteration 2 Review Handoff Report

**Agent**: `m4_reviewer_3`  
**Review Target**: Milestone 4 Iteration 2 (Core Gameplay Engine & Collisions Remediation)  
**Verdict**: **REQUEST_CHANGES**

---

## 1. Observation

1. **Source Code Observations**:
   - In `src/missiles.s` lines 177–213:
     ```assembly
             ; Scan from bottom row (4) up to row (0) for alive invader in this column
             ldy     #4
     @row_scan:
             phy
             lda     row_mul11_table, y
             clc
             adc     tmp1                    ; Invader index = row * 11 + col
             tay
             lda     invader_alive_grid, y
             beq     @row_miss

             ; Found alive invader at index Y!
             ply
     ```
     At line 179, `phy` pushes the row counter ($Y \in [0, 4]$) onto the stack. At lines 180–183, `tay` places the computed invader index ($row \times 11 + col \in [0, 54]$) into register $Y$. When an alive invader is confirmed at line 185, line 188 executes `ply`, pulling the stacked row counter ($0 \dots 4$) directly into register $Y$, clobbering the invader index.
   - Lines 202 and 209 in `src/missiles.s`:
     ```assembly
             lda     invader_pos_x, y        ; Indexes invader_pos_x[0..4]
             adc     #5
             sta     im_x, x
             ...
             lda     invader_pos_y, y        ; Indexes invader_pos_y[0..4]
             adc     #8
             sta     im_y, x
     ```
     Because register $Y$ is overwritten with the row counter ($0 \dots 4$), `invader_pos_x, y` and `invader_pos_y, y` read coordinates from Row 0 (Columns 0..4) instead of the actual living invader.
   - In `src/graphics.s` lines 796–930: `update_player_sprite`, `update_ufo_sprite`, and `update_missile_sprites` calculate physical screen coordinates $40 + 2X$ and $40 + 2Y$ with 16-bit word writes to `S_X` and `S_Y`.
   - In `src/graphics.s` lines 390–393: `graphics_init_invaders` calls `graphics_clear_layer2` and loads `invader_origin_y` dynamically into `tmp2`.
   - In `src/invaders_engine.s` lines 148–165: `invaders_drop_and_reverse` calls `graphics_clear_layer2` and re-blits all living invaders.
   - In `src/invaders_engine.s` lines 172–230: `invaders_check_low` scans `invader_alive_grid` from index 54 down to 0, computes row quotient $row = index / 11$, and evaluates living row altitude $Y = invader\_origin\_y + 16 \times row$.
   - In `src/shields.s` lines 386–456: `shield_erode_low_invaders` checks living invaders in $Y \in [137, 175]$ and zeroes overlapping bunker pixels in Window A ($A000).
   - In `src/collisions.s` lines 145–148: `collision_player_missile_vs_ufo` resets `ufo_timer` to 900 frames.
   - In `src/game.s` lines 160–183: `game_start_new` resets `invader_origin_y = 36`, calls `shields_init`, and calls `graphics_init_invaders`.
2. **Build and Verification Results**:
   - `make clean && make`: Exit code 0 (`build/INVADERS.PRG`, 18,151 bytes; `build/sd.img`, 64MB FAT32).
   - `make test`: Exit code 0 across 7 test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`, `m4_stress_test`).
   - `python3 tests/sim_e2e_test.py`: Exit code 0 (Title and Gameplay BMPs verified).
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0 (tank bounding box $[344, 408, 375, 437]$, center $X = 359.5$, scanline 408).

---

## 2. Logic Chain

1. From Observation 1, the remediation implemented genuine 65C02 assembly logic for 6 of the 7 remediation items:
   - Physical screen transformation ($S\_X = 40 + 2X, S\_Y = 40 + 2Y$) correctly places the player tank at physical scanline 408 and spawns player missiles at scanline 400 safely below the bunker baseline (scanlines 328..390).
   - Dynamic `invader_origin_y` allows waves 0..4 to lower formation altitude by 8 pixels per wave.
   - Layer 2 VRAM clear on drop purges stale bitmaps, eliminating drop ghosting.
   - `invaders_check_low` accurately tracks lowest living row altitude across sparse formations.
   - `shield_erode_low_invaders` erodes the $12 \times 8$ footprint of low invaders in Window A.
   - UFO timer reload to 900 prevents 16-bit underflow lockout to 65,535 frames.
   - `game_start_new` cleanly restores all subsystems upon replay.
2. However, in `src/missiles.s:188`, using `ply` to balance the stack after confirming an alive invader pulls the stacked row counter ($0 \dots 4$) into register $Y$, clobbering the invader index ($0 \dots 54$).
3. Because $Y$ is overwritten with the row index ($0 \dots 4$), lines 202 and 209 read `invader_pos_x, y` and `invader_pos_y, y` from Row 0 (Columns 0..4).
4. As confirmed in `tests/m4_stress_test.c:224-235`, when Invader 49 (Row 4, Column 5) fires, the bomb spawns at $Y = 48$ (Row 0) instead of $Y = 112$ (Row 4). When Invader 54 (Row 4, Column 10) fires, the bomb spawns at $X = 117$ (Column 4) instead of $X = 213$ (Column 10).
5. This severely corrupts Requirement R3 ("Up to 3 concurrent animated invader missiles dropped from lowest invaders").
6. The mitigation is a single-instruction change: replacing `ply` at line 188 with `pla`, which discards the stacked row counter without modifying register $Y$.

---

## 3. Caveats

- High-score table disk file persistence (`D:INVSCORE.DAT`) belongs to Milestone 5 and was kept intact for M5 implementation.
- All 7 test suites under `make test` pass exit code 0 because `m4_stress_test.c` asserts the current behavior to document the bug; fixing `src/missiles.s:188` will allow assertions to verify true lowest-invader spawn coordinates.

---

## 4. Conclusion

**Verdict**: **REQUEST_CHANGES**

Six of the seven remediation items are completely and genuinely resolved. However, Milestone 4 cannot be approved until the alien bomb spawn coordinate clobber in `src/missiles.s:188` is fixed:
Replace `ply` with `pla` at line 188 of `src/missiles.s`.

---

## 5. Verification Method

Execute from project root (`/Users/wboyce/git/invaders`):
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
Expected output:
- `make clean && make`: Exit code 0, generates `build/INVADERS.PRG` and `build/sd.img`.
- `make test`: Exit code 0 across all unit test suites.
- `python3 tests/sim_e2e_test.py`: Exit code 0 (`=== End-to-End Simulator Automation Test PASSED ===`).
- `python3 tests/test_m2_graphics_challenger.py`: Exit code 0 (`VERDICT: ALL CRITICAL GRAPHICS SPECIFICATIONS VERIFIED!`).
- In `src/missiles.s:188`, verify `pla` is used instead of `ply`.
