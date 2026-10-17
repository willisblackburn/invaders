# Milestone 4 Iteration 2 Review & Adversarial Challenge Report

**Reviewer**: `m4_reviewer_3` (Roles: Reviewer, Critic)  
**Target**: Milestone 4 Iteration 2 (Core Gameplay Engine & Collisions Remediation)  
**Date**: 2026-10-16  
**Verdict**: **REQUEST_CHANGES**

---

## Executive Summary

Milestone 4 Iteration 2 underwent rigorous independent code inspection, verification against `PROJECT.md` and `ORIGINAL_REQUEST.md`, empirical testing under `sim65`, and full end-to-end automation testing with the live `vc83_sim` simulator.

Six of the seven remediation items have been genuinely and robustly resolved with clean 65C02 assembly implementations. Hardware sprite registers now correctly map to CEA-861 display coordinates ($40 + 2X, 40 + 2Y$), centering the player tank at physical scanline 408 and allowing player missiles to spawn at scanline 400 safely below the bunkers. Fleet descent cleanly purges Layer 2 VRAM, lowest-alive altitude calculation correctly scans living row heights, low invader bunker erosion carves overlapping 2bpp pixels in Window A ($A000), UFO destruction correctly resets `ufo_timer` to 900 frames, and `game_start_new` cleanly re-initializes all subsystems on replay.

However, adversarial stress testing and assembly code review identified a **CRITICAL NEW DEFECT** introduced during the column-selection remediation in `src/missiles.s`:
At line 188 of `src/missiles.s`, a stack restore instruction (`ply`) pulls the stacked row counter ($0 \dots 4$) into register $Y$, clobbering the previously computed invader index ($0 \dots 54$). Consequently, **every alien bomb in the game spawns at Row 0 altitude ($Y \approx 48$) and at Columns $0 \dots 4$**, completely decoupling bomb spawn positions from the living aliens that dropped them.

---

## Findings

### [Critical] Finding 1: Alien Bomb Spawn Coordinates Scrambled by Register $Y$ Stack Clobber (`ply`)
- **What**: When an alien missile slot is spawned, the spawn position $(X, Y)$ is calculated using the row counter ($0 \dots 4$) instead of the living invader's grid index ($0 \dots 54$).
- **Where**: `src/missiles.s:176–213`
- **Why this is a problem**:
  In `src/missiles.s`:
  ```assembly
          ; Scan from bottom row (4) up to row (0) for alive invader in this column
          ldy     #4
  @row_scan:
          phy                             ; Push row counter (4..0) onto stack
          lda     row_mul11_table, y
          clc
          adc     tmp1                    ; Invader index = row * 11 + col (0..54)
          tay                             ; Y = invader index
          lda     invader_alive_grid, y
          beq     @row_miss

          ; Found alive invader at index Y!
          ply                             ; <--- BUG: Pulls stacked row counter (0..4) into Y!
          ; Initialize missile slot in X
          lda     #1
          sta     im_active, x
          txa
          sta     im_type, x
          stz     im_anim_frame, x

          txa
          asl
          tax                             ; Coordinate word index (0, 2, or 4)

          ; X position: invader_pos_x[Y] + 5
          clc
          lda     invader_pos_x, y        ; <--- Indexes invader_pos_x[0..4] (Row 0, Cols 0..4)!
          adc     #5
          sta     im_x, x
          stz     im_x+1, x

          ; Y position: invader_pos_y[Y] + 8
          clc
          lda     invader_pos_y, y        ; <--- Indexes invader_pos_y[0..4] (Row 0 altitude)!
          adc     #8
          sta     im_y, x
          stz     im_y+1, x
  ```
  1. Line 179 (`phy`) pushes the row index ($Y \in [0, 4]$) to the stack.
  2. Lines 180–183 compute the actual invader index $Y = row \times 11 + col \in [0, 54]$.
  3. When an alive alien is confirmed at line 185, line 188 executes `ply` to balance the stack.
  4. `ply` pulls the stacked row counter ($0 \dots 4$) directly into register $Y$, immediately overwriting the invader index that was just computed!
  5. Lines 202 and 209 read `invader_pos_x, y` and `invader_pos_y, y`. Because $Y \in [0, 4]$, it only ever accesses indices 0, 1, 2, 3, or 4 (which are the first 5 invaders of Row 0).
  6. **Empirical impact**:
     - When Invader 54 (Row 4, Column 10) drops a bomb, the bomb spawns at $X = invader\_pos\_x[4] + 5 = 117$ (Column 4) and $Y = invader\_pos\_y[4] + 8 = 48$ (Row 0 altitude).
     - Descended invaders near the player bunkers drop bombs that appear 100+ scanlines higher at the top of the screen.
     - Bombs from the right side of the fleet (Columns 5..10) appear on the left side (Columns 0..4).
