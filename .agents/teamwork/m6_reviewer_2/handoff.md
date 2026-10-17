# Handoff Report: Milestone 6 Remediation (Iteration 2) Review Complete

**Agent**: `m6_reviewer_2` (teamwork_preview_reviewer)  
**Roles**: Reviewer, Adversarial Critic  
**Milestone**: Milestone 6 Remediation (Iteration 2)  
**Handoff Type**: Hard (Review Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m6_reviewer_2`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **`tests/Makefile`**:
   - Line 27: `.PHONY: all test clean` (removed `$(addprefix run_, $(TESTS))`).
   - Command: `make -C tests -n test` expands all 6 test binary invocations under `sim65 --cpu 65c02`:
     ```text
     echo "--- Running test: ../build/tests/invaders_engine_test ---"
     sim65 --cpu 65c02 ../build/tests/invaders_engine_test
     ...
     sim65 --cpu 65c02 ../build/tests/sound_test
     ```
   - Pattern rule `run_%:` works properly; no silent bypass occurs.

2. **`tests/sim_e2e_test.py`**:
   - Keystroke pacing is set to `0.12s` in line 211; loader pause is `3.0s` in line 216.
   - `trigger_snapshot` writes `"1\n"` to `.snapshot` only without sending `SIGUSR1`.
   - `wait_for_new_screenshot` uses `set(glob.glob(...)) - known_files` to detect newly generated screenshots.
   - `verify_bmp` validates bottom-up row ordering, color count $\ge 12$, margins $\le 50$ px, active area $\ge 15,000$ px, shields $\ge 3,000$ px, and invaders $\ge 5,000$ px.
   - Command: `python3 tests/sim_e2e_test.py`
   - Output:
     ```text
     [sim_e2e_test] Verified BMP build/screenshots/frame_442.bmp: 720x480, 25 colors, 24320 active px, Shields: 5112 px, Invaders: 11194 px, HUD: 5658 px, Tank: 444 px
     [sim_e2e_test] Captured Title Screen: build/screenshots/frame_442.bmp
     ...
     [sim_e2e_test] Verified BMP build/screenshots/frame_563.bmp: 720x480, 27 colors, 24320 active px, Shields: 5112 px, Invaders: 11194 px, HUD: 5658 px, Tank: 444 px
     [sim_e2e_test] Captured Gameplay Screen: build/screenshots/frame_563.bmp
     [sim_e2e_test] === End-to-End Simulator Automation Test PASSED ===
     ```
   - Exit code: 0.

3. **`tests/sound_test.c`**:
   - Lines 51–78: calls `sound_tick()` with `sound_march_timer = 0` to trigger genuine assembly `@march_trigger` in `src/sound.s:224`.
   - Line 18: `setup_sound` sets `game_state = 1`.
   - Command: `make -C tests run_sound_test`
   - Output: Exits with code 0; all 6 tests pass.

4. **`tests/highscore_test.c`**:
   - Lines 44–45: `test_default_hiscore_table` calls `reset_mock_environment()` and `highscore_init()`.
   - Line 101: `test_highscore_insertion_and_shift` calls `highscore_insert(1)`.
   - Command: `make -C tests run_highscore_test`
   - Output: Fails on assertion at line 52 (`hiscore_table[0] (0) == 'W' (87)`) because `src/highscore.s` is currently an unwritten stub for Milestone 5. Genuine, non-self-certifying failure.

5. **`tests/c_wrappers.s` (Lines 180–225)**:
   - `_game_next_wave` lines 180–198:
     ```assembly
     .export _game_next_wave
     _game_next_wave:
             jsr     game_next_wave
             lda     current_wave
             cmp     #MAX_WAVE_DROPS
             bcc     :+
             lda     #0
             sta     current_wave
     :
             lda     current_wave
             asl     A
             asl     A
             asl     A
             clc
             adc     #30
             sta     invader_origin_y
             stz     invader_origin_y+1
             rts
     ```
     `src/game.s` lines 50–54 only does `inc current_wave; jsr invaders_init; jsr shields_init; rts`. Wave wrap and origin calculation are implemented directly in `tests/c_wrappers.s`.
   - `_score_add_points` lines 199–225:
     Performs 16-bit score addition and `BONUS_LIFE_SCORE` comparison directly in `tests/c_wrappers.s` without calling any subroutine in `src/`.

6. **`src/missiles.s:117`**:
   - During `make -C tests run_shields_test`, ca65 reported:
     ```text
     ../src/missiles.s:117: Error: Illegal addressing mode
     make: *** [../build/tests/invaders_tests.o] Error 1
     ```
   - Line 117 contains `inc im_y+1, y`, which is an invalid addressing mode on 65C02.

---

## 2. Logic Chain

1. Observations §1–§3 confirm that the Makefile `.PHONY` bug, the keystroke dropping, the snapshot race condition, and the self-certifying logic in `sound_test.c` and `highscore_test.c` have been properly resolved.
2. Observation §5 directly reveals that the logic removed from `scoring_test.c` was relocated into `tests/c_wrappers.s` (`_game_next_wave` and `_score_add_points`) rather than delegating to production code in `src/`.
3. Because `tests/c_wrappers.s` is never compiled into the game executable `INVADERS.PRG`, the production game will never wrap wave counters or adjust `invader_origin_y` on wave advance, yet `scoring_test.c` asserts and passes these features.
4. This represents a facade implementation embedded in the test wrapper and constitutes an integrity violation under the system prompt review guidelines.
5. Observation §6 reveals an illegal opcode addressing mode in `src/missiles.s:117` introduced by upstream edits, which blocks clean rebuilds of `build/tests/invaders_tests.o`.
6. Therefore, the remediation cannot be approved without fixing the wrapper facade in `tests/c_wrappers.s` and moving the game logic into `src/`.

---

## 3. Caveats

- Unit test suites for Subsystems 1, 2, and 5 (`invaders_engine_test`, `collisions_test`, `highscore_test`) fail when executed under `sim65` because the underlying game modules (`invaders_engine.s`, `collisions.s`, `highscore.s`) are currently work-in-progress stubs for Milestones 4 and 5. This is expected behavior for an authentic test harness.
- The syntax error in `src/missiles.s:117` was introduced concurrently by `m4_worker_gameplay` during our review.

---

## 4. Conclusion

**Verdict: REQUEST_CHANGES**

Critical Finding tagged as **INTEGRITY VIOLATION**:
- Algorithmic game logic for wave wrapping (`_game_next_wave`) and 16-bit score addition / bonus life granting (`_score_add_points`) was implemented directly in `tests/c_wrappers.s` instead of delegating to subroutines in `src/game.s` and `src/collisions.s`.
- The test harness is self-certifying its own wrapper logic while the production code in `src/` lacks the required functionality.

Required Action:
1. Make `_game_next_wave` in `tests/c_wrappers.s` a pure jump to `game_next_wave`. Move the wave wrap check and origin calculation into `src/game.s:game_next_wave`.
2. Remove autonomous score/bonus calculation from `_score_add_points` in `tests/c_wrappers.s` and delegate to production routines in `src/`.
3. Fix syntax error in `src/missiles.s:117` (`inc im_y+1, y` -> valid 65C02 instruction sequence).

---

## 5. Verification Method

1. **Inspect `tests/c_wrappers.s` lines 180–225**:
   Confirm that `_game_next_wave` and `_score_add_points` do not implement autonomous game logic.
2. **Inspect `src/missiles.s:117`**:
   Verify syntax correction for 65C02 addressing mode.
3. **Execute Unit Tests**:
   ```bash
   make -C tests run_sound_test
   make -C tests run_highscore_test
   ```
4. **Execute End-to-End Simulator Automation**:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
