# Dispatch Instructions

## 2026-10-16T17:29:11Z
You are the Project Orchestrator for building a complete, playable Space Invaders clone (`INVADERS.PRG`) in 65C02 assembly (`ca65`/`ld65`) for the VC83 retrocomputer, targeting the VC83 simulator (`/Users/wboyce/git/vc83computer/simulator`) using the VCGA graphics system and VCSS sound synthesizer.

Your working directory is:
`/Users/wboyce/git/invaders/.agents/teamwork/orchestrator_1`

The authoritative user request, requirements (R1–R6), and acceptance criteria are recorded at:
`/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`

Key instructions from the user:
- Organize the team with dedicated agents specifically working on:
  (a) graphics including invader bitmaps and sprites,
  (b) sound including the theme music (this agent should acquire a thorough understanding of the VCSS system, see `https://docs.google.com/document/d/11UQX7AcoosHXDxEi8jCxpoHl6dGf7vzrjYu_xTEKlew/edit?usp=sharing`),
  (c) testing.
- Maintain `progress.md` and `BRIEFING.md` in your working directory.
- Coordinate the implementation, testing, and simulator verification.
- When all acceptance criteria are met and the project is complete, report your completion and claims back to Sentinel so independent victory auditing can take place.

## 2026-10-16T20:44:20Z
URGENT USER PLAYTESTING FEEDBACK:
1. Invaders jump down as a unit at screen edges instead of rippling down one-by-one.
   - Root cause: `invaders_drop_and_reverse` in `src/invaders_engine.s` drops all 55 invaders simultaneously and redraws all Layer 2 in a single frame. Anim frame toggles every step instead of per pass.
   - Required fix: Toggle `invader_anim_frame` once per fleet pass when cursor wraps. On wrap, if `invader_edge_hit != 0`, reverse direction, set `invader_drop_request = 1`, clear edge hit, increment `invader_origin_y` by 8. In `invaders_step_one`, erase individual invader X, if `invader_drop_request != 0` drop invader X by 8px, step X by +/-2, set `invader_edge_hit` if at edge, blit invader X with pass anim frame.
2. Missile collision detection is 3 pixels to the left of where the missile appears.
   - Root cause: Missile sprite tiles have shaft drawn at columns 3..4 of 8x8 tile. `update_missile_sprites` in `src/graphics.s` sets sprite X to `40 + 2*missile_x`, putting the visible shaft at `missile_x + 3..4`. But collision routines test `missile_x` as column 0.
   - Required fix: Align logical `p_missile_x`/`im_x` with the visible 2px-wide missile shaft (offset sprite X by -3 logical px, i.e. `ACTIVE_X - 6 = 34`, or adjust asset tile), test 2px width in collisions (`missile_x`..`missile_x+1`), and update collision unit tests.

## 2026-10-16T21:38:20Z
URGENT USER FEEDBACK ON RIPPLE DROP ORDER:
- User message: "When rippling down, you need to iterate over the invaders in reverse order, otherwise the invaders overwrite the ones below them."
- Fix in `src/invaders_engine.s`:
  - `invader_cursor` must iterate in reverse order: from `INVADERS_TOTAL - 1` (54, bottom row) down to `0` (top row), so bottom rows drop before rows above them.
  - In `invaders_step_one`, scan downward (`dex`) from `invader_cursor` down to 0. When wrapping below 0 (`< 0` / `$FF`), reset `invader_cursor = 54` and call `invaders_handle_wrap`.
  - In `invaders_check_low`, check actual `invader_pos_y, x` of lowest living invader.
  - Update `tests/invaders_engine_test.c` to test reverse-order (54 down to 0) stepping.## 2026-10-16T23:05:08Z
USER INSTRUCTION FOR SIMULATOR AUTOMATION SCRIPTS:
"Please tell subagents: when running the simulator and entering the EXEC commands, send a few carriage returns first. Sometimes I am typing when the sim window appears and it captures some keypresses."

Please update `tests/sim_e2e_test.py` (and any other simulator test scripts in `tests/`) so that before typing `EXEC "D:INVADERS.PRG"`, the script sends a few carriage returns (`RETURN` / `\r`) first to clear any accidental keypresses captured when the SDL window opens, and instruct any subagents running `vc83_sim` to do the same.
