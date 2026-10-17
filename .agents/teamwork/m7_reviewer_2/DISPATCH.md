# Dispatch Instructions: m7_reviewer_2

## Role
Teamwork Preview Reviewer for Milestone 7 (Test Suite & Verification Review).

## Mission
Review the entire verification infrastructure across all 10 unit test suites under `sim65` and live simulator automation.

## Review Targets
1. `tests/`:
   - `tests/m7_adversarial_test.c`: 1-invader speedup, bunker buffer guards, mid-air missile tolerance, VCSS bounds, 10-wave cyclical progression.
   - `tests/m7_challenger_2_test.c`: 7 hardening test cases.
   - All 8 prior suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`).
2. Live simulator automation:
   - `python3 tests/sim_e2e_test.py`: TCP automation against `vc83_sim`, title and gameplay screenshots.
   - `python3 tests/test_m2_graphics_challenger.py`: frame geometry, starfield twinkle, HUD, bunkers, invaders, melded tank.
3. Verification:
   - Run `make clean && make`, `make test`, `python3 tests/sim_e2e_test.py`, and `python3 tests/test_m2_graphics_challenger.py`.

## Output Requirements
- Explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
- Write report to `report.md` and `handoff.md` in your working directory.
- Notify orchestrator via `send_message`.
## 2026-10-16T22:58:37Z
You are m7_reviewer_2, a teamwork_preview_reviewer performing final test suite and verification review on Milestone 7.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, TEST_INFRA.md, TEST_READY.md, and m7_worker_hardening handoff at /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_hardening/handoff.md.

Review:
- All 10 unit test suites under `sim65` (including `m7_adversarial_test.c` and `m7_challenger_2_test.c`).
- `python3 tests/sim_e2e_test.py` and `python3 tests/test_m2_graphics_challenger.py`.
- Ensure zero dummy tests, verify authentic test assertions.

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_2/report.md and produce handoff.md with an explicit verdict (APPROVE / REQUEST_CHANGES).
When complete, notify orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
