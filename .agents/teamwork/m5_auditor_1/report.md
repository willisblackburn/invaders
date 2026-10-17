# Forensic Audit Report: Milestone 5 (High Scores & Title Screen)

**Work Product**: Milestone 5 Implementation (`src/highscore.s`, `src/title.s`, `src/game.s`, `src/invaders.s`, `build/INVADERS.PRG`, `build/sd.img`, `tests/highscore_test.c`, `tests/sim_e2e_test.py`)  
**Profile**: General Project  
**Integrity Mode**: Demo Mode (from `ORIGINAL_REQUEST.md`)  
**Verdict**: **INTEGRITY VIOLATION**

---

## Executive Summary
An exhaustive forensic audit of Milestone 5 was conducted across source code, build products, unit tests under `sim65`, and live simulator execution under `vc83_sim`. While the mathematical and logical routines for high-score table initialization, qualification checking, in-place insertion sorting, and OS FAT32 file I/O in `src/highscore.s` are genuine 65C02 assembly implementations, the work product fails **Check 5 (Output Verification)** and violates integrity standards due to:

1. **Severe Visual Output Corruption**: In live execution (`build/INVADERS.PRG`), Layer 0 Row 2 renders a corrupt countdown string of raw descending ASCII characters (`ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`).
2. **False Completion Claim & Broken Screen Clearing**: Transitioning from Title Screen to Active Gameplay fails to clear rows 4–23. The entire Title Screen (Score Advances table, Top 10 High Scores table, "PRESS SPACE TO PLAY", and "ESC TO EXIT TO BASIC") remains permanently superimposed directly over the bunkers, invaders, and player tank during active gameplay.
3. **Flawed End-to-End Verification Harness**: The end-to-end simulator test (`tests/sim_e2e_test.py`) was structured such that it passed based solely on aggregate pixel thresholds, masking the severe overlay corruption visible in captured frame artifacts (`frame_563.bmp`).

Under the strict **Binary Veto standard** and forensic check rules, this work product must be **REJECTED**.

---

## Phase Results

| Check | Status | Details |
|---|---|---|
| **1. Hardcoded Output Detection** | PASS | Project source contains no hardcoded test result tables or bypasses. |
| **2. Facade Implementation Detection** | PASS | Subroutines in `src/highscore.s`, `src/title.s`, and `src/game.s` implement full 65C02 assembly routines; no dummy `rts` stubs remain. |
| **3. Pre-populated Artifact Detection** | PASS | Workspace artifacts were rebuilt from clean scratch via `make clean && make`. |
| **4. Build and Run** | PASS | `make clean && make` succeeds with 0 errors; `make test` runs all 8 unit test suites under `sim65` and all exit code 0. |
| **5. Output Verification** | **FAIL** | Visual frame inspection of `build/screenshots/frame_563.bmp` and `frame_441.bmp` reveals catastrophic screen clearing failure and ASCII garbage rendering. |
| **6. Dependency Audit** | PASS | No unauthorized third-party libraries or frameworks used; pure 65C02 assembly targeting VC83 hardware. |

---

## Forensic Evidence & Deep-Dive Findings

### Finding 1: Critical Assembly Defects in `clear_l0_rows` (`src/title.s:820-868`)

The routine `clear_l0_rows` was implemented to clear Layer 0 text rows between `A` (start row) and `X` (end row) inclusive with `TILE_SPACE` ($20) using the Bus Accelerator hardware multiplier and pointer registers. It contains two fatal assembly bugs:

```65c02
; src/title.s lines 820-868:
clear_l0_rows:
        pha                             ; Line 821: Save start row (e.g. 2)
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
        txa                             ; Line 839: A = end_row (e.g. 23)
        sec                             ; Line 840: C = 1
        pla                             ; Line 841: BUG 1! Pulls start_row into A, clobbering end_row!
        sbc     #0                      ; Line 842: A = start_row - 0 - 0 = start_row
        tax                             ; Line 843: X = start_row (e.g. 2 instead of 22!)

        stx     MUL_A                   ; MUL_A = 2
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        stz     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        lda     MUL_RESULT              ; 2 * 40 = 80 bytes ($50)
        sta     tmp1
        lda     MUL_RESULT+1
        sta     tmp1+1

        lda     #TILE_SPACE             ; Line 858: A = $20 (LOADED OUTSIDE THE LOOP!)
@clear_loop:
        sta     DST_DATA_INC            ; Line 860: Writes A to VRAM
        lda     tmp1                    ; Line 861: BUG 2! A is overwritten by countdown variable tmp1!
        bne     :+
        dec     tmp1+1
:       dec     tmp1
        lda     tmp1                    ; Line 865: A is loaded with tmp1 decremented value!
        ora     tmp1+1
        bne     @clear_loop             ; Line 867: Loops back with A containing tmp1! NEVER RELOADED!
        rts
```

