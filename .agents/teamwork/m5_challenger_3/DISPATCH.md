# Dispatch Instructions: m5_challenger_3

## Role
Teamwork Preview Challenger for Milestone 5 Iteration 2 (Simulator Automation & Visual Verification).

## Mission
Perform live simulator testing and automation on the VC83 hardware simulator (`vc83_sim`) via TCP socket commands.

## Test Scope
1. Run `python3 tests/sim_e2e_test.py` and inspect screenshots (`build/screenshots/`).
2. Run `python3 tests/test_m2_graphics_challenger.py`.
3. Verify that Row 2 on the Title Screen has no non-black residue (< 200 px).
4. Verify that when transitioning from Title Screen to Gameplay, all Title Screen text (Rows 4..23) is completely wiped, leaving Row 21 clean (< 300 px) and High Score region clean (< 400 px).
5. Verify state transitions: Space starts game, ESC exits or returns to Title.

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- Worker handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`

## Output Requirements
- Provide an explicit verdict: `APPROVE` or `REJECT`.
- Write report to `report.md` and `handoff.md` in your working directory.
- Notify orchestrator via `send_message`.

## 2026-10-16T22:09:30Z
You are m5_challenger_3, a teamwork_preview_challenger performing live simulator automation and visual verification for Milestone 5 Iteration 2.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_3
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_3/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m5_worker_remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md.

Empirically test:
1. `python3 tests/sim_e2e_test.py`
2. `python3 tests/test_m2_graphics_challenger.py`
3. Inspect generated screenshot bitmaps in `build/screenshots/` to verify:
   - Row 2 on Title Screen is clean (< 200 non-black px).
   - On Gameplay screen, Title Screen text in Rows 4..23 is cleanly erased (< 300 px on Row 21, < 400 px in high score region).
   - Game properly starts with Space and handles transitions.

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_3/report.md and produce handoff.md with an explicit verdict (APPROVE / REJECT).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
