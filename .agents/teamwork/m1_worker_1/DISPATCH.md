# Dispatch for M1 Worker 1: Build System, Packaging, & Project Skeleton Implementation

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1`
**Authoritative Documents & Specifications to Read First**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (MANDATORY: read this first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3/report.md`

**Exclusive Write Ownership**:
- `Makefile`
- `invaders.cfg`
- `tools/pack_prg.py`
- `tools/generate_score_dat.py`
- `src/invaders.s`
- `src/config.inc`
- `src/os.inc`
- `src/vcga.inc`
- `src/vcss.inc`
- `src/accel.inc`
- `src/graphics.s` (skeleton/stub)
- `src/artwork.s` (skeleton/stub)
- `src/sound.s` (skeleton/stub)
- `src/invaders_engine.s` (skeleton/stub)
- `src/player.s` (skeleton/stub)
- `src/missiles.s` (skeleton/stub)
- `src/shields.s` (skeleton/stub)
- `src/collisions.s` (skeleton/stub)
- `src/highscore.s` (skeleton/stub)
- `src/title.s` (skeleton/stub)
- `src/game.s` (skeleton/stub)

**Implementation Tasks**:
1. Create `invaders.cfg` for ca65/ld65 targeting `$0800` code, Zero Page `$00`–`$FF`, and BSS `$0400`–`$07FF`.
2. Implement `tools/pack_prg.py` to package `"VC83"` multi-segment binary with segment headers for Code (`$00:$0800`), Font (`$A2:$0000`), Sprites/Tiles (`$A3:$0000`), and Palette RAM (`$B0:$0800`). Include `--verify` and `--inspect` modes.
3. Implement `tools/generate_score_dat.py` generating an exact 50-byte `INVSCORE.DAT` (10 entries × 5 bytes, `WBB` #1 with score 10,000).
4. Implement all include files (`config.inc`, `os.inc`, `vcga.inc`, `vcss.inc`, `accel.inc`) per `m1_explorer_2/report.md`.
5. Implement `src/invaders.s` and all 11 module stubs with proper entry point bootstrap (`start:` configuring banking windows A=$81, C=$C0, D=$B0).
6. Implement `Makefile` with targets:
   - `all`: builds `build/INVADERS.PRG` and `build/sd.img`
   - `build/INVADERS.PRG`: compiles `src/invaders.s` with `ca65`/`ld65` and packages/verifies with `tools/pack_prg.py`
   - `build/sd.img`: generates FAT32 disk image with `mformat -C -F -R 32 -T 131072` and copies `INVADERS.PRG` and `INVSCORE.DAT` via `mcopy`
   - `clean`: removes `build/`
7. Run the build (`make clean && make`) and verify that:
   - `build/INVADERS.PRG` is created and valid.
   - `build/sd.img` is created and contains `INVADERS.PRG` and `INVSCORE.DAT`.
8. Produce `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1/report.md` and write `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.


## 2026-10-16T17:48:50Z
You are m1_worker_1, a teamwork_preview_worker implementing Milestone 1 (Build System, Packaging, & Project Skeleton).
Your working directory is: /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md.
Read reports from M1 explorers:
- /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md
- /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/report.md
- /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_3/report.md

Exclusive write ownership:
Makefile, invaders.cfg, tools/pack_prg.py, tools/generate_score_dat.py, src/invaders.s, src/config.inc, src/os.inc, src/vcga.inc, src/vcss.inc, src/accel.inc, and the 11 stub modules in src/.

Implement the files, run `make clean && make`, verify build/INVADERS.PRG and build/sd.img.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1/report.md and produce handoff.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
