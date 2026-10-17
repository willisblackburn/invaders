# Dispatch for M1 Explorer 1: Build System & Linker Configuration

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1`
**Authoritative Documents & References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read this first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md`
- `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile`
- `/Users/wboyce/git/vc83computer/submodules/vc83os/Makefile`
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s` (lines 1321–1403: OS EXEC loader)

**Objective**:
Recommend the concrete technical strategy for:
1. `Makefile` targets: `all`, `build/INVADERS.PRG`, `build/sd.img`, `clean`, `test`.
2. `invaders.cfg` (ca65 linker script) or Python/assembly multi-segment packaging script: how to assemble 65C02 source and produce a valid multi-segment `"VC83"` executable containing:
   - Header: `"VC83"` magic ($56 $43 $38 $33) + 2-byte start address ($0800)
   - Code segment: offset $0800, segment $00, length, code data
   - Tile RAM segment: offset $0000, segment $A2, length, font data
   - Sprite/Invader Tile RAM segment: offset $0000, segment $A3, length, tile data
   - Palette RAM segment: offset $0800, segment $B0, length, palette data
3. FAT32 disk image generation (`build/sd.img`) using `mformat` and `mcopy`, seeding `INVSCORE.DAT` (50 bytes, `WBB` #1 with score 10,000).

Produce `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md` and write `handoff.md`.

## 2026-10-16T17:41:01Z
You are m1_explorer_1, a teamwork_preview_explorer investigating Milestone 1 (Build System & Linker Configuration).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md.
Produce your report at /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md and write handoff.md.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