- **Suggestion**:
  Replace `ply` at line 188 with `pla`:
  ```assembly
          ; Found alive invader at index Y!
          pla                             ; Discard stacked row counter from stack, leaving Y intact
  ```
  Because lines 190–191 immediately overwrite accumulator $A$ (`lda #1; sta im_active, x`), pulling into $A$ safely discards the stack entry without modifying register $Y$, preserving the true invader index $0 \dots 54$.

---

## Remediation Item Evaluation (7 Items)

| Item | Requirement / Defect | Remediation Implementation | Verified Result | Status |
|:---|:---|:---|:---|:---|
| **1** | Hardware sprite physical screen coordinate mapping ($40+2X, 40+2Y$) | `src/graphics.s`: `update_player_sprite`, `update_ufo_sprite`, and `update_missile_sprites` map coordinates via 16-bit word writes to `S_X` and `S_Y`. | Verified in unit tests and simulator screenshots (`frame_563.bmp`). Tank centered at scanline 408 ($X=359.5$), player missile spawns at scanline 400 safely below bunkers (328..390). | **PASS** |
| **2** | Dynamic starting altitude in `graphics_init_invaders` | `src/graphics.s:390-393`: Calls `graphics_clear_layer2` and dynamically loads `lda invader_origin_y; sta tmp2`. | Waves 0..4 advance $Y$ by 8px per wave ($36, 44, 52, 60, 68$) and wrap at wave 5. Verified in `scoring_test.c` and `m4_stress_test.c`. | **PASS** |
| **3** | Fleet drop ghosting prevention on direction reversal | `src/invaders_engine.s:148-165`: `invaders_drop_and_reverse` calls `graphics_clear_layer2` and re-blits all living invaders at updated positions. | Zero ghost duplicates or stale bitmaps remain on Layer 2 VRAM upon drop. | **PASS** |
| **4** | Lowest-alive altitude detection in `invaders_check_low` | `src/invaders_engine.s:172-230`: Scans `invader_alive_grid` from index 54 down to 0, divides by 11 to obtain lowest living row, and computes $Y = invader\_origin\_y + 16 \times row$. | Accurately detects shield infiltration ($Y \ge 144 \to 1$) and tank invasion ($Y \ge 184 \to 2$) across sparse, bottom-row, and middle-row formations. | **PASS** |
| **5** | Modulo-11 column selection for alien bomb drops | `src/missiles.s:167-175`: Computes `game_frame_cnt % 11` via repeated subtraction and carry addition. | Uniformly distributes drops across all columns $0 \dots 10$. However, spawn coordinates are corrupted by `ply` at line 188 (Finding 1). | **FAIL** (Finding 1) |
| **6** | Bunker erosion by low-altitude invading aliens | `src/shields.s:386-456`: `shield_erode_low_invaders` clears overlapping bunker pixels across $12 \times 8$ footprint using `shield_clear_single_pixel`. Called in `src/game.s:103`. | Overlapping living alien at $Y=152$ erodes 24 bytes in Window A ($A000) bunker bitmap. Verified in `m4_stress_test.c:320-346`. | **PASS** |
| **7** | Mystery UFO timer reload on destruction and replay lifecycle reset | `src/collisions.s:145-148`: Reloads `ufo_timer` to 900 upon destruction. `src/game.s:160-183`: `game_start_new` resets `invader_origin_y=36`, regenerates shields via `shields_init`, and redraws formation via `graphics_init_invaders`. | UFO timer decrements from 900 to 899 without underflow to 65,535. Full replay resets all 55 aliens, bunkers, and player lives. Verified in `m4_stress_test.c`. | **PASS** |

