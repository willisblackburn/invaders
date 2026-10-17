# Handoff Report: Milestone 5 Iteration 2 Review

**Agent**: `m5_reviewer_3`  
**Roles**: Reviewer, Adversarial Critic  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_3`  
**Milestone**: Milestone 5 Iteration 2 (Reverse Ripple Drop & Test Hardening)  
**Verdict**: **APPROVE**  

---

## 1. Observation

1. **`src/invaders_engine.s`**:
   - Lines 11–12:
     ```assembly
     lda     #(INVADERS_TOTAL - 1)   ; Start at bottom row (54 down to 0)
     sta     invader_cursor
     ```
   - Lines 36–54:
     ```assembly
     ; Scan from invader_cursor down to 0 for next alive invader
     ldx     invader_cursor

     @scan_loop:
             cpx     #INVADERS_TOTAL
             bcc     @check_alive

             ; Wrapped below 0 (index < 0 / wrapped to $FF)
             lda     #(INVADERS_TOTAL - 1)
             sta     invader_cursor
             tax
             jsr     invaders_handle_wrap

     @check_alive:
             lda     invader_alive_grid, x
             bne     @found_alive
             dex
             jmp     @scan_loop
     ```
   - Lines 113–122:
     ```assembly
             ; 5. Decrement cursor to next invader
             dex
             stx     invader_cursor
             cpx     #INVADERS_TOTAL
             bcc     @step_done

             ; Wrapped below 0 ($FF) at end of reverse fleet pass
             lda     #(INVADERS_TOTAL - 1)
             sta     invader_cursor
             jsr     invaders_handle_wrap
     ```
   - Lines 160–224 (`invaders_check_low`):
     ```assembly
     invaders_check_low:
             ; Find lowest living invader scanning from bottom (54 down to 0)
             ldx     #(INVADERS_TOTAL - 1)
     @find_lowest:
             lda     invader_alive_grid, x
             bne     @found_lowest
             dex
             bpl     @find_lowest

             ; No living invaders
             lda     #0
             rts

     @found_lowest:
             ; X contains index of lowest living invader (0..54)
             lda     invader_pos_y, x
             bne     @use_pos_y
     ...
     @use_pos_y:
             ; Compare against TANK_LOGICAL_Y (184) and SHIELD_TOP_Y (144)
             cmp     #TANK_LOGICAL_Y
             bcs     @tank
             cmp     #SHIELD_TOP_Y
             bcs     @shield
             lda     #0
             rts
     ```

2. **`src/title.s`**:
   - Lines 820–866 (`clear_l0_rows`):
     ```assembly
     clear_l0_rows:
             sta     scratch_byte            ; Save start_row
             ...
             txa                             ; A = end_row
             sec
             sbc     scratch_byte            ; A = end_row - start_row
             inc                             ; A = end_row - start_row + 1
             ...
             ldx     #TILE_SPACE             ; X = $20 (Preserved across loop iterations!)
     @clear_loop:
             stx     DST_DATA_INC            ; Write TILE_SPACE to VRAM via Bus Accelerator
             lda     tmp1
             bne     :+
             dec     tmp1+1
     :       dec     tmp1
             lda     tmp1
             ora     tmp1+1
             bne     @clear_loop
             rts
     ```

3. **`tests/invaders_engine_test.c`**:
   - Lines 9–23:
     ```c
     static void setup_test_formation(void) {
         int i;
         reset_mock_environment();
         invaders_init();
         invader_origin_x = 40;
         invader_origin_y = 30;
         invader_dir = 0;
         invader_edge_hit = 0;
         invader_cursor = INVADERS_TOTAL - 1; /* 54: reverse order */
         invader_anim_frame = 0;
         for (i = 0; i < 55; ++i) {
             invader_pos_x[i] = 0;
             invader_pos_y[i] = 0;
         }
     }
     ```
   - Lines 69–82, 101–128, 129–176:
     Verified tests asserting reverse cursor decrement (`invader_cursor == 53`), edge reversal and wrap at 0, and individual one-by-one drop sequencing across invaders 54 down to 0.

4. **`tests/sim_e2e_test.py`**:
   - Lines 117–142 (`verify_bmp` title & gameplay mode assertions):
     Strict bounding box thresholds on Row 2 non-black count (< 200 px), Title header (>= 300 px), High score table (>= 3000 px), Shields band (>= 3000 px), and Gameplay Row 21 clear (< 300 px).
   - Lines 267–311:
     Replaced instantaneous keypress pulses with held `keydown` and `keyup` commands (0.1–0.2s duration) for SPACE, LEFT, RIGHT, and ESC.

5. **Empirical Command Runs**:
   - `make clean && make`: Exited with code 0. Produced `build/INVADERS.PRG` (20,423 bytes) and `build/sd.img` (64MB FAT32).
   - `make test`: Exited with code 0. All 8 unit test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`) passed.
   - `python3 tests/sim_e2e_test.py`: Exited with code 0. Title screen snapshot (`build/screenshots/frame_441.bmp`, 27 colors, 53,708 active px) and gameplay screen snapshot (`build/screenshots/frame_578.bmp`, 26 colors, 24,376 active px) verified.
   - `python3 tests/test_m2_graphics_challenger.py`: Exited with code 0. Verified all geometry, starfield twinkling, HUD glyphs, 4 green bunkers, 55 invaders, and player tank composite sprite.

