# Handoff Report: Forensic Integrity Audit of Milestone 5

## 1. Observation
1. **Source Inspection of `src/title.s:820-868`**:
   The routine `clear_l0_rows` is responsible for clearing Layer 0 text rows between `A` (start_row) and `X` (end_row) with `TILE_SPACE` ($20):
   - Lines 839–843:
     ```65c02
             txa
             sec
             pla                             ; start row
             sbc     #0                      ; A = end_row - start_row + 1
             tax                             ; X = number of rows
     ```
     `txa` places `end_row` in `A`. `pla` immediately pulls `start_row` into `A`, clobbering `end_row`. `sbc #0` leaves `A = start_row`. `tax` moves `start_row` into `X`.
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
     `lda #TILE_SPACE` is executed once before the loop. Inside `@clear_loop`, `A` is overwritten by `tmp1` during countdown and loop condition testing (`lda tmp1`, `dec tmp1`, `lda tmp1`). On branch back to `@clear_loop`, `A` is never reloaded with `TILE_SPACE`.
2. **Build and Packaging**:
   - `make clean && make` built `build/INVADERS.PRG` (20,413 bytes, 4 segments: Code, Font, Tiles, Palettes) and `build/sd.img` (FAT32 image containing `INVADERS.PRG` and `INVSCORE.DAT`).
3. **Automated Tests**:
   - `make test` executed all 8 test suites under `sim65` and all 8 exited with status 0.
   - In `tests/highscore_test.c`, `test_state_machine_transitions` calls `game_start_playing()`. In `src/game.s:196-204`, `clear_l0_rows` is enclosed in `.ifndef __TEST__`, completely bypassing execution under `sim65`.
   - `python3 tests/sim_e2e_test.py` completed with exit status 0 and logged `=== End-to-End Simulator Automation Test PASSED ===`.
4. **Captured Visual Frame Artifacts**:
   - Inspection of `build/screenshots/frame_441.bmp` (Title Screen) shows Layer 0 Row 2 rendering the verbatim raw decremented ASCII countdown string:
     `ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`
   - Inspection of `build/screenshots/frame_563.bmp` (Active Gameplay) shows that when entering gameplay from the Title Screen, rows 4–23 are never cleared:
     - Row 5 displays `*SCORE ADVANCES*` and `RANK  SCORE  NAME`.
     - Rows 7–16 display the full Top 10 High Scores table directly superimposed on the alive invaders.
     - Row 19 displays `PRESS SPACE TO PLAY` inside the bunker shields.
     - Row 21 displays `ESC TO EXIT TO BASIC` below the shields.

## 2. Logic Chain
1. *From Observation 1*: In `clear_l0_rows`, when called with `start_row = 2` and `end_row = 23` (from `title_screen_init` or `game_start_playing`), `X` becomes 2 instead of 22. Multiplying by 40 via the hardware Bus Accelerator produces `tmp1 = 80` bytes instead of 880 bytes.
2. *From Observation 1*: In `@clear_loop`, because `A` is not reloaded with `TILE_SPACE`, bytes 1 through 79 written to Layer 0 VRAM are the decrementing counter values of `tmp1` ($4F down to $01), which correspond to ASCII characters 'O', 'N', 'M', ..., '!'.
3. *From Logic Steps 1 & 2*: `clear_l0_rows` writes 80 bytes of descending ASCII garbage on rows 2 and 3, and terminates without clearing rows 4 through 23.
4. *From Observations 1 & 4*: When `game_start_playing` calls `clear_l0_rows(2, 23)` to erase the Title Screen text before starting gameplay, the Title Screen text is not erased. The entire table of high scores, score advances, and prompts remains permanently displayed across the screen during gameplay.
5. *From Observation 3*: Because `clear_l0_rows` was guarded with `.ifndef __TEST__` in `src/game.s`, headless unit tests under `sim65` did not catch the error. Because `sim_e2e_test.py` only checked whether `band_pixels["Shields"] >= 3000` and `band_pixels["Invaders"] >= 5000`, the presence of the corrupted text on top of the shields and invaders did not trip the automated thresholds.
6. *From Observations 1–4 and Logic Steps 1–5*: The work product fails forensic Check 5 (Output Verification: project must produce correct results, not just "passing" tests) and contains false claims of screen clearing in worker handoff. Under the Binary Veto standard, this constitutes an integrity violation.

## 3. Caveats
- The core data structures and 65C02 algorithms in `src/highscore.s` (`highscore_init`, `highscore_load`, `highscore_save`, `highscore_check`, `highscore_insert`, `bin_to_dec_5`) are genuine, robust, and correctly tested under `sim65`.
- The failure is isolated to Layer 0 row clearing (`clear_l0_rows` in `src/title.s`) and the masking of this bug by `tests/sim_e2e_test.py`.

## 4. Conclusion
**VERDICT: INTEGRITY VIOLATION**  
Milestone 5 is **REJECTED**. The work product fails Output Verification due to fatal assembly register clobbers in `clear_l0_rows` that cause visual corruption (raw ASCII countdown on row 2) and leave the entire Title Screen superimposed on the gameplay playfield. Detailed forensic analysis and exact remediation instructions have been written to `/Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md`.

## 5. Verification Method
To independently verify this finding:
1. View the captured gameplay screenshot `build/screenshots/frame_563.bmp` directly using `view_file` or an image viewer:
   Observe `* SCORE ADVANCES *`, `RANK  SCORE  NAME`, the high score table, `PRESS SPACE TO PLAY`, and `ESC TO EXIT TO BASIC` stamped directly across the invaders and shields.
2. View the title screenshot `build/screenshots/frame_441.bmp`:
   Observe the raw ASCII line `ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!` on Row 2 directly above `* SPACE INVADERS *`.
3. Inspect lines 839–868 of `src/title.s`:
   Verify the stack clobber `txa; sec; pla; sbc #0; tax` and the un-reloaded accumulator in `@clear_loop`.
