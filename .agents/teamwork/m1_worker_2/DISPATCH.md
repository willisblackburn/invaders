# Dispatch for M1 Worker 2: Address Review Feedback (Zero Page & Equates Fixes)

**Milestone**: M1 (Iteration 2)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2`
**Authoritative Documents**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_2/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_2/handoff.md`

**Specific Changes Required**:
1. **Critical Zero-Page Conflict Fix**:
   In `src/invaders.s`, change:
   ```assembly
   zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
   zp_os_api_reserved:     .res $60    ; $20-$7F (OS Kernal, I/O scratch, and FAT32 driver through $6B)
   ```
   so that game variables start at `$0080` (matching standard VC83 programs like `vc83basic`).
   Verify in `build/invaders.map` that:
   - First game variable (`ptr1`) is at `$0080`.
   - All game variables fit within `$0080`–`$00FF` (zero page).
2. **Missing OS Vector**:
   In `src/os.inc`, add `API_EXEC = $E000` (`EXEC: jmp exec` OS entry point, needed for ESC return to BASIC per R3).
3. **Graphics Init Window A**:
   In `src/graphics.s`, add `lda #BANK_SHIELDS; sta BANK_SELECT_A` in `graphics_init` so Layer 1 bunker shields VRAM is mapped to Window A (`$A000`–`$AFFF`) per `PROJECT.md § Interface Contracts (1)`.
4. **Build & Verify**:
   Run `make clean && make`.
   Verify `python3 tools/pack_prg.py --verify build/INVADERS.PRG`.
   Verify `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT`.
   Verify `mdir -i build/sd.img ::`.

Produce report at `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2/report.md` and write `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.


## 2026-10-16T18:07:49Z
You are m1_worker_2, a teamwork_preview_worker for Milestone 1 (Iteration 2).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m1_reviewer_2 handoff: /Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_2/handoff.md.

Implement the three fixes:
1. Reserve $00-$7F in src/invaders.s so game variables start at $80.
2. Add API_EXEC = $E000 in src/os.inc.
3. Add lda #BANK_SHIELDS; sta BANK_SELECT_A in graphics_init (src/graphics.s).
Run `make clean && make`, verify map file and all build artifacts.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2/report.md and produce handoff.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
