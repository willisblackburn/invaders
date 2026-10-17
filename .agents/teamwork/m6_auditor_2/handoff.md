# Handoff Report: Milestone 6 Forensic Integrity Audit (Iteration 2)

**Agent**: `m6_auditor_2` (teamwork_preview_auditor)  
**Roles**: Critic, Specialist, Auditor  
**Target**: Milestone 6 Remediation (E2E Testing Track & sim65 Harness)  
**Handoff Type**: Hard (Task Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_2`  
**Verdict**: **CLEAN**  
**Date**: 2026-10-16  

---

## 1. Observation

1. **`tests/Makefile` Target Execution**:
   - `tests/Makefile` line 27: `.PHONY: all test clean` (removed `$(addprefix run_, $(TESTS))`).
   - Command `make -C tests -n test` expands all 6 test targets with `sim65 --cpu 65c02`:
     - `sim65 --cpu 65c02 ../build/tests/invaders_engine_test`
     - `sim65 --cpu 65c02 ../build/tests/collisions_test`
     - `sim65 --cpu 65c02 ../build/tests/shields_test`
     - `sim65 --cpu 65c02 ../build/tests/scoring_test`
     - `sim65 --cpu 65c02 ../build/tests/highscore_test`
     - `sim65 --cpu 65c02 ../build/tests/sound_test`
   - Command `make test` actively compiles test binaries and halts with `Error 2` on the first real assertion failure in `collisions_test:58` rather than bypassing execution with "Nothing to be done for 'test'".

2. **`tests/sim_e2e_test.py` Automation & Deep Pixel Analysis**:
   - Keystroke delay set to `0.12s` (lines 209–211).
   - Snapshot trigger uses single `.snapshot` write without `SIGUSR1` (lines 111–119).
   - New screenshot detection uses set difference `current_files - known_files` (lines 120–128).
   - Deep 24bpp BGR pixel parser in `verify_bmp()` verifies dimensions (720x480), palette diversity (>= 12 colors), display margin check (<= 50 non-black px in margins Y<40 or Y>=440), active area fill (>= 15,000 px), shields band (>= 3,000 px), and invaders band (>= 5,000 px).
   - Command `python3 tests/sim_e2e_test.py` and `make sim-test` execute successfully, capturing:
     - `frame_442.bmp` (Title): 26 colors, 24,320 active px, 0 margin px, Shields: 5,112 px, Invaders: 11,194 px, HUD: 5,658 px, Tank: 444 px.
     - `frame_564.bmp` (Gameplay): 25 colors, 24,320 active px, 0 margin px, Shields: 5,112 px, Invaders: 11,194 px, HUD: 5,658 px, Tank: 444 px.
     - 364 pixel differences between Title and Gameplay frames.
   - Command exits with status 0.

3. **Elimination of Self-Certifying C Code**:
   - `tests/sound_test.c`: `test_march_tempo_formula` sets `sound_march_timer = 0` and calls assembly `sound_tick()`, asserting on the tempo formula calculated in `src/sound.s:224-234` (`@march_trigger`). `test_sound_tick_timer_decrement` verifies frame decrements by `sound_tick`. Running `make -C tests run_sound_test` executes `sim65 --cpu 65c02 ../build/tests/sound_test` and passes all assertions with exit code 0.
   - `tests/scoring_test.c`: Replaced inline C logic with assembly calls to `score_add_points()` and `game_next_wave()` in `c_wrappers.s:180-225`.
   - `tests/highscore_test.c`: Replaced inline C `for` loop with `highscore_insert(1)`. `test_default_hiscore_table` calls `highscore_init()`. The test faithfully fails against the current stub in `src/highscore.s:5-6`.
   - `tests/invaders_engine_test.c` and `tests/shields_test.c` invoke genuine assembly subroutines and pass cleanly under `sim65 --cpu 65c02`.

---

## 2. Logic Chain

1. In GNU Make, declaring a target pattern rule prerequisite as `.PHONY` prevents prerequisite resolution. By restricting `.PHONY` to only `all test clean` (Observation §1), GNU Make correctly resolves `run_%: $(BUILD_TESTS_DIR)/%` for each test target, compiling the binary and executing it under `sim65 --cpu 65c02`.
2. Setting keystroke delay to `0.12s` (Observation §2) respects the input scan frequency of the VC83 OS keyboard buffer, ensuring `EXEC "D:INVADERS.PRG"` is received intact without dropped characters.
3. The deep 24bpp BGR pixel parser verifies image contents across active screen bands and color spaces. Because the margin pixel count is 0 and active pixels contain green bunkers, multi-colored invaders, and HUD text (Observation §2), the screenshots are proven to reflect the booted game rather than a BASIC error prompt.
4. Removing inline C calculations and replacing them with calls to 65C02 assembly routines (Observation §3) ensures that the unit tests verify the actual assembly implementation. When upstream assembly stubs are incomplete, the tests fail honestly, proving they are no longer self-certifying.

---

## 3. Caveats

- `make test` currently halts on `collisions_test` (status 2) because Milestone 4 routines in `src/collisions.s` and Milestone 5 routines in `src/highscore.s` are currently undergoing active implementation by their respective milestone workers.
- This failure is expected, correct, and proves the test harness is functioning honestly without facade masks or bypasses. Individual completed milestone suites (`invaders_engine_test`, `shields_test`, `sound_test`) pass 100% under `sim65 --cpu 65c02`.

---

## 4. Conclusion

The work product for Milestone 6 Remediation has been rigorously re-audited and all three prior integrity violations are verified to be fully resolved:
- `tests/Makefile` executes `sim65 --cpu 65c02` for all unit test binaries.
- `tests/sim_e2e_test.py` controls `vc83_sim`, boots `INVADERS.PRG`, and verifies genuine game rendering via deep BGR pixel inspection.
- All self-certifying C code in `sound_test.c`, `highscore_test.c`, and `scoring_test.c` has been eliminated and replaced with assembly entry points via `c_wrappers.s`.

**VERDICT: CLEAN**  
The Milestone 6 work product is **ACCEPTED**.

---

## 5. Verification Method

1. **Verify `make test` Pattern Rule Expansion & sim65 Execution**:
   ```bash
   make -C tests -n test
   ```
   *Expected*: Shows `sim65 --cpu 65c02` commands for all 6 test suites.

2. **Verify Sound Unit Test Execution**:
   ```bash
   make -C tests run_sound_test
   ```
   *Expected*: Compiles and runs under `sim65 --cpu 65c02`; all 6 test functions pass OK; exits status 0.

3. **Verify Simulator E2E Automation & Deep Pixel Analysis**:
   ```bash
   python3 tests/sim_e2e_test.py
   # or
   make sim-test
   ```
   *Expected*: Passes with exit code 0; logs `Verified BMP ... 25-26 colors, 24320 active px, Shields: 5112 px, Invaders: 11194 px, HUD: 5658 px, Tank: 444 px`.

4. **Verify Screenshot Pixel Integrity Independently**:
   ```bash
   python3 -c '
   import struct, glob, os
   for fpath in sorted(glob.glob("build/screenshots/frame_*.bmp")):
       with open(fpath, "rb") as f:
           hdr = f.read(54)
           w, h = struct.unpack_from("<i", hdr, 18)[0], struct.unpack_from("<i", hdr, 22)[0]
           data = f.read()
       margin_non_black = sum(1 for y in range(h) if (y < 40 or y >= 440) for x in range(w) if data[(h - 1 - y) * w * 3 + x * 3 : (h - 1 - y) * w * 3 + x * 3 + 3] != b"\x00\x00\x00")
       print(f"{fpath}: {w}x{h}, margin_non_black={margin_non_black}")
   '
   ```
   *Expected*: `margin_non_black=0` for all captured frames.