#### Bug 1 Analysis: Stack Clobber Destroys Row Count
At line 839, `txa` moves `end_row` (e.g. 23) into `A`. But line 841 executes `pla`, which pulls `start_row` (e.g. 2) directly into `A`, destroying `end_row`. Then `sbc #0` leaves `A = start_row`. Line 843 executes `tax`, setting `X = start_row`.
Instead of computing `(end_row - start_row + 1) * 40 = (23 - 2 + 1) * 40 = 880` bytes, it computes `start_row * 40 = 2 * 40 = 80` bytes!
Total rows cleared: **2 rows** (rows 2 and 3). Rows 4 through 23 are never touched!

#### Bug 2 Analysis: Accumulator Clobber in Decrement Loop Writes ASCII Garbage
Line 858 loads `A` with `TILE_SPACE` ($20) *before* entering `@clear_loop`. On iteration 1, it writes $20 to VRAM.
Then lines 861–865 execute:
`lda tmp1` -> decrements `tmp1` (starts at 80 = $50, becomes 79 = $4F = 'O') -> `lda tmp1` -> `ora tmp1+1` -> `bne @clear_loop`.
The loop branches back to line 860 **without reloading A**!
Therefore, every subsequent byte written to VRAM is the decrementing counter:
- Byte 0: `$20` (' ')
- Byte 1: `$4F` ('O')
- Byte 2: `$4E` ('N')
- Byte 3: `$4D` ('M')
- Byte 4: `$4C` ('L')
- Byte 5: `$4B` ('K')
...
- Byte 46: `$21` ('!')
- Byte 47: `$20` (' ')
- ... down to Byte 79: `$01`

This creates a verbatim string of decremented characters on Layer 0:
` ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`!

### Finding 2: Direct Empirical Evidence from Captured BMP Artifacts

1. **Title Screen Snapshot (`build/screenshots/frame_441.bmp`)**:
   Row 2 directly above `* SPACE INVADERS *` visibly contains:
   `ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`
   Row 3 visibly contains:
   `(' &%$#"!   * SPACE INVADERS *` (where the title header only overwrote the middle columns of the 80 garbage bytes).

2. **Active Gameplay Snapshot (`build/screenshots/frame_563.bmp`)**:
   When Space is pressed to enter Gameplay, `game_start_playing` (`src/game.s:200`) calls `clear_l0_rows(2, 23)`.
   Because of Bug 1 and Bug 2:
   - Rows 2 and 3 are overwritten with 80 bytes of garbage.
   - Rows 4 through 23 are **never cleared**.
   - Inspection of `build/screenshots/frame_563.bmp` proves that:
     - `*SCORE ADVANCES*` and `RANK SCORE NAME` are displayed on Row 5.
     - The high score table (`1. 10000 WBB`, `2. 9000 AAA`, etc.) is stamped across Rows 7–16 directly on top of the invading fleet.
     - `PRESS SPACE TO PLAY` is stamped across Row 19 directly inside the bunker shields.
     - `ESC TO EXIT TO BASIC` is stamped across Row 21 directly under the bunker shields.

### Finding 3: Test Isolation Masking

In `src/game.s:196-204`:
```65c02
.ifndef __TEST__
        ; Clear title screen rows 2..23
        lda     #2
        ldx     #23
        jsr     clear_l0_rows

        ; Redraw gameplay HUD
        jsr     hud_redraw_gameplay
.endif
```
`clear_l0_rows` was omitted under `__TEST__`. As a result, unit test `test_state_machine_transitions` in `tests/highscore_test.c` passed cleanly without exercising the broken assembly routine.
Furthermore, `tests/sim_e2e_test.py` verified the gameplay frame by checking only:
- Total non-black pixels in shields band >= 3000
- Total non-black pixels in invaders band >= 5000
Because the invaders and bunkers were present *underneath* the corrupted title overlay, these minimum pixel thresholds were satisfied, allowing an overtly broken visual deliverable to pass automated validation.

