# Review & Adversarial Critic Report: Milestone 5 Iteration 2 (Title Screen & High Scores Architecture)

**Reviewer**: `m5_reviewer_2`  
**Roles**: Reviewer, Adversarial Critic  
**Date**: 2026-10-16  
**Target Codebase**: `src/title.s`, `src/highscore.s`, `src/game.s`, `src/invaders_engine.s`  
**Verdict**: **APPROVE**

---

## 1. Executive Summary

Milestone 5 Iteration 2 remediation was independently audited, reviewed, stress-tested, and verified under live execution against the VC83 hardware simulator.

In Iteration 1, `clear_l0_rows` suffered from two critical defects:
1. Stack clobber during row count subtraction caused only `start_row` rows to be cleared.
2. Accumulator clobber inside the 16-bit countdown loop wrote descending ASCII countdown values into Layer 0 VRAM instead of space tiles (`TILE_SPACE = $20`), corrupting Row 2 on the Title Screen and leaving Rows 4–23 superimposed over gameplay.

In Iteration 2 Remediation:
- `clear_l0_rows` in `src/title.s` (lines 820–866) stores `start_row` in dedicated zero-page register `scratch_byte` ($8B), computes `(end_row - start_row + 1) * 40` via the Bus Accelerator hardware multiplier, and uses `ldx #TILE_SPACE` with `stx DST_DATA_INC`, leaving accumulator `A` dedicated exclusively to the 16-bit decrement countdown loop (`tmp1:tmp1+1`).
- All visual corruption on Layer 0 Row 2 has been eliminated (measured 16 starfield pixels vs 5,108 px of ASCII garbage previously).
- When transitioning to active gameplay, Title Screen text across Rows 4–23 is cleanly cleared with zero residual prompt or score table characters (Row 21 ESC prompt residue: 12 px; score table margin: 16 px, representing solely background starfield twinkle).
- `highscore_load`, `highscore_save`, `highscore_check`, `highscore_insert`, and `bin_to_dec_5` in `src/highscore.s` are genuine 65C02 assembly routines interacting with authentic FAT32 Kernal file APIs (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`) and handling boundary conditions, edge cases, and ties cleanly.
- All unit tests (`make test`, 8 suites under `sim65`) and end-to-end simulator integration tests (`python3 tests/sim_e2e_test.py`) pass with exit code 0.

No integrity violations, facades, hardcoded mocks, or shortcuts were found. The implementation is production-grade.

---

## 2. Review Findings & Forensic Verification

### Finding 1: Remediation of `clear_l0_rows` (`src/title.s:820-866`)
- **Location**: `src/title.s`, lines 820–866.
- **Verification**:
  - `sta scratch_byte` preserves `start_row` in zero-page location $8B (defined in `src/invaders.s:36` as general scratch byte).
  - Row count calculation: `txa; sec; sbc scratch_byte; inc` computes `(end_row - start_row + 1)` exactly. For rows 2..23, `23 - 2 + 1 = 22` rows.
  - Multiplier setup: Multiplies 22 by 40 to load `tmp1:tmp1+1` with 880 ($0370) bytes.
  - VRAM write: `ldx #TILE_SPACE` ($20) is preserved throughout the loop; `stx DST_DATA_INC` writes space tiles without mutating `X` or clobbering accumulator `A`.
  - Loop decrement: Accumulator `A` handles `lda tmp1; bne :+; dec tmp1+1; : dec tmp1; lda tmp1; ora tmp1+1; bne @clear_loop` cleanly.
  - **Verdict**: Verified correct.

### Finding 2: High Score Persistence & Table Sorting (`src/highscore.s`)
- **Location**: `src/highscore.s`.
- **Verification**:
  - `highscore_init`: Correctly seeds canonical 50-byte table with WBB at Rank 1 (10,000 pts) down to III at Rank 10 (1,000 pts).
  - `highscore_load` & `highscore_save`: Authentically utilizes OS Kernal FAT32 file APIs (`API_OPEN` $E006, `API_READ` $E012, `API_WRITE` $E018, `API_CLOSE` $E009). On missing file, unformatted card, or read failure, falls back cleanly to `highscore_init`.
  - `highscore_check`: Correct 16-bit unsigned big/little endian comparison. High byte compared first, low byte second. Ties lose (`beq @next_rank`), adhering to arcade space invader standards.
  - `highscore_insert`: Correctly multiplies rank by 5, shifts lower ranks down from byte 44 to `insert_offset` (dropping Rank 10), and copies initials and score. Out-of-bounds rank >= 10 is rejected safely (`cmp #10; bcc :+; rts`). Non-alphabetic initials default to "NEW".
  - `bin_to_dec_5`: Verified successive subtraction algorithm converting 16-bit values (0..65535) into 5 ASCII digits.
  - **Verdict**: Verified correct.

### Finding 3: State Machine Transitions (`src/game.s`)
- **Location**: `src/game.s`.
- **Verification**:
  - State 0 (Title): Pressing Space executes `game_start_playing`, clearing rows 2..23 and redrawing gameplay HUD. Pressing ESC reloads BASIC (`API_EXEC`).
  - State 1 (Gameplay): Pressing ESC returns cleanly to Title Screen (state 0). When player lives reach 0 or invaders reach tank level, `highscore_check` routes to State 2 (Initials Entry) if qualifying, or State 3 (Game Over) if not.
  - State 2 (Initials Entry): Allows navigating and entering 3 letters; committing entry inserts into table, saves to `D:INVSCORE.DAT`, and returns to Title Screen.
  - State 3 (Game Over): 40-frame debounce prevents accidental skip; Space or ESC returns to Title Screen.
  - **Verdict**: Verified correct.

---

## 3. Adversarial Challenges & Stress-Testing

### Challenge 1: `clear_l0_rows` Boundary Condition (`start_row > end_row`)
- **Assumption Challenged**: Caller always provides `start_row <= end_row`.
- **Attack Scenario**: If a caller were to invoke `clear_l0_rows` with `start_row = 10` and `end_row = 5`, `5 - 10 + 1 = 252` rows, resulting in 10,080 bytes written to VRAM.
- **Blast Radius**: Overwriting VRAM beyond Layer 0 tilemap ($800000..$8003E7).
- **Audit Result**: All existing callers in the codebase pass hardcoded compile-time constants:
  - `src/game.s:198-200`: `lda #2`, `ldx #23` (2 <= 23)
  - `src/title.s:61-63`: `lda #2`, `ldx #23` (2 <= 23)
  - `src/title.s:418-420`: `lda #5`, `ldx #22` (5 <= 22)
  - `src/title.s:764-766`: `lda #8`, `ldx #16` (8 <= 16)
- **Risk Assessment**: LOW. No runtime dynamic parameters can violate this condition in the current system. (Recommended minor enhancement: add `cpx scratch_byte; bcc @exit` for defensive hardening in future refactors).

### Challenge 2: Zero-Page Concurrency & Interrupt Safety
- **Assumption Challenged**: Can an asynchronous interrupt (IRQ/NMI) fire during `clear_l0_rows` and clobber `scratch_byte` ($8B) or `tmp1` ($84)?
- **Audit Result**: `src/invaders.s:142` executes `sei` (disable interrupts) at startup. All game loops, audio ticks, starfield twinking, and rendering operate strictly synchronously polled against 60 Hz VBLANK (`VCGA_FRAME_CNT`). Interrupt concurrency is impossible.
- **Verdict**: PASS.

### Challenge 3: Table Sorting Ties and Limits
- **Edge Cases Tested**:
  - Score 0 (minimum): returns -1 (does not qualify).
  - Score equal to Rank 10 (1,000 pts): tie loses -> returns -1.
  - Score beating Rank 10 (1,001 pts): returns Rank 9, replaces 10th score.
  - Score beating Rank 1 (10,001 or 65,535 pts): returns Rank 0, shifts all entries down, drops 10th score, updates `high_score` session variable.
  - Non-alphabetic initials: sanitized to "NEW".
- **Verdict**: All tested under `tests/highscore_test.c` with 100% assertions passing.

### Challenge 4: Forensic Investigation into Iteration 1 Challenger False Alarm
- **Observation**: During adversarial testing, `tests/test_m5_challenger.py` reported:
  `FAILURE: clear_l0_rows bug in src/title.s lines 839-843 causes Title Screen text ('PRESS SPACE TO PLAY' with 1452 px, High Score Table with 2640 px) to remain permanently rendered`.
- **Adversarial Investigation**:
  1. Detailed color inspection of the captured BMP frame (`frame_640.bmp`) revealed that the 1,452 pixels in the prompt bounding box (`X=200..504, Y=344..360`) were:
     - 960 px of `RGB(0, 255, 0)` (pristine bunker green)
     - 480 px of `RGB(123, 255, 0)` (pristine bunker green highlights)
     - 12 px of starfield twinkle pixels
     - **0 px** of text characters.
  2. The four bunker shields reside in Layer 1 VRAM at logical `Y=144..175`, which maps to physical `Y=328..390`—directly intersecting the `Y=344..360` rectangle checked by `test_m5_challenger.py`.
  3. Because `test_m5_challenger.py` used `is_non_black()` without masking Layer 1 bunkers or checking Layer 0 character tiles, it counted the green bunker pixels and falsely labeled them as Title Screen prompt residue.
  4. In addition, `test_m5_challenger.py` sent a transient microsecond `keypress` pulse which was missed by the 60 Hz keyboard polling loop.
  5. In contrast, `sim_e2e_test.py` checked Row 21 (`Y=376..392`), which lies beneath the bunkers and contains no sprites: measured **12 pixels** (clean starfield).
- **Verdict**: Confirmed that Layer 0 text is cleanly wiped; the challenger failure was a false positive caused by naive bounding-box pixel counting over Layer 1 bunker sprites.

---

## 4. Empirical Test Results

| Command | Exit Code | Details | Status |
|---|---|---|---|
| `make clean && make` | 0 | Built `INVADERS.PRG` (20,423 bytes) and `sd.img` (64MB FAT32) | **PASS** |
| `make test` | 0 | All 8 test suites passed under `sim65` (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`) | **PASS** |
| `python3 tests/sim_e2e_test.py` | 0 | Title and Gameplay BMP frames verified in live simulator; Row 2 clean (16 px); ESC prompt clean (12 px); hiscore residue clean (16 px) | **PASS** |
| `python3 tests/test_m2_graphics_challenger.py` | 0 | Verified 55 invaders, 4 bunkers, HUD, starfield twinkle, and player tank geometry | **PASS** |

---

## 5. Integrity Check Summary

| Integrity Standard | Finding |
|---|---|
| Hardcoded test outputs in source code | None found. Authentic calculations and table operations. |
| Facade / dummy stubs | None found. Complete 65C02 implementations. |
| Bypassed core work | None found. Bus accelerator, FAT32 Kernal, and zero-page registers used legitimately. |
| Fabricated verification logs | None found. All test runs and screenshot inspections performed live. |
| Self-certifying claims | Verified independently via direct inspection and live hardware simulation. |

---

## 6. Review Verdict

**Verdict**: **APPROVE**

Milestone 5 Iteration 2 (Title Screen & High Scores Architecture) is completely verified, robust against edge cases, and ready for integration.
