# Dispatch for M1 Challenger 1: Empirical Verification of Build Artifacts & Disk Image

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_challenger_1`
**Authoritative Documents**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1/handoff.md`

**Tasks**:
1. Empirically verify `make clean && make`.
2. Empirically verify `build/INVADERS.PRG`:
   - Inspect raw binary header bytes: verify `"VC83"` magic at offset 0, entry point `$0800` at offset 4.
   - Parse each 5-byte segment header: verify offset, segment, length, and sum of segment lengths against total file size.
   - Verify Segments: Code at `$00:$0800`, Font at `$A2:$0000`, Tiles at `$A3:$0000`, Palettes at `$B0:$0800`.
3. Empirically verify `build/sd.img`:
   - Check filesystem integrity with `mdir -i build/sd.img ::`.
   - Extract `INVSCORE.DAT` from disk image via `mcopy` and verify size is exactly 50 bytes.
   - Verify rank 1 is `"WBB"` with score 10,000 (`$10, $27`).
4. Provide your verdict: `APPROVE` or `REJECT`.
Write `report.md` and `handoff.md` in your working directory.

## 2026-10-16T17:57:30Z

You are m1_challenger_1, a teamwork_preview_challenger for Milestone 1 (Empirical Build & Disk Image Verification).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_challenger_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_challenger_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m1_worker_1 handoff.
Empirically verify make clean && make, inspect binary headers of build/INVADERS.PRG, parse segment headers, verify build/sd.img and INVSCORE.DAT. Output report and handoff.md with verdict (APPROVE / REJECT).
When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
