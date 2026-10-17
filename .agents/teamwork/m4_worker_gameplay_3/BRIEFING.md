# BRIEFING — 2026-10-16T21:03:00Z

## Mission
Implement Milestone 4 Iteration 3 remediation: fix alien bomb spawn index, implement authentic rippling invader drop and per-pass animation, align missile collisions with 2px-wide visible sprite shaft, and update tests.

## 🔒 My Identity
- Archetype: teamwork_preview_worker
- Roles: implementer, qa, specialist
- Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3
- Original parent: acda4d25-0073-4350-be2c-74fb3b33a915
- Milestone: M4 Iteration 3 Remediation

## 🔒 Key Constraints
- Exclusive write ownership:
  - src/missiles.s
  - src/invaders_engine.s
  - src/graphics.s
  - src/collisions.s
  - src/shields.s
  - tests/invaders_engine_test.c
  - tests/collisions_test.c
- Integrity Mandate: Genuine implementations only, no hardcoded results or shortcuts.
- Verification requirements: `make clean && make`, `make test`, `python3 tests/sim_e2e_test.py` must pass with exit code 0.

## Current Parent
- Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915
- Updated: not yet

## Task Summary
- **What to build**:
  1. Fix alien bomb spawn register corruption in `src/missiles.s:188` (`ply` -> `pla`).
  2. Implement authentic rippling invader drop and per-pass animation in `src/invaders_engine.s` (no bulk drop or full Layer 2 redraw; one-by-one erase, drop if drop_request, step X, set edge hit, blit with pass anim frame).
  3. Align missile collision detection and visual sprite coordinates (`src/graphics.s`, `src/collisions.s`, `src/shields.s`, `src/missiles.s`).
  4. Update unit tests in `tests/invaders_engine_test.c` and `tests/collisions_test.c`.
- **Success criteria**: All builds clean, all unit tests pass (7 test suites), sim_e2e_test passes cleanly.
- **Interface contracts**: PROJECT.md
- **Code layout**: PROJECT.md § Code Layout

## Key Decisions Made
- Replaced `ply` at `src/missiles.s:188` with `pla`, preserving the genuine invader index (0..54) in register Y when computing spawn coordinates.
- Removed bulk drop and Layer 2 clear in `src/invaders_engine.s`. Replaced with `invaders_handle_wrap` called when the cursor wraps to 0 at the end of a fleet pass: toggles `invader_anim_frame` once per pass, and if `invader_edge_hit != 0`, flips direction, increments `invader_origin_y` by 8, and sets `invader_drop_request = 1`. In `invaders_step_one`, each living invader is erased, dropped by 8px if `invader_drop_request == 1`, stepped in X, edge-tested, and blitted at its updated position with the pass animation frame.
- In `src/graphics.s`, offset missile hardware sprite X positions by -3 logical px (-6 screen px: `ACTIVE_X - 6 = 34 + 2*X`) so visible 2px shaft at tile columns 3..4 aligns directly with logical missile coordinates.
- In `src/collisions.s`, updated player missile vs invader, player missile vs UFO, alien bomb vs player tank, and mid-air missile vs missile to account for 2px missile width.
- In `src/shields.s`, updated `shield_check_collision` to test both `shield_px_x` and `shield_px_x + 1`, and updated `@clear_crater_row_2px` to clear `dx = -1, 0, 1` so both pixels of the 2px missile are cleared.
- Added comprehensive unit tests in `tests/invaders_engine_test.c` and `tests/collisions_test.c`.
- Updated `tests/m4_stress_test.c` to assert remediated genuine behavior for bomb spawn and sprite X.

## Artifact Index
- DISPATCH.md — Dispatch instructions from orchestrator
- report.md — Comprehensive worker report
- handoff.md — 5-component handoff report
- progress.md — Liveness heartbeat

## Change Tracker
- **Files modified**:
  - `src/missiles.s`: Fixed `ply` -> `pla` at line 188.
  - `src/graphics.s`: Offset hardware sprite S_X by -6 screen px for player and alien missiles.
  - `src/invaders_engine.s`: Implemented rippling one-by-one drop and per-pass animation on cursor wrap.
  - `src/collisions.s`: Updated 2px missile width collisions for invaders, UFO, tank, and opposing missiles.
  - `src/shields.s`: Updated `shield_check_collision` and `@clear_crater_row_2px` for 2px missiles.
  - `tests/invaders_engine_test.c`: Updated cursor advance and edge hit tests, added `test_invaders_rippling_drop_pass`.
  - `tests/collisions_test.c`: Added boundary tests for 2px missile width across all actors and shields.
  - `tests/m4_stress_test.c`: Updated sprite S_X and bomb coordinate assertions to remediated values.
- **Build status**: PASS (`make clean && make`, `make test`, `python3 tests/sim_e2e_test.py`)
- **Pending issues**: None

## Quality Status
- **Build/test result**: PASS (all 7 suites pass under `sim65`, E2E automation pass, graphics challenger pass)
- **Lint status**: clean
- **Tests added/modified**: `test_invaders_rippling_drop_pass`, `test_2px_missile_invader_bounds`, `test_2px_missile_ufo_bounds`, `test_2px_missile_player_tank_bounds`, `test_2px_missile_vs_missile_overlap`, `test_2px_missile_shield_column_alignment`.

## Loaded Skills
- none
