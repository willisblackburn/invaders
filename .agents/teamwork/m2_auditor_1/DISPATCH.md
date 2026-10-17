# DISPATCH — m2_auditor_1

## Identity
- Role: M2 Forensic Auditor
- Archetype: teamwork_preview_auditor
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_auditor_1
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Scope
Perform strict forensic integrity auditing of Milestone 2 (Graphics Engine & Custom Artwork):
1. **Asset Authenticity**:
   - Verify `tools/generate_assets.py` synthesizes authentic, non-dummy font glyphs, sprites, and palettes.
   - Verify `build/assets/font.bin` (4096 bytes), `tiles.bin` (4096 bytes), and `palettes.bin` (2048 bytes) contain non-trivial pixel patterns and valid RGB555 palettes.
2. **Assembly & Packaging Authenticity**:
   - Verify `src/graphics.s`, `src/shields.s`, `src/artwork.s` contain genuine 65C02 assembly routines and data structures.
   - Verify `build/INVADERS.PRG` packages all 4 segments into valid load addresses ($00:$0800, $A2:$0000, $A3:$0000, $B0:$0800).
3. **Runtime & Visual Verification**:
   - Launch `vc83_sim` with automation socket.
   - Send `EXEC "D:INVADERS.PRG"` with proper character delays (>= 0.12s).
   - Capture a screenshot and inspect actual pixel data (DO NOT just check 54-byte BMP header!). Check green pixels for bunkers, color diversity for invaders, starfield pixels, and tank sprite.
4. **Integrity Verdict**:
   - Report `CLEAN` or `INTEGRITY VIOLATION` with full evidence in `report.md` and `handoff.md`.
5. Notify orchestrator via `send_message`.

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/handoff.md`


## 2026-10-16T19:28:37Z
[Message] timestamp=2026-10-16T19:28:37Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH content=You are m2_auditor_1, a teamwork_preview_auditor performing forensic integrity verification on Milestone 2 (Graphics Engine & Custom Artwork).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_auditor_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m2_auditor_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m2_worker_graphics handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/handoff.md.

Forensic audit:
- Verify tools/generate_assets.py generates authentic 4bpp arcade font glyphs, sprites, and RGB555 palettes (no dummy/placeholder bytes).
- Verify build/INVADERS.PRG contains genuine segments at proper memory banks ($00, $A2, $A3, $B0).
- Launch vc83_sim via automation socket, send `EXEC "D:INVADERS.PRG"` with proper delay (>= 0.12s), capture frame screenshot, and perform pixel-level analysis (inspect non-empty screen, bunker green pixels, invader colors, tank sprite).
- Report CLEAN or INTEGRITY VIOLATION with full evidence in report.md and handoff.md.
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
