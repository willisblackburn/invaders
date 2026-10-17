# Dispatch for M1 Reviewer 3: Verification of Iteration 2 Fixes

**Milestone**: M1 (Iteration 2 Verification)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_3`
**Authoritative Documents**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_2/report.md` (Read the original issues!)
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2/handoff.md`

**Tasks**:
1. Verify that `src/invaders.s` reserves `$00`–`$7F` and that game variables start at `$0080` (`ptr1`). Verify that `build/invaders.map` shows `ptr1` at `$0080` and `ZEROPAGE` fits within `$00FF`.
2. Verify that `src/os.inc` defines `API_EXEC = $E000`.
3. Verify that `src/graphics.s` sets `BANK_SELECT_A = BANK_SHIELDS`.
4. Run `make clean && make`, verify build products.
5. Provide your verdict: `APPROVE` or `REQUEST_CHANGES`.
Write report and handoff.md.


## 2026-10-16T18:15:32Z
[Message] timestamp=2026-10-16T18:15:32Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH
You are m1_reviewer_3, a teamwork_preview_reviewer verifying the fixes in Milestone 1 (Iteration 2).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_3
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_3/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, m1_reviewer_2 handoff, and m1_worker_2 handoff.
Verify that:
1. Zero Page $00-$7F is reserved, game variables start at $0080 (ptr1), and build/invaders.map confirms this.
2. API_EXEC = $E000 is defined in src/os.inc.
3. graphics_init in src/graphics.s sets BANK_SELECT_A = BANK_SHIELDS.
4. make clean && make builds cleanly with zero warnings/errors.
Output your report and handoff.md with verdict (APPROVE / REQUEST_CHANGES).
When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
