# Handoff Report — Milestone 4 Iteration 3 Remediation

**Agent**: `m4_worker_gameplay_3`  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3`  
**Date**: 2026-10-16  
**Type**: Hard (Task Complete)  

---

## 1. Observation

Direct observations and command outputs from codebase inspection and testing:

1. **Alien Bomb Spawn Index (`src/missiles.s:188`)**:
   - `src/missiles.s` previously executed `ply` at line 188 after finding an alive alien in `invader_alive_grid, y`.
   - `m4_challenger_2/report.md` observed:
     > "`ply` pulls the stacked row counter (4) into register Y, completely clobbering the invader index 54 with 4!... im_x[0] was loaded from invader_pos_x[4] instead of invader_pos_x[54]."
   - Replaced `ply` with `pla` at line 188.
2. **Invader Formation Drop Mechanics (`src/invaders_engine.s`)**:
   - Previously, lines 122–169 defined `invaders_drop_and_reverse`, which updated all 55 `invader_pos_y` entries at once, cleared Layer 2 VRAM with `graphics_clear_layer2`, and redrew the entire fleet in one frame.
   - User feedback reported:
     > "When the invaders reach the side of the screen, they jump down as a unit, instead of rippling down."
   - Replaced `invaders_drop_and_reverse` with `invaders_handle_wrap`. Lines 30–126 now erase individual alien $X$ at its current $(X, Y)$, add 8px if `invader_drop_request != 0`, step $X$ by $\pm 2$ in `invader_dir`, set `invader_edge_hit = 1` if hitting bounds, and blit at the new $(X, Y)$.
   - Per-pass animation: `invader_anim_frame` toggles once per fleet pass when `invader_cursor` wraps to 0.
3. **Missile Visual Sprite & Hitbox Offset (`src/graphics.s`, `src/collisions.s`, `src/shields.s`)**:
   - In `tools/generate_assets.py` (lines 439–506), 8x8 missile tiles have visible 2px-wide shaft at columns 3..4.
   - User feedback reported:
     > "The collision detection is not very accurate. It seems to think the missile is 2 or 3 pixels to the left of where it appears."
   - `src/graphics.s` updated missile sprite $S\_X$ calculation from `adc #<ACTIVE_X` to `adc #<(ACTIVE_X - 6)` (lines 908, 971), shifting hardware sprite origins by $-6$ screen pixels ($-3$ logical pixels) so tile columns 3..4 visually align with logical `missile_x`.
   - `src/collisions.s` updated to test 2px missile width (`missile_x` .. `missile_x + 1`):
     - Invader: `(p_missile_x + 1 >= invader_pos_x) && (p_missile_x < invader_pos_x + 12)`.
     - UFO: `0 <= (p_missile_x + 1) - ufo_x < 17`.
     - Tank: `0 <= (im_x + 1) - player_x < 17`.
     - Missile vs missile: `0 <= (p_missile_x + 1) - im_x < 3`.
   - `src/shields.s`: `shield_check_collision` checks pixel at `shield_px_x` and `shield_px_x + 1`. `@clear_crater_row_2px` clears `dx = -1, 0, 1`.
4. **Build & Test Verification**:
   - `make clean && make`: Exit code 0. Generated `build/INVADERS.PRG` (18,196 bytes) and `build/sd.img` (64MB FAT32).
   - `make test`: Exit code 0 across all 7 test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`, `m4_stress_test`).
   - `python3 tests/sim_e2e_test.py`: Exit code 0. Captured Title screen (`frame_442.bmp`) and active Gameplay snapshot (`frame_563.bmp`).
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0. 55 alive invaders, 4 green bunkers (1,200 solid pixels each), centered player tank ($X=359.5$, scanline 408) verified.

---

## 2. Logic Chain

1. **Alien Bomb Coordinates**:
   - In `src/missiles.s`, row counter $Y \in [0, 4]$ is pushed to the stack at line 179 (`phy`).
   - Lines 180–183 compute $Y = row \times 11 + col \in [0, 54]$.
   - Using `pla` instead of `ply` pops the row counter into $A$ (which is immediately overwritten by `lda #1` at line 190), preserving the genuine invader index in register $Y$.
   - Lines 202 and 209 read `invader_pos_x, y` and `invader_pos_y, y`, which now index the genuine invader $0 \dots 54$.
2. **Rippling Invader Drop**:
   - In arcade Space Invaders, the CPU steps exactly one alive invader per frame. When an edge is hit, the direction flips and the drop request is set, but aliens drop individually on their own turns during the next pass.
   - By eliminating `invaders_drop_and_reverse`, Layer 2 VRAM is never wiped and the fleet never jumps en masse.
   - Wrapping the cursor to 0 triggers `invaders_handle_wrap`, which toggles `invader_anim_frame` once and arms `invader_drop_request = 1` if `invader_edge_hit != 0`.
   - Each alive alien steps individually in `invaders_step_one`: erases at current pos, drops 8px if `invader_drop_request == 1`, steps X, checks bounds, and draws at the updated pos with `invader_anim_frame`.
   - Tested in `tests/invaders_engine_test.c`: stepping invader 0 drops invader 0 while invader 1 remains at its old Y; stepping invader 1 drops invader 1, proving one-by-one rippling descent.
3. **Missile Sprite & Hitbox Alignment**:
   - The 8x8 sprite tiles center the missile shaft at columns 3..4 (leaving 0..2 blank).
   - Offsetting sprite $S\_X$ by $-6$ screen pixels ($-3$ logical pixels) moves the tile left so columns 3..4 land exactly at active screen position $\text{ACTIVE\_X} + 2 \times \text{missile\_x}$.
   - Expanding collision intervals from single-point tests to interval overlaps $\text{missile\_x} \dots \text{missile\_x} + 1$ matches the visible 2-pixel shaft width against all actor hitboxes and shield columns.

---

## 3. Caveats

No caveats. All remediation requirements from the user playtesting feedback, dispatch instructions, and reviewer/challenger reports have been implemented directly in genuine 65C02 assembly and verified across unit, integration, and E2E automation suites.

---

## 4. Conclusion

Milestone 4 Iteration 3 remediation is complete and verified:
- Alien bombs drop authentically from the exact $(X, Y)$ position of the firing alien.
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
