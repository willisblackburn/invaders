# VC83 Space Invaders: Test Infrastructure & Verification Specification

**Target**: VC83 Space Invaders (`INVADERS.PRG`)  
**Architecture**: 65C02 CPU, VCGA 2.0 Graphics (4 layers), VCSS Audio Synthesizer, Bus Accelerator  
**Document**: `TEST_INFRA.md`  

---

## 1. Overview & Testing Philosophy

The test infrastructure for VC83 Space Invaders implements a rigorous, dual-track testing regime that guarantees complete functional correctness, arcade authenticity, and zero regression across all subsystems.

### 1.1 Dual-Track Testing Architecture
1. **Track A — Fast Instruction-Level Unit Testing (`sim65`)**:
   - Executes unit test suites compiled for the `sim6502` CPU target using cc65 (`cl65 --cpu 65c02 -t sim6502 -C tests/sim6502.cfg`).
   - Connects high-level C test specifications (`tests/*_test.c`) to assembly language game routines via `__fastcall__` assembly bridges (`tests/c_wrappers.s`).
   - Validates low-level algorithms in isolation: one-by-one stepping cursor, hitbox mathematics, 2bpp crater bitmask operations, score accumulation, high-score table sorting, and audio sequencer state machines.
   - Executes in milliseconds with zero dependencies on GUI windows or host display servers.

2. **Track B — Full System Behavioral & Visual E2E Automation (`vc83_sim`)**:
   - Spawns the behavioral simulator `/Users/wboyce/git/vc83computer/simulator/build/vc83_sim` mounted with the generated FAT32 SD disk image (`build/sd.img`).
   - Interacts over a non-blocking TCP socket (`localhost:8384`) using the simulator's ASCII automation protocol (`tests/sim_e2e_test.py`).
   - Drives boot sequences, sends `EXEC "D:INVADERS.PRG"` keystrokes, launches game sessions, moves the tank, fires missiles, triggers frame snapshots via `.snapshot` triggers, and validates 720×480 uncompressed BMP graphics output.

### 1.2 Testing Philosophy & Anti-Facade Principles
- **Opaque-Box Verification**: Tests inspect and assert observable behavior: modified zero-page states, memory buffers, return registers, and framebuffers.
- **No Facade Tests**: Tests exercise genuine assembly logic. No hardcoded or dummy assertions that pass regardless of implementation state are permitted.
- **Progressive Testability & Defect Escalation**: Test suites fail gracefully when underlying features are stubbed or defective, providing clear diagnostics and line numbers for implementing worker agents.
- **Independence & Clean Slate**: Every test case initializes its own state via `reset_mock_environment()` or subsystem setup routines, preventing state leakage across test cases.

---

## 2. Test Harness Layout & Components

```
tests/
├── sim6502.cfg             # cc65 linker configuration for sim6502 target
├── test.h                  # C unit test assertion macros, equates & ZP mappings
├── c_wrappers.s            # C-to-65C02 __fastcall__ calling wrappers & symbol exports
├── invaders_tests.s        # Assembly harness translation unit (mocks & submodules)
├── Makefile                # Test build rules (compiles with cl65, runs with sim65)
├── invaders_engine_test.c  # Subsystem 1: Invaders stepping cursor, edge detection & descent
├── collisions_test.c       # Subsystem 2: Missile & actor hitbox and pixel collision detection
├── shields_test.c          # Subsystem 3: 2bpp bunker bitmap pixel read & crater erosion
├── scoring_test.c          # Subsystem 4: Point awards, bonus tank at 1,500, wave progression
├── highscore_test.c        # Subsystem 5: Top-10 qualification, sorting, insertion & format
├── sound_test.c            # Subsystem 6: VCSS sound sequencer, march tempo & SFX timers
└── sim_e2e_test.py         # Track B automated simulator runner with screenshot validation
```

---

## 3. Four-Tier Testing Methodology

### Tier 1: Feature Coverage (>=5 Tests per Subsystem)

#### Subsystem 1: Invaders Formation & Stepping Engine (`invaders_engine_test.c`)
1. `test_invaders_init`: Verifies `invaders_alive_cnt == 55`, `invader_cursor == 0`, `invader_dir == 0`, `invader_edge_hit == 0`, and all 55 grid elements set to 1.
2. `test_invaders_kill`: Kills first, middle, and last invaders (indices 0, 27, 54); verifies `invader_alive_grid` state and count decrement.
3. `test_invaders_step_one_cursor_advance`: Verifies `invader_cursor` increments and animation frame toggles.
4. `test_invaders_skip_dead`: Verifies that stepping cursor skips multiple dead invaders and locates the next living invader.
5. `test_invaders_edge_hit_and_reversal`: Verifies that boundary contact sets `invader_edge_hit`, reverses direction, and lowers formation by 8px on fleet wrap.
6. `test_invaders_check_low`: Verifies return codes: 0 (safe), 1 (invaded shields at Y=144), 2 (invaded tank at Y=184 -> Game Over).

