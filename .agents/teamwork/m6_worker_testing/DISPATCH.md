# Dispatch for M6 Testing Worker: E2E Testing Track Infrastructure & sim65 Harness

**Milestone**: M6 (E2E Testing Track & Automation Harness)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing`
**Authoritative References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md`
- `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile` (lines 150-167)
- `/Users/wboyce/git/vc83computer/submodules/vc83basic/tests/` (sim6502 target, test.h, c_wrappers.s)
- `/Users/wboyce/git/vc83computer/simulator/src/` (automation server & screenshot capture)

**Exclusive Write Ownership**:
- `tests/*`
- `TEST_INFRA.md`
- `test` target in `Makefile`

**Tasks & Deliverables**:
1. **Create `TEST_INFRA.md`** at project root following the template in `PROJECT.md` and `PROJECT_PATTERN`:
   - Document testing philosophy, opaque-box requirements, 4-tier methodology (Tier 1 Feature coverage, Tier 2 Boundary/Corner, Tier 3 Pairwise, Tier 4 Real-World scenarios).
   - Document feature inventory mapping and threshold goals.
2. **Setup `sim65` C Unit Test Harness (`tests/`)**:
   - `tests/Makefile` or top-level `Makefile` target `test`: compiles C unit tests using `cl65 -t sim6502` and runs with `sim65`.
   - `tests/sim6502.cfg`: Linker script for sim6502 target matching `vc83basic`.
   - `tests/test.h`: Unit test assertion macros (`TEST_ASSERT`, `TEST_ASSERT_EQ`), test runner entry point.
   - `tests/c_wrappers.s`: C-to-6502 assembly calling wrappers (`__fastcall__`).
   - Mock/stub hardware environment for sim65 execution (mock VRAM, mock VCSS, mock keyboard).
3. **Implement C Unit Test Suites for the 6 Subsystems in Requirement R6**:
   - `tests/invaders_engine_test.c`: Subsystem 1 (One-by-one stepping cursor, skipping dead invaders, edge detection, direction reversal, 8px descent).
   - `tests/collisions_test.c`: Subsystem 2 (Player missile & invader missile hitboxes and collisions against invaders, UFO, tank, and opposing missiles).
   - `tests/shields_test.c`: Subsystem 3 (Shield 2bpp bitmap pixel read/collision and crater erosion at `$A000`).
   - `tests/scoring_test.c`: Subsystem 4 (Scoring 10/20/30 pts, UFO 50/100/150/300 pts, 1,500-pt bonus tank, wave progression).
   - `tests/highscore_test.c`: Subsystem 5 (High score table sorting, qualification, insertion, initial entry state transitions).
   - `tests/sound_test.c`: Subsystem 6 (Sound sequencer tempo countdown, SFX timer & pitch transitions).
4. **Implement Simulator Automation Test Runner (`tests/sim_e2e_test.py`)**:
   - Python script that launches `vc83_sim --sd build/sd.img --automation`, connects to TCP port 8384, sends `EXEC "D:INVADERS.PRG"`, verifies Title Screen, starts game (`SPACE`), moves player tank (`LEFT`/`RIGHT`), fires missiles (`SPACE`), triggers screenshot capture via `.snapshot`, and validates execution.
5. Publish `TEST_READY.md` upon test suite readiness.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Produce report at `/Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing/report.md` and write `handoff.md`.


## 2026-10-16T18:54:53Z
You are m6_worker_testing, a dedicated teamwork_preview_test_writer building Milestone 6 (E2E Testing Track Infrastructure, sim65 Harness & Test Suites).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m6_worker_testing/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and survey report: /Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md.
Build:
1. TEST_INFRA.md at project root
2. tests/sim6502.cfg, tests/test.h, tests/c_wrappers.s, tests/Makefile (or top-level make test integration)
3. C unit test suites for all 6 subsystems in Requirement R6
4. Simulator automation test runner (tests/sim_e2e_test.py) for vc83_sim --automation
5. Publish TEST_READY.md when complete.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
