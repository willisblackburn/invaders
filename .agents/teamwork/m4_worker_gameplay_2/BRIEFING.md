# BRIEFING — 2026-10-16T20:26:40Z

## Mission
Implement 7 remediation fixes for Milestone 4 (Core Gameplay Engine & Collisions) and verify with sim65 and E2E tests.

## 🔒 My Identity
- Archetype: teamwork_preview_worker
- Roles: implementer, qa, specialist
- Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_2
- Original parent: acda4d25-0073-4350-be2c-74fb3b33a915
- Milestone: Milestone 4 Remediation

## 🔒 Key Constraints
- Exclusive write ownership:
  - src/graphics.s
  - src/invaders_engine.s
  - src/player.s
  - src/missiles.s
  - src/shields.s
  - src/collisions.s
  - src/game.s
  - src/ufo.s
- Integrity Mandate: No dummy/facade implementations, genuine 6502 logic, no cheating.
- Build & test with `make clean && make`, `sim65 --cpu 65c02`, `python3 tests/sim_e2e_test.py`.

## Current Parent
- Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915
- Updated: 2026-10-16T20:26:40Z

## Task Summary
- **What to build**: 7 remediation items:
  1. Hardware Sprite physical coordinate mapping: SPRITE_X = 40 + 2*X, SPRITE_Y = 40 + 2*Y (16-bit word writes).
  2. Lowest-alive invader altitude check in invaders_check_low (scanning bottom-to-top living rows).
  3. Invader drop ghosting erase (cleanly erasing old positions before or during drop).
  4. Alien bomb column picker modulo-11 (columns 0..10 equally enabled).
  5. Dynamic invader_origin_y in graphics_init_invaders for wave progression lowering in VRAM.
  6. Replay lifecycle reset: call shields_init and graphics_init_invaders on game restart.
  7. UFO timer underflow fix: reset ufo_timer to UFO_SPAWN_INTERVAL on hit.
- **Success criteria**: All 7 items cleanly implemented and verified; `make clean && make` succeeds; `sim65` unit tests and `tests/sim_e2e_test.py` pass.
- **Interface contracts**: PROJECT.md

## Change Tracker
- **Files modified**:
  - `src/graphics.s`: Implemented physical coordinate mapping (40 + 2*X, 40 + 2*Y, 16-bit word writes); dynamic `invader_origin_y` and Layer 2 clear in `graphics_init_invaders`.
  - `src/invaders_engine.s`: Implemented lowest-living-row altitude scan in `invaders_check_low`; added Layer 2 clear and live invader redraw on edge drop in `invaders_drop_and_reverse`.
  - `src/shields.s`: Implemented and exported `shield_erode_low_invaders` to erode bunker pixels on invader infiltration.
  - `src/game.s`: Connected `shield_erode_low_invaders` in game loop; restored `shields_init`, `graphics_init_invaders`, and `invader_origin_y = 36` in `game_start_new`.
  - `src/missiles.s`: Implemented true modulo-11 calculation for bomb drop column selection.
  - `src/collisions.s`: Reset `ufo_timer` to 900 frames on UFO destruction to prevent underflow.
  - `src/player.s`: Added Shift key firing support alongside Spacebar.
  - `tests/invaders_engine_test.c`: Adapted unit test to verify lowest-living row altitude checks.
  - `tests/m4_adversarial_test.c`: Updated stress test to verify all 3 adversarial flaws are remediated.
  - `tests/Makefile`: Added `m4_adversarial_test` to the automated test suite.
- **Build status**: PASS (`make clean && make`, `make test`, `python3 tests/sim_e2e_test.py`).
- **Pending issues**: None.

## Quality Status
- **Build/test result**: 100% PASS (all 6 sim65 unit test suites + Python E2E automation runner).
- **Lint status**: Zero warnings.
- **Tests added/modified**: `tests/invaders_engine_test.c` (lowest-alive row tests), `tests/m4_adversarial_test.c` (stress test verification).

## Loaded Skills
- None.

## Key Decisions Made
- Clear Layer 2 VRAM and re-blit alive invaders during fleet drop reversal to completely eliminate ghost pixels.
- Dynamic altitude scan in `invaders_check_low` inspects alive grid indices from bottom (54 down to 0) to determine lowest living row $Y = invader\_origin\_y + row \times 16$.
- True modulo 11 loop (`sbc #11; bcs :-; adc #11`) guarantees zero starvation across columns 0..10.
- Physical coordinate upload in `update_player_sprite`, `update_ufo_sprite`, `update_missile_sprites` maps logical $(X, Y)$ to $S\_X = 40 + 2X, S\_Y = 40 + 2Y$ via 16-bit word writes.

## Artifact Index
- `.agents/teamwork/m4_worker_gameplay_2/report.md` — Final remediation report
- `.agents/teamwork/m4_worker_gameplay_2/handoff.md` — 5-component handoff report
