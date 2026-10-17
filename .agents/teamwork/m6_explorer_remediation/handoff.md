# Handoff Report: Milestone 6 Forensic Integrity Remediation

**Agent**: `m6_explorer_remediation` (teamwork_preview_explorer)  
**Roles**: Explorer, Investigator, Synthesizer  
**Milestone**: Milestone 6 Forensic Integrity Remediation  
**Handoff Type**: Hard (Investigation & Remediation Strategy Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **`tests/sim_e2e_test.py` Keystroke Dropping & Facade Screenshot Validation**:
   - `tests/sim_e2e_test.py` line 152: `time.sleep(0.04)` transmits keystrokes faster than the VC83 OS keyboard buffer and BASIC line input can poll them. In `m6_auditor_1/report.md:73–83`, the captured screen showed:
     ```text
     VC83 BASIC v0.11.1-7-gcbb6870e-dirty
     25327 BYTES FREE

     READY
     EXEC "D:RG"

     ERR: I/O
     ```
   - `trigger_snapshot` (`tests/sim_e2e_test.py:46–59`) wrote `.snapshot` AND sent `SIGUSR1`. Both triggered screenshot requests in `vc83_sim` (`main.cpp:48` and `vcga_device.cpp:240`), generating 2 BMPs per call. Line 194 hardcoded `prev_count = 1 if title_bmp else 0`, so `wait_for_new_screenshot` returned the second Title Screen BMP as the Gameplay BMP.
   - `verify_bmp` (`tests/sim_e2e_test.py:26–44`) only read 54 bytes to verify `b"BM"` and 720×480 dimensions. Any blank screen or BASIC error prompt passed unconditionally.
   - Empirical experiment: Running `vc83_sim` with 0.12s keystroke delay and single `.snapshot` trigger successfully booted `INVADERS.PRG`, yielding `frame_480.bmp` (Title) and `frame_603.bmp` (Gameplay). Pixel analysis revealed:
     - 24–26 unique colors across 4 VCGA layers (vs 2 colors in BASIC).
     - 24,320 non-black pixels strictly within active coordinates ($X \in [40, 680), Y \in [40, 440)$).
     - 0 non-black pixels in borders ($Y < 40$ and $Y \ge 440$).
     - 5,112 non-black pixels in shields band ($Y \in [328, 390]$) and 11,194 pixels in invaders band ($Y \in [100, 300]$).

2. **Silent Test Execution Bypass via GNU Make `.PHONY` Conflict**:
   - In `tests/Makefile` line 27: `.PHONY: all test clean $(addprefix run_, $(TESTS))`
   - Command: `make test`
   - Verbatim output:
     ```text
     /Applications/Xcode.app/Contents/Developer/usr/bin/make -C tests test
     make[1]: Nothing to be done for `test'.
     ```
   - Exit code: 0.
   - GNU Make ignores pattern rules (`run_%: $(BUILD_TESTS_DIR)/%`) for targets declared `.PHONY`.
   - Empirical experiment: Removing `$(addprefix run_, $(TESTS))` from line 27 (or using an explicit `$(eval)` macro) causes `make test` to expand all 6 test executions under `sim65 --cpu 65c02`.

3. **Self-Certifying C Unit Tests**:
   - `tests/sound_test.c:51,56,61,66`: `test_march_tempo_formula` assigned `(invaders_alive_cnt > 4) ? invaders_alive_cnt : 4` in C without calling `sound_tick`.
   - `tests/sound_test.c:114–133`: `test_sound_tick_timer_decrement` failed because `setup_sound` left `game_state = 0` (Title), but `src/sound.s:212` requires `game_state == 1` to decrement the march timer.
   - `tests/highscore_test.c:44–60`: `test_default_hiscore_table` populated `hiscore_table` via local C function `seed_canonical_table()` without calling `highscore_init`.
   - `tests/highscore_test.c:98–110`: `test_highscore_insertion_and_shift` shifted array elements using a manual C `for` loop without calling `highscore_insert`.
   - `tests/scoring_test.c:100–103`: `test_bonus_life_awarded_at_1500` used a C `if` statement to increment `player_lives` and set `bonus_life_awarded`.
   - `tests/scoring_test.c:135–138, 151–154`: `test_wave_progression` and `test_wave_wrap_after_5_waves` computed wave advances and modulo wrapping inline in C rather than invoking `game_next_wave` in `src/game.s:50`.

---

## 2. Logic Chain

1. **Keystroke & Visual Inspection Remediation (Observation §1)**:
   Pacing keystrokes at $\ge 0.12\text{s}$ eliminates character dropping, allowing the OS loader to boot `INVADERS.PRG`. Eliminating `SIGUSR1` and tracking screenshot files by set-difference eliminates the double-trigger race condition. Inspecting 24bpp BGR pixels for palette diversity ($\ge 12$ unique colors), clean borders ($Y < 40$ has 0 px), and functional band geometry (bunkers $\ge 3,000$ px, invaders $\ge 5,000$ px) prevents facade validation and reliably detects unbooted BASIC error screens.

2. **Makefile Rule Remediation (Observation §2)**:
   In GNU Make, pattern rules do not apply to targets declared `.PHONY`. Removing `$(addprefix run_, $(TESTS))` from `.PHONY` (matching `vc83basic/Makefile`) allows GNU Make to match `run_%: $(BUILD_TESTS_DIR)/%`. `make test` will reliably build and execute every test binary under `sim65 --cpu 65c02` and propagate failure exit codes.

3. **Eliminating Self-Certifying Tests (Observation §3)**:
   - In `sound_test.c`, setting `game_state = 1` and calling `sound_tick()` with `sound_march_timer = 0` triggers `@march_trigger` in `src/sound.s:224`, exercising the authentic assembly tempo calculation and timer decrements.
   - In `highscore_test.c`, calling `highscore_init()` and `highscore_insert(1)` exercises the actual assembly routines exported via `c_wrappers.s`.
   - In `scoring_test.c`, exporting `_game_next_wave` and `_score_add_points` in `c_wrappers.s` and calling them directly from C tests replaces all inline C logic with genuine 65C02 assembly routines.

---

## 3. Caveats

- Downstream assembly stubs for Milestone 4 (e.g. `invaders_kill`, `collision_player_missile_vs_invaders`) and Milestone 5 (`highscore_init`, `highscore_insert`) are not yet implemented. Tests invoking these stubs will genuinely fail under `sim65`, which is the intended behavior of an uncompromised test harness until the implementing workers complete those milestones.
- In `sim_e2e_test.py`, the simulator process requires approximately 3.0s after sending `EXEC "D:INVADERS.PRG"` to unpack all 4 binary segments into VRAM and RAM on typical host CPU environments.

---

## 4. Conclusion

The Milestone 6 test infrastructure defects have been fully diagnosed and an actionable, empirically validated remediation strategy has been produced:
1. `tests/sim_e2e_test.py`: Pacing set to $\ge 0.12\text{s}$, single `.snapshot` trigger, and deep BGR pixel inspection for palette diversity ($\ge 12$ colors), non-black active pixels ($\ge 15,000$), bunker shields ($\ge 3,000$), and invaders ($\ge 5,000$).
2. `tests/Makefile`: Remove `run_%` targets from `.PHONY` to enable automatic compilation and execution under `sim65 --cpu 65c02`.
3. `tests/*_test.c`: Eliminate all 5 self-certifying tests in `sound_test.c`, `highscore_test.c`, and `scoring_test.c`, replacing inline C logic with calls to genuine assembly routines (`sound_tick`, `highscore_init`, `highscore_insert`, `game_next_wave`, and `score_add_points`).

Full implementation specifications and code diffs are documented in `/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/report.md`.

---

## 5. Verification Method

1. **Verify `make test` Pattern Matching**:
   Inspect `tests/Makefile` to confirm `.PHONY: all test clean` does not contain `run_%`. Run dry-run:
   ```bash
   make -n test
   ```
   *Expected*: Emits commands running `sim65 --cpu 65c02` for all 6 test targets.

2. **Verify E2E Keystroke Pacing and BMP Content Inspection**:
   Run the end-to-end simulator test:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   *Expected*: Connects to `vc83_sim`, types `EXEC "D:INVADERS.PRG"`, captures `frame_*.bmp`, validates $\ge 12$ colors and $\ge 15,000$ active pixels, starts game, fires missile, captures second gameplay frame, and exits 0.

3. **Verify Elimination of Inline C Test Logic**:
   Inspect `tests/sound_test.c:44–68`, `tests/highscore_test.c:38–61, 90–128`, and `tests/scoring_test.c:86–116, 118–158`.
   Confirm 0 inline C algorithms remain and all assertions test outputs of assembly functions via `c_wrappers.s`.
