# Empirical Adversarial Challenge Report: Milestone 5

## Challenge Summary

**Overall risk assessment**: CRITICAL

Milestone 5 implements High Scores Persistence (`D:INVSCORE.DAT`), Title Screen with Attract Mode, Initial Entry UI, and State Machine Transitions. While the pure algorithmic components (16-bit qualification check, in-place insertion sort, tie handling, decimal conversion, and file I/O structure) are logically robust and pass comprehensive headless unit tests under `sim65`, **empirical testing against the live VC83 simulator uncovered a critical defect in Layer 0 screen clearing (`clear_l0_rows` in `src/title.s`)**.

Due to an assembly register clobbering bug in `clear_l0_rows` (lines 839–843), the calculation of rows to clear computes `start_row` rather than `end_row - start_row + 1`. Consequently, when transitioning from the Title Screen to active gameplay (`A = 2, X = 23`), only 2 rows (rows 2 and 3) are cleared. **Rows 4 through 23 of the Title Screen—including the Score Advances table, the Top 10 High Score table (15,964 pixels), and the prompt "PRESS SPACE TO PLAY" (3,328 pixels)—are never cleared and remain permanently rendered on Layer 0 directly overlaying active gameplay and bunker shields.**

---

## Confirmed Defects & Vulnerabilities

### [CRITICAL] Defect 1: Register Destruction in `clear_l0_rows` Clobbers Row Count Calculation

- **Source Location**: `src/title.s` lines 820–844
- **Code**:
  ```assembly
  clear_l0_rows:
          pha                             ; Save start row (e.g. 2)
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
- **Root Cause**:
  1. `clear_l0_rows` takes `A = start_row` and `X = end_row`.
  2. At line 821, `pha` pushes `start_row` to the hardware stack.
  3. At line 839, `txa` copies `end_row` into the accumulator `A`.
  4. At line 840, `sec` sets the carry flag (`C = 1`).
  5. At line 841, `pla` pulls `start_row` from the stack directly into `A`! **This completely overwrites and destroys the value of `end_row` in `A`!**
  6. At line 842, `sbc #0` subtracts `0` from `start_row` with `C = 1`:
     $$\text{Result} = \text{start\_row} - 0 - (1 - C) = \text{start\_row} - 0 - 0 = \text{start\_row}$$
  7. At line 843, `tax` copies `start_row` into `X`.
  8. At line 845, `stx MUL_A` sets the row count to `start_row` instead of `(end_row - start_row + 1)`.
  9. The number of cleared bytes is therefore always `start_row * 40`.
- **Blast Radius & Empirical Evidence**:
  1. **Gameplay Transition (`game_start_playing`)**:
     - `game_start_playing` (`src/game.s` line 198) calls `clear_l0_rows` with `A = 2, X = 23` to erase the Title Screen before starting play.
     - With `start_row = 2`, `clear_l0_rows` clears only $2 \times 40 = 80$ bytes (rows 2 and 3).
     - Rows 4..23 are left completely untouched!
     - In `tests/test_m5_challenger.py` snapshot `frame_640.bmp` (and `tests/sim_e2e_test.py` snapshot `frame_563.bmp`), Row 19 still contains **3,328 non-black pixels** (`"PRESS SPACE TO PLAY"`), and Rows 7..16 contain **15,964 non-black pixels** (Top 10 High Score Table). The player tank and invaders move underneath a permanent ghost overlay of the Title Screen.
  2. **Initials Entry Screen (`initials_screen_init`)**:
     - `initials_screen_init` (`src/title.s` line 418) calls `clear_l0_rows` with `A = 5, X = 22`.
     - With `start_row = 5`, `clear_l0_rows` clears only $5 \times 40 = 200$ bytes (rows 5..9).
     - Rows 10..22 are untouched. Rows 10..16 of the High Score table and bottom prompts remain on screen during initial entry.
  3. **Game Over Screen (`game_over_init`)**:
     - `game_over_init` (`src/title.s` line 764) calls `clear_l0_rows` with `A = 8, X = 16`.
     - Clears only 8 rows (rows 8..15). Row 16 is untouched.
- **Required Mitigation for Worker**:
  Fix the row calculation in `clear_l0_rows` without clobbering the registers. For example:
  ```assembly
  clear_l0_rows:
          sta     tmp_y                   ; tmp_y = start_row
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
          inc     a                       ; A = end_row - start_row + 1
          tax                             ; X = number of rows
          stx     MUL_A
  ```

---

## Stress Test Results

### 1. `sim65` Unit Test Suites (`make test`)

All 8 test suites passed with exit code 0:
1. Subsystem 1: Invaders Engine (`invaders_engine_test`) — PASSED
2. Subsystem 2: Collisions (`collisions_test`) — PASSED
3. Subsystem 3: Shields (`shields_test`) — PASSED
4. Subsystem 4: Scoring (`scoring_test`) — PASSED
5. Subsystem 6: Sound (`sound_test`) — PASSED
6. Subsystem 5: High Score (`highscore_test`) — PASSED (10/10 test functions passed)
7. M4 Adversarial Challenger Suite (`m4_adversarial_test`) — PASSED
8. M4 Challenger 2 Comprehensive Stress Harness (`m4_stress_test`) — PASSED

#### Subsystem 5 Stress Test Matrix (`tests/highscore_test.c`):

