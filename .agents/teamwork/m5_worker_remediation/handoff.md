# Handoff Report: Milestone 5 Iteration 2 Remediation

## 1. Observation
1. **Source Modifications**:
   - `src/title.s` lines 820–868 (`clear_l0_rows`):
     - Saved `start_row` in `scratch_byte` ($8B).
     - Calculated row count via `txa; sec; sbc scratch_byte; inc`.
     - Multiplied row count by 40 via Bus Accelerator multiplier to set `tmp1:tmp1+1`.
     - Loaded `ldx #TILE_SPACE` ($20) and wrote via `stx DST_DATA_INC`, leaving accumulator `A` dedicated to the 16-bit countdown without corrupting VRAM data.
   - `src/invaders_engine.s`:
     - In `invaders_init`: initialized `invader_cursor = INVADERS_TOTAL - 1` (54).
     - In `invaders_step_one`: decremented cursor (`dex`), wrapped on `< 0` ($FF) resetting to 54, and invoked `invaders_handle_wrap`.
     - In `invaders_check_low`: checked actual `invader_pos_y, x` of the lowest living invader, with fallback to `invader_origin_y + row * 16`.
   - `tests/invaders_engine_test.c`:
     - Updated cursor initialization in `setup_test_formation` to 54, and zeroed `invader_pos_x` and `invader_pos_y` arrays to prevent test cross-contamination.
     - Updated assertions across `test_invaders_init`, `test_invaders_step_one_cursor_advance`, `test_invaders_skip_dead`, `test_invaders_edge_hit_and_reversal`, and `test_invaders_rippling_drop_pass`.
     - Added assertions for `invader_pos_y` altitude checks.
   - `tests/sim_e2e_test.py`:
     - Parameterized `verify_bmp` for `mode="title"` and `mode="gameplay"` with strict bounding-box checks.
     - Switched `space` and `esc` automation from transient `keypress` to held `keydown`/`keyup` pairs for reliable matrix polling.
2. **Empirical Measurements**:
   - `make clean && make`: Built `build/INVADERS.PRG` (20,423 bytes) and `build/sd.img` (64MB FAT32) with exit code 0.
   - `make test`: All 8 unit test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`) passed under `sim65` with exit code 0.
   - `python3 tests/sim_e2e_test.py`: Title and Gameplay snapshots verified with exit code 0.
     - Title Screen Row 2 non-black pixels: 16 px (threshold <= 200, was 5,108 px).
     - Gameplay Screen Row 21 ("ESC TO EXIT TO BASIC") non-black pixels: 12 px (threshold <= 300, was 2,376 px).
     - Gameplay Screen High Score table residue: 16 px (threshold <= 400, was ~4,000 px).
   - `python3 tests/test_m2_graphics_challenger.py`: Passed all screen geometry, starfield, HUD, 4 bunkers, 55 invaders, and player tank checks with exit code 0.

## 2. Logic Chain
1. *From Observation 1 (`src/title.s`)*: Using `scratch_byte` preserves `start_row` without clobbering `end_row` during subtraction. Computing `(end_row - start_row + 1) * 40` yields the exact byte count (880 bytes for rows 2..23). Using register `X` to store `#TILE_SPACE` ($20) and `stx DST_DATA_INC` ensures that VRAM receives only clean space tiles, while `A` handles the 16-bit countdown loop.
2. *From Observation 1 (`src/invaders_engine.s`)*: In a 5x11 grid where indices 0..10 represent the top row and 44..54 represent the bottom row, iterating downward from 54 to 0 ensures that Row 4 steps and drops first into empty space below. Subsequent rows drop into spaces previously vacated by the row beneath them. This completely eliminates invader overwriting during ripple drop.
3. *From Observation 1 (`tests/invaders_engine_test.c`)*: Zeroing `invader_pos_x` and `invader_pos_y` in `setup_test_formation` ensures tests running after `test_invaders_rippling_drop_pass` start with clean mock state, allowing `test_invaders_check_low` to test both the fallback mode and explicit coordinates without side effects.
4. *From Observation 1 (`tests/sim_e2e_test.py`)*: Because the game directly polls the memory-mapped keyboard matrix at 60 Hz, instantaneous automation keypress pulses (which set and cleared the bit within the same microsecond) were missed. Emitting `keydown`, waiting 0.1–0.2s, and emitting `keyup` reliably triggers state transitions in the simulator.

## 3. Caveats
- No caveats. All tasks in the dispatch are fully resolved, implemented, and empirically verified against the VC83 hardware simulator.

## 4. Conclusion
Milestone 5 Iteration 2 Remediation is complete and production-ready:
- Title Screen Layer 0 corruption is completely eliminated.
- Layer 0 Title Screen text is cleanly wiped upon transitioning to gameplay.
- Reverse-order ripple drop (54 down to 0) operates correctly without overwriting lower invaders.
- Unit and end-to-end integration test suites pass with exit code 0.

## 5. Verification Method
Execute the four standard verification commands from the project root:
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
All commands must exit with status 0.
Bitmap verification:
- Inspect `build/screenshots/frame_*.bmp` files to verify that Row 2 is clean transparent space on the Title Screen and Rows 4..23 are cleanly cleared during gameplay.
