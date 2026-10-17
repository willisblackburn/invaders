# Handoff Report — Milestone 4 Iteration 3 Adversarial Testing

**Agent**: `m4_challenger_3`  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m4_challenger_3`  
**Date**: 2026-10-16  
**Type**: Hard (Task Complete)  
**Verdict**: **APPROVE**  

---

## 1. Observation

Direct observations and command outputs from codebase inspection, test execution, and adversarial challenge harnesses:

1. **Alien Bomb Spawn Index (`src/missiles.s:188`)**:
   - In `src/missiles.s`, line 188 now executes `pla` instead of `ply`.
   - In `tests/m4_stress_test.c`:
     ```
     [CHALLENGE REMEDIATED] Alien bomb spawned at Y=112 (Row 4 altitude), expected Y=112 (Row 4 altitude)!
     m4_stress_test.c:224: assert im_y[0] (112, $70) == invader_pos_y[49] + 8 (112, $70): OK
     [CHALLENGE REMEDIATED] Column 10 alien bomb spawned at X=213 (Column 10), expected X=213 (Column 10)!
     m4_stress_test.c:234: assert im_x[0] (213, $D5) == invader_pos_x[54] + 5 (213, $D5): OK
     ```
   - In `tests/m4_challenger_harness.c`:
     All 55 combinations of $(row, col)$ for $col \in [0, 10]$ and lowest alive $row \in [0, 4]$ verified to drop bombs at $X = \text{invader\_pos\_x}[row \times 11 + col] + 5$ and $Y = \text{invader\_pos\_y}[row \times 11 + col] + 8$. Dead columns verified to spawn no bombs and set `im_reload_timer = 15`.

2. **Invader Formation Rippling Drop Mechanics (`src/invaders_engine.s`)**:
   - `invaders_drop_and_reverse` has been completely removed; Layer 2 VRAM is never wiped during edge reversal.
   - Cursor wrapping triggers `invaders_handle_wrap`, toggling `invader_anim_frame` once per pass and arming `invader_drop_request = 1` if `invader_edge_hit != 0`.
   - In `tests/invaders_engine_test.c` (`test_invaders_rippling_drop_pass`):
     ```
     invaders_engine_test.c:148: assert invader_pos_y[0] (48, $30) == orig_y0 + 8 (48, $30): OK
     invaders_engine_test.c:149: assert invader_pos_y[1] (40, $28) == orig_y1 (40, $28): OK
     invaders_engine_test.c:153: assert invader_pos_y[1] (48, $30) == orig_y1 + 8 (48, $30): OK
     ```
   - In `tests/m4_challenger_harness.c`:
     - Checkerboard fleet (28 alive, 27 dead) verified: each alive alien dropped on its turn; dead aliens skipped; pass completed with zero distortion.
     - Single alien at index 54 tested: bounced at right edge ($X=241$), dropped 8px ($Y=108$), stepped left.
     - Geometry invariance across 3 passes: inter-column spacing remained exactly 16px; inter-row spacing remained exactly 16px.

3. **Missile Visual Sprite Offset & 2px Hitbox Math (`src/graphics.s`, `src/collisions.s`, `src/shields.s`)**:
   - In `src/graphics.s` (lines 908, 971), hardware sprite $S_X$ calculation uses `adc #<(ACTIVE_X - 6)`, shifting the sprite left by 6 screen pixels (3 logical pixels): $S_X = 34 + 2X$.
   - Columns 3..4 of the 8x8 sprite tile land at active display coordinates $\text{ACTIVE\_X} + 2X$ and $\text{ACTIVE\_X} + 2(X+1)$.
   - In `tests/collisions_test.c`:
     Boundary hits and misses confirmed for 12px invaders, 16px UFO, 16px player tank, mid-air missiles, and 2bpp shields.
   - In `tests/m4_challenger_harness.c`:
     - Exhaustive $X$ coordinate sweeps against mathematical oracles:
       - 12px invader: 13 hits in $[99, 111]$, 38 misses. 100% oracle match.
       - 16px UFO: 17 hits in $[99, 115]$, 34 misses. 100% oracle match.
       - 16px player tank: 17 hits in $[99, 115]$, 34 misses. 100% oracle match.
       - 2px mid-air missile: 3 hits in $[99, 101]$, 18 misses. 100% oracle match.
     - Hardware sprite $S_X$ range safety: verified $S_X \in [34, 672] \subset [0, 720)$ for $X \in [0, 319]$.

