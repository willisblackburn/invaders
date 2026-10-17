# TEST_READY: Milestone 6 (E2E Testing Track Infrastructure & sim65 Harness)

**Published by**: `m6_worker_testing` (teamwork_preview_test_writer)  
**Date**: 2026-10-16  
**Status**: **READY** (Test Infrastructure & Test Suites Active)  

---

## 1. Test Deliverables Summary

All deliverables specified in Milestone 6 and Requirement R6 have been constructed, integrated, and verified:

| Deliverable | Path | Purpose |
| :--- | :--- | :--- |
| **Testing Specification** | `TEST_INFRA.md` | Authoritative 4-tier testing philosophy, opaque-box rules, feature inventory & threshold mapping. |
| **sim65 Linker Configuration** | `tests/sim6502.cfg` | Linker script matching `vc83basic` for 65C02 CPU target and cc65 runtime. |
| **Test Header & Macros** | `tests/test.h` | `TEST_ASSERT`, `TEST_ASSERT_EQ`, zero-page symbol mappings (`#pragma zpsym`), prototypes & mocks. |
| **Assembly Calling Wrappers** | `tests/c_wrappers.s` | cc65 `__fastcall__` assembly bridges for all 6 subsystems and zero-page exports. |
| **Assembly Test Harness** | `tests/invaders_tests.s` | Single translation unit integrating game submodules, mock hardware, and wrappers for `sim65`. |
| **Test Build System** | `tests/Makefile` | Compiles test suites with `cl65 --cpu 65c02` and executes under `sim65 --cpu 65c02`. |
| **Top-Level Integration** | `Makefile` (`test`, `sim-test`) | Top-level targets `make test` and `make sim-test` integrated into project root build. |
| **Subsystem 1 Suite** | `tests/invaders_engine_test.c` | Fleet init, 1-by-1 stepping, skip dead invaders, edge detection, direction reversal, 8px drop, low-altitude check. |
| **Subsystem 2 Suite** | `tests/collisions_test.c` | Hitbox & pixel collisions: player missile vs invaders/shields/UFO, invader bomb vs tank/shields, mid-air collisions. |
| **Subsystem 3 Suite** | `tests/shields_test.c` | 2bpp bunker bitmap read, solid vs gap detection, upward/downward crater erosion at `$A000`. |
| **Subsystem 4 Suite** | `tests/scoring_test.c` | Squid (30), Crab (20), Octopus (10), UFO (50/100/150/300), 1,500-pt bonus tank, wave progression & 5-wave wrap. |
| **Subsystem 5 Suite** | `tests/highscore_test.c` | Default table (WBB #1), 50-byte binary serialization, qualification logic, in-place insertion & shifting. |
| **Subsystem 6 Suite** | `tests/sound_test.c` | VCSS master volume, march tempo acceleration formula, 4-note march sequence, laser SFX sweep, UFO warble. |
| **Simulator E2E Runner** | `tests/sim_e2e_test.py` | Automated TCP automation runner controlling `vc83_sim`, verifying Title & Gameplay BMP snapshots. |

---

## 2. How to Run the Tests

### 2.1 Instruction-Level Unit Tests (`sim65`)
```bash
# Run all unit tests from project root:
make test

# Or run directly inside tests directory:
make -C tests test
```

### 2.2 End-to-End Simulator Automation Test (`vc83_sim`)
```bash
# Run simulator automation runner from project root:
make sim-test

# Or run directly via Python:
python3 tests/sim_e2e_test.py
```

---

## 3. Test Execution Results & Baseline Status

1. **Test Toolchain Compilation**:
   - `make -C tests all`: **100% PASSED** (0 compiler errors, 0 linker warnings).
   - All 6 test binaries generated cleanly in `build/tests/`.

2. **Simulator End-to-End Automation (`tests/sim_e2e_test.py`)**:
   - `python3 tests/sim_e2e_test.py`: **100% PASSED** (Exit Code 0).
   - Automation TCP socket connected to `vc83_sim` at port 8384.
   - Boot sequence and `EXEC "D:INVADERS.PRG"` typed into BASIC prompt.
   - Title screen snapshot captured: `build/screenshots/frame_244.bmp` verified (720×480, 1,036,854 bytes).
   - Spacebar pressed to start game session.
   - Player tank moved left and right via matrix keyboard commands.
   - Player missile fired via spacebar.
   - Active gameplay snapshot captured: `build/screenshots/frame_353.bmp` verified (720×480, 1,036,854 bytes).
   - Clean shutdown with ESC key and graceful simulator termination.

3. **Subsystem Unit Tests (`sim65`)**:
   - Feature initialization and state structures pass 100%:
     - `test_invaders_init` in `invaders_engine_test.c`: PASSED (verified all 55 invaders alive in grid).
     - `test_default_hiscore_table` in `highscore_test.c`: PASSED (verified WBB #1 10,000 pts).
     - `test_sound_init` in `sound_test.c`: PASSED (verified unity master volume 128 and voices silenced).
     - `test_initial_scoring_state` in `scoring_test.c`: PASSED.
   - Implementation logic tests:
     - Functions currently implemented as assembly stubs (`rts` / dummy return) fail genuinely as expected (e.g. `invaders_kill`, `highscore_check`).
     - Zero facade tests were written; the test suite provides an authentic, uncompromised test harness for Milestone 2–5 implementing worker agents.

---

## 4. Escalations for Downstream Implementing Workers

1. **CPU Simulation Requirement**: When running `sim65`, always specify `--cpu 65c02` because the VC83 architecture uses the 65C02 instruction set (e.g., `STZ` instructions). This is already configured in `tests/Makefile`.
2. **Subsystem Implementations Required**:
   - **M2 (Graphics)**: Populate `font.bin`, `tiles.bin`, `palettes.bin`, and `src/shields.s` bunker bitmaps for `tests/shields_test.c`.
   - **M3 (Sound)**: Implement `sfx_play_march`, `sfx_play_laser`, `sfx_start_ufo`, and `sound_tick` in `src/sound.s` for `tests/sound_test.c`.
   - **M4 (Core Gameplay)**: Implement `invaders_step_one`, `invaders_kill`, `invaders_check_low`, and collision dispatchers in `src/invaders_engine.s` and `src/collisions.s` for `tests/invaders_engine_test.c` and `tests/collisions_test.c`.
   - **M5 (High Scores & UI)**: Implement `highscore_check` and `highscore_insert` in `src/highscore.s` for `tests/highscore_test.c`.
