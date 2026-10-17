# Dispatch: m5_worker_remediation

## Objective
Implement Milestone 5 Iteration 2 Remediation:
1. Fix `clear_l0_rows` in `src/title.s` (fix stack/register clobbers, row count calculation, and preserve TILE_SPACE $20 in register X so countdown does not corrupt VRAM).
2. Implement reverse-order ripple drop (54 down to 0) in `src/invaders_engine.s` so lower rows drop before rows above, preventing overwriting lower rows. Update `invaders_check_low` to inspect actual Y coordinates.
3. Update unit tests in `tests/invaders_engine_test.c` to test reverse-order stepping.
4. Harden `tests/sim_e2e_test.py` with bounding-box pixel checks verifying Title Screen Row 2 is clean transparent space and Active Gameplay Rows 4..23 are cleanly cleared.

## Context & Inputs
- Original Request & Follow-ups: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (READ FIRST)
- Remediation Report & Patches:
  - Report: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/report.md`
  - Handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/handoff.md`
  - Patch 1: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/title_clear_l0_rows.patch`
  - Patch 2: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/invaders_engine_reverse_ripple.patch`
  - Patch 3: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/invaders_engine_test_reverse.patch`
  - Patch 4: `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/sim_e2e_test_hardening.patch`

## Exclusive Write Ownership
- `src/title.s`
- `src/invaders_engine.s`
- `tests/invaders_engine_test.c`
- `tests/sim_e2e_test.py`

## Implementation Tasks
1. Apply or implement the fixes in `src/title.s`:
   - In `clear_l0_rows`:
     - Save `start_row` in `scratch_byte` ($8B).
     - Calculate row count: `txa; sec; sbc scratch_byte; inc` (`A = end_row - start_row + 1`).
     - Multiply by 40 via Bus Accelerator to compute byte count in `tmp1`.
     - Load `ldx #TILE_SPACE` and store via `stx DST_DATA_INC` so `$20` is written to every byte while accumulator `A` performs 16-bit countdown arithmetic.
2. Apply or implement the fixes in `src/invaders_engine.s`:
   - Initialize `invader_cursor = INVADERS_TOTAL - 1` (54) in `invaders_init`.
   - In `invaders_step_one`: decrement cursor (`dex`) from 54 down to 0. When wrapping below 0 (`< 0` / `$FF`), reset `invader_cursor = 54` and call `invaders_handle_wrap`.
   - In `invaders_check_low`: check the actual `invader_pos_y, x` of the lowest living invader (with fallback to `invader_origin_y + row * 16` if uninitialized).
3. Update `tests/invaders_engine_test.c` to test reverse-order stepping (54 down to 0).
4. Harden `tests/sim_e2e_test.py` to check that Title Screen row 2 is transparent (< 200 non-black px) and Active Gameplay rows 4..23 text is erased (Row 21 < 300 px, High score residue < 400 px, Row 2 < 200 px).

## Verification Commands
Execute from project root:
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
Ensure exit code 0 across all verification commands.

## Mandatory Integrity Warning
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

## Deliverables
- Write report to `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/report.md`
- Write handoff to `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`
- Message orchestrator (`acda4d25-0073-4350-be2c-74fb3b33a915`) when complete.


## 2026-10-16T21:57:54Z
You are m5_worker_remediation, a dedicated teamwork_preview_worker implementing Milestone 5 Iteration 2 Remediation.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/DISPATCH.md
Read the remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/handoff.md and report at /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/report.md.

Exclusive write ownership:
- src/title.s
- src/invaders_engine.s
- tests/invaders_engine_test.c
- tests/sim_e2e_test.py
