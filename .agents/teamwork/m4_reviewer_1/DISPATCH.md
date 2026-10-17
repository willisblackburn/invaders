# DISPATCH — m4_reviewer_1

## Identity
- Role: M4 Gameplay Mechanics Reviewer
- Archetype: teamwork_preview_reviewer
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Scope
Review Milestone 4 (Core Gameplay Engine & Collisions):
- `src/invaders_engine.s` (1-by-1 alive invader stepping cursor, boundary drop on fleet reversal, altitude check, march tempo acceleration)
- `src/shields.s` (2bpp bunker bitmap collision test in Window A $A000, 3x4 / 4x4 crater carving)
- `src/collisions.s` (hitbox and bitmap collisions: player missile vs invaders, UFO, shields, alien missiles; alien missiles vs player tank & shields; 1,500 bonus tank)
- `src/game.s` (wave progression, starting 8px lower, wrap after wave 5, shield restoration)

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay/handoff.md`

## Instructions
1. Run `make clean && make` to verify clean build.
2. Run `sim65` unit tests:
   - `make -C tests ../build/tests/invaders_engine_test && sim65 --cpu 65c02 build/tests/invaders_engine_test`
   - `make -C tests ../build/tests/collisions_test && sim65 --cpu 65c02 build/tests/collisions_test`
   - `make -C tests ../build/tests/shields_test && sim65 --cpu 65c02 build/tests/shields_test`
   - `make -C tests ../build/tests/scoring_test && sim65 --cpu 65c02 build/tests/scoring_test`
3. Inspect assembly code for correctness, edge cases, and interface compliance.
4. Record findings in `report.md` and write `handoff.md` with explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
5. Notify orchestrator via `send_message`.

## 2026-10-16T20:00:05Z
You are m4_reviewer_1, a teamwork_preview_reviewer reviewing Milestone 4 (Gameplay Mechanics).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m4_worker_gameplay handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay/handoff.md.

Review:
- src/invaders_engine.s (1-by-1 stepping cursor, boundary drop, altitude check, tempo acceleration)
- src/shields.s (2bpp bunker collision, 3x4 / 4x4 crater carving)
- src/collisions.s (hitbox & bitmap collisions, scoring, 1500 bonus tank)
- src/game.s (wave progression, lowering by 8px, 5-wave wrap)

Run `make clean && make` and unit tests in build/tests/ (invaders_engine_test, collisions_test, shields_test, scoring_test).
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1/report.md and produce handoff.md with explicit verdict (APPROVE / REQUEST_CHANGES).
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
