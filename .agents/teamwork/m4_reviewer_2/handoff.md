# Handoff Report: Milestone 4 Review (Controls & Entities)

**Agent**: `m4_reviewer_2`  
**Role**: Reviewer & Adversarial Critic  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Build & Test Suite Execution**:
   - `make clean && make`: Built cleanly with code size $1D71 (7,537 bytes), produced valid 17,803-byte `INVADERS.PRG` and 64MB FAT32 `sd.img`.
   - `make -C tests ../build/tests/sound_test && sim65 --cpu 65c02 build/tests/sound_test`: PASSED (100% assertions OK).
   - `make -C tests ../build/tests/collisions_test && sim65 --cpu 65c02 build/tests/collisions_test`: PASSED (100% assertions OK).
   - `make -C tests ../build/tests/shields_test && sim65 --cpu 65c02 build/tests/shields_test`: PASSED (100% assertions OK).
   - `make -C tests ../build/tests/scoring_test && sim65 --cpu 65c02 build/tests/scoring_test`: PASSED (100% assertions OK).
   - `make -C tests ../build/tests/invaders_engine_test && sim65 --cpu 65c02 build/tests/invaders_engine_test`: PASSED (100% assertions OK).
   - `python3 tests/sim_e2e_test.py`: PASSED (Connected to `vc83_sim` automation socket, executed Title boot, Spacebar start, left/right tank motion, missile launch, and ESC return).
   - `python3 tests/test_m2_graphics_challenger.py`: PASSED (All graphics and player tank geometry checks passed).

2. **Source Code Observations**:
   - In `src/ufo.s:41-43`, when the UFO spawns, `ufo_timer` is zero.
   - In `src/collisions.s:140-143`, when player missile destroys the UFO:
     ```assembly
     stz p_missile_active
     stz ufo_active
     jsr sfx_stop_ufo
     ```
     `ufo_timer` is not reset. On the next frame, `src/ufo.s:33-40` decrements `ufo_timer` from 0, resulting in underflow to `$FFFF` (65,535 frames = 18.2 minutes lockout).
   - In `src/missiles.s:170`, the alien bomb column picker executes `lda game_frame_cnt; and #$07; cmp #11; bcc :+; sbc #11; : sta tmp1`. Because `game_frame_cnt & $07` yields only values in `0..7`, columns 8, 9, and 10 are never selected.
   - In `src/graphics.s:391-392`, `graphics_init_invaders` initializes row position with `lda #36; sta tmp2`, ignoring `invader_origin_y` computed during `game_next_wave`.
   - In `src/invaders_engine.s:153-170`, `invaders_check_low` compares `invader_origin_y` (Row 0) against `SHIELD_TOP_Y` and `TANK_LOGICAL_Y`, neglecting the 64-pixel depth of the formation.
   - In `src/player.s:49-54`, only Spacebar (`$D08B:5`) is polled for missile firing; Shift is not checked.

---

## 2. Logic Chain

1. From Observation 1, the implementation is authentic 65C02 assembly running on real simulator hardware and `sim65`; no integrity violations or fake tests exist.
2. From Observation 2 (item 2), destroying a UFO causes `ufo_timer` to underflow to 65,535 frames, completely breaking periodic UFO appearances for the rest of any normal playthrough.
3. From Observation 2 (item 3), restricting the column randomizer to `0..7` permanently disables bomb drops from the 3 rightmost invader columns, altering gameplay mechanics and creating a safe haven.
4. From Observation 2 (item 4), hardcoding `lda #36` in `graphics_init_invaders` prevents the formation from starting 8 pixels lower on waves 1 through 4, breaking Requirement R3 on the simulator display.
5. From Observation 2 (item 5), checking `invader_origin_y` instead of the lowest alive row allows bottom-row invaders to descend 64 pixels past the player tank before triggering Game Over.
6. Therefore, while core framework and architecture are strong, these defects prevent approval until corrected.

---

## 3. Caveats

- Milestone 5 (`src/highscore.s` and `src/title.s`) was excluded from this review as it is assigned to the M5 worker.
- Unit tests under `sim65` passed because the unit test cases targeted the individual subroutines within their specific test assertions and did not test multi-minute UFO respawn loops or column 8–10 bomb drop distributions.

---

## 4. Conclusion

**Verdict: REQUEST_CHANGES**

Milestone 4 cannot be approved in its current state due to 1 Critical and 3 Major functional defects:
1. **Critical**: Reset `ufo_timer` to 900 upon UFO destruction in `src/collisions.s`.
2. **Major**: Change `and #$07` to `and #$0F` in `src/missiles.s:170` to enable bomb drops from columns 8–10.
3. **Major**: Load `invader_origin_y` instead of `#36` in `src/graphics.s:391` so wave progression visually and physically lowers the fleet.
4. **Major**: Adjust `invaders_check_low` in `src/invaders_engine.s` to account for formation height.
5. **Minor**: Add Shift key polling in `src/player.s`.

Detailed technical documentation and diff suggestions are provided in `report.md`.

---

## 5. Verification Method

To verify the defects:
1. **UFO Underflow**: Inspect `src/collisions.s:140` and observe `ufo_timer` is untouched; trace into `src/ufo.s:34-40` with `ufo_timer == 0`.
2. **Column Picker**: Trace `src/missiles.s:170`: `(X & 0x07)` has range `[0, 7]`, never producing column 8, 9, or 10.
3. **Wave Lowering**: Inspect `src/graphics.s:391` where `lda #36` is hardcoded regardless of `current_wave`.
4. **Altitude Check**: Trace `invaders_check_low` in `src/invaders_engine.s:156` where `invader_origin_y` is compared to `TANK_LOGICAL_Y` (180), while Row 4 is at `invader_origin_y + 64`.
