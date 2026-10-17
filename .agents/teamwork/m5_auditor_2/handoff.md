# Handoff Report: Milestone 5 Iteration 2 Forensic Audit

## 1. Observation
1. **Source Implementation (`src/title.s:820-867`)**:
   - `clear_l0_rows` saves `start_row` into `scratch_byte` ($8B), computes `(end_row - start_row + 1) * 40` using the hardware multiplier `MUL_A`, `MUL_B`, stores the product in `tmp1:tmp1+1`, loads `ldx #TILE_SPACE` ($20), and writes to VRAM using `stx DST_DATA_INC` inside a 16-bit countdown loop in accumulator `A`.
2. **Reverse Ripple Stepping (`src/invaders_engine.s:8-125, 160-224`)**:
   - `invader_cursor` initializes to 54 (`INVADERS_TOTAL - 1`), scans downward (`dex`), wraps on $< 0$ ($FF) back to 54, toggles `invader_anim_frame`, and flips `invader_dir` with `invader_drop_request = 1` on edge hit.
   - `invaders_check_low` evaluates actual coordinates in `invader_pos_y, x` of the lowest living invader against `TANK_LOGICAL_Y` (184) and `SHIELD_TOP_Y` (144).
3. **Build & Test Results**:
   - `make clean && make`: Exited code 0, generated `build/INVADERS.PRG` (20,423 bytes, 4 valid segments: code at $00:$0800, font at $A2:$0000, tiles at $A3:$0000, palettes at $B0:$0800) and `build/sd.img` (64MB FAT32 disk image containing `INVADERS.PRG` and `INVSCORE.DAT`).
   - `make test`: All 8 unit test suites under `sim65` passed with exit code 0 (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`).
   - `python3 tests/sim_e2e_test.py`: Full live simulator automation passed with exit code 0.
   - `python3 tests/test_m2_graphics_challenger.py`: Full visual challenger harness passed with exit code 0.
4. **Empirical Screenshot Pixel Analysis**:
   - Title Screen (`build/screenshots/frame_441.bmp`): Row 2 ($Y = 72..87$) contains 16 non-black pixels (pure starfield), compared to 5,108 pixels of ASCII countdown string in Iteration 1.
   - Gameplay Screen (`build/screenshots/frame_578.bmp`): Rows 2, 3, 14, 15, 16, 17, 18, 21, and 22 contain exactly 16 non-black pixels each (starfield only). Row 21 (`ESC TO EXIT TO BASIC`) was reduced from 2,380 pixels to 16 pixels. Rows 14–16 (High Score table) were reduced from ~1,400 pixels to 16 pixels.

## 2. Logic Chain
1. *From Observation 1 (`src/title.s`)*: Using `scratch_byte` ($8B) avoids clobbering `end_row` during subtraction (`txa; sec; sbc scratch_byte; inc`). Multiplied by 40, this yields the exact byte count (880 bytes for rows 2..23). Using `ldx #TILE_SPACE` with `stx DST_DATA_INC` ensures that only space characters ($20) are written to VRAM, eliminating the accumulator clobber defect where the countdown value was previously written into VRAM.
2. *From Observation 2 (`src/invaders_engine.s`)*: Scanning from 54 down to 0 ensures that Row 4 drops before Row 3, which drops before Row 2, etc. Each invader moves into space previously vacated by the row below it, preventing visual overwriting. Checking `invader_pos_y, x` directly in `invaders_check_low` ensures accurate invasion triggers during active gameplay.
3. *From Observations 3 and 4 (Build, Tests, and Screenshots)*: Zero compiler or linker errors occur, all unit and E2E automation tests pass, and independent pixel-by-pixel frame analysis confirms that both the Title Screen countdown corruption and the gameplay text superimposition defects are 100% remediated.

## 3. Caveats
No caveats. All components under audit have been verified both statically at the source code level and dynamically via simulated hardware execution.

## 4. Conclusion
**VERDICT: CLEAN.**
Milestone 5 Iteration 2 is fully compliant with all architectural specifications and Demo Mode integrity requirements. The previous binary veto is resolved and the work product is accepted.

## 5. Verification Method
To independently reproduce the audit results, run:
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```
And verify pixel counts in `build/screenshots/`:
```bash
python3 -c '
import struct
for path in ["build/screenshots/frame_441.bmp", "build/screenshots/frame_578.bmp"]:
    with open(path, "rb") as f:
        f.seek(54)
        data = f.read()
    # Row 2 (screen Y=72..87): file offset for 720x480 BMP
    row2_px = sum(1 for y in range(72, 88) for x in range(40, 680)
                  if data[((479 - y) * 720 + x) * 3 : ((479 - y) * 720 + x) * 3 + 3] != b"\x00\x00\x00")
    print(path, "Row 2 non-black pixels:", row2_px)
'
```
Expected output: Row 2 non-black pixels $\le 20$ (starfield only) for both frames.
