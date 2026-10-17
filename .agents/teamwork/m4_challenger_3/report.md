# Empirical Adversarial Challenge Report — Milestone 4 Iteration 3 Remediation

**Challenger**: `m4_challenger_3`  
**Date**: 2026-10-16  
**Target Build**: Milestone 4 Iteration 3 Remediation (`build/INVADERS.PRG`, `build/sd.img`)  
**Verdict**: **APPROVE**  

---

## 1. Challenge Summary

**Overall risk assessment**: **LOW**

All reported defects and user playtesting feedback have been rigorously investigated, empirically challenged with custom adversarial test harnesses and oracles, and verified to be genuinely resolved:
1. **Alien Bomb Spawn Coordinates (`src/missiles.s`)**: Verified that replacing `ply` with `pla` at line 188 preserves register $Y$ ($0 \dots 54$), eliminating the clobbering bug where bomb coordinates defaulted to Row 0. Verified bottom-up drop scanning across all 55 combinations (5 rows $\times$ 11 columns).
2. **Authentic Rippling Invader Drop (`src/invaders_engine.s`)**: Verified elimination of `invaders_drop_and_reverse` bulk fleet drops and Layer 2 clears. Confirmed that aliens drop individually by 8px on their own turn during the drop pass, preserving relative spacing and toggling animation once per pass.
3. **Missile Visual Alignment & 2px Hitbox Math (`src/graphics.s`, `src/collisions.s`, `src/shields.s`)**: Verified hardware sprite $S_X$ offset $(\text{ACTIVE\_X} - 6) + 2X = 34 + 2X$ perfectly centers the 2px visible missile shaft. Exhaustive coordinate sweeps confirmed exact interval overlap matching theoretical oracles across Invaders (13 hit positions), UFO (17 hit positions), Tank (17 hit positions), and Mid-air Missiles (3 hit positions).

---

## 2. Empirical Verification Results

### 2.1. Standard Unit Test Suites under `sim65` (`make test`)
All 7 unit test suites pass cleanly with exit code 0:
- `invaders_engine_test`: **PASS** (10 tests: cursor stepping, skipping dead aliens, edge hit detection, rippling drop pass, low-altitude invasion).
- `collisions_test`: **PASS** (12 tests: player missile vs invader, UFO, tank, mid-air collisions, shields, plus 2px width boundary tests).
- `shields_test`: **PASS** (4 tests: 2bpp bunker bitmap initialization, solid pixel checks, upward & downward crater erosion).
- `scoring_test`: **PASS** (6 tests: 10/20/30 pts, UFO 50/100/150/300 pts, 1,500 bonus life award, wave wrap).
- `sound_test`: **PASS** (6 tests: VCSS registers, 4-note march tempo scaling, laser sweep, UFO warble, noise explosions).
- `m4_adversarial_test`: **PASS** (3 tests: Row 4 tank invasion Game Over, modulo-11 column distribution across 256 frames, missile launch scanline).
- `m4_stress_test`: **PASS** (5 tests: sprite mapping, lowest-alive altitude tracking, alien bomb coordinates $Y=112, X=213$, bunker erosion, wave descent replay reset).

### 2.2. Live Simulator Automation Verification
- **End-to-End Game Flow (`python3 tests/sim_e2e_test.py`)**:
  - Command: `python3 tests/sim_e2e_test.py`
  - Exit code: 0
  - Verified booting simulator, sending `EXEC "D:INVADERS.PRG"`, verifying Title Screen snapshot (`frame_442.bmp`), starting game with SPACE, moving left/right, firing missile, capturing active gameplay snapshot (`frame_564.bmp`), returning via ESC.
- **Graphics Specification Verification (`python3 tests/test_m2_graphics_challenger.py`)**:
  - Command: `python3 tests/test_m2_graphics_challenger.py`
  - Exit code: 0
  - Verified centered 640×400 active area (0 border violations), starfield Palette 3 rotation across frames, HUD glyphs, 4 green bunkers (1,200 solid pixels each), 55 alive invaders in 11×5 grid, player tank centered at $X=359.5$, scanline 408 with Group 0 sprite melding.

---

## 3. Independent Adversarial Stress Testing (`tests/m4_challenger_harness.c`)

To empirically challenge assumptions, edge cases, and boundary limits, an independent stress harness was written and executed under `sim65`:

### 3.1. Sparse Formation & Rippling Drop Invariance
- **Checkerboard Formation**:
  - Created alternating alive/dead grid (28 alive, 27 dead).
  - Armed edge hit reversal.
  - Stepped through the entire drop pass: every alive alien dropped by exactly 8px on its turn while intermediate unstepped aliens remained at their prior altitude.
  - At the end of the pass, `invader_drop_request` reset to 0, and subsequent steps moved horizontally without vertical drop.
- **Single Alien Formation**:
  - Tested lone survivor at index 54 (bottom-right).
  - Hit right edge at $X=241$, reversed direction to left, dropped 8px to $Y=108$, and continued stepping left.
- **Formation Geometry Invariance**:
  - Stepped full formation through 3 full passes (165 steps).
  - Asserted that horizontal column spacing remained strictly 16px and vertical row spacing remained strictly 16px. Zero formation distortion or skewing observed.

### 3.2. Exhaustive Alien Bomb Bottom-Up Scanning Oracle
- Tested all 11 columns $c \in [0, 10]$ and all rows $r \in [4, 0]$ (55 distinct scenarios).
- For every $(r, c)$ where row $r$ was the lowest alive invader:
  - Asserted `im_active[0] == 1`.
  - Asserted `im_x[0] == invader_pos_x[r * 11 + c] + 5`.
  - Asserted `im_y[0] == invader_pos_y[r * 11 + c] + 8`.
