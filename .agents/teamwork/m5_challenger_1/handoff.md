# Handoff Report: Milestone 5 Empirical Challenge

## 1. Observation
- `src/title.s` lines 820–844 defines `clear_l0_rows` as:
  ```assembly
  clear_l0_rows:
          pha                             ; Save start row
          sta     MUL_A
          stz     MUL_A+1
          lda     #40
          sta     MUL_B
          stz     MUL_B+1
          stz     MUL_C
          stz     MUL_C+1
          stz     MUL_C+2
          sta     MUL_TO_DST              ; DST_ADDR = start_row * 40
          lda     #$80                    ; Segment $80 (VRAM)
          sta     DST_ADDR+2

          lda     #1
          sta     DST_STEP
          stz     DST_STEP+1

          ; Count = (end_row - start_row + 1) * 40
          txa
          sec
          pla                             ; start row
          sbc     #0                      ; A = end_row - start_row + 1
          tax                             ; X = number of rows
  ```
- Running `python3 tests/test_m5_challenger.py` captures active gameplay frame `build/screenshots_m5_challenger/frame_640.bmp` immediately after starting gameplay via Spacebar from Title Screen. Pixel analysis of `frame_640.bmp` reveals:
  - Row 19 (`PRESS SPACE TO PLAY` prompt bounding box `X=200..504, Y=344..360`) contains `3,328` active non-black pixels.
  - Rows 7..16 (Top 10 High Score Table bounding box `X=376..648, Y=152..312`) contains `15,964` active non-black pixels.
  - In `build/screenshots/frame_563.bmp` from `sim_e2e_test.py`, the exact same pixel residue is present: Row 19 contains `3,296` active pixels and High Score Table contains `15,964` active pixels.
- In `tests/highscore_test.c`, all 10 stress test functions (`test_default_hiscore_table`, `test_highscore_qualification`, `test_highscore_insertion_and_shift`, `test_highscore_insert_rank_0`, `test_highscore_insert_rank_9`, `test_highscore_load_fallback`, `test_state_machine_transitions`, `test_highscore_ties_and_bounds_stress`, `test_highscore_consecutive_inserts_and_truncation`, `test_highscore_initials_sanitization_and_bounds`) pass with exit code 0 under `sim65`.
- Live simulator verification confirmed:
  - Title Screen renders header (2,360 px), score advances (10,288 px), high scores (18,568 px).
  - Prompt "PRESS SPACE TO PLAY" blinks every ~32 frames (alternating between 1,452 px and 3,328 px).
  - Pressing ESC during gameplay cleanly returns `game_state` to 0 (Title Screen).
  - Pressing ESC on the Title Screen invokes OS `API_EXEC "A:BASIC.PRG"`, reloading BASIC.

## 2. Logic Chain
1. *Observation*: In `clear_l0_rows` (`src/title.s` lines 821, 839–843), `pha` pushes `start_row` to stack. `txa` copies `end_row` into `A`. `pla` pulls `start_row` into `A`, clobbering `end_row`. `sbc #0` subtracts 0 from `start_row`, leaving `A = start_row`. `tax` sets `X = start_row`. `stx MUL_A` sets the multiplier to `start_row`.
   *Inference*: The number of rows cleared is always calculated as `start_row` rather than `(end_row - start_row + 1)`.
2. *Observation*: `game_start_playing` (`src/game.s` line 198) calls `clear_l0_rows` with `A = 2, X = 23`.
   *Inference*: Because `start_row = 2`, `clear_l0_rows` clears only 2 rows ($2 \times 40 = 80$ bytes, rows 2 and 3). Rows 4 through 23 of Layer 0 are never cleared.
3. *Observation*: Layer 0 is the topmost VCGA layer rendered over Layer 1 (shields) and Layer 2 (invaders).
   *Inference*: The Title Screen Score Advances table, Top 10 High Score table, and blinking prompt remain permanently drawn on Layer 0 during active gameplay, obscuring invaders and bunkers.
4. *Observation*: `initials_screen_init` (`src/title.s` line 418) calls `clear_l0_rows` with `A = 5, X = 22`.
   *Inference*: Clears only 5 rows (rows 5..9), leaving rows 10..22 uncleared on initials entry.
5. *Observation*: The system prompt mandates finding bugs empirically and not approving defective deliverables.
   *Inference*: Milestone 5 cannot be approved while visual corruption covers the active playfield.

## 3. Caveats
- Headless unit tests under `sim65` passed completely because `clear_l0_rows` uses VC83 hardware Bus Accelerator registers (`MUL_TO_DST`, `DST_DATA_INC`), which are guarded with `.ifndef __TEST__` in `game_boot` and `game_start_playing`.
- FAT32 file persistence (`D:INVSCORE.DAT`) was verified structurally via `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT` and `mdir -i build/sd.img ::`.

## 4. Conclusion
**VERDICT: REJECT**.
Milestone 5 is rejected due to a critical visual and screen-management defect in `src/title.s` (`clear_l0_rows`). The worker must remediate lines 838–844 in `src/title.s` so that `clear_l0_rows` correctly computes `end_row - start_row + 1` without clobbering registers, ensuring Layer 0 rows 2..23 are erased upon entering gameplay and rows 5..22 upon entering initials entry.

## 5. Verification Method
To independently reproduce and verify this defect:
```bash
# 1. Run live simulator test harness (fails with exit code 2 and logs active title residue in gameplay)
python3 tests/test_m5_challenger.py

# 2. Inspect active pixels during gameplay in captured frames
python3 -c "
import struct
with open('build/screenshots_m5_challenger/frame_640.bmp', 'rb') as f:
    d = f.read()
row_stride = ((720 * 3 + 3) // 4) * 4
pixels = d[54:]
hiscore_px = sum(1 for y in range(152, 312) for x in range(376, 648)
                 if pixels[(479 - y) * row_stride + x * 3 : (479 - y) * row_stride + x * 3 + 3] != b'\x00\x00\x00')
prompt_px = sum(1 for y in range(344, 360) for x in range(200, 504)
                if pixels[(479 - y) * row_stride + x * 3 : (479 - y) * row_stride + x * 3 + 3] != b'\x00\x00\x00')
print(f'Active Title residue during gameplay: HighScore={hiscore_px} px, Prompt={prompt_px} px')
"
```
Expected output:
- `python3 tests/test_m5_challenger.py` exits with code 2 and reports `title_screen_cleared_properly: FAIL`.
- Pixel inspection reveals thousands of non-black pixels from the Title Screen on Layer 0 during active gameplay.
- Invalidation condition: Fixing `clear_l0_rows` in `src/title.s` will result in `title_screen_cleared_properly: PASS` and 0 residual text pixels on Layer 0.
