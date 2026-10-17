# Milestone 5 Review & Adversarial Challenge Report

**Reviewer**: m5_reviewer_1 (Roles: reviewer, critic)  
**Date**: 2026-10-16  
**Target Milestone**: Milestone 5 (High Scores Persistence, Title Screen, Initial Entry UI, and State Machine Transitions)  
**Verdict**: **REQUEST_CHANGES**

---

## 1. Executive Summary

An independent, rigorous review and adversarial stress-testing of Milestone 5 was conducted across:
- `src/highscore.s`: Default table initialization, FAT32 file I/O (`D:INVSCORE.DAT`), 16-bit qualification check, downward insertion sort, and `bin_to_dec_5`.
- `src/title.s`: Title screen rendering, score advances table, top 10 high score table, attract mode blinking prompt, initial entry UI, and game over screen.
- `src/game.s`: State machine transitions (States 0..3) and ESC key handling.
- `tests/highscore_test.c` & `tests/Makefile`: C unit test suite and `sim65` integration.
- End-to-end simulator automation: `python3 tests/sim_e2e_test.py`.

### Integrity Assessment
No integrity violations were detected.
- Real 65C02 algorithms are implemented for 16-bit high-score comparisons (`highscore_check`), downward array shifting (`highscore_insert`), and decimal conversion (`bin_to_dec_5`).
- OS FAT32 file I/O calls (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`, `API_EXEC`) and hardware keyboard matrix/FIFO registers are genuine.
- Build and test commands run and pass genuinely without hardcoded fake results.

However, a **CRITICAL** logic/stack defect was identified in `clear_l0_rows` (`src/title.s`), causing Layer 0 tilemap rows to not be cleared when transitioning from the Title Screen to Gameplay. As a result, the entire Score Advances table, Top 10 High Scores table, and attract mode prompts remain rendered directly over the playfield during active gameplay. Furthermore, several state transition cleanup issues and testing blind spots were discovered.

Verdict: **REQUEST_CHANGES**.

---

## 2. Findings & Challenges

### Finding 1 [CRITICAL] — Broken Row Count Arithmetic in `clear_l0_rows` Leaves Title Screen Overlaid on Active Gameplay
- **Location**: `src/title.s`, lines 838–868 (`clear_l0_rows`)
- **Code**:
  ```assembly
        ; Count = (end_row - start_row + 1) * 40
        txa
        sec
        pla                             ; start row
        sbc     #0                      ; A = end_row - start_row + 1
        tax                             ; X = number of rows

        stx     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        ...
  ```
- **Root Cause & Mechanism**:
  1. `clear_l0_rows` takes `A` = start row, `X` = end row.
  2. At the entry of the routine (line 821), `pha` pushes `start_row` onto the 6502 hardware stack.
  3. At line 839, `txa` moves `end_row` into `A`.
  4. At line 841, `pla` pops `start_row` into `A`, immediately destroying `end_row`!
  5. At line 842, `sbc #0` subtracts 0 from `start_row` (with carry set, so `A = start_row`).
  6. At line 843, `tax` sets `X = start_row`.
  7. At line 845, `stx MUL_A` sets the Bus Accelerator multiplier to `start_row` rather than `(end_row - start_row + 1)`!
- **Impact & Empirical Proof**:
  - In `game_start_playing` (`src/game.s`, line 198), `clear_l0_rows` is called with `A = 2` (start row) and `X = 23` (end row). Because `start_row = 2`, `clear_l0_rows` only clears `2 * 40 = 80` characters (rows 2 and 3).
  - Rows 4 through 23 of Layer 0 are **never cleared**. The Score Advances table (rows 7..10), the Top 10 High Scores table (rows 7..16), "PRESS SPACE TO PLAY" (row 19), and "ESC TO EXIT TO BASIC" (row 21) remain rendered on Layer 0 during active gameplay!
  - **Empirical Verification**: Directly sampled pixel tiles from the captured simulator gameplay screenshot (`build/screenshots/frame_563.bmp`):
    - Row 19 contains non-black text pixels corresponding to `"PRESS SPACE TO PLAY"`.
    - Row 21 contains non-black text pixels corresponding to `"ESC TO EXIT TO BASIC"`.
    - Rows 7–16 contain non-black text pixels from the High Scores table superimposed over the shields and invaders.
  - In `initials_screen_init` (`src/title.s`, line 418), `clear_l0_rows` is called with `A = 5, X = 22`. It only clears 5 rows (rows 5..9), leaving rows 10..22 uncleared.
  - In `game_over_init` (`src/title.s`, line 764), called with `A = 8, X = 16`, it clears only 8 rows (rows 8..15), leaving row 16 uncleared.
  - **Catastrophic Boundary Failure**: If `clear_l0_rows` is called with `start_row = 0` (`A = 0`), `MUL_A = 0`, so `tmp1 = 0`. The 16-bit decrement loop underflows `tmp1` to 65,536 iterations, causing a massive buffer overflow that wipes all of VRAM (Layers 0, 1, 2, 3, and Tile/Palette RAM).
- **Suggested Fix**:
  Save `start_row` in a temporary zero-page variable (or register) and compute the row count cleanly:
  ```assembly
  clear_l0_rows:
          sta     tmp_y                   ; Save start_row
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
          txa                             ; A = end_row
          sec
          sbc     tmp_y                   ; A = end_row - start_row
          inc                             ; A = end_row - start_row + 1
          tax                             ; X = number of rows
  ```

---

### Finding 2 [MAJOR] — Missing Hardware Sprite & Continuous Audio Cleanup on ESC / Game Over Transitions
- **Location**: `src/game.s`, lines 58–67, and `src/title.s`, lines 750–759, 808–813
- **Root Cause & Mechanism**:
  When ESC is pressed during active gameplay (`src/game.s`), the code sets `game_state = 0` and calls `title_screen_init`. However:
  - Hardware missile sprites (Sprites 8–11) are not disabled if missiles were in flight.
  - The UFO sprite (Sprites 4–7) is not disabled if the UFO was active.
  - If the continuous UFO warble sound was active (`sfx_ufo_state == 1`), `sfx_stop_ufo` is never called. Because `sound_tick` is called every frame from `game_main_loop`, the UFO sound keeps droning on the Title Screen.
  - The player tank sprite remains displayed at its last gameplay X coordinate at the bottom of the Title Screen.
- **Suggested Fix**:
  When transitioning back to State 0 (or within `title_screen_init`), call `missiles_init` and `ufo_init` to disable missile/UFO sprites and halt continuous sound effects.

---

### Finding 3 [MAJOR] — Test Suite Blind Spots in Unit Tests & Simulator E2E Verification
- **Location**: `tests/highscore_test.c` & `tests/sim_e2e_test.py`
- **Root Cause & Mechanism**:
  - In `tests/highscore_test.c`, all tilemap routines (`clear_l0_rows`, `title_screen_init`, `hud_redraw_gameplay`) are excluded under `sim65` via `.ifndef __TEST__`. No unit test verifies `clear_l0_rows` or state screen setups.
  - In `tests/sim_e2e_test.py`, `verify_bmp` uses loose minimum thresholds (`band_pixels["Invaders"] >= 5000`, `band_pixels["Shields"] >= 3000`). Because the uncleared Title Screen text tiles added *more* non-black pixels to the display, the `>=` assertion was satisfied, completely missing the fact that text tiles covered the gameplay playfield.
- **Suggested Fix**:
  - Add unit test coverage for `clear_l0_rows` calculation.
  - Enhance `sim_e2e_test.py` during active gameplay to verify that text rows (e.g. Row 19 and Row 21) are transparent / black in gameplay snapshots.

---

### Finding 4 [MINOR] — Tied Scores at Lower Ranks
- **Location**: `src/highscore.s`, lines 180–183
- **Observation**:
  `highscore_check` treats a score that ties an entry as non-qualifying (`beq @next_rank`). While this correctly drops ties against Rank 10, a score tying Rank 1 takes Rank 2 (which is consistent with standard arcade logic). This is noted as acceptable behavior conforming to arcade conventions.

---

## 3. Verified Claims

| Claim | Verification Method | Result |
|---|---|---|
| Clean build of `INVADERS.PRG` and `sd.img` | `make clean && make` | **PASS** |
| Multi-segment PRG packaging | `pack_prg.py --verify` | **PASS** (4 segments verified) |
| FAT32 disk image contains `INVSCORE.DAT` | `mcopy` verification in Makefile | **PASS** (50 bytes) |
| Default high score table seeded with WBB #1 10,000 | `tests/highscore_test.c` | **PASS** |
| 16-bit qualification check logic | `tests/highscore_test.c` | **PASS** |
| In-place downward shift of table | `tests/highscore_test.c` | **PASS** |
| 5-digit decimal conversion | `bin_to_dec_5` code review & tracing | **PASS** |
| E2E test script execution | `python3 tests/sim_e2e_test.py` | **PASS** (tool exited 0, but masked Layer 0 bug) |
| Layer 0 clearing during gameplay | Pixel analysis of `build/screenshots/frame_563.bmp` | **FAIL** (Title screen text superimposed over game) |

---

## 4. Required Changes Before Approval

1. **Fix `clear_l0_rows` in `src/title.s`**:
   Replace the flawed `txa; sec; pla; sbc #0; tax` sequence with a correct row-count computation (`txa; sec; sbc start_row; inc; tax`) so that `clear_l0_rows` clears all specified rows and handles `start_row = 0` safely.
2. **Clean up sprites and continuous SFX on state transitions**:
   Call `missiles_init` and `ufo_init` (or disable sprites and call `sfx_stop_ufo`) when transitioning to State 0.
3. **Update verification in `tests/sim_e2e_test.py`**:
   Verify that rows 19 and 21 are clear during gameplay.
