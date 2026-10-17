# Dispatch Instructions: m7_auditor_final

## Role
Teamwork Preview Forensic Auditor for Milestone 7 (Final Project Integrity Audit & Victory Verification).

## Mission
Perform comprehensive forensic integrity auditing across the entire project (`INVADERS.PRG`, VC83 packaging, assembly source code, assets, audio synthesizer, unit tests, and simulator execution).

## Audit Scope
1. **Packaging & Binary Integrity**:
   - Verify `build/INVADERS.PRG` structure: 4 segments (Code at $00:$0800, Font at $A2:$0000, Tiles at $A3:$0000, Palettes at $B0:$0800).
   - Verify `build/sd.img`: 64MB FAT32 image containing `INVADERS.PRG` and `INVSCORE.DAT`.
2. **Source Code Authenticity**:
   - Inspect all assembly modules in `src/`: verify authentic 65C02 assembly logic.
   - Verify absence of dummy stubs, hardcoded test strings, bypassed routines, or fake returns.
   - Verify all 7 hardening fixes in `src/title.s`, `src/game.s`, `src/ufo.s`, `src/player.s`.
3. **Execution & Test Verification**:
   - Verify `make clean && make` succeeds.
   - Verify all 10 unit test suites under `sim65 --cpu 65c02` pass with exit code 0 (`make test`).
   - Verify live behavioral simulator automation (`python3 tests/sim_e2e_test.py` and `python3 tests/test_m2_graphics_challenger.py`).
   - Verify screenshots in `build/screenshots/` (Title Screen clean, Gameplay clean, all layers rendered).
4. **Final Deliverable**:
   - Deliver explicit binary verdict: `CLEAN` or `INTEGRITY VIOLATION`.
   - Write report to `report.md` and `handoff.md` in your working directory.
   - Notify orchestrator via `send_message`.


## 2026-10-16T22:58:38Z
You are m7_auditor_final, a teamwork_preview_auditor performing the comprehensive final forensic integrity audit on Milestone 7.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m7_auditor_final
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m7_auditor_final/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, TEST_INFRA.md, and m7_worker_hardening handoff at /Users/wboyce/git/invaders/.agents/teamwork/m7_worker_hardening/handoff.md.

Perform comprehensive forensic integrity auditing:
1. Verify `build/INVADERS.PRG` multi-segment binary packaging: 4 segments (Code at $00:$0800, Font at $A2:$0000, Tiles at $A3:$0000, Palettes at $B0:$0800) and `build/sd.img` FAT32 image.
2. Inspect source code in `src/`: verify authentic 65C02 assembly logic across all modules. Verify absence of dummy stubs or fake returns. Verify the 7 hardening fixes.
3. Verify clean build (`make clean && make`).
4. Verify all 10 unit test suites under `sim65 --cpu 65c02` pass with exit code 0 (`make test`).
5. Verify live simulator execution (`python3 tests/sim_e2e_test.py` and `python3 tests/test_m2_graphics_challenger.py`).
6. Inspect screenshots in `build/screenshots/`.

Deliver an explicit binary verdict: `CLEAN` or `INTEGRITY VIOLATION`.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m7_auditor_final/report.md and produce handoff.md.
When complete, notify orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
