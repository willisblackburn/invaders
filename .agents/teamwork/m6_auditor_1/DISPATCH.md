# Dispatch for M6 Forensic Auditor: Testing Track Integrity Audit

**Milestone**: M6 (E2E Testing Track Infrastructure & sim65 Harness)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1`
**Authoritative References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/TEST_INFRA.md`
- `/Users/wboyce/git/invaders/TEST_READY.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing/handoff.md`

**Tasks**:
Perform strict forensic integrity auditing on Milestone 6:
1. Verify that `tests/*_test.c` are genuine C test files that compile to real 65C02 test binaries and genuinely test the game logic (absence of hardcoded test bypasses, empty assertions, or always-true dummies).
2. Verify that `tests/sim_e2e_test.py` actually drives `vc83_sim` over TCP socket, sends authentic keypresses, and inspects real captured BMP screenshots rather than mocking output.
3. Verify that `tests/c_wrappers.s` and `tests/invaders_tests.s` correctly bridge C tests to game assembly modules without bypassing functionality.
4. Report `CLEAN` or `INTEGRITY VIOLATION` with full evidence in report and handoff.md.

## 2026-10-16T19:18:08Z
[Message] sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH
You are m6_auditor_1, a teamwork_preview_auditor performing forensic integrity verification on Milestone 6.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m6_auditor_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, TEST_INFRA.md, TEST_READY.md, and m6_worker_testing handoff.
Perform strict forensic integrity auditing: verify authentic C test assertions, genuine sim65 compilation and execution, genuine simulator TCP automation in tests/sim_e2e_test.py, and real BMP screenshots in build/screenshots/. Absence of hardcoded dummies, facades, or cheated outputs.
Report CLEAN or INTEGRITY VIOLATION with full evidence in report and handoff.md.
When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
