# Handoff Report: Milestone 5 Review (m5_reviewer_1)

## 1. Observation
- `make clean && make` built `build/INVADERS.PRG` (20,413 bytes, 4 segments) and `build/sd.img` containing `INVSCORE.DAT` (50 bytes).
- `make test` executed all 8 test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`) and all passed with exit code 0.
- `python3 tests/sim_e2e_test.py` ran to completion with exit code 0, capturing `frame_441.bmp` (Title) and `frame_563.bmp` (Active Gameplay).
- In `src/title.s`, lines 838–844 (`clear_l0_rows`):
  ```assembly
        ; Count = (end_row - start_row + 1) * 40
        txa
        sec
        pla                             ; start row
        sbc     #0                      ; A = end_row - start_row + 1
        tax                             ; X = number of rows
  ```
- Line 821 pushed `start_row` via `pha`. In lines 839–841, `txa` sets `A = end_row`, but `pla` immediately pops `start_row` back into `A`, destroying `end_row`. `sbc #0` then subtracts 0 from `start_row`. As a result, `X` is set to `start_row` instead of `(end_row - start_row + 1)`.
- Line 845 sets `MUL_A = X`, resulting in `MUL_RESULT = start_row * 40`.
- In `src/game.s`, line 198 (`game_start_playing`):
  ```assembly
        lda     #2
        ldx     #23
        jsr     clear_l0_rows
  ```
  `start_row = 2`, so `clear_l0_rows` cleared only `2 * 40 = 80` characters (rows 2 and 3). Rows 4 through 23 were left uncleared.
- Direct pixel inspection of `build/screenshots/frame_563.bmp` during active gameplay revealed non-black text pixels on Row 19 (`"PRESS SPACE TO PLAY"`), Row 21 (`"ESC TO EXIT TO BASIC"`), and Rows 7–16 (Top 10 High Scores table).
- In `src/game.s`, lines 58–67, pressing ESC during gameplay sets `game_state = 0` and calls `title_screen_init`, but does not call `missiles_init` or `ufo_init`, leaving hardware missile sprites, UFO sprite, and UFO continuous warble audio active on the Title Screen.

## 2. Logic Chain
1. *Observation*: Line 821 pushes `start_row`. Line 839 sets `A = end_row`. Line 841 pops `start_row` into `A`.
   *Inference*: The value of `end_row` is destroyed before the subtraction. Line 842 computes `start_row - 0 = start_row`. Therefore, `MUL_A` receives `start_row` instead of `(end_row - start_row + 1)`.
2. *Observation*: In `game_start_playing`, `clear_l0_rows` is invoked with `A = 2, X = 23`.
   *Inference*: Only 80 characters (rows 2 and 3) are cleared. Rows 4 through 23 of the Title Screen remain in Layer 0 VRAM during gameplay.
3. *Observation*: Analysis of `build/screenshots/frame_563.bmp` shows non-black text characters at rows 7–16, 19, and 21.
   *Inference*: The Title Screen text is visibly drawn directly over the shields and invaders during gameplay, violating the visual requirements of Feature 37 and Milestone 5.
4. *Observation*: If `clear_l0_rows` is called with `A = 0`, `MUL_A = 0`, so `tmp1 = 0`. The decrement loop `dec tmp1+1; dec tmp1` underflows to 65,536 iterations.
   *Inference*: Calling `clear_l0_rows` for row 0 corrupts all VRAM and palette memory.
5. *Observation*: On ESC keypress during gameplay (`src/game.s`), `game_state` is set to 0 and `title_screen_init` is called without clearing sprites or stopping audio.
   *Inference*: In-flight missiles, the UFO sprite, and UFO continuous warble sound persist onto the Title Screen.

## 3. Caveats
- No integrity violations were detected; the implementation contains real assembly logic and file I/O, but has critical algorithmic bugs.
- Under `sim65` unit tests, `clear_l0_rows` was guarded by `.ifndef __TEST__`, explaining why unit tests passed despite the bug.

## 4. Conclusion
**Verdict**: **REQUEST_CHANGES**

Milestone 5 cannot be approved due to:
1. **Critical Defect**: Flawed row-count arithmetic in `clear_l0_rows` leaves the Title Screen text (high score table, score advances, and prompts) overlaid on the gameplay screen during active play.
2. **Major Defect**: Unhandled sprite and audio cleanup when returning to the Title Screen via ESC or Game Over.

## 5. Verification Method
1. Inspect `src/title.s` lines 838–845.
2. Run BMP pixel sampling on `build/screenshots/frame_563.bmp` (or after applying a fix, re-run `python3 tests/sim_e2e_test.py` and verify rows 7–23 are clean during gameplay).
3. Verify `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`.