---

## 2. Logic Chain

1. *From Observation 1 (`src/invaders_engine.s`)*: In a 5-row by 11-column formation where Row 0 is indices 0..10 (top) and Row 4 is indices 44..54 (bottom), setting `invader_cursor` to 54 and decrementing downward ensures that Row 4 invaders move and drop before upper rows. When dropping 8 pixels down, Row 4 moves into empty space below the formation, while upper rows drop into spaces previously vacated by the rows below them. This eliminates sprite/bitmap collision and overwriting during descent.
2. *From Observation 1 (`src/invaders_engine.s`)*: In 65C02 assembly, decrementing `X = 0` via `dex` produces `$FF` (255 unsigned). Unsigned comparison `cpx #55` leaves Carry set ($FF >= 55), cleanly bypassing `bcc` and executing the wrap handler. The wrap handler flips direction, flags `invader_drop_request = 1`, and toggles `invader_anim_frame` once per full fleet pass.
3. *From Observation 1 (`invaders_check_low`)*: Scanning from 54 down to 0 guarantees finding the lowest living invader on the screen. Evaluating its actual `invader_pos_y, x` coordinate directly determines whether it has reached `SHIELD_TOP_Y` (144) to erode bunkers or `TANK_LOGICAL_Y` (184) to trigger an immediate Game Over, without premature trigger from unadjusted fleet origin coordinates.
4. *From Observation 2 (`src/title.s`)*: Storing `start_row` in zero-page `scratch_byte` ($8B) prevents clobbering during subtraction, accurately computing `(end_row - start_row + 1) * 40`. Writing `#TILE_SPACE` ($20) using `ldx` and `stx DST_DATA_INC` isolates the data byte from the loop counter in `A`, preventing garbage bytes from writing to VRAM.
5. *From Observation 3 & 4 (`tests/invaders_engine_test.c` & `sim_e2e_test.py`)*: Zeroing coordinate arrays prevents test cross-talk, while held keyboard matrix pulses ensure the 60 Hz polled engine captures player inputs reliably. Visual inspection of `build/screenshots/frame_441.bmp` and `frame_578.bmp` confirms clean text wiping between Title and Gameplay modes.
6. *From Observations 1–5*: All acceptance criteria and user playtesting bug fixes are satisfied with zero integrity violations.

---

## 3. Caveats

No caveats. All components have been independently verified through source code inspection, unit test execution, and end-to-end hardware simulation.

---

## 4. Conclusion

Milestone 5 Iteration 2 is fully functional, robustly tested, and production-ready.
- Reverse-order ripple drop (54 down to 0) operates cleanly without invader overwriting.
- Altitude checking accurately tracks lowest living invader Y positions.
- Layer 0 row clearing is artifact-free.
- Unit and end-to-end simulation suites pass 100%.

**Verdict**: **APPROVE**

---

## 5. Verification Method

To independently verify this evaluation, run the following commands from the repository root:

```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```

Expected results:
- All commands exit with status 0.
- `sim65` reports 8/8 test suites passing.
- `sim_e2e_test.py` logs `=== End-to-End Simulator Automation Test PASSED ===`.
- Inspection of `build/screenshots/frame_*.bmp` confirms clean display surfaces and active gameplay.
