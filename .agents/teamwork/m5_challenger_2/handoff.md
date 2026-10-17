# Handoff Report: Milestone 5 Iteration 2 Challenger Verification

**Agent**: `m5_challenger_2` (Empirical Challenger)  
**Date**: 2026-10-16T22:18:30Z  
**Verdict**: **APPROVE**

---

## 1. Observation

1. **Unit Test Execution (`sim65`)**:
   - Command: `make test`
   - Result: All 8 test suites passed with exit code 0 under `sim65 --cpu 65c02`:
     - `build/tests/invaders_engine_test` (7 passed)
     - `build/tests/collisions_test` (14 passed)
     - `build/tests/shields_test` (6 passed)
     - `build/tests/scoring_test` (6 passed)
     - `build/tests/sound_test` (7 passed)
     - `build/tests/highscore_test` (10 passed)
     - `build/tests/m4_adversarial_test` (4 passed)
     - `build/tests/m4_stress_test` (5 passed)

2. **Empirical Stress Harness Execution**:
   - Created `tests/m5_challenger_stress_test.c` and compiled with `cl65 --cpu 65c02 -t sim6502 -C tests/sim6502.cfg`.
   - Executed under `sim65 --cpu 65c02 build/tests/m5_challenger_stress_test`:
     - `test_m5_hiscore_comprehensive`:
       - Exact ties with ranks 0..8 verified: older score maintains seniority; tied score placed immediately below.
       - Tie with rank 9 returns `$FF` / `-1` (does not qualify).
       - Extreme boundaries: 0 (fails), 999 (fails), 1001 (qualifies at 9), 65534 (qualifies at 0), 65535 (qualifies at 0).
       - Identical scores table (10x 5000): 5001 qualifies at rank 0; 5000 fails; 4999 fails.
       - Guard buffer after `hiscore_table` (byte 50): 16 bytes of `$AA` canary completely unperturbed after downward shift.
       - Out of range insert (`rank >= 10`) rejected safely.
     - `test_m5_reverse_cursor_and_ripple_drop`:
       - `invader_cursor` decrements from 54 down to 0.
       - Dead row 4 (44..54) correctly skipped, processing invader 43 next.
       - During drop pass, all 11 invaders of Row 4 (54..44) dropped by 8px before Row 3 (43..33) started dropping.
       - When cursor wrapped below 0 (`< 0` / `$FF`), cursor reset to 54, `invader_drop_request` cleared to 0, and `invader_anim_frame` toggled.
     - `test_m5_low_altitude_detection`:
       - Y=143 returns 0 (safe).
       - Y=144 (`SHIELD_TOP_Y`) returns 1 (shields).
       - Y=183 returns 1 (shields).
       - Y=184 (`TANK_LOGICAL_Y`) returns 2 (Game Over).

3. **Layer 0 Clearing and Framebuffer Verification (`vc83_sim`)**:
   - `python3 tests/sim_e2e_test.py`: Exit code 0.
     - Title frame `build/screenshots/frame_441.bmp`:
       - Row 2: 16 active px (clean starfield; was 5,108 px corrupt countdown in Iteration 1).
       - Row 3: 2,376 active px ("* SPACE INVADERS *").
       - Row 21: 2,380 active px ("ESC TO EXIT TO BASIC").
     - Gameplay frame `build/screenshots/frame_578.bmp`:
       - Rows 0, 1: HUD headers and scores intact (3,428 px and 2,524 px).
       - Row 3: 16 active px (clean starfield, title header cleanly erased).
       - Rows 14..18: 16 active px each (clean starfield, High Score table cleanly erased).
       - Row 21: 16 active px (clean starfield, ESC prompt cleanly erased).
       - Row 24: 2,096 active px (Lives mini-tanks and CREDIT 00 intact).
   - `python3 tests/test_m5_challenger.py`: Exit code 0 after addressing false-positive bounding box conflict with Layer 1 shields and Layer 2 invaders.
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0.

---

## 2. Logic Chain

1. *From Observation 1 & 2 (`src/highscore.s`)*: In `highscore_check`, when comparing scores, `beq @next_rank` (line 183) guarantees that equal scores step to the next rank rather than taking the current entry's position. This ensures exact arcade seniority: ties place below the existing score, and tying rank 9 fails to qualify because no lower rank exists. In `highscore_insert`, the shift loop copies backwards from index 44 to 49, guaranteeing that byte 50 ($0432) is never written, preventing memory corruption.
2. *From Observation 2 (`src/invaders_engine.s`)*: Initializing `invader_cursor = 54` and scanning downward via `dex` ensures bottom-to-top traversal. In `invaders_step_one`, an alive invader drops by 8px before moving horizontally. Because Row 4 (indices 44..54) is processed before Row 3 (indices 33..43), lower invaders vacate their grid cells before upper invaders move into them, eliminating sprite clipping and overwriting.
3. *From Observation 3 (`src/title.s` lines 820–866)*: In `clear_l0_rows`, loading `ldx #TILE_SPACE` ($20) prior to the loop and writing via `stx DST_DATA_INC` ensures that only clean space characters are written to VRAM. The countdown decrement uses accumulator `A` and `tmp1:tmp1+1`, preserving `X` across all iterations. Because the row calculation `(end_row - start_row + 1) * 40` matches the exact tile range, rows 2..23 are cleared while HUD rows 0, 1 and lives row 24 remain unperturbed.

---

## 3. Caveats

- In `tests/test_m5_challenger.py`, the initial test harness used `send_cmd("keypress space")` which produced transient pulses (<1 microsecond) that the 60 Hz hardware keyboard polling matrix missed. Updating the test automation to `keydown`/`keyup` pairs (0.2s hold) aligns with hardware keyboard matrix polling.
- Bounding box checks in integration tests must account for the multi-layer VCGA compositor, where Layer 1 shields and Layer 2 invaders shine through transparent Layer 0 spaces.

---

## 4. Conclusion

Milestone 5 Iteration 2 satisfies all architectural and functional requirements.
- High score table sorting, qualification, ties, bounds, and persistence are 100% correct.
- Reverse cursor drop (54 down to 0) operates with proper ripple sequencing without overwriting lower invaders.
- Layer 0 row clearing is verified clean: no corruption, no countdown residue, and pristine HUD preservation.

**Final Verdict**: **APPROVE**

---

## 5. Verification Method

To independently verify:
```bash
# 1. Clean build
make clean && make

# 2. Run all 8 sim65 unit test suites
make test

# 3. Run M5 challenger stress harness
cl65 -c --cpu 65c02 -t sim6502 -C tests/sim6502.cfg -I tests -o build/tests/m5_challenger_stress_test.o tests/m5_challenger_stress_test.c
cl65 --cpu 65c02 -t sim6502 -C tests/sim6502.cfg -o build/tests/m5_challenger_stress_test build/tests/m5_challenger_stress_test.o build/tests/invaders_tests.o
sim65 --cpu 65c02 build/tests/m5_challenger_stress_test

# 4. Run end-to-end simulator verification
python3 tests/sim_e2e_test.py
python3 tests/test_m5_challenger.py
python3 tests/test_m2_graphics_challenger.py
```
All commands must terminate with exit code 0.