---

## Adversarial Challenge & Stress-Testing Summary

| Challenge Dimension | Test Scenario | Expected Outcome | Observed Outcome | Status |
|:---|:---|:---|:---|:---|
| **Alien Bomb Spawn Y Coordinate** | Invader 49 (Row 4, Col 5) fires bomb | Bomb spawns at $Y = 112$ | Spawns at $Y = 48$ (Row 0 altitude) | **FAIL (Defect)** |
| **Alien Bomb Spawn X Coordinate** | Invader 54 (Row 4, Col 10) fires bomb | Bomb spawns at $X = 213$ | Spawns at $X = 117$ (Column 4) | **FAIL (Defect)** |
| **Player Tank Centering & Bounds** | Read tank coordinates in active area | Screen center $X \approx 360$, bounds $X \in [72, 616]$ | Center $X = 359.5$, scanline 408, bounds verified | **PASS** |
| **Player Missile Launch Scanline** | Fire missile from tank at $Y=184$ | Missile at scanline 400 ($40 + 180 \times 2$) below bunker bottom (390) | Scanline 400 verified, zero self-bunker collision | **PASS** |
| **UFO Respawn Lifecycle** | Shoot down active UFO | `ufo_timer` reloads to 900, decrements to 899, respawns after 900 frames | Verified 900 -> 899 -> 0 -> respawn | **PASS** |
| **Lowest-Alive Altitude Tracking** | Kill rows 0..3, leave living row 4 at $Y=184$ | `invaders_check_low()` returns 2 (Game Over) | Returns 2 verified | **PASS** |
| **Low Alien Bunker Erosion** | Invader 44 at $X=36, Y=152$ | 24 bytes in Bunker 0 bitmap eroded to 0 | Solid bytes decreased from 320 to 296, zeros confirmed | **PASS** |
| **Replay Reset from Game Over** | Restart session after game over | Bunkers restored, origin $Y=36$, 55 aliens alive | 100% state restored cleanly | **PASS** |

---

## Build and Test Verification

1. **Clean Build**:
   ```bash
   make clean && make
   ```
   Result: Exit code 0. Generates `build/INVADERS.PRG` (18,151 bytes) and `build/sd.img` (64MB FAT32).
   Verification: `python3 tools/pack_prg.py --verify build/INVADERS.PRG` passed (4 valid segments: `$00:$0800`, `$A2:$0000`, `$A3:$0000`, `$B0:$0800`).

2. **Unit Tests (`sim65`)**:
   ```bash
   make test
   ```
   Result: Exit code 0 across all 7 test suites:
   - `invaders_engine_test`: PASS
   - `collisions_test`: PASS
   - `shields_test`: PASS
   - `scoring_test`: PASS
   - `sound_test`: PASS
   - `m4_adversarial_test`: PASS
   - `m4_stress_test`: PASS

3. **End-to-End Simulator Automation**:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   Result: Exit code 0. Successfully automated simulator boot, typed `EXEC "D:INVADERS.PRG"`, captured Title screen (`frame_441.bmp`), started game with Spacebar, moved tank left/right, fired missile, captured active gameplay snapshot (`frame_563.bmp`), and returned to Title via ESC.

4. **Graphics Challenger Verification**:
   ```bash
   python3 tests/test_m2_graphics_challenger.py
   ```
   Result: Exit code 0. 55 invaders, 4 bunkers with 1,200 green pixels each, twinkling starfield, and Group 0 melded player tank at $[344, 408]$ verified.

---

## Integrity Assessment

- **Hardcoded test returns**: None detected.
- **Facade implementations**: None detected.
- **Bypassed specifications**: None detected.
- **Fabricated verification outputs**: None detected.
The work is genuine and non-trivial, but contains a severe logic regression in `src/missiles.s:188`.

---

## Verdict & Recommended Action

**Verdict**: **REQUEST_CHANGES**

**Required Action**:
In `src/missiles.s` line 188, change `ply` to `pla`:
```assembly
        ; Found alive invader at index Y!
        pla                             ; Discard stacked row index without clobbering Y
```
This single instruction fix restores register $Y$ to the genuine invader index, ensuring alien bombs drop from the correct $(X, Y)$ position of the firing invader.
