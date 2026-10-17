# Dispatch: m5_explorer_remediation

## Objective
Investigate the remediation strategy for:
1. The Milestone 5 Forensic Integrity Audit Failure (Layer 0 clearing bug in `src/title.s`, raw ASCII row 2 countdown, uncleared Title Screen during gameplay, and `tests/sim_e2e_test.py` hardening).
2. The User Playtesting Feedback on Reverse Ripple Drop Order in `src/invaders_engine.s` and `tests/invaders_engine_test.c`.

## Context & Inputs
- Original Request & Follow-ups: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (READ FIRST, including 2026-10-16T21:38:19Z section)
- Scope Document: `/Users/wboyce/git/invaders/PROJECT.md`
- Full Forensic Auditor Evidence Report: `/Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md`
- Forensic Auditor Handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/handoff.md`
- Source files: `src/title.s`, `src/invaders_engine.s`, `src/game.s`, `tests/sim_e2e_test.py`, `tests/invaders_engine_test.c`

## Investigation Scope

### 1. Layer 0 Row Clearing in `src/title.s` (`clear_l0_rows`)
- Analyze the stack/register clobbers in lines 820–868 of `src/title.s`:
  - `txa; sec; pla; sbc #0; tax`: why `pla` overwrites `end_row` with `start_row`.
  - Fix row count calculation: `(end_row - start_row + 1)`.
  - Multiply by 40 via Bus Accelerator to compute byte count in `tmp1`.
  - Fix loop accumulator clobber: `lda #TILE_SPACE` must be preserved or reloaded so `TILE_SPACE` ($20) is written to every byte, rather than writing the decrementing `tmp1` countdown values ($4F down to $01, which caused the corrupted string `ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`).
  - Verify that `clear_l0_rows(2, 23)` completely wipes rows 2 through 23 with transparent spaces ($20), erasing the Title Screen completely when transitioning into active gameplay in `game_start_playing`.

### 2. User Playtesting Feedback: Reverse Ripple Drop Order in `src/invaders_engine.s`
- Examine `invaders_init` and `invaders_step_one` in `src/invaders_engine.s`:
  - User feedback: "When rippling down, you need to iterate over the invaders in reverse order, otherwise the invaders overwrite the ones below them."
  - Row 0 = indices 0..10 (top), Row 4 = indices 44..54 (bottom).
  - Stepping in reverse order (`INVADERS_TOTAL - 1` = 54 down to 0) ensures Row 4 drops before Row 3, Row 3 drops before Row 2, ..., and Row 0 drops last, so lower rows always clear space before rows above drop!
  - Cursor wrapping: when `invader_cursor` decrements below 0 (`< 0` / `$FF`), reset `invader_cursor = 54` and call `invaders_handle_wrap`.
  - Altitude check in `invaders_check_low`: check the actual `invader_pos_y, x` of the lowest living invader.
  - Update `tests/invaders_engine_test.c` to test reverse-order (54 down to 0) stepping.

### 3. Test Runner Hardening in `tests/sim_e2e_test.py`
- Inspect `tests/sim_e2e_test.py`:
  - Add explicit verification that the gameplay snapshot (`frame_563.bmp` / `frame_564.bmp`) does NOT contain the Title Screen text:
    - Check that pixels at the title table text coordinates (rows 4..23, columns 10..30) are not solid text colors overlaying the invaders.
    - Check that row 2 in title snapshot is clean transparent space ($20) and not raw ASCII countdown.

## Deliverables
- Write comprehensive remediation plan to `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/report.md`
- Write handoff to `/Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/handoff.md`
- Message orchestrator (`acda4d25-0073-4350-be2c-74fb3b33a915`) when complete.


## 2026-10-16T21:43:49Z
[Message] timestamp=2026-10-16T21:43:49Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH content=You are m5_explorer_remediation, a teamwork_preview_explorer investigating the remediation for Milestone 5 Forensic Integrity Audit failure and user playtesting feedback on reverse ripple drop order.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/DISPATCH.md
Read the full forensic audit report at: /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md
and handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/handoff.md.

Investigate:
1. clear_l0_rows in src/title.s: fix stack/register clobbers, row count calculation (end_row - start_row + 1), Bus Accelerator multiplication by 40, and loop accumulator preservation so TILE_SPACE ($20) is written to every byte without writing countdown bytes.
2. User playtesting feedback: reverse-order invader stepping in src/invaders_engine.s (54 down to 0) so bottom rows drop before rows above, preventing overwriting lower rows. Update tests/invaders_engine_test.c.
3. Test hardening in tests/sim_e2e_test.py: verify row 2 is clean on title screen and rows 4..23 are cleanly cleared during gameplay.

Write your report to /Users/wboyce/git/invaders/.agents/teamwork/m5_explorer_remediation/report.md and produce handoff.md.
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
