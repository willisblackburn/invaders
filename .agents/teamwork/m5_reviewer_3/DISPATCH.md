# Dispatch Instructions: m5_reviewer_3

## Role
Teamwork Preview Reviewer for Milestone 5 Iteration 2 (Reverse Ripple Drop & Test Hardening).

## Mission
Review the implementation of reverse-order invader stepping (cursor 54 down to 0) in `src/invaders_engine.s`, and the associated unit and automation tests in `tests/invaders_engine_test.c` and `tests/sim_e2e_test.py`.

## Key Files to Review
- `src/invaders_engine.s` (reverse cursor initialization to 54, decrement `dex`, wrap on negative `< 0` to 54, `invaders_check_low` Y check against lowest living invader, bottom-to-top drop sequence)
- `tests/invaders_engine_test.c` (reverse cursor tests, formation mock cleanup, edge reversal)
- `tests/sim_e2e_test.py` (bounding-box pixel checks on title and gameplay screens, keyboard matrix holding)

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- Worker handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`

## Verification Requirements
1. Verify that reverse ripple drop prevents invader overwriting during descent.
2. Run `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`.
3. Provide an explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
4. Write report to `report.md` and `handoff.md` in your working directory.
5. Notify orchestrator via `send_message`.


## 2026-10-16T22:09:30Z
You are m5_reviewer_3, a teamwork_preview_reviewer reviewing Milestone 5 Iteration 2 (Reverse Ripple Drop & Test Hardening).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_3
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_3/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and the remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md.

Review:
- `src/invaders_engine.s`: reverse ripple drop (cursor 54 down to 0, dex, wrap on <0 to 54, invaders_check_low checking actual lowest living invader Y position).
- `tests/invaders_engine_test.c`: reverse cursor testing and mock state reset.
- `tests/sim_e2e_test.py`: hardened bounding box checks and held matrix key input.

Run:
make clean && make
make test
python3 tests/sim_e2e_test.py

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m5_reviewer_3/report.md and produce handoff.md with an explicit verdict (APPROVE / REQUEST_CHANGES).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