| Test Scenario | Input / Score | Expected Output | Actual Behavior | Result |
|---|---|---|---|---|
| Rank 0 Tie | 10,000 pts (ties WBB #1) | Qualifies at Rank 1 (beats AAA 9,000) | `rank = 1` | PASS |
| Rank 1 Tie | 9,000 pts (ties AAA #2) | Qualifies at Rank 2 (beats BBB 8,000) | `rank = 2` | PASS |
| Rank 2 Tie | 8,000 pts (ties BBB #3) | Qualifies at Rank 3 (beats CCC 7,000) | `rank = 3` | PASS |
| Rank 3 Tie | 7,000 pts (ties CCC #4) | Qualifies at Rank 4 (beats DDD 6,000) | `rank = 4` | PASS |
| Rank 4 Tie | 6,000 pts (ties DDD #5) | Qualifies at Rank 5 (beats EEE 5,000) | `rank = 5` | PASS |
| Rank 5 Tie | 5,000 pts (ties EEE #6) | Qualifies at Rank 6 (beats FFF 4,000) | `rank = 6` | PASS |
| Rank 6 Tie | 4,000 pts (ties FFF #7) | Qualifies at Rank 7 (beats GGG 3,000) | `rank = 7` | PASS |
| Rank 7 Tie | 3,000 pts (ties GGG #8) | Qualifies at Rank 8 (beats HHH 2,000) | `rank = 8` | PASS |
| Rank 8 Tie | 2,000 pts (ties HHH #9) | Qualifies at Rank 9 (beats III 1,000) | `rank = 9` | PASS |
| Rank 9 Tie | 1,000 pts (ties III #10) | Does NOT qualify (arcade rule: strict exceed) | `rank = -1` ($FF) | PASS |
| Bound: Zero | 0 pts | Does not qualify | `rank = -1` ($FF) | PASS |
| Bound: 1 Below Last | 999 pts | Does not qualify | `rank = -1` ($FF) | PASS |
| Bound: 1 Above Last | 1,001 pts | Qualifies at Rank 9 | `rank = 9` | PASS |
| Bound: 1 Below Top | 9,999 pts | Qualifies at Rank 1 | `rank = 1` | PASS |
| Bound: 1 Above Top | 10,001 pts | Qualifies at Rank 0 | `rank = 0` | PASS |
| Bound: 16-bit Max | 65,535 pts ($FFFF) | Qualifies at Rank 0 | `rank = 0` | PASS |
| Rank 0 Insert & Shift | 15,000 pts "TOP" | Shifts Ranks 0..8 down to 1..9, drops Rank 9 | Table shifted, III dropped | PASS |
| Rank 4 Middle Insert | 6,500 pts "MID" | Shifts Ranks 4..8 down to 5..9, drops Rank 9 | Table shifted, III dropped | PASS |
| Rank 9 Direct Insert | 1,200 pts "END" | Replaces Rank 9 directly, zero shifts | Ranks 0..8 untouched | PASS |
| 10 Sequential Inserts | 60,000 down to 51,000 | Complete table replacement, high_score = 60000 | Fully sorted, session high_score updated | PASS |
| Non-Alpha Initials | " 12", "   ", "@#$" | Sanitizes initials to default "NEW" | "NEW" inserted into table | PASS |
| Out-of-Bounds Rank | `highscore_insert(10)` | Out-of-range protection, no table corruption | Table untouched | PASS |

---

### 2. Live Simulator Automation Verification (`tests/test_m5_challenger.py`)

| Test Area | Procedure / Command | Expected Behavior | Actual Behavior | Result |
|---|---|---|---|---|
| Title Screen Boot | `EXEC "D:INVADERS.PRG"` | Title header "* SPACE INVADERS *" rendered on Layer 0 | 2,360 active header pixels at screen coords (216, 88, 504, 104) | PASS |
| Score Advances | Visual check on left column | 4 arcade glyphs (UFO, Squid, Crab, Octo) with point values | 10,288 active pixels at (72, 120, 328, 216) | PASS |
| High Score Table | Visual check on right column | Top 10 high scores rendered with decimal scores & initials | 18,568 active pixels at (376, 120, 648, 312) | PASS |
| Prompt Blinking | Observe over 1.2 seconds | "PRESS SPACE TO PLAY" toggles every ~32 frames (~0.5s) | Pixel count toggles between 1,452 and 3,328 px | PASS |
| Space Game Start | Press SPACE on Title | Transitions `game_state` 0 $\to$ 1, starts gameplay | 33,332 invader px, 9,100 shield px | PASS |
| **Layer 0 Screen Clear** | **Inspect gameplay frame** | **Rows 4..23 cleared of Title Screen text** | **Title text NOT cleared: 15,964 hiscore px & 3,328 prompt px remain!** | **FAIL** |
| ESC from Gameplay | Press ESC during gameplay | Transitions `game_state` 1 $\to$ 0, returns to Title Screen | Title header returned (2,360 px), `game_state = 0` | PASS |
| ESC on Title Screen | Press ESC on Title Screen | Calls `API_EXEC "A:BASIC.PRG"` to reload BASIC | OS reloaded BASIC, text mode restored (4,184 px) | PASS |

---

## Unchallenged Areas

- **Full interactive Initial Entry typing via live simulator**: While unit tests under `sim65` verified `initials_screen_init` cursor tracking, debounce timers, letter shifting, and high score committing, manual typing via simulator automation server was not fully driven through all 3 initials during a live game over due to the playfield clear defect blocking completion.

---

## Recommendation

**REJECT Milestone 5**.
Milestone 5 must not be approved until `clear_l0_rows` in `src/title.s` is corrected and verified to cleanly erase Layer 0 rows 2..23 on gameplay transition, rows 5..22 on initials entry, and rows 8..16 on game over.
