# Handoff Report — Milestone 4 Iteration 3 Remediation Review

**Agent**: `m4_reviewer_4`  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4`  
**Date**: 2026-10-16  
**Type**: Hard (Task Complete)  
**Verdict**: **APPROVE**  

---

## 1. Observation

Direct observations from independent codebase inspection and test executions:

1. **Alien Bomb Spawn Fix (`src/missiles.s:188`)**:
   - `src/missiles.s` line 188 executes:
     ```assembly
             ; Found alive invader at index Y!
             pla                             ; Discard saved row counter, leaving genuine invader index in Y
     ```
   - Preceding line 179 executed `phy` (pushing row counter $Y \in [0, 4]$). Lines 180–183 computed invader index $Y = row \times 11 + col$.
   - `pla` pops into $A$ without modifying register $Y$. Lines 202 and 209 read `invader_pos_x, y` and `invader_pos_y, y` with $Y \in [0, 54]$.
   - In `tests/m4_stress_test.c`:
     `assert im_y[0] (112, $70) == invader_pos_y[49] + 8 (112, $70): OK`
     `assert im_x[0] (213, $D5) == invader_pos_x[54] + 5 (213, $D5): OK`
2. **Authentic Rippling Invader Drop (`src/invaders_engine.s`)**:
   - Bulk drop function `invaders_drop_and_reverse` and bulk Layer 2 clearing during gameplay have been completely removed.
   - `invaders_handle_wrap` (lines 124–154) toggles `invader_anim_frame` once per pass. When `invader_edge_hit != 0`, it reverses `invader_dir`, arms `invader_drop_request = 1`, and clears `invader_edge_hit = 0`.
   - `invaders_step_one` (lines 30–121) erases alien $X$ at $(pos\_x[X], pos\_y[X])$, adds `INVADER_DROP_PX` (8) to `invader_pos_y, x` if `invader_drop_request == 1`, steps $X$ by $\pm 2$, and blits at the new coordinates.
   - In `tests/invaders_engine_test.c` (`test_invaders_rippling_drop_pass`):
     Invader 0 dropped by 8px while Invader 1 remained at its original $Y$; on the next step, Invader 1 dropped by 8px.
3. **Missile Visual Sprite Offset (`src/graphics.s`)**:
   - Lines 908 and 971 compute missile sprite $S\_X$ as:
     `adc #<(ACTIVE_X - 6)`
     With `ACTIVE_X = 40`, $S\_X = 34 + 2X$.
   - The visible 2-pixel shaft at tile columns 3..4 (+6 screen pixels) renders at:
     $$S\_X + 6 = 34 + 2X + 6 = 40 + 2X = \text{ACTIVE\_X} + 2X$$
   - In `tests/m4_stress_test.c`:
     `assert get_sprite_x(8) (352, $160) == 352 (352, $160): OK`
     `assert get_sprite_x(9) (130, $82) == 130 (130, $82): OK`
4. **2px Hitbox Collision Checks (`src/collisions.s`, `src/shields.s`)**:
   - In `src/collisions.s`:
     - Invaders: `(p_missile_x < invader_pos_x + 12) && (p_missile_x + 1 >= invader_pos_x)`
     - UFO: `0 <= (p_missile_x + 1) - ufo_x < 17`
     - Tank: `0 <= (im_x + 1) - player_x < 17`
     - Mid-air: `0 <= (p_missile_x + 1) - im_x < 3` and $|dy| \le 4$
   - In `src/shields.s`:
     `shield_check_collision` checks `shield_px_x` and `shield_px_x + 1`. `@clear_crater_row_2px` clears $dx \in [-1, 1]$.
   - `tests/collisions_test.c`: All 12 collision tests passed.
5. **Execution Results**:
   - `make clean && make`: Exit code 0, generated `build/INVADERS.PRG` (18,196 bytes) and `build/sd.img`.
   - `make test`: Exit code 0 across all 7 test suites under `sim65`.
   - `python3 tests/sim_e2e_test.py`: Exit code 0, verified snapshots `frame_441.bmp` and `frame_563.bmp`.
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0, verified 55 invaders, 4 bunkers (1,200 green px each), starfield, and player tank.

---

## 2. Logic Chain

1. **Alien Bomb Fix**:
   - Observation 1 demonstrates that `pla` at `src/missiles.s:188` safely pops the row counter into $A$ while leaving register $Y$ untouched.
   - Therefore, $Y$ contains the authentic invader index $0 \dots 54$.
   - Lines 202 and 209 index `invader_pos_x, y` and `invader_pos_y, y` accurately, ensuring bombs spawn directly from the firing alien.
2. **Rippling Invader Drop**:
   - Observation 2 demonstrates that bulk fleet updates and Layer 2 clearing were removed.
   - When an edge collision occurs, `invader_drop_request = 1` is armed for the next pass.
   - During the drop pass, each alive invader drops 8px on its individual step.
   - Therefore, the formation descends in a rippling wave across the fleet, exactly resolving the user playtesting issue.
3. **Missile Visual Alignment**:
   - Observation 3 shows that offset $S\_X = (\text{ACTIVE\_X} - 6) + 2X$ moves the sprite 6 screen pixels (3 logical pixels) to the left.
   - Because the 2px shaft is centered at tile columns 3..4 ($+6$ screen pixels), the shaft renders precisely at screen logical coordinate $X$.
   - This directly resolves the 3-pixel visual discrepancy reported in user playtesting feedback.
4. **2px Hitbox Collisions**:
   - Observation 4 shows that all collision bounding checks span $[\text{missile\_x}, \text{missile\_x} + 1]$.
   - Both pixel columns are checked against bunker bitmaps in `src/shields.s`, preventing lasers from slipping through gaps.
5. **Integrity & Verification**:
   - Observation 5 confirms clean builds, 100% unit test passes, live simulator automation, and screenshot validation with zero integrity violations.

---

## 3. Caveats

No caveats. All remediation requirements from user playtesting feedback and prior challenge reports have been implemented directly in genuine 65C02 assembly and verified across unit, integration, and E2E automation suites.

---

## 4. Conclusion

**Verdict: APPROVE**

Milestone 4 Iteration 3 Remediation is complete, correct, and robust:
- Alien bombs drop authentically from the exact $(X, Y)$ coordinates of the firing alien.
- Invaders drop one-by-one in an authentic rippling wave without fleet jumping or VRAM wipes.
- Animation frames toggle once per pass across the fleet.
- Missile sprites and hitboxes are aligned to the true visible 2px shaft coordinates.
- All unit, integration, and end-to-end simulator tests pass with exit code 0.

---

## 5. Verification Method

To independently verify the implementation:

1. Clean build of PRG and FAT32 SD disk image:
   ```bash
   make clean && make
   ```
   *Expected*: Exit code 0, generates valid multi-segment `build/INVADERS.PRG` and `build/sd.img`.

2. Execute all 7 unit test suites under `sim65`:
   ```bash
   make test
   ```
   *Expected*: Exit code 0, all 7 suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`, `m4_stress_test`) pass.

3. Execute end-to-end simulator automation:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   *Expected*: Exit code 0, verified Title Screen and active Gameplay screen snapshots with player tank, bunkers, invaders, and HUD.

4. Execute graphics challenger verification:
   ```bash
   python3 tests/test_m2_graphics_challenger.py
   ```
   *Expected*: Exit code 0, all critical graphics specifications verified.