4. **Suite and Simulator Verification**:
   - `make clean && make`: Exit code 0, generated valid multi-segment `build/INVADERS.PRG` (18,196 bytes) and `build/sd.img` (64MB FAT32).
   - `make test`: Exit code 0 across all 7 unit test suites under `sim65`.
   - `python3 tests/sim_e2e_test.py`: Exit code 0, verified Title screen (`frame_442.bmp`) and active Gameplay snapshot (`frame_564.bmp`).
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0, verified 640×400 geometry, starfield twinkling, HUD, bunkers, 55 invaders, and centered player tank.

---

## 2. Logic Chain

1. **Alien Bomb Coordinates (Observation 1)**:
   - In `src/missiles.s`, when scanning bottom-up for an alive alien, row counter $Y \in [0, 4]$ is pushed (`phy`) before index calculation $Y = row \times 11 + col$.
   - Executing `pla` instead of `ply` upon finding an alive invader pops the row counter into $A$ (which is immediately overwritten by `lda #1`), leaving register $Y$ with the authentic invader index $0 \dots 54$.
   - Subsequent coordinate reads `invader_pos_x, y` and `invader_pos_y, y` reference the exact invader that fired.
   - Empirically confirmed by `m4_stress_test` ($Y=112, X=213$) and `m4_challenger_harness` across all 55 grid cells.

2. **Rippling Invader Drop Mechanics (Observation 2)**:
   - Authentic arcade gameplay requires one invader step per frame and individual dropping during edge reversal.
   - By eliminating bulk drops, Layer 2 VRAM is never wiped.
   - When the cursor wraps, `invaders_handle_wrap` toggles `invader_anim_frame` and sets `invader_drop_request = 1` if an edge was reached.
   - Each alive alien steps individually in `invaders_step_one`: erases at current pos, drops 8px if `invader_drop_request == 1`, steps horizontally by $\pm 2$px, and blits at updated pos.
   - Empirically confirmed by unit tests (invader 0 drops while invader 1 remains at old Y) and stress tests across checkerboard, single alien, and multi-pass formations.

3. **Missile Visual Alignment & Hitbox Overlap (Observation 3)**:
   - 8x8 sprite tiles place the visible 2px shaft at tile columns 3..4.
   - Offsetting sprite $S_X$ by $-6$ screen pixels ($34 + 2X$) places columns 3..4 at active screen positions matching logical coordinates $X$ and $X+1$.
   - Updating collision checks to test interval overlap $[X, X+1]$ against target hitboxes eliminates missed grazing hits and aligns visual appearance with collision physics.
   - Empirically confirmed by exhaustive coordinate sweeps matching theoretical mathematical oracles with 100% precision.

---

## 3. Caveats

No caveats. All remediation requirements and playtesting feedback have been directly implemented in 65C02 assembly and verified across unit, integration, and live simulator automation environments.

---

## 4. Conclusion

**Verdict**: **APPROVE**  
Milestone 4 Iteration 3 Remediation is verified to be robust, authentic, and defect-free. All acceptance criteria and user playtesting requirements are met.

---

## 5. Verification Method

To independently verify the results:

1. Clean build and packaging:
   ```bash
   make clean && make
   ```
   *Expected*: Exit code 0, creates `build/INVADERS.PRG` (18,196 bytes) and `build/sd.img`.

2. Execute all 7 standard unit test suites under `sim65`:
   ```bash
   make test
   ```
   *Expected*: Exit code 0, all 7 suites pass.

3. Execute empirical challenger stress harness under `sim65`:
   ```bash
   cl65 --cpu 65c02 -t sim6502 -C tests/sim6502.cfg -I tests -o build/tests/m4_challenger_harness tests/m4_challenger_harness.c build/tests/invaders_tests.o && sim65 --cpu 65c02 build/tests/m4_challenger_harness
   ```
   *Expected*: Exit code 0, 100% pass across checkerboard drops, 55-cell bomb scan, and exhaustive hitbox sweeps.

4. Execute live simulator automation:
   ```bash
   python3 tests/sim_e2e_test.py
   python3 tests/test_m2_graphics_challenger.py
   ```
   *Expected*: Exit code 0 for both scripts.
