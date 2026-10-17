# Progress: Milestone 1 (Iteration 2) Fixes

Last visited: 2026-10-16T18:14:40Z

- [x] Initial briefing and dispatch review completed.
- [x] Investigate target files: `src/invaders.s`, `src/os.inc`, `src/graphics.s`.
- [x] Apply Fix 1: Reserve $00-$7F in `src/invaders.s` (`zp_os_api_reserved: .res $60`).
- [x] Apply Fix 2: Add `API_EXEC = $E000` in `src/os.inc`.
- [x] Apply Fix 3: Add `lda #BANK_SHIELDS; sta BANK_SELECT_A` in `src/graphics.s`.
- [x] Build & Verify: `make clean && make`, check map file, verify PRG, DAT, and sd.img.
- [x] Write report.md and handoff.md.
- [x] Send message to orchestrator.
