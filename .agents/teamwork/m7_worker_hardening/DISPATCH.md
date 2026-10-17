# Dispatch Instructions: m7_worker_hardening

## Role
Dedicated Teamwork Preview Worker implementing Milestone 7 Tier 5 Hardening Remediation.

## Mission
Implement the 7 concrete fixes identified in the adversarial gap report from `m7_challenger_2`:
1. `src/title.s`:
   - Debounce ESC entry: In `title_screen_init`, set `key_debounce = 20` (or wait for ESC release) so holding ESC returning from gameplay does not instantly trigger `API_EXEC` on frame 1.
   - Dynamic lives HUD: In `hud_redraw_gameplay` (or where Row 24 lives are rendered), display actual `player_lives` count (ASCII '0' + player_lives) followed by the appropriate number of `TILE_MINI_TANK` glyphs, instead of drawing static string `"3 "`.
2. `src/ufo.s`:
   - Initialize `ufo_dir`: In `ufo_init`, add `stz ufo_dir`.
   - UFO left despawn margin: In `fly_left`, do not despawn at logical X = 0 (which is screen X = 40, right at the playfield edge); allow UFO to fly offscreen (e.g. until screen X <= 24 or logical X < -16 / wraps to high byte negative).
3. `src/game.s`:
   - Clean UFO audio/sprite on state transition: When leaving gameplay (to Title on ESC, or to Game Over / Initials on game over), call `sfx_stop_ufo` and disable UFO sprites if active.
4. `src/player.s`:
   - Negative underflow bounds: In `player_move_left`, ensure signed/16-bit underflow cannot bypass the `TANK_MIN_X` clamp (screen X >= 56, logical X >= 16).
   - Clean up `player_kill`: Ensure `player_lives` is cleanly decremented and state is consistent.
5. `tests/`:
   - Ensure all unit tests (`make test`, all suites including `m7_adversarial_test` and `m7_challenger_2_test`) compile and pass cleanly under `sim65`.
   - Ensure `python3 tests/sim_e2e_test.py` and `python3 tests/test_m2_graphics_challenger.py` pass cleanly.

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- `m7_challenger_2` report: `/Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/report.md`
- `m7_challenger_2` handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/handoff.md`

## Verification Requirements
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
All commands must exit code 0.

## Mandatory Integrity Warning
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Write your report to `report.md` and `handoff.md` in your working directory.
When complete, notify orchestrator via `send_message`.

## 2026-10-16T22:42:00Z
From: acda4d25-0073-4350-be2c-74fb3b33a915
You are m7_worker_hardening, a dedicated teamwork_preview_worker implementing Milestone 7 Tier 5 Hardening Remediation.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_hardening
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_hardening/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, the m7_challenger_2 report at /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/report.md, and handoff at /Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_2/handoff.md.

Exclusive write ownership:
- src/title.s
- src/ufo.s
- src/game.s
- src/player.s
- src/graphics.s
- tests/

Implement the 7 concrete fixes:
1. `src/title.s`: Debounce ESC on title screen entry (`key_debounce = 20` or wait for key release). Draw dynamic lives count and mini-tank glyphs in Row 24 HUD instead of static `"3 "`.
2. `src/ufo.s`: Initialize `ufo_dir` in `ufo_init` (`stz ufo_dir`). Allow UFO flying left to exit screen off left margin before despawn.
3. `src/game.s`: Silence UFO audio via `sfx_stop_ufo` and disable UFO sprites on transition out of gameplay.
4. `src/player.s`: Ensure signed/16-bit negative underflow in `player_move_left` cannot bypass `TANK_MIN_X` clamp. Clean up `player_kill` / lives decrement.
5. `tests/`: Ensure all unit test suites (`make test`, all 10 suites) and simulator tests pass.

Verify with:
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
