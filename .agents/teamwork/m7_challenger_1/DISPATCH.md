# Dispatch Instructions: m7_challenger_1

## Role
Teamwork Preview Challenger for Milestone 7 Tier 5 Adversarial Coverage Hardening (Core Engine & Subsystems).

## Mission
Perform white-box adversarial stress testing on the complete codebase (`src/*.s`, `tests/*.c`).
Analyze source and existing tests to find untested code paths, edge cases, and potential bugs in:
1. `src/invaders_engine.s`:
   - Cursor wraparound edge cases (fleet reduced to 1 invader, edge hits at screen boundaries X < 17 or X >= 240).
   - Speedup tempo acceleration when invaders count drops to 1.
2. `src/collisions.s`:
   - Pixel-perfect bunker erosion boundary cases (missile at exact edges of 2bpp bunker bitmaps).
   - Collision of player laser with alien bombs mid-air.
3. `src/sound.s`:
   - Frequency registers and tempo overflow/underflow protection.
   - SFX priority and channel voice conflict safety.
4. `src/game.s`:
   - Wave wrap progression (wave 5 wrapping back to wave 1 with 8px lowering up to limits).

## Output Requirements
- Produce gap report and adversarial test cases.
- Write report to `/Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_1/report.md` and `handoff.md`.
- Provide an explicit assessment of remaining gaps (NONE or GAPS IDENTIFIED).
- Notify orchestrator via `send_message`.


## 2026-10-16T22:29:02Z
From: acda4d25-0073-4350-be2c-74fb3b33a915
Content:
You are m7_challenger_1, a teamwork_preview_challenger performing Milestone 7 Tier 5 Adversarial Coverage Hardening on the Space Invaders core engine and subsystems.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, /Users/wboyce/git/invaders/TEST_INFRA.md, and all source files in `src/`.

Analyze source and existing tests to find untested code paths and potential bugs in:
1. `src/invaders_engine.s` (cursor wrap, 1-invader speedup, edge reversal).
2. `src/collisions.s` (bunker erosion at bitmap boundaries, laser vs bomb mid-air).
3. `src/sound.s` (register bounds, tempo overflow protection).
4. `src/game.s` (wave wrap progression).

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py
Write adversarial tests or stress scripts if needed.
Write your report to /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_1/report.md and produce handoff.md with an explicit assessment of remaining gaps (NONE or GAPS IDENTIFIED).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
