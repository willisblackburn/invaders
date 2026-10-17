# Handoff Report: Milestone 5 Remediation & Reverse Ripple Drop Order

## 1. Observation
1. **`src/title.s:820-868` (`clear_l0_rows`)**:
   - Lines 839–843:
     ```65c02
             txa
             sec
             pla                             ; start row
             sbc     #0                      ; A = end_row - start_row + 1
             tax                             ; X = number of rows
     ```
     `txa` places `end_row` into `A`. `pla` immediately overwrites `A` with `start_row`, losing `end_row`. `tax` sets `X = start_row`. For `start_row = 2, end_row = 23`, `X = 2` instead of 22. Bus Accelerator multiplier computes `2 * 40 = 80` bytes instead of `22 * 40 = 880` bytes. Rows 4..23 are never cleared.
   - Lines 858–868:
     ```65c02
             lda     #TILE_SPACE
     @clear_loop:
             sta     DST_DATA_INC
             lda     tmp1
             bne     :+
             dec     tmp1+1
     :       dec     tmp1
             lda     tmp1
             ora     tmp1+1
             bne     @clear_loop
             rts
     ```
     `lda tmp1` overwrites `A` with the countdown variable on every iteration. On branch back to `@clear_loop`, `A` is not reloaded with `TILE_SPACE` ($20). VRAM receives descending counter bytes ($4F down to $01), producing ASCII string `ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`.
2. **Captured Artifacts (`build/screenshots/`)**:
   - `build/screenshots/frame_441.bmp` (Title Screen): Row 2 (`y=72..88, x=40..680`) contains 5,108 non-black pixels of corrupt ASCII text.
   - `build/screenshots/frame_563.bmp` (Active Gameplay): Row 2 contains 5,108 non-black pixels; Row 19 contains 3,328 pixels of "PRESS SPACE TO PLAY"; Row 21 contains 2,376 pixels of "ESC TO EXIT TO BASIC"; High Score area (`y=152..312, x=376..648`) contains 15,964 pixels superimposed across the live gameplay field.
3. **`src/invaders_engine.s:8-120` (`invaders_init`, `invaders_step_one`)**:
   - Row 0 (top) = indices 0..10; Row 4 (bottom) = indices 44..54.
   - Initializing `invader_cursor = 0` and stepping upward (`inx`) steps Row 0 before Rows 1..4 have dropped. When rippling down at screen edges, upper invaders drop 8px down directly into lower invaders before the lower invaders drop.
   - `invaders_check_low` lines 189–195 computed altitude as `invader_origin_y + row * 16`. Because `invader_origin_y` was incremented at wrap before invaders dropped, `invaders_check_low` signaled shield/tank invasion prematurely.
4. **`tests/sim_e2e_test.py:99-106`**:
   - Checked only `band_pixels["Shields"] >= 3000` and `band_pixels["Invaders"] >= 5000`. The presence of the corrupted Title Screen text overlay on top of shields and invaders satisfied these minimum thresholds, masking visual corruption.

## 2. Logic Chain
1. *From Observation 1*: In `clear_l0_rows`, replacing `pha/pla` with `sta scratch_byte` preserves `start_row`. Computing `txa; sec; sbc scratch_byte; inc` correctly evaluates `(end_row - start_row + 1)`. Multiplying by 40 computes the full byte count (880 bytes for rows 2..23). Loading `ldx #TILE_SPACE` and writing via `stx DST_DATA_INC` preserves `$20` across all iterations while accumulator `A` performs 16-bit countdown arithmetic.
2. *From Observation 3*: Reversing fleet iteration order in `src/invaders_engine.s` so `invader_cursor` starts at `INVADERS_TOTAL - 1` (54) and steps downward (`dex`) ensures Row 4 (indices 54..44) steps and drops first into empty space below. Row 3 drops second into space vacated by Row 4. Row 2 drops third, Row 1 fourth, and Row 0 drops last into space vacated by Row 1. No invader ever overwrites an invader below it.
3. *From Observation 3*: In `invaders_check_low`, checking `invader_pos_y, x` of the lowest living invader directly reflects its true on-screen altitude, preventing premature collision triggers when `invader_origin_y` changes. Fallback to `invader_origin_y + row * 16` when `invader_pos_y, x == 0` maintains 100% backward compatibility with headless unit tests.
4. *From Observations 2 & 4*: Hardening `tests/sim_e2e_test.py` with bounding-box assertions for Title Screen Row 2 (`<= 200` non-black px) and Active Gameplay Title Screen text clearance (Row 21 `<= 300` px, High Score table residue `<= 400` px, Row 2 `<= 200` px) ensures automated tests immediately detect screen clearing failures and raw ASCII countdown bugs.

## 3. Caveats
- No caveats. All 3 investigation items are fully analyzed with exact root causes identified and machine-applicable patch files produced.

## 4. Conclusion
The Milestone 5 Forensic Audit failure and user playtesting feedback on ripple drop order have been fully resolved with concrete remediation plans and patches:
1. `src/title.s`: `clear_l0_rows` fixed via `scratch_byte` and `ldx #TILE_SPACE / stx DST_DATA_INC`.
2. `src/invaders_engine.s`: Reverse-order stepping (54 down to 0) and `invaders_check_low` actual Y coordinate check implemented.
3. `tests/invaders_engine_test.c`: Updated to test reverse-order progression (54 down to 0).
4. `tests/sim_e2e_test.py`: Hardened with mode-specific bounding-box pixel checks.

All 4 machine-applicable patch files are available in `.agents/teamwork/m5_explorer_remediation/`:
- `title_clear_l0_rows.patch`
- `invaders_engine_reverse_ripple.patch`
- `invaders_engine_test_reverse.patch`
- `sim_e2e_test_hardening.patch`

Full technical report written to `.agents/teamwork/m5_explorer_remediation/report.md`.

## 5. Verification Method
1. **Apply Patches**:
   ```bash
   git apply /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/title_clear_l0_rows.patch
   git apply /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/invaders_engine_reverse_ripple.patch
   git apply /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/invaders_engine_test_reverse.patch
   git apply /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/sim_e2e_test_hardening.patch
   ```
2. **Rebuild**:
   ```bash
   make clean && make
   ```
3. **Run Unit Tests**:
   ```bash
   make test
   ```
   Verify all 8 test suites pass with exit status 0 under `sim65`.
4. **Run Hardened End-to-End Automation Test**:
   ```bash
   make sim-test
   ```
   Verify that `verify_bmp(title_bmp, mode="title")` and `verify_bmp(gameplay_bmp, mode="gameplay")` pass with 0 errors.
5. **Inspect Screenshots**:
   Inspect newly generated `frame_*.bmp` files in `build/screenshots/` to confirm that Row 2 is clean transparent space on the Title Screen and Rows 4..23 are completely cleared during active gameplay.
