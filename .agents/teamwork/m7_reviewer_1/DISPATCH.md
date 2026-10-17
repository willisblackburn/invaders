# Dispatch Instructions: m7_reviewer_1

## Role
Teamwork Preview Reviewer for Milestone 7 (Final Architecture & Hardening Review).

## Mission
Review the complete codebase and specifically the 7 hardening fixes in `src/title.s`, `src/game.s`, `src/ufo.s`, `src/player.s`, and `src/graphics.s`.

## Review Targets
1. `src/title.s`:
   - Debounce on title screen entry (`key_debounce = 20`) preventing immediate re-trigger of `API_EXEC`.
   - `hud_update_lives`: dynamic formatting of `str_lives` with `'0' + player_lives` and mini-tank glyphs.
2. `src/ufo.s`:
   - `ufo_dir` initialization in `ufo_init` (`stz ufo_dir`).
   - `fly_left` offscreen margin check ($X < -16$).
3. `src/game.s`:
   - Silencing Voice 6 (`sfx_stop_ufo`) and disabling UFO sprites on state transitions.
   - Long jump fixing 8-bit branch range error.
4. `src/player.s`:
   - Negative 16-bit underflow clamp (`bmi @clamp_min`) in `player_move_left`.
   - Clean `player_kill` / lives decrement.
5. Verification:
   - Run `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`.

## Output Requirements
- Explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
- Write report to `report.md` and `handoff.md` in your working directory.
- Notify orchestrator via `send_message`.

## 2026-10-16T22:58:37Z
You are m7_reviewer_1, a teamwork_preview_reviewer performing final architecture and hardening review on Milestone 7.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m7_worker_hardening handoff at /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_hardening/handoff.md.

Review:
- `src/title.s`: Debounce on title screen entry (`key_debounce = 20`); dynamic formatting of `str_lives` in `hud_update_lives`.
- `src/ufo.s`: `ufo_dir` initialization in `ufo_init` (`stz ufo_dir`); `fly_left` offscreen margin check (X < -16).
- `src/game.s`: Silencing Voice 6 (`sfx_stop_ufo`) and disabling UFO sprites on state transitions; 8-bit branch range fix.
- `src/player.s`: Negative underflow clamp in `player_move_left`; clean `player_kill` / lives decrement.

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m7_reviewer_1/report.md and produce handoff.md with an explicit verdict (APPROVE / REQUEST_CHANGES).
When complete, notify orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
