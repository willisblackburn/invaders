# Dispatch: m4_reviewer_4

## Objective
Independent code review of Milestone 4 Iteration 3 Remediation (Alien bomb spawn coordinates, rippling invader drop, missile sprite alignment & 2px hitbox collisions).

## Context & Inputs
- Original Request: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (READ FIRST, including user playtesting follow-up)
- Scope Document: `/Users/wboyce/git/invaders/PROJECT.md`
- Remediation Report & Handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3/handoff.md` and `report.md`
- Previous findings from `m4_reviewer_3` and `m4_challenger_2`.

## Review Scope
Review the 4 remediation items:
1. `src/missiles.s:188`: Verify `ply` replaced with `pla`, confirming register Y retains the authentic invader index ($0 \dots 54$).
2. `src/invaders_engine.s`: Verify elimination of bulk drops and Layer 2 clears; verify authentic rippling drop (`invader_drop_request` applied one-by-one in `invaders_step_one`) and once-per-pass `invader_anim_frame` toggle in `invaders_handle_wrap`.
3. `src/graphics.s`: Verify missile sprite $S\_X$ calculation with $-3$ logical px offset (`ACTIVE_X - 6 = 34`).
4. `src/collisions.s` & `src/shields.s`: Verify 2px missile shaft width interval checks against invaders, UFO, player tank, opposing missiles, and shields.
5. Unit tests in `tests/invaders_engine_test.c`, `tests/collisions_test.c`, `tests/m4_stress_test.c`.

## Verification Commands
Run from `/Users/wboyce/git/invaders`:
1. `make clean && make`
2. `make test`
3. `python3 tests/sim_e2e_test.py`

## Deliverables
- Write review report to `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4/report.md`
- Write handoff to `/Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4/handoff.md` with explicit verdict: `APPROVE` or `REQUEST_CHANGES`
- Message orchestrator (`acda4d25-0073-4350-be2c-74fb3b33a915`) when complete.

## 2026-10-16T21:04:20Z
[Message] timestamp=2026-10-16T21:04:20Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH content=You are m4_reviewer_4, a teamwork_preview_reviewer reviewing Milestone 4 Iteration 3 Remediation.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m4_worker_gameplay_3 handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay_3/handoff.md.

Review the 4 remediation items in src/missiles.s, src/invaders_engine.s, src/graphics.s, src/collisions.s, src/shields.s, and tests/.
Run `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py`.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m4_reviewer_4/report.md and produce handoff.md with explicit verdict (APPROVE / REQUEST_CHANGES).
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
