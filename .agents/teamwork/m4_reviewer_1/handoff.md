# Handoff Report: Milestone 4 (Core Gameplay Engine & Collisions) Review

## 1. Observation
1. **Build and Unit Test Execution**:
   - `make clean && make`: Succeeded with exit code 0, generated valid 17,803-byte `INVADERS.PRG` and 64MB FAT32 `sd.img`.
   - `sim65 build/tests/invaders_engine_test`: Exit code 0, 100% assertions passed.
   - `sim65 build/tests/collisions_test`: Exit code 0, 100% assertions passed.
   - `sim65 build/tests/shields_test`: Exit code 0, 100% assertions passed.
   - `sim65 build/tests/scoring_test`: Exit code 0, 100% assertions passed.
   - `sim65 build/tests/sound_test`: Exit code 0, 100% assertions passed.
   - `python3 tests/sim_e2e_test.py`: Exit code 0, verified basic boot, title screen, player tank movement, and laser firing.
2. **Static Code Inspection & Trace Analysis**:
   - `src/invaders_engine.s:153-171`: `invaders_check_low` compares `invader_origin_y` (the Row 0 anchor, starting at $Y=36$) directly against `TANK_LOGICAL_Y` (184) and `SHIELD_TOP_Y` (144). The 55 invaders span 5 rows with 16px vertical pitch, meaning Row 4 is at `invader_origin_y + 64`. When Row 4 penetrates shields ($Y=144$) or tank ($Y=184$), `invader_origin_y` is only 80 and 120 respectively, returning 0 (safe). `tests/invaders_engine_test.c:120-136` merely overrides `invader_origin_y` to test values without testing living grid invaders.
   - `src/invaders_engine.s:123-149` vs `src/graphics.s:670-675`: `invaders_drop_and_reverse` updates `invader_pos_y, y` by 8 in memory before stepping. When `invaders_step_one` steps each invader, `blit_invader` erases at the already-updated `invader_pos_y, x`, leaving the graphic at the previous $Y$ position permanently visible on Layer 2 VRAM as a ghost duplicate.
   - `src/game.s:94-105`: If `invaders_check_low` returns 1 (shields level), `cmp #2; bne @check_player_status` ignores it completely. There is zero shield erosion code for invading aliens.
   - `src/graphics.s:389-405`: `graphics_init_invaders` hardcodes `lda #36; sta tmp2`, ignoring `invader_origin_y` and `current_wave`. Waves 1..4 always start at $Y=36$. `tests/scoring_test.c` only tests the memory scalar `invader_origin_y` because `graphics_init_invaders` was compiled out under `.ifndef __TEST__`.
   - `src/game.s:146-167`: Restarting from Game Over calls `game_start_new`, which never re-initializes shields (`shields_init`) or invader bitmaps (`graphics_init_invaders`), leaving game 2 corrupted.
   - `src/missiles.s:169-174`: `lda game_frame_cnt; and #$07` restricts alien bomb column selection to 0..7, so columns 8, 9, 10 can never fire.
   - `src/invaders_engine.s:185-194`: `invaders_kill` erases invaders with blanks immediately, never showing the invader explosion frame required by R3.

## 2. Logic Chain
1. From Observation 2.1, `invaders_check_low` is a facade implementation that does not check the lowest alive invader as claimed. Row 4 invaders will walk through bunkers and player tanks without triggering Game Over.
2. From Observation 2.2, bulk updating `invader_pos_y` before individual erase steps causes `blit_invader` to erase at $Y+8$, creating visible ghost clones of the entire fleet upon every edge drop.
3. From Observation 2.3, requirement R3 and Feature 31 ("Invaders reaching shield level erode the shields") were completely bypassed.
4. From Observation 2.4, wave lowering by 8px per wave was bypassed in production graphics code while masked by a test that only asserted against a zero-page variable.
5. Under integrity rules, facade implementations, bypassed specifications, and self-certifying tests that conceal production defects constitute integrity violations that mandate a verdict of `REQUEST_CHANGES`.

## 3. Caveats
- Subsystem 5 (High Score table persistence and entry screen) was out of scope for Milestone 4 and is properly assigned to Milestone 5.
- The 2bpp bunker bitmap collision and crater carving logic in `src/shields.s`, hitbox collision detection in `src/collisions.s`, and VCSS sound sequencing remain solid and well-architected.

## 4. Conclusion
**Verdict**: **REQUEST_CHANGES**

Milestone 4 cannot be approved in its current state. The implementation contains critical integrity violations (facade implementation in altitude checking, bypassed invader shield erosion), game-breaking graphical ghosting on fleet drops, wave progression lowering failures, and game-over replay lifecycle corruption. See `report.md` for full breakdown and suggested fixes.

## 5. Verification Method
To independently verify the identified defects:
1. **Altitude & Facade Test**:
   Examine `src/invaders_engine.s:153-171`. Notice `invaders_check_low` checks `invader_origin_y` against `TANK_LOGICAL_Y` (184). In a game where Row 4 is alive at $Y=184$, `invader_origin_y` is only 120, so `invaders_check_low` returns 0.
2. **Drop Ghosting Defect**:
   Examine `invaders_drop_and_reverse` in `src/invaders_engine.s:140-143` (adds 8 to `invader_pos_y`) and `blit_invader` in `src/graphics.s:675` (erases at `invader_pos_y`). Because `invader_pos_y` was already updated, erase occurs at $Y+8$, never clearing $Y$.
3. **Wave Progression Bug**:
   Examine `src/graphics.s:391`: `lda #36; sta tmp2`. Compare with `src/game.s:193`: `sta invader_origin_y`. The graphics blit ignores `invader_origin_y` completely.
4. **Replay Corruption**:
   Examine `game_start_new` in `src/game.s:153-167`. Observe the absence of `shields_init` and `graphics_init_invaders`.
