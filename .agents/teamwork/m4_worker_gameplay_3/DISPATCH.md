# Dispatch: m4_worker_gameplay_3

## Objective
Implement Milestone 4 Iteration 3 remediation:
1. Fix alien bomb spawn register corruption in `src/missiles.s:188` (`ply` -> `pla`).
2. Implement authentic one-by-one rippling invader drop and per-pass animation in `src/invaders_engine.s` per user playtesting feedback.
3. Align missile collision detection with visible sprite coordinates in `src/graphics.s`, `src/collisions.s`, `src/shields.s`, `src/missiles.s` per user playtesting feedback.
4. Update unit tests in `tests/invaders_engine_test.c` and `tests/collisions_test.c`.

## Reference Inputs
- Original Request: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (READ FIRST, including Follow-up section)
- Review Report: `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_3/report.md`
- Challenger Report: `/Users/wboyce/git/invaders/.agents/teamwork/m4_challenger_2/report.md`
- Scope Document: `/Users/wboyce/git/invaders/PROJECT.md`

## Exclusive Write Ownership
- `src/invaders_engine.s`
- `src/missiles.s`
- `src/graphics.s`
- `src/collisions.s`
- `src/shields.s`
- `tests/invaders_engine_test.c`
- `tests/collisions_test.c`

## Detailed Implementation Tasks

### 1. Fix Alien Bomb Spawn Index in `src/missiles.s:188`
- At line 188 of `src/missiles.s`, replace `ply` with `pla`.
- Explanation: Line 179 pushed row index $Y \in [0, 4]$ onto the stack. Lines 180–183 computed invader index $0 \dots 54$ into $Y$. Line 188 must discard the stacked row counter using `pla` instead of `ply`, so that register $Y$ retains the authentic invader index $0 \dots 54$ for lines 202 and 209 (`invader_pos_x, y` and `invader_pos_y, y`).

### 2. Implement Authentic Rippling Invader Drop in `src/invaders_engine.s`
- **Do NOT bulk-update `invader_pos_y` for all 55 invaders, and do NOT clear/redraw all Layer 2 in a single frame.**
- **Pass End & Wrapping**:
  - When `invader_cursor` wraps to 0 at the end of a fleet pass:
    - Toggle `invader_anim_frame` (0 <-> 1) ONCE per pass (remove the per-step animation toggle from lines 93–95).
    - If `invader_edge_hit != 0`:
      - Flip `invader_dir` (+2 <-> -2).
      - Set `invader_drop_request = 1` for the upcoming pass.
      - Clear `invader_edge_hit = 0`.
      - Increment `invader_origin_y` by 8 (`INVADER_DROP_PX`).
    - If `invader_edge_hit == 0`:
      - Clear `invader_drop_request = 0`.
- **Single Invader Stepping (`invaders_step_one`)**:
  - For the single alive invader `X` stepped on the current frame:
    1. Erase invader `X` at its CURRENT `(invader_pos_x[X], invader_pos_y[X])` before updating coordinates.
    2. If `invader_drop_request != 0`:
       - Add `INVADER_DROP_PX` (8) to `invader_pos_y[X]`.
    3. Step `invader_pos_x[X]` by `+2` or `-2` (depending on `invader_dir`).
    4. If invader `X` hits or exceeds the right edge (`>= 240`) or left edge (`< 17`), set `invader_edge_hit = 1`.
    5. Blit invader `X` at its UPDATED `(invader_pos_x[X], invader_pos_y[X])` using the pass's `invader_anim_frame`.
- Update `tests/invaders_engine_test.c` to verify that during a drop pass, each invader drops on its own `invaders_step_one` call, rippling across the fleet one by one.

### 3. Align Missile Collision Detection & Visual Sprite Coordinates
- The 8x8 missile sprite tiles have the visible 2px-wide shaft at columns 3..4 (columns 0..2 are transparent).
- Make `p_missile_x` and `im_x` represent the true logical X coordinate of the visible 2px shaft:
  - In `src/graphics.s` (`update_missile_sprites`):
    - When writing hardware sprite `S_X`, offset by -3 logical pixels (-6 screen pixels), i.e.:
      `S_X = (ACTIVE_X - 6) + (missile_x * 2) = 34 + (missile_x * 2)`
      (so that tile columns 3..4 visually appear exactly at active display coordinates `40 + missile_x * 2` and `40 + (missile_x + 1) * 2`).
  - In `src/collisions.s`:
    - Account for the 2px width of missiles (`missile_x` to `missile_x + 1`):
      - Player missile vs. Invader: `(p_missile_x + 1 >= invader_pos_x) && (p_missile_x < invader_pos_x + 12)`.
      - Player missile vs. UFO: `(p_missile_x + 1 >= ufo_x) && (p_missile_x < ufo_x + 16)`.
      - Alien bomb vs. Player tank: `(im_x + 1 >= player_x) && (im_x < player_x + 16)`.
      - Alien bomb vs. Player missile: check horizontal overlap `(p_missile_x + 1 >= im_x) && (p_missile_x <= im_x + 1)`.
  - In `src/shields.s`:
    - Check shield pixel at `shield_px_x`, and if background, check `shield_px_x + 1` so that neither column of the 2px-wide missile slips through.
  - In `src/missiles.s`:
    - Player missile spawn X: set `p_missile_x = player_x + 7` (the center barrel of the 16px tank), which now aligns directly with the visible cannon barrel.
  - In `tests/collisions_test.c`:
    - Update test assertions to reflect the 2px width and exact coordinate alignment.

## Verification
Execute from project root:
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
```
Ensure exit code 0 on all commands.

## Mandatory Integrity Warning
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

## Deliverables
- Write full report to `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3/report.md`
- Write handoff to `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3/handoff.md`
- Message orchestrator (`acda4d25-0073-4350-be2c-74fb3b33a915`) when complete.


## 2026-10-16T20:45:54Z
[Message from orchestrator acda4d25-0073-4350-be2c-74fb3b33a915]
Implement Milestone 4 Iteration 3 remediation:
1. Fix alien bomb spawn register corruption in `src/missiles.s:188` (`ply` -> `pla`).
2. Implement authentic rippling invader drop and per-pass animation in `src/invaders_engine.s`:
   - Never bulk drop or clear Layer 2.
   - On cursor wrap: toggle anim frame once. If edge hit != 0: flip dir, set drop_request = 1, clear edge hit, increment origin_y by 8. (If edge hit == 0: clear drop_request = 0).
   - In invaders_step_one: erase invader X at current pos, if drop_request != 0 drop invader X by 8px, step X by +/-2, set edge hit if >= 240 or < 17, blit invader X at new pos with pass anim frame.
3. Align missile collision detection and visual sprite coordinates:
   - In src/graphics.s: offset hardware sprite X for missiles by -3 logical px (-6 screen px: 34 + 2*X) so visible 2px shaft at tile cols 3..4 aligns with logical missile_x.
   - In src/collisions.s & src/shields.s: test 2px missile width (missile_x .. missile_x + 1) against 12px invaders, 16px UFO, 16px player tank, and 2bpp shields.
   - In src/missiles.s: spawn player laser at player_x + 7 (center barrel).
4. Update unit tests in tests/invaders_engine_test.c and tests/collisions_test.c.

Verify with:
make clean && make
make test
python3 tests/sim_e2e_test.py