#### Subsystem 2: Hitboxes & Collisions (`collisions_test.c`)
7. `test_player_missile_vs_invader_hit`: Verifies missile overlapping alive invader destroys invader, deactivates missile, and decrements fleet count.
8. `test_player_missile_vs_invader_miss`: Verifies missile flying past invader preserves invader and keeps missile active.
9. `test_player_missile_vs_dead_invader`: Verifies missile passing through coordinates of destroyed invader causes no collision.
10. `test_player_missile_vs_ufo`: Verifies missile hitting flying UFO awards score, deactivates missile, and sets `ufo_active = 0`.
11. `test_invader_missile_vs_player_tank`: Verifies invader bomb hitting player tank decrements `player_lives` and triggers death.
12. `test_missile_vs_missile_midair`: Verifies mid-air collision between opposing missiles deactivates both missiles.
13. `test_player_missile_vs_shields_collision`: Verifies missile hitting shield bitmap at Y=150 is consumed.

#### Subsystem 3: Shields 2bpp Bitmap & Crater Erosion (`shields_test.c`)
14. `test_shields_init`: Verifies pristine bunker bitmaps loaded into Window A (`$A000`–`$AFFF`) with >100 solid bytes.
15. `test_shield_pixel_collision_inside_bunker`: Verifies `shield_check_collision` returns 1 (Carry set) for points inside bunker solid pixels.
16. `test_shield_pixel_collision_outside_bunker`: Verifies `shield_check_collision` returns 0 for empty space between bunkers.
17. `test_shield_collision_outside_y_band`: Verifies points above Y=144 or below Y=175 return 0 without accessing out-of-bounds memory.
18. `test_shield_crater_erosion_upward`: Verifies player missile crater carves zeros into `$A000` bitmap and subsequent collision check returns 0.
19. `test_shield_crater_erosion_downward`: Verifies invader bomb crater carves downward crater zeros into `$A000`.

#### Subsystem 4: Scoring, Bonus Life & Wave Progression (`scoring_test.c`)
20. `test_initial_scoring_state`: Verifies startup score = 0, lives = 3, wave = 0, bonus life unearned.
21. `test_invader_row_point_awards`: Verifies top row squid = 30 pts, middle crab = 20 pts, bottom octopus = 10 pts.
22. `test_ufo_mystery_scoring`: Verifies UFO mystery score awards valid arcade values (50, 100, 150, or 300 pts).
23. `test_bonus_life_awarded_at_1500`: Verifies score crossing 1,500 grants 1 extra tank and subsequent increases do not grant additional lives.
24. `test_wave_progression`: Verifies clearing all 55 invaders increments `current_wave`, revives fleet, and drops starting Y by 8px.
25. `test_wave_wrap_after_5_waves`: Verifies wave count wraps cleanly back to 0 after wave 4 (5 waves total).

#### Subsystem 5: High Score Table Persistence & Entry (`highscore_test.c`)
26. `test_default_hiscore_table`: Verifies Rank 1 seeded with `WBB` (10,000 pts) and 50-byte fixed binary format.
27. `test_highscore_qualification`: Verifies scores >10,000 qualify at rank 0, scores between ranks qualify at appropriate index, and scores $\le$ Rank 10 fail (-1).
28. `test_highscore_insertion_and_shift`: Verifies inserting a new qualifying score shifts lower scores down and drops the 11th entry.

#### Subsystem 6: Sound Engine & SFX Subsystem (`sound_test.c`)
29. `test_sound_init`: Verifies master stereo volumes set to 128 (unity) and all 8 voices initialized with zero velocity.
30. `test_march_tempo_formula`: Verifies tempo formula $\max(4, \text{Alive})$: 55 alive $\to$ 55 frames, 20 $\to$ 20, 4 $\to$ 4, 1 $\to$ 4.
31. `test_march_4_note_sequence`: Verifies Voice 4 note index cycles continuously 0 $\to$ 1 $\to$ 2 $\to$ 3 $\to$ 0.
32. `test_laser_sfx_trigger`: Verifies `sfx_play_laser` loads non-zero duration into `sfx_laser_timer`.
33. `test_ufo_warble_start_stop`: Verifies `sfx_start_ufo` sets `sfx_ufo_state = 1` and `sfx_stop_ufo` resets state to 0.
34. `test_sound_tick_timer_decrement`: Verifies 60 Hz frame tick decrements active sound timers.

---

### Tier 2: Boundary & Corner Cases

1. **Fleet Boundary Edge Cases**:
   - Rightmost living invader reaches logical X=288 (`TANK_MAX_X` boundary) $\to$ `invader_edge_hit` latched immediately.
   - Leftmost living invader reaches logical X=16 (`TANK_MIN_X` boundary) $\to$ `invader_edge_hit` latched immediately.
   - Fleet reduced to 1 living invader $\to$ cursor steps that invader every frame, generating maximum authentic speedup.
