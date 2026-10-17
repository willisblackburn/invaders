# DISPATCH — m4_worker_gameplay_2

## Identity
- Role: M4 Remediation Worker
- Archetype: teamwork_preview_worker
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_2
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Exclusive Write Ownership
Implement all fixes identified by `m4_reviewer_1`, `m4_reviewer_2`, and `m4_challenger_1`.

Exclusive Write Ownership:
- `src/graphics.s`
- `src/invaders_engine.s`
- `src/player.s`
- `src/missiles.s`
- `src/shields.s`
- `src/collisions.s`
- `src/game.s`
- `src/ufo.s`

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_2/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m4_challenger_1/report.md`

## The 7 Remediation Tasks
1. **Hardware Sprite Coordinate Mapping (40 + 2X, 40 + 2Y)**:
   - In `src/player.s`, `src/missiles.s`, `src/ufo.s`, and `src/graphics.s`:
   - Hardware sprites operate in active physical screen coordinates ($720 \times 480$).
   - Transform logical $(X, Y)$ to physical:
     $X_{phys} = 40 + 2 \times X_{logical}$ (16-bit word write to `SPRITE_X`)
     $Y_{phys} = 40 + 2 \times Y_{logical}$ (16-bit word write to `SPRITE_Y`)
   - This centers the tank, gives the player full horizontal range across the screen, spawns missiles below the shields, and gives the UFO full-screen flight.
2. **Lowest-Alive Altitude Detection**:
   - In `src/invaders_engine.s` (`invaders_check_low`):
   - Find the lowest row (Row 4 down to 0) containing at least one living invader.
   - Calculate living row altitude $Y = \text{invader\_origin\_y} + \text{row} \times 16$.
   - Check against $Y \ge 184$ (tank level -> Game Over) and $Y \ge 144$ (shields level).
   - In `src/game.s`: when shields level is reached, call shield erosion for living aliens overlapping bunker pixels.
3. **Drop Ghosting Erase**:
   - In `src/invaders_engine.s` (`invaders_drop_and_reverse`):
   - Erase old positions before applying the $+8$ vertical drop, or clear Layer 2 VRAM and re-blit all living invaders, so no ghost pixels remain on Layer 2 VRAM.
4. **Alien Bomb Column Picker**:
   - In `src/missiles.s`:
   - Replace `and #$07` with a modulo-11 calculation (or rejection sampling) so columns $0..10$ all have equal opportunity to drop bombs.
5. **Wave Progression Lowering in VRAM**:
   - In `src/graphics.s` (`graphics_init_invaders`):
   - Use `invader_origin_y` dynamically instead of hardcoded `lda #36`.
6. **Replay Lifecycle Reset**:
   - In `src/game.s` (`game_start_new`):
   - Call `shields_init` and `graphics_init_invaders` when starting a new game after Game Over.
7. **UFO Timer Underflow**:
   - In `src/collisions.s`:
   - When UFO is destroyed, reset `ufo_timer` to `UFO_SPAWN_INTERVAL` (e.g. 1500 frames / 25 seconds) to prevent 16-bit underflow.

Run `make clean && make`. Run all `sim65` unit tests and `python3 tests/sim_e2e_test.py`.
Write report in `report.md` and produce `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
## 2026-10-16T20:12:10Z
[Message] timestamp=2026-10-16T20:12:10Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH content=You are m4_worker_gameplay_2, a dedicated teamwork_preview_worker implementing the remediation fixes for Milestone 4 (Core Gameplay Engine & Collisions).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and the review reports from:
- /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_1/report.md
- /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_2/report.md
- /Users/wboyce/git/invaders/.agents/teamwork/m4_challenger_1/report.md

Exclusive write ownership:
- src/graphics.s
- src/invaders_engine.s
- src/player.s
- src/missiles.s
- src/shields.s
- src/collisions.s
- src/game.s
- src/ufo.s

Implement the 7 remediation items:
1. Hardware Sprite physical coordinate mapping: SPRITE_X = 40 + 2*X, SPRITE_Y = 40 + 2*Y (16-bit word writes).
2. Lowest-alive invader altitude check in invaders_check_low (scanning bottom-to-top living rows).
3. Invader drop ghosting erase (cleanly erasing old positions before or during drop).
4. Alien bomb column picker modulo-11 (columns 0..10 equally enabled).
5. Dynamic invader_origin_y in graphics_init_invaders for wave progression lowering in VRAM.
6. Replay lifecycle reset: call shields_init and graphics_init_invaders on game restart.
7. UFO timer underflow fix: reset ufo_timer to UFO_SPAWN_INTERVAL on hit.

Run `make clean && make`, run unit tests under `sim65 --cpu 65c02`, and run `python3 tests/sim_e2e_test.py`.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_2/report.md and produce handoff.md.
