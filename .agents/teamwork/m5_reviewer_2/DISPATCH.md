# Dispatch Instructions: m5_reviewer_2

## Role
Teamwork Preview Reviewer for Milestone 5 Iteration 2 (Title Screen & High Scores Architecture).

## Mission
Review the implementation of `src/title.s` and `src/highscore.s`, specifically the remediation of `clear_l0_rows` and high score table persistence and display.

## Key Files to Review
- `src/title.s` (specifically `clear_l0_rows` lines ~820-870: row count calculation, Bus Accelerator multiplier, VRAM writing with `stx DST_DATA_INC`, and loop counter `tmp1:tmp1+1`)
- `src/highscore.s` (table structure, sorting, file I/O `API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`, `bin_to_dec_5`)
- `src/game.s` (state transitions: Title -> Gameplay -> Initials -> Game Over)

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- Worker handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`
- Auditor 1 report: `/Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md`

## Verification Requirements
1. Verify `clear_l0_rows` does not corrupt register state or write countdown bytes into Layer 0 VRAM.
2. Run `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`.
3. Provide an explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
4. Write report to `report.md` and `handoff.md` in your working directory.
5. Notify orchestrator via `send_message`.

## 2026-10-16T22:09:29Z
You are m5_reviewer_2, a teamwork_preview_reviewer reviewing Milestone 5 Iteration 2 (Title Screen & High Scores Architecture).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, the remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md, and m5_auditor_1 report at /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md.

Review:
- `src/title.s` (`clear_l0_rows`): verify `scratch_byte` ($8B), `(end_row - start_row + 1) * 40`, and `stx DST_DATA_INC` with `ldx #TILE_SPACE` ($20) without corrupting VRAM.
- `src/highscore.s`: persistence with `API_OPEN`/`API_READ`/`API_WRITE`/`API_CLOSE`, binary-to-decimal conversion, table sorting.
- `src/game.s`: state transitions.

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_2/report.md and produce handoff.md with an explicit verdict (APPROVE / REQUEST_CHANGES).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