- For every column where all 5 rows were dead:
  - Asserted `im_active[0] == 0`.
  - Asserted `im_reload_timer == 15`.
- 100% pass across all 55 alive cases and 11 all-dead column cases.

### 3.3. Exhaustive 2D Hitbox Coordinate Sweeps vs Mathematical Oracles
Swept missile coordinates across full ranges against fixed targets to verify exact hit/miss boundary sets:
1. **Player Missile vs Invader** (Target at $X=100$, width 12: $100 \dots 111$):
   - Missile shaft at $X \dots X + 1$.
   - Theoretical overlap interval: $X \in [99, 111]$ (13 discrete integer positions).
   - Swept $X \in [80, 130]$: exactly 13 hits in $[99, 111]$, 38 misses. 100% match.
2. **Player Missile vs UFO** (Target at $X=100$, width 16: $100 \dots 115$):
   - Theoretical overlap interval: $X \in [99, 115]$ (17 discrete integer positions).
   - Swept $X \in [80, 130]$: exactly 17 hits in $[99, 115]$, 34 misses. 100% match.
3. **Alien Bomb vs Player Tank** (Target at $X=100$, width 16: $100 \dots 115$):
   - Theoretical overlap interval: $X \in [99, 115]$ (17 discrete integer positions).
   - Swept $X \in [80, 130]$: exactly 17 hits in $[99, 115]$, 34 misses. 100% match.
4. **Missile vs Missile Mid-Air** (Player missile at $X=100$, shaft $100 \dots 101$):
   - Bomb shaft at $X \dots X + 1$.
   - Theoretical overlap interval: $X \in [99, 101]$ (3 discrete integer positions).
   - Swept $X \in [90, 110]$: exactly 3 hits in $[99, 101]$, 18 misses. 100% match.

### 3.4. Hardware Sprite Boundary Mapping Safety
- Tested missile positions $X \in \{0, 1, 16, 100, 240, 288, 319\}$.
- Read hardware register $S_X$ from VCGA sprite memory (`$D100 + 8 \times 8$).
- Verified $S_X == 34 + 2X$ across all coordinates.
- Confirmed no integer underflow at $X=0$ ($S_X=34 \ge 0$) and no overflow at $X=319$ ($S_X=672 < 720$).

---

## 4. Stress Test Results Summary

| Scenario | Expected Behavior | Actual Behavior | Result |
|---|---|---|---|
| Alien Bomb Col 10 Row 4 Spawn | $X=213, Y=112$ | $X=213, Y=112$ | **PASS** |
| Alien Bomb All Rows Scanning (55 tests) | Bottom-up lowest alive alien $(X+5, Y+8)$ | Exact $(X+5, Y+8)$ for all 55 cells | **PASS** |
| All-Dead Column Bomb Scan | $im\_active=0, reload=15$ | $im\_active=0, reload=15$ | **PASS** |
| Rippling Drop Pass (Invader 0 vs 1) | Invader 0 drops 8px; Invader 1 unshifted | Invader 0 drops 8px; Invader 1 unshifted | **PASS** |
| Rippling Drop Pass (Invader 1 step) | Invader 1 drops 8px | Invader 1 drops 8px | **PASS** |
| Drop Pass Completion & Arming | $drop\_request=0$ on wrap; no drop next pass | $drop\_request=0$; subsequent pass $Y$ unchanged | **PASS** |
| Sparse Checkerboard Formation Drop | Alive drop on turn; dead skipped; no skew | All 28 drop on turn; spacing preserved | **PASS** |
| Single Alien Edge Bounce & Drop | Hits edge, flips dir, drops 8px alone | Steps 241 -> reverses -> drops 8px -> steps left | **PASS** |
| Invader Hitbox Sweep (12px target) | Hits iff $X \in [99, 111]$ (13 hits) | Hits iff $X \in [99, 111]$ (13 hits) | **PASS** |
| UFO Hitbox Sweep (16px target) | Hits iff $X \in [99, 115]$ (17 hits) | Hits iff $X \in [99, 115]$ (17 hits) | **PASS** |
| Tank Hitbox Sweep (16px target) | Hits iff $X \in [99, 115]$ (17 hits) | Hits iff $X \in [99, 115]$ (17 hits) | **PASS** |
| Mid-Air Missile Sweep (2px target) | Hits iff $X \in [99, 101]$ (3 hits) | Hits iff $X \in [99, 101]$ (3 hits) | **PASS** |
| Hardware Sprite $S_X$ Range Safety | $S_X = 34 + 2X \in [0, 720)$ for $X \in [0, 319]$ | $S_X \in [34, 672]$, no underflow/overflow | **PASS** |
| Live Simulator E2E Flow | Boot, EXEC, Title, Space, Move, Fire, ESC | Exits 0, valid BMP snapshots | **PASS** |
| Live Graphics Specification | 720x480, 4 bunkers, 55 invaders, centered tank | Exits 0, all criteria verified | **PASS** |

---

## 5. Unchallenged Areas
- **FPGA Hardware Deployment**: Tested against the official VC83 software simulator (`vc83_sim`) with cycle-accurate timing and automation rather than physical Spartan-7 FPGA hardware, per project instructions.

---

## 6. Final Recommendation

**Verdict**: **APPROVE**  
Milestone 4 Iteration 3 Remediation is completely sound, fully verified, and ready for release.
