# Dispatch Instructions: m7_challenger_2

## Role
Teamwork Preview Challenger for Milestone 7 Tier 5 Adversarial Coverage Hardening (UI, State Machine & Persistence).

## Mission
Perform white-box adversarial stress testing on the complete codebase (`src/*.s`, `tests/*.c`).
Analyze source and existing tests to find untested code paths, edge cases, and potential bugs in:
1. `src/title.s`:
   - Keyboard matrix polling edge-triggering vs level-triggering (e.g. holding ESC returning from gameplay without instantly terminating to BASIC).
   - Initials entry character cycle limits (letters 'A'..'Z', backspace at index 0, enter with empty/full initials).
2. `src/highscore.s`:
   - Corrupt or missing `D:INVSCORE.DAT` handling (file I/O error fallback to default table).
   - Insertion into full table at ranks 0..9 and score tie handling.
3. `src/player.s`:
   - Left and right screen boundary clamping ($X = 16..224$).
   - Death sequence animation timing and life counter decrement.
4. `src/ufo.s`:
   - Saucer spawn timer, boundary exit off right screen ($X >= 240$), Voice 6 sound start and stop.

## Output Requirements
- Produce gap report and adversarial test cases.
- Write report to `/Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/report.md` and `handoff.md`.
- Provide an explicit assessment of remaining gaps (NONE or GAPS IDENTIFIED).
- Notify orchestrator via `send_message`.

## 2026-10-16T22:29:02Z
You are m7_challenger_2, a teamwork_preview_challenger performing Milestone 7 Tier 5 Adversarial Coverage Hardening on UI, State Machine, and Persistence.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, /Users/wboyce/git/invaders/TEST_INFRA.md, and all source files in `src/`.

Analyze source and existing tests to find untested code paths and potential bugs in:
1. `src/title.s` (matrix polling edge-triggering vs level-triggering on ESC, initials entry character cycle).
2. `src/highscore.s` (missing file error fallback, full table insertion, ties).
3. `src/player.s` (screen bounds clamping, death sequence animation timing).
4. `src/ufo.s` (saucer timer, right boundary exit, sound start/stop).

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py
Write adversarial tests or stress scripts if needed.
Write your report to /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/report.md and produce handoff.md with an explicit assessment of remaining gaps (NONE or GAPS IDENTIFIED).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