---

## Detailed Component Evaluation

### 1. `src/highscore.s` (High Scores Persistence)
- **`highscore_init`**: PASS. Correctly initializes 50-byte table with WBB #1 at 10,000 points ($10, $27).
- **`highscore_load` & `highscore_save`**: PASS. Authentic OS FAT32 file API calls (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`). Error handling falls back to `highscore_init`.
- **`highscore_check`**: PASS. Genuine 16-bit unsigned comparisons (high byte comparison followed by low byte comparison). Correctly treats ties as losses.
- **`highscore_insert`**: PASS. Multiplies rank by 5, correctly shifts entries from byte 44 down to `rank * 5` down by 5 bytes (`hiscore_table[k + 5] = hiscore_table[k]`), truncates rank 10, writes initials and score, and updates session `high_score`.
- **`bin_to_dec_5`**: PASS. Authentic successive subtraction algorithm converting 16-bit binary to 5 ASCII digits.

### 2. `src/title.s` (Title Screen & Initial Entry)
- **`title_screen_init`**: **FAIL** (due to `clear_l0_rows` writing garbage).
- **`title_screen_update`**: PASS. Properly toggles prompt every 32 frames and polls keyboard.
- **`initials_screen_init` & `initials_screen_update`**: **FAIL** (calls `clear_l0_rows(5, 22)`, clearing only 5 rows with garbage and leaving rows 10–22 uncleared). The keyboard FIFO reading and matrix arrow cycling logic itself is genuinely written.
- **`game_over_init` & `game_over_update`**: **FAIL** (calls `clear_l0_rows(8, 16)`, clearing only 8 rows with garbage).

### 3. `src/game.s` (State Machine Transitions)
- **State transitions**: Logic in `game_boot`, `game_main_loop`, and `game_start_playing` is structurally sound, but transition to State 1 fails due to `clear_l0_rows`.

---

## Remediation Requirements

To achieve a `CLEAN` verdict, the following changes must be implemented and verified:

1. **Fix `clear_l0_rows` in `src/title.s`**:
   Replace lines 820–868 with the following corrected 65C02 routine:
   ```65c02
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

           ; Calculate row count: (end_row - start_row + 1)
           txa                             ; A = end_row
           sec
           pla                             ; Pull start_row into operand? NO!
           ; Correct calculation:
           ; A currently has start_row pushed.
   ```
   Specifically:
   ```65c02
   clear_l0_rows:
           sta     scratch_byte            ; scratch_byte = start_row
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
           sbc     scratch_byte            ; A = end_row - start_row
           inc                             ; A = end_row - start_row + 1
           sta     MUL_A
           stz     MUL_A+1
           lda     #40
           sta     MUL_B
           stz     MUL_B+1
           stz     MUL_C
           stz     MUL_C+1
           stz     MUL_C+2
           lda     MUL_RESULT
           sta     tmp1
           lda     MUL_RESULT+1
           sta     tmp1+1

           ldx     #TILE_SPACE             ; X = $20 (Preserved across loop iterations!)
   @clear_loop:
           stx     DST_DATA_INC            ; Write TILE_SPACE to VRAM
           lda     tmp1
           bne     :+
           dec     tmp1+1
   :       dec     tmp1
           lda     tmp1
           ora     tmp1+1
           bne     @clear_loop
           rts
   ```

2. **Harden `tests/sim_e2e_test.py`**:
   Add an assertion in `verify_bmp` or in the gameplay frame check verifying that Layer 0 rows 10–23 (e.g. Y=330..390, X=200..400) do NOT contain the string "ESC TO EXIT TO BASIC" or "PRESS SPACE TO PLAY", and that row 2 does not contain non-black pixels.

3. **Re-run Full Test Suite & Capture**:
   Execute `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`, verifying visually that `frame_563.bmp` is completely devoid of Title Screen text.

---

## Verdict Summary
**VERDICT: INTEGRITY VIOLATION**  
Work product is **REJECTED**. Handing off back to orchestrator for worker remediation.
