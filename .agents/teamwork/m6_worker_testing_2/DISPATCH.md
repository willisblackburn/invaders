# DISPATCH — m6_worker_testing_2

## Identity
- Role: M6 Testing Remediation Worker
- Archetype: teamwork_preview_worker
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_2
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Exclusive Write Ownership
Implement the Milestone 6 test infrastructure remediation as designed by `m6_explorer_remediation`.

Exclusive Write Ownership:
- `tests/sim_e2e_test.py`
- `tests/Makefile`
- `tests/c_wrappers.s`
- `tests/sound_test.c`
- `tests/highscore_test.c`
- `tests/scoring_test.c`

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/handoff.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/report.md`

## Instructions
1. **Fix `tests/sim_e2e_test.py`**:
   - Increase keystroke delay to 0.12s (or 0.15s) in line 152 so `EXEC "D:INVADERS.PRG"` is never dropped by the VC83 OS keyboard buffer.
   - Eliminate double-trigger screenshot race (remove SIGUSR1, use single `.snapshot` socket command and track new screenshot by set-difference).
   - Implement deep BGR pixel inspection in `verify_bmp`:
     - Validate 24bpp 720x480 BMP geometry.
     - Validate palette color diversity: >= 12 unique colors (rejects 2-color BASIC screens).
     - Validate active non-black pixel count: >= 15,000 pixels.
     - Validate zero non-black pixels in top/bottom borders (Y < 40 and Y >= 440).
     - Validate playfield bands (bunkers >= 3,000 px, invaders >= 5,000 px, HUD >= 2,000 px, player tank >= 200 px).
2. **Fix `tests/Makefile`**:
   - Remove `$(addprefix run_, $(TESTS))` from `.PHONY:` line so GNU Make pattern rule `run_%: $(BUILD_TESTS_DIR)/%` reliably compiles and executes every test binary under `sim65 --cpu 65c02`.
3. **Eliminate All Self-Certifying C Tests**:
   - `tests/sound_test.c`: Set `game_state = 1` in `setup_sound()`, call `sound_tick()` with `sound_march_timer = 0` to exercise genuine assembly march tempo and timer logic.
   - `tests/highscore_test.c`: Remove local C seeding and shifting. Call `highscore_init` and `highscore_insert` via assembly wrappers.
   - `tests/scoring_test.c`: Export `_game_next_wave` and `_score_add_points` in `c_wrappers.s` and call them directly; remove inline C `if` math.
4. Run `python3 tests/sim_e2e_test.py` to verify simulator automation with real pixel inspection.
5. Record report in `report.md` and write `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.



## 2026-10-16T19:41:23Z
You are m6_worker_testing_2, a dedicated teamwork_preview_worker remediating Milestone 6 (E2E Testing Track Infrastructure & sim65 Harness).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_2/DISPATCH.md
Read the remediation report at: /Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/report.md
and handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/handoff.md.

Exclusive write ownership:
- tests/sim_e2e_test.py
- tests/Makefile
- tests/c_wrappers.s
- tests/sound_test.c
- tests/highscore_test.c
- tests/scoring_test.c
