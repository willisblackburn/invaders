# Dispatch for M1 Explorer 3: Multi-Segment Binary Format & SD Image Tooling

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3`
**Authoritative Documents & References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read this first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md`
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s` (lines 1321–1403)
- `/Users/wboyce/git/vc83computer/submodules/vc83os/Makefile`

**Objective**:
Recommend the concrete technical strategy for:
1. Multi-Segment Binary Packaging:
   - Investigate how `vc83os` or other tools package multi-segment binaries.
   - Design a lightweight Python or shell packager (`tools/pack_prg.py`) or `ld65` multi-segment configuration that emits the exact OS EXEC format:
     `"VC83"` magic (4B) + Entry point (2B LE) + segments `[Offset 2B LE][Segment 1B][Length 2B LE][Data bytes...]`.
   - Verify compatibility with `os.s` line 1342–1386.
2. `INVSCORE.DAT` generation:
   - Exact 50-byte layout (10 entries × 5 bytes: 3 ASCII characters + 2-byte little-endian 16-bit score).
   - Entry 1: `"WBB"` with score 10,000 (`$10, $27` little-endian = 10000).
   - Entries 2–10: default initials and descending scores.
3. Makefile rules for `mformat` and `mcopy` to reliably build `build/sd.img` containing both `INVADERS.PRG` and `INVSCORE.DAT`.

Produce `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3/report.md` and write `handoff.md`.


## 2026-10-16T17:41:01Z
You are m1_explorer_3, a teamwork_preview_explorer investigating Milestone 1 (Multi-Segment Binary Format & SD Image Tooling).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md.
Produce your report at /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3/report.md and write handoff.md.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