2. **Hitbox Edges & Corners**:
   - Missile coordinate exactly on boundary pixel ($X = \text{box}_{\text{left}}$, $Y = \text{box}_{\text{top}}$) $\to$ collision registers.
   - Missile coordinate 1 pixel outside bounding box $\to$ zero collision.
3. **Shield Boundary Clamping**:
   - Missile hitting top shield border ($Y = 144$) $\to$ erosions do not underflow into Layer 0/2 memory.
   - Missile hitting bottom shield border ($Y = 175$) $\to$ erosions do not overflow past `$A9FF`.
4. **Scoring Overflow & Extreme Boundaries**:
   - Score crossing 65,535 boundary $\to$ 16-bit math behaves deterministically without CPU hang.
   - Exact tie with Rank 10 score (1,000 pts) $\to$ does not qualify (arcade rule: must strictly beat existing score).

---

### Tier 3: Cross-Feature / Pairwise Combinations

1. **Invader Stepping + Shield Collision**: Invader dropping into shield Y band ($Y \ge 144$) erodes bunker pixels directly beneath its sprite.
2. **Missile Collision + Score Award + Bonus Life**: Player missile destroying row 0 invader advances score by 30; if passing 1,500, simultaneously increments `player_lives` from 3 to 4.
3. **Fleet Depletion + March Acceleration + Wave Reset**: Destroying 54th invader accelerates march tempo to 4 frames; destroying 55th halts march, increments `current_wave`, drops origin Y by 8px, and restores march tempo to 55.
4. **Dual Missile Collision in Bunker Gap**: Player missile and invader missile meeting in open air between bunkers destroy each other without carving shield craters.

---

### Tier 4: Real-World Gameplay Scenarios (Automated via `sim_e2e_test.py`)

1. **Cold Boot & OS Multi-Segment Load**:
   - Bootloader loads OS Kernal and initializes BASIC REPL.
   - `EXEC "D:INVADERS.PRG"` reads 4 binary segments from SD card into RAM `$0800`, Tile RAM `$A2`/`$A3`, and Palette RAM `$B0`.
   - Title screen renders top 10 high scores over procedural twinkling starfield.
2. **Player Tank Control & Missile Barrage**:
   - Spacebar transitions state machine from Title $\to$ Gameplay.
   - Left/Right keyboard matrix inputs move player tank between $X=16$ and $X=288$.
   - Firing Spacebar spawns player missile sprite and plays laser sound effect.
3. **Screenshot Verification**:
   - Frame 244+ captured via `.snapshot` trigger verifies 720×480 24bpp BMP title screen geometry.
   - Frame 350+ captured during active gameplay verifies player tank, shields, and invaders rendered on display.

---

## 4. Feature Inventory Mapping

| Requirement | Feature | Unit Test File | Automation Verification |
| :--- | :--- | :--- | :--- |
| **R1** | Multi-Segment PRG Packaging | `tools/pack_prg.py --verify` | `EXEC "D:INVADERS.PRG"` executes cleanly |
| **R1** | FAT32 Disk Image (`sd.img`) | `tools/generate_score_dat.py` | Mounted via `--sd build/sd.img` |
| **R2** | VCGA 4-Layer Configuration | `tests/shields_test.c` | Title & Gameplay 720×480 BMP verification |
| **R3** | One-by-One Stepping Cursor | `tests/invaders_engine_test.c` | Visual invader stepping across frames |
| **R3** | Hitboxes & Actor Collisions | `tests/collisions_test.c` | Missile/Invader collision handling |
| **R3** | Shield 2bpp Crater Erosion | `tests/shields_test.c` | Crater carving in Window A `$A000` |
| **R3** | Tank Controls & Bounds | `tests/collisions_test.c` | Left/Right keydown/keyup commands |
| **R4** | High Scores Table Persistence | `tests/highscore_test.c` | `INVSCORE.DAT` reading & default `WBB` #1 |
| **R5** | VCSS Synthesizer & Audio SFX | `tests/sound_test.c` | Master volume 128, tempo acceleration |
| **R6** | `sim65` Unit Test Harness | `tests/Makefile` (`make test`) | All 6 test suites compiled and executed |
| **R6** | Simulator Automation Runner | `tests/sim_e2e_test.py` | End-to-end socket control & screenshot capture |

---

## 5. Verification Commands & Execution

### Running the `sim65` C Unit Test Suite
```bash
# From project root:
make test

# Or directly in tests directory:
make -C tests test
```
*Expected Output*: Compiles all 6 C unit test files and the assembly harness (`invaders_tests.s`) into `build/tests/`, runs each under `sim65 --cpu 65c02`, and prints assertion logs.

### Running the End-to-End Simulator Automation Runner
```bash
# From project root:
make sim-test

# Or directly via Python:
python3 tests/sim_e2e_test.py
```
*Expected Output*: Spawns `vc83_sim`, connects to automation port 8384, sends keystrokes, verifies Title Screen and Active Gameplay BMP snapshots in `build/screenshots/`, and exits status 0.
