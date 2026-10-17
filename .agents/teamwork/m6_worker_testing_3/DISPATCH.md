# DISPATCH — m6_worker_testing_3

## Identity
- Role: M6 Wrapper Cleanup Worker
- Archetype: teamwork_preview_worker
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_3
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Exclusive Write Ownership
Clean up `tests/c_wrappers.s` so that `_game_next_wave` and `_score_add_points` do NOT contain local algorithmic implementations. Instead, they must delegate directly to the genuine production subroutines in `src/game.s` and `src/collisions.s`.

Exclusive Write Ownership:
- `tests/c_wrappers.s`
- `tests/scoring_test.c` (if adjustments to wrappers are needed)

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_reviewer_2/report.md`
- `/Users/wboyce/git/invaders/src/game.s`
- `/Users/wboyce/git/invaders/src/collisions.s`

## Instructions
1. Inspect `src/game.s` for `game_next_wave` and `src/collisions.s` for score addition / bonus tank logic.
2. Update `tests/c_wrappers.s` so `_game_next_wave` and `_score_add_points` jump to or call the production assembly routines (`jmp game_next_wave` / `jmp collision_add_score` or appropriate production label), without any duplicate logic in `tests/c_wrappers.s`.
3. Verify that `make -C tests ../build/tests/scoring_test && sim65 --cpu 65c02 build/tests/scoring_test` compiles and passes.
4. Run `python3 tests/sim_e2e_test.py`.
5. Write report to `report.md` and produce `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).

## 2026-10-16T20:00:05Z
You are m6_worker_testing_3, a dedicated teamwork_preview_worker cleaning up tests/c_wrappers.s.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_3
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_3/DISPATCH.md
Read /Users/wboyce/git/invaders/.agents/teamwork/m6_reviewer_2/report.md, src/game.s, and src/collisions.s.

Update tests/c_wrappers.s so that `_game_next_wave` and `_score_add_points` cleanly delegate (jmp/jsr) to the production implementations in src/game.s and src/collisions.s, removing all duplicate/inline game logic from the test wrapper.
Verify that `make -C tests ../build/tests/scoring_test && sim65 --cpu 65c02 build/tests/scoring_test` compiles and passes.
Run `python3 tests/sim_e2e_test.py`.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing_3/report.md and produce handoff.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
