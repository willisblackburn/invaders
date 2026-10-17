# DISPATCH — m6_explorer_remediation

## Identity
- Role: M6 Testing Remediation Explorer
- Archetype: teamwork_preview_explorer
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission
Investigate and design a comprehensive remediation strategy for the three integrity violations identified during the Milestone 6 Forensic Integrity Audit.

You MUST read the full audit evidence report at:
`/Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/report.md`
and the auditor handoff at:
`/Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/handoff.md`

Read also:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/TEST_INFRA.md`
- `/Users/wboyce/git/invaders/TEST_READY.md`

## The Three Integrity Violations to Remediate

1. **`tests/sim_e2e_test.py` Keystroke Dropping & Facade Screenshot Validation**:
   - Keystroke pacing (0.04s) causes the VC83 OS keyboard buffer to drop characters, typing `EXEC "D:RG"` and failing with `ERR: I/O` in BASIC.
   - `verify_bmp()` only checks the 54-byte BMP header for `BM` magic and 720x480 resolution, ignoring pixels, colors, and HUD text.
   - Strategy needed: Increase keystroke delay (>= 0.12s), verify game launch, and implement genuine visual verification (bunker pixels, invader formation, HUD text, non-black active display, detection of BASIC error strings).

2. **Silent Non-Execution of Unit Tests via `make test`**:
   - `tests/Makefile` declared `$(addprefix run_, $(TESTS))` as `.PHONY`, preventing GNU Make from matching pattern rule `run_%: $(BUILD_TESTS_DIR)/%`. `make test` outputs `Nothing to be done for 'test'` and exits 0.
   - Strategy needed: Restructure `tests/Makefile` with explicit target dependencies or non-phony prerequisites so `make test` actively compiles and runs every test binary under `sim65 --cpu 65c02`.

3. **Self-Certifying C Unit Tests**:
   - `scoring_test.c`: `test_bonus_life_awarded_at_1500`, `test_wave_progression`, `test_wave_wrap_after_5_waves` execute algorithm logic inline in C rather than calling assembly routines.
   - `highscore_test.c`: `test_default_hiscore_table` and `test_highscore_insertion_and_shift` populate and shift tables using inline C code rather than calling `highscore_init` or `highscore_insert`.
   - `sound_test.c`: `test_march_tempo_formula` calculates tempo using inline C ternary expression rather than calling `sound_tick`.
   - Strategy needed: Design clean assembly wrappers and real entry-point calls for all tests. Note which assembly functions exist now (e.g. sound) vs which are stubs to be implemented in M4/M5, and how the test wrappers should call the genuine assembly entry points.

## Output Requirements
Produce a detailed technical remediation report at:
`/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/report.md`
and write `handoff.md`.
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).


## 2026-10-16T19:29:43Z
From: acda4d25-0073-4350-be2c-74fb3b33a915 (Parent Orchestrator)
Content:
You are m6_explorer_remediation, a teamwork_preview_explorer investigating the remediation for the Milestone 6 Forensic Integrity Audit failure.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/DISPATCH.md
Read the full forensic audit evidence report at: /Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/report.md
and the audit handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/handoff.md.

Investigate:
1. tests/sim_e2e_test.py keystroke pacing (>= 0.12s) and genuine BMP visual content inspection (verifying real game graphics, bunkers, HUD, invaders, not just 54-byte header).
2. tests/Makefile rule structure so `make test` reliably compiles and executes every test under `sim65 --cpu 65c02`.
3. C unit tests in tests/*_test.c: eliminate all self-certifying inline C logic in scoring_test.c, highscore_test.c, and sound_test.c, connecting them to genuine assembly entry points via c_wrappers.s.

Produce your comprehensive report at:
/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/report.md
and write handoff.md.
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).


## 2026-10-16T19:31:59Z
From: acda4d25-0073-4350-be2c-74fb3b33a915 (Parent Orchestrator)
Content:
**Context**: Milestone 6 Reviewer Report Available
**Content**: m6_reviewer_1 has completed its review and delivered its report at:
- Review Report: /Users/wboyce/git/invaders/.agents/teamwork/m6_reviewer_1/review_report.md
- Handoff Report: /Users/wboyce/git/invaders/.agents/teamwork/m6_reviewer_1/handoff.md
Verdict: REQUEST_CHANGES.
It corroborates the auditor's findings and additionally identified:
1. Double snapshot trigger in `tests/sim_e2e_test.py` (.snapshot socket command + SIGUSR1 signal) creates two BMP files, causing wait_for_new_screenshot to return the 2nd title screen image as the gameplay image.
2. In `sound_test.c`, `test_sound_tick_timer_decrement` failed because `setup_sound` left `game_state = 0` (Title), but `sound_tick` requires `game_state = 1` (Playing) to decrement the march timer.
**Action**: Incorporate these additional reviewer findings into your remediation strategy alongside the auditor's report.
