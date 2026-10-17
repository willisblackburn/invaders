# Dispatch Instructions: m7_worker_sim_cr

## Role
Dedicated Teamwork Preview Worker updating simulator automation scripts with user-requested carriage return preamble.

## Mission
Fulfill user instruction:
"when running the simulator and entering the EXEC commands, send a few carriage returns first. Sometimes I am typing when the sim window appears and it captures some keypresses."

Update `tests/sim_e2e_test.py` (and `tests/test_m5_challenger.py`):
Before typing `EXEC "D:INVADERS.PRG"`, send 2 or 3 carriage returns (`send_cmd("keypress return")` or `\r` with small delay e.g. 0.15s between them) to flush/clear any accidental keypresses captured when the SDL window appears.

## Verification
Run:
```bash
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
Ensure exit code 0.

Write report to `report.md` and `handoff.md`.
Notify orchestrator when complete.

## 2026-10-16T23:07:30Z

You are m7_worker_sim_cr, a teamwork_preview_worker updating simulator automation scripts with carriage return preambles per user instructions.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_sim_cr
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_sim_cr/DISPATCH.md

Task:
In `tests/sim_e2e_test.py` and `tests/test_m5_challenger.py`, before typing `EXEC "D:INVADERS.PRG"`, add 3 carriage returns (`send_cmd("keypress return")` or `\r` with ~0.15s delay between each) so any stray keypresses captured by the SDL window on open are cleared on the BASIC prompt.

Verify by running:
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py

Write report to report.md and produce handoff.md.
When complete, notify orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
