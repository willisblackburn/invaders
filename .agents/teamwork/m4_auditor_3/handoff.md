# Handoff Report — Milestone 4 Iteration 3 Remediation Forensic Audit

**Agent**: `m4_auditor_3`  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m4_auditor_3`  
**Date**: 2026-10-16  
**Type**: Hard (Task Complete)  
**Verdict**: **CLEAN**

---

## 1. Observation

Direct observations from source code inspection, build, packaging verification, sim65 unit test execution, and live simulator automation:

1. **Rippling Invader Drop (`src/invaders_engine.s:30-154`)**:
   - `invaders_drop_and_reverse` has been completely deleted.
   - Cursor wrapping triggers `invaders_handle_wrap` (lines 124–154), which toggles `invader_anim_frame` once per pass.
   - If `invader_edge_hit != 0`, `invaders_handle_wrap` sets `invader_drop_request = 1`, flips `invader_dir`, clears `invader_edge_hit = 0`, and increments `invader_origin_y` by `INVADER_DROP_PX` (8).
   - In `invaders_step_one` (lines 53–121), the single alive invader $X$ is erased at its current $(X, Y)$, drops 8px if `invader_drop_request == 1`, steps $X$ by $\pm 2$ in `invader_dir`, checks edge bounds, and blits at the new position with `invader_anim_frame`.
   - Zero bulk formation drops and zero Layer 2 VRAM clears occur.

2. **Missile Visual Sprite & Hitbox Offset (`src/graphics.s`, `src/collisions.s`, `src/shields.s`, `src/missiles.s`)**:
   - In `src/graphics.s:908, 971`, sprite $S\_X$ calculation for Sprite 8 (player missile) and Sprites 9..11 (alien bombs) is offset by $-6$ screen pixels: `adc #<(ACTIVE_X - 6)` ($S\_X = 34 + 2X$). Because 8x8 sprite tiles center the 2px missile shaft at tile columns 3..4 (+6 screen pixels from tile left edge), the visible missile shaft lands exactly at screen coordinate $\text{ACTIVE\_X} + 2X$, aligning with logical coordinates.
   - Player missile fires from `player_x + 7` (`src/missiles.s:42`), centered on the 16px player tank cannon barrel.
   - In `src/collisions.s:43-70, 122-142, 300-320, 371-391`, collision bounding boxes test the full 2px width ($X \dots X+1$):
     - Invader: `(p_missile_x + 1 >= invader_pos_x) && (p_missile_x < invader_pos_x + 12)`.
     - UFO: $0 \le (p\_missile\_x + 1) - ufo\_x < 17$.
     - Player tank: $0 \le (im\_x + 1) - player\_x < 17$.
     - Missile vs missile: $0 \le (p\_missile\_x + 1) - im\_x < 3$.
   - In `src/shields.s:139-158`, `shield_check_collision` checks pixel at `shield_px_x` and if empty, checks `shield_px_x + 1`. In lines 296–326, `@clear_crater_row_2px` clears `dx = -1, 0, 1`.

3. **Alien Bomb Column Spawn Preservation (`src/missiles.s:188`)**:
   - `pla` replaces `ply` upon finding an alive invader in the column scan, discarding the stacked row counter from the hardware stack into $A$ (which is immediately overwritten by `lda #1`) while leaving register $Y$ holding the authentic invader index $0 \dots 54$.
   - Coordinates read from `invader_pos_x, y` and `invader_pos_y, y` genuinely reflect the firing alien.

4. **Build, Test, and Runtime Verification**:
   - `make clean && make`: Exit code 0, 0 warnings. Generates `build/INVADERS.PRG` (18,196 bytes) and `build/sd.img` (64MB FAT32).
   - `python3 tools/pack_prg.py --verify build/INVADERS.PRG`: Exit code 0. Valid 4-segment binary ($00:$0800, $A2:$0000, $A3:$0000, $B0:$0800).
   - `make test`: All 7 test suites under `sim65` pass with exit code 0.
   - `python3 tests/sim_e2e_test.py`: Exit code 0. Full automation flow succeeds, Title screen and Gameplay screen snapshots verified.
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0. All critical graphics specifications verified.

---

## 2. Logic Chain

1. Ground truth user constraints in `ORIGINAL_REQUEST.md` (Integrity Mode: `demo`) require authentic 65C02 assembly implementation of Space Invaders, with specific follow-up playtesting mandates:
   - Invaders must ripple down one-by-one at screen edges without bulk dropping or clearing Layer 2 VRAM.
   - Missile sprites and hitboxes must align with the visible 2-pixel wide missile shaft.
   - Alien bombs must spawn from the genuine coordinates of the firing alien.
2. Direct inspection of `src/invaders_engine.s` confirms that bulk fleet loops and `graphics_clear_layer2` calls have been eliminated. Each alive alien is stepped, checked, and dropped individually on its own frame, reproducing authentic arcade behavior.
3. Direct inspection of `src/graphics.s`, `src/collisions.s`, `src/shields.s`, and `src/missiles.s` confirms that sprite hardware offsets and 2-pixel interval arithmetic are implemented authentically without stubs or facade return values.
4. Static analysis across all files confirmed zero hardcoded test returns, zero dummy stubs, zero pre-populated log artifacts, and zero unauthorized third-party delegations.
5. All test suites under `sim65` and live simulator automation in `vc83_sim` run authentically and pass with exit code 0.
6. Therefore, the implementation is genuine and complete, warranting an unconditional verdict of **CLEAN**.

---

## 3. Caveats

No caveats. All remediation requirements and adversarial stress points have been empirically verified across static source analysis, compilation, packaging verification, unit tests, and live simulator automation.

---

## 4. Conclusion

**Verdict**: **CLEAN**

Milestone 4 Iteration 3 Remediation satisfies all functional requirements and integrity constraints. The codebase is clean, authentic, robust, and ready for production milestone sign-off.

---

## 5. Verification Method

To independently reproduce the audit verification:

1. Clean build and packaging verification:
   ```bash
   make clean && make
   python3 tools/pack_prg.py --inspect build/INVADERS.PRG
   ```
   *Expected*: Exit code 0, 4-segment PRG (18,196 bytes) and 64MB FAT32 `sd.img`.

2. Execute all 7 unit test suites under `sim65`:
   ```bash
   make test
   ```
   *Expected*: Exit code 0 across `invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`, and `m4_stress_test`.

3. Execute end-to-end simulator automation:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   *Expected*: Exit code 0, verifying Title Screen and Active Gameplay screen snapshots in `vc83_sim`.

4. Execute graphics challenger verification:
   ```bash
   python3 tests/test_m2_graphics_challenger.py
   ```
   *Expected*: Exit code 0, confirming screen geometry, starfield, HUD, bunkers, 55 invaders, and centered tank.
