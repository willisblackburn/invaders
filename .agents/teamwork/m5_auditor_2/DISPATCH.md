# Dispatch Instructions: m5_auditor_2

## Role
Teamwork Preview Forensic Auditor for Milestone 5 Iteration 2 (Integrity Verification).

## Mission
Perform comprehensive forensic integrity auditing on Milestone 5 Iteration 2 fixes.
Recall: Iteration 1 FAILED due to a BINARY VETO on `clear_l0_rows` register corruption that caused an ASCII countdown row on Row 2 and left Title Screen text uncleared during active gameplay.

## Audit Targets
1. `src/title.s` (`clear_l0_rows`):
   - Check if `scratch_byte` ($8B) correctly preserves `start_row`.
   - Check if `(end_row - start_row + 1) * 40` computes the exact number of bytes.
   - Check that `stx DST_DATA_INC` with `ldx #TILE_SPACE` writes genuine space characters ($20), without loop counter countdown corruption into VRAM.
   - Verify absence of dummy stubs or fake returns.
2. `src/invaders_engine.s`:
   - Verify authentic reverse ripple drop: cursor 54 down to 0, row 4 dropping before row 3.
   - Verify `invaders_check_low` checks actual Y coordinates of living invaders.
3. Tests & Builds:
   - Verify clean build (`make clean && make`).
   - Verify unit tests under `sim65` (`make test`).
   - Verify live simulator execution (`python3 tests/sim_e2e_test.py`).
   - Check screenshots in `build/screenshots/` to confirm that Row 2 is clean on Title Screen and Rows 4..23 are cleanly cleared during gameplay.

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- Auditor 1 report: `/Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md`
- Worker handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`

## Output Requirements
- Deliver an explicit binary verdict: `CLEAN` or `INTEGRITY VIOLATION`.
- Write report to `report.md` and `handoff.md` in your working directory.
- Notify orchestrator via `send_message`.


## 2026-10-16T22:09:30Z
You are m5_auditor_2, a teamwork_preview_auditor performing forensic integrity verification on Milestone 5 Iteration 2.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, the m5_auditor_1 report at /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_1/report.md, and m5_worker_remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md.

Perform strict forensic integrity auditing:
1. `src/title.s` (`clear_l0_rows`):
   - Verify genuine 65C02 assembly logic.
   - Verify `scratch_byte` ($8B) preservation, `(end_row - start_row + 1) * 40` byte count calculation, and `stx DST_DATA_INC` with `ldx #TILE_SPACE` ($20).
   - Verify absence of countdown byte clobbering in Layer 0 VRAM.
2. `src/invaders_engine.s`:
   - Verify authentic reverse ripple drop (54 down to 0) and `invaders_check_low` Y position checking.
3. Build & Test Verification:
   - Verify clean build (`make clean && make`).
   - Verify unit tests under `sim65` (`make test`).
   - Verify live simulator execution (`python3 tests/sim_e2e_test.py`).
   - Check screenshots in `build/screenshots/` to confirm that Title Screen text is cleanly wiped during gameplay.

Deliver an explicit binary verdict: `CLEAN` or `INTEGRITY VIOLATION`.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m5_auditor_2/report.md and produce handoff.md.
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
