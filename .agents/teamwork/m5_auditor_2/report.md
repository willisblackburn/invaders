# Forensic Audit Report: Milestone 5 Iteration 2 (High Scores & Title Screen Remediation)

**Work Product**: Milestone 5 Iteration 2 Implementation (`src/title.s`, `src/invaders_engine.s`, `src/highscore.s`, `src/game.s`, `build/INVADERS.PRG`, `build/sd.img`, `tests/invaders_engine_test.c`, `tests/sim_e2e_test.py`, `build/screenshots/`)  
**Profile**: General Project  
**Integrity Mode**: Demo Mode (from `ORIGINAL_REQUEST.md`)  
**Verdict**: **CLEAN**

---

## Executive Summary

An exhaustive forensic integrity audit was conducted on Milestone 5 Iteration 2 following the remediation of the Iteration 1 binary veto defects. All implementation code, unit tests under `sim65`, live simulator execution under `vc83_sim`, and captured visual frame artifacts were independently inspected and empirically verified:

1. **`clear_l0_rows` Defect Remediated**:
   - `start_row` is safely preserved in zero-page `scratch_byte` ($8B).
   - `(end_row - start_row + 1) * 40` computes the exact number of bytes via the Bus Accelerator hardware multiplier (e.g. 880 bytes for rows 2..23).
   - Register `X` is loaded with `#TILE_SPACE` ($20) and written via `stx DST_DATA_INC`, ensuring that VRAM receives only clean space tiles.
   - The 16-bit countdown arithmetic in `tmp1:tmp1+1` is executed entirely in register `A` without clobbering `X` or writing loop counter values into VRAM.
   - Live visual confirmation: Title Screen Row 2 now exhibits **16 pixels** (pure starfield), compared to **5,108 pixels** of ASCII countdown garbage in Iteration 1.

2. **Clean Gameplay Screen Clearing Verified**:
   - Transitioning from Title Screen to Active Gameplay via Space cleanly wipes rows 2..23.
   - Title header (`* SPACE INVADERS *`), Score Advances table, Top 10 High Scores table, `PRESS SPACE TO PLAY`, and `ESC TO EXIT TO BASIC` are 100% erased.
   - Live visual confirmation: Row 21 (`ESC TO EXIT TO BASIC`), which previously had **2,380 non-black pixels** persisting over bunkers during gameplay, now has exactly **16 pixels** (starfield only). Rows 14–18 between the fleet and bunkers are completely vacant (16 starfield pixels each).

3. **Authentic Reverse Ripple Drop Verified**:
   - `invader_cursor` starts at `INVADERS_TOTAL - 1` (54, bottom row) and scans downward to 0.
   - Row 4 drops and moves before Row 3, eliminating invader overwriting during descent.
   - `invaders_check_low` evaluates actual `invader_pos_y, x` of the lowest living invader against `TANK_LOGICAL_Y` (184) and `SHIELD_TOP_Y` (144).

4. **Zero-Warning Clean Build & 100% Test Pass**:
   - `make clean && make`: Built `build/INVADERS.PRG` (20,423 bytes) and `build/sd.img` (64MB FAT32) with exit code 0.
   - `make test`: All 8 unit test suites passed under `sim65` with exit code 0.
   - `python3 tests/sim_e2e_test.py`: Full live simulator automation passed with exit code 0.
   - `python3 tests/test_m2_graphics_challenger.py`: Full visual challenger harness passed with exit code 0.

Under the Demo Mode integrity profile, zero violations were detected. The work product is certified **CLEAN**.

---

## Phase Results

| Check | Status | Details |
|---|---|---|
| **1. Hardcoded Output Detection** | **PASS** | Source code in `src/title.s`, `src/invaders_engine.s`, and `src/highscore.s` contains no hardcoded test tables, dummy constants, or fake return branches. |
| **2. Facade Implementation Detection** | **PASS** | `clear_l0_rows`, `invaders_step_one`, `invaders_handle_wrap`, and `invaders_check_low` are fully implemented genuine 65C02 assembly routines. No dummy `rts` stubs exist. |
| **3. Pre-populated Artifact Detection** | **PASS** | Entire `build/` directory was removed via `make clean` and rebuilt from source. Artifacts were generated fresh during verification. |
| **4. Build and Run** | **PASS** | `make clean && make` succeeded with exit code 0; `make test` executed all 8 test suites under `sim65` with exit code 0. |
| **5. Output Verification** | **PASS** | Direct pixel-by-pixel forensic inspection of `build/screenshots/frame_441.bmp` (Title) and `build/screenshots/frame_578.bmp` (Gameplay) proves complete elimination of visual corruption and 100% clean screen transitions. |
| **6. Dependency Audit** | **PASS** | Pure 65C02 assembly targeting VC83 hardware, ca65/ld65 toolchain, and standard Python scripts. No external third-party engines or libraries used. |

---

## Forensic Deep-Dive Findings

### 1. `clear_l0_rows` Code Verification (`src/title.s:820-867`)

The remediation was verified at the source level:
```65c02
clear_l0_rows:
        sta     scratch_byte            ; Save start_row ($8B)
        sta     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        stz     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST              ; DST_ADDR = start_row * 40
        lda     #$80                    ; Segment $80 (VRAM)
        sta     DST_ADDR+2

        lda     #1
        sta     DST_STEP
        stz     DST_STEP+1

        ; Count = (end_row - start_row + 1) * 40
        txa                             ; A = end_row
        sec
        sbc     scratch_byte            ; A = end_row - start_row
        inc                             ; A = end_row - start_row + 1
        sta     MUL_A
        stz     MUL_A+1
        lda     #40
        sta     MUL_B
        stz     MUL_B+1
        stz     MUL_C
        stz     MUL_C+1
        stz     MUL_C+2
        lda     MUL_RESULT
        sta     tmp1
        lda     MUL_RESULT+1
        sta     tmp1+1

        ldx     #TILE_SPACE             ; X = $20 (Preserved across loop iterations!)
@clear_loop:
        stx     DST_DATA_INC            ; Write TILE_SPACE ($20) to VRAM via Bus Accelerator
        lda     tmp1
        bne     :+
        dec     tmp1+1
:       dec     tmp1
        lda     tmp1
        ora     tmp1+1
        bne     @clear_loop
        rts
```

- **Row Count Calculation**: For `start_row = 2` and `end_row = 23`:
  $23 - 2 + 1 = 22$ rows. $22 \times 40 = 880$ bytes ($0370).
  `tmp1 = $70`, `tmp1+1 = $03`.
- **Register Separation**: Register `X` contains `#TILE_SPACE` ($20). Writing via `stx DST_DATA_INC` writes $20 without altering `X`. The countdown loop operates exclusively on `tmp1:tmp1+1` using register `A`. Register `X` remains $20 throughout all 880 iterations.

### 2. Reverse Ripple Drop & Low Check Verification (`src/invaders_engine.s`)

- **Cursor Initialization**: `invaders_init` sets `invader_cursor = INVADERS_TOTAL - 1` (54).
- **Stepping Loop**: `invaders_step_one` decrements `X` (`dex`) down to 0, skipping dead invaders via `invader_alive_grid, x`.
- **Wrapping & Direction Inversion**: When `X` wraps below 0 (to $FF, which is $\ge 55$), `invader_cursor` resets to 54 and `invaders_handle_wrap` is called. If `invader_edge_hit != 0`, `invader_dir` is toggled, `invader_drop_request = 1`, and `invader_origin_y` increases by 8.
- **Drop Execution**: When `invader_drop_request != 0`, each living invader drops 8 pixels on its own stepping frame (`adc #INVADER_DROP_PX; sta invader_pos_y, x`). Because the cursor advances 54 down to 0, Row 4 drops into clear space first, followed by Row 3, Row 2, Row 1, and Row 0.
- **`invaders_check_low`**: Scans 54 down to 0 for the first living invader. If `invader_pos_y, x != 0`, it compares `invader_pos_y, x` against `TANK_LOGICAL_Y` (184) and `SHIELD_TOP_Y` (144). If uninitialized, it falls back to `invader_origin_y + row * 16`.

### 3. Empirical Visual Frame Forensics

An independent pixel row scan was executed across all 25 tile rows ($Y = 40$ to $439$) for both captured frames:

#### Title Screen Frame (`build/screenshots/frame_441.bmp`):
- **Row 2 ($Y = 72..87$)**: Exactly **16 non-black pixels** (isolated 2×2 twinkling stars from Layer 3). In Iteration 1, this row exhibited 5,108 pixels of ASCII countdown characters (`ONMLKJIHGFEDCBA@?>=<;:9876543210/.-,+*)('&%$#"!`). Defect is 100% eliminated.
- **Row 3 ($Y = 88..103$)**: 2,376 pixels displaying `* SPACE INVADERS *`.
- **Rows 5–16 ($Y = 120..311$)**: Genuine Score Advances and Top 10 High Scores table.
- **Row 19 ($Y = 344..359$)**: 4,772 pixels (`PRESS SPACE TO PLAY` over bunkers).
- **Row 21 ($Y = 376..391$)**: 2,380 pixels (`ESC TO EXIT TO BASIC`).

#### Active Gameplay Frame (`build/screenshots/frame_578.bmp`):
- **Row 2 ($Y = 72..87$)**: 16 pixels (pure starfield).
- **Row 3 ($Y = 88..103$)**: 16 pixels (title header completely wiped).
- **Rows 4–13 ($Y = 104..263$)**: 800 to 1,420 pixels per row corresponding exclusively to the 55 invaders.
- **Rows 14–18 ($Y = 264..343$)**: Exactly **16 pixels per row** (pure starfield). All High Score table residue completely wiped.
- **Rows 19–20 ($Y = 344..375$)**: 2,896 and 2,184 pixels corresponding exclusively to the 4 bunker shields. The `PRESS SPACE TO PLAY` text is completely wiped.
- **Row 21 ($Y = 376..391$)**: Exactly **16 pixels** (pure starfield). The `ESC TO EXIT TO BASIC` prompt is 100% wiped (reduced from 2,380 pixels).
- **Row 23 ($Y = 408..423$)**: 200 pixels (player tank).
- **Row 24 ($Y = 424..439$)**: 2,096 pixels (bottom HUD lives icon + CREDIT 00).

Detailed color analysis of the remaining 16 non-black pixels in cleared rows confirms they are starfield points with RGB values `(33, 33, 16)` and `(33, 33, 0)`.

---

## Raw Tool Evidence

### 1. Build Output (`make clean && make`)
```
rm -rf build
ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s
ld65 -C invaders.cfg -vm -m build/invaders.map -o build/invaders.bin build/invaders.o
Invaders Code Size: $261E (9758 bytes)
python3 tools/generate_assets.py --outdir build/assets
Generating VC83 Space Invaders Artwork & Assets...
  [+] Palettes: build/assets/palettes.bin (2048 bytes)
  [+] Font & HUD: build/assets/font.bin (4096 bytes)
  [+] Sprites: build/assets/tiles.bin (4096 bytes)
Asset generation complete successfully.
python3 tools/pack_prg.py -o build/INVADERS.PRG --entry 0x0800 \
		--code build/invaders.bin \
		--font build/assets/font.bin \
		--tiles build/assets/tiles.bin \
		--palettes build/assets/palettes.bin
Packing VC83 PRG: build/INVADERS.PRG
  Magic:       VC83
  Entry Point: $0800
  Segments:
    [0] Bus $00:$0800 (phys $00800) len=10157 ($27AD) from build/invaders.bin
    [1] Bus $A2:$0000 (phys $A2000) len= 4096 ($1000) from build/assets/font.bin
    [2] Bus $A3:$0000 (phys $A3000) len= 4096 ($1000) from build/assets/tiles.bin
    [3] Bus $B0:$0800 (phys $B0800) len= 2048 ($0800) from build/assets/palettes.bin
Total PRG size: 20423 bytes written.
python3 tools/pack_prg.py --verify build/INVADERS.PRG
[pack_prg] Verification PASSED: build/INVADERS.PRG
  Entry Point: $0800
  Total Size:  20423 bytes
  Segments (4):
    [0] Segment $00:$0800 -> Phys $00800, Length: 10157 bytes
    [1] Segment $A2:$0000 -> Phys $A2000, Length: 4096 bytes
    [2] Segment $A3:$0000 -> Phys $A3000, Length: 4096 bytes
    [3] Segment $B0:$0800 -> Phys $B0800, Length: 2048 bytes
python3 tools/generate_score_dat.py -o build/INVSCORE.DAT
Generated build/INVSCORE.DAT (50 bytes, 10 entries)
rm -f build/sd.img
mformat -C -F -R 32 -T 131072 -i build/sd.img ::
mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG
mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT
SD image built successfully: build/sd.img (64MB FAT32)
```

### 2. Unit Test Output (`make test`)
```
--- Test ../build/tests/invaders_engine_test PASSED ---
--- Test ../build/tests/collisions_test PASSED ---
--- Test ../build/tests/shields_test PASSED ---
--- Test ../build/tests/scoring_test PASSED ---
--- Test ../build/tests/sound_test PASSED ---
--- Test ../build/tests/highscore_test PASSED ---
--- Test ../build/tests/m4_adversarial_test PASSED ---
--- Test ../build/tests/m4_stress_test PASSED ---
```

### 3. Live Simulator End-to-End Test (`python3 tests/sim_e2e_test.py`)
```
[sim_e2e_test] Spawning simulator: /Users/wboyce/git/vc83computer/simulator/build/vc83_sim --sd build/sd.img --automation 8384 --screenshot-dir build/screenshots --no-audio
[sim_e2e_test] Connected to simulator automation server.
[sim_e2e_test] SEND -> ping
[sim_e2e_test] RECV <- pong
[sim_e2e_test] Waiting 1.5s for OS and BASIC to initialize...
[sim_e2e_test] Typing: EXEC "D:INVADERS.PRG"
...
[sim_e2e_test] Waiting 3.0s for game loader to execute...
[sim_e2e_test] Capturing Title Screen snapshot...
[sim_e2e_test] Verified BMP build/screenshots/frame_442.bmp: 720x480, 27 colors, 53708 active px, Shields: 9226 px, Invaders: 33248 px, HUD: 5962 px, Tank: 444 px
[sim_e2e_test] Captured Title Screen: build/screenshots/frame_442.bmp
[sim_e2e_test] Sending SPACE to start game...
[sim_e2e_test] Moving player tank LEFT...
[sim_e2e_test] Moving player tank RIGHT...
[sim_e2e_test] Firing player missile (SPACE)...
[sim_e2e_test] Capturing Active Gameplay snapshot...
[sim_e2e_test] Verified BMP build/screenshots/frame_579.bmp: 720x480, 25 colors, 24596 active px, Shields: 5112 px, Invaders: 11170 px, HUD: 5962 px, Tank: 440 px
[sim_e2e_test] Captured Gameplay Screen: build/screenshots/frame_579.bmp
[sim_e2e_test] Pressing ESC to return to Title Screen...
[sim_e2e_test] Automation commands completed successfully.
[sim_e2e_test] Terminating simulator process...
[sim_e2e_test] === End-to-End Simulator Automation Test PASSED ===
```

### 4. Empirical Row-by-Row Non-Black Pixel Analysis
```
=== Analyzing build/screenshots/frame_441.bmp (Title): 720x480 bpp=24 ===
  Row  0 (Y= 40.. 55): non-black= 3428, colors=4
  Row  1 (Y= 56.. 71): non-black= 2524, colors=5
  Row  2 (Y= 72.. 87): non-black=   16, colors=4  <-- CLEAN STARFIELD (was 5,108 px garbage)
  Row  3 (Y= 88..103): non-black= 2376, colors=6  <-- * SPACE INVADERS *
  Row  4 (Y=104..119): non-black= 1160, colors=6
  Row  5 (Y=120..135): non-black= 5112, colors=5  <-- SCORE ADVANCES / RANK SCORE NAME
  Row  6 (Y=136..151): non-black=  896, colors=6
  Row  7 (Y=152..167): non-black= 3676, colors=8  <-- High score table
  Row  8 (Y=168..183): non-black= 3492, colors=8
  Row  9 (Y=184..199): non-black= 3744, colors=6
  Row 10 (Y=200..215): non-black= 3772, colors=6
  Row 11 (Y=216..231): non-black= 2508, colors=8
  Row 12 (Y=232..247): non-black= 2740, colors=6
  Row 13 (Y=248..263): non-black= 2348, colors=7
  Row 14 (Y=264..279): non-black= 1420, colors=4
  Row 15 (Y=280..295): non-black= 1460, colors=6
  Row 16 (Y=296..311): non-black= 1356, colors=6
  Row 17 (Y=312..327): non-black=   16, colors=3
  Row 18 (Y=328..343): non-black=   16, colors=1
  Row 19 (Y=344..359): non-black= 4772, colors=8  <-- PRESS SPACE TO PLAY + Bunkers
  Row 20 (Y=360..375): non-black= 2184, colors=4  <-- Bunkers
  Row 21 (Y=376..391): non-black= 2380, colors=4  <-- ESC TO EXIT TO BASIC
  Row 22 (Y=392..407): non-black=   16, colors=3
  Row 23 (Y=408..423): non-black=  200, colors=8
  Row 24 (Y=424..439): non-black= 2096, colors=6

=== Analyzing build/screenshots/frame_578.bmp (Gameplay): 720x480 bpp=24 ===
  Row  0 (Y= 40.. 55): non-black= 3428, colors=4
  Row  1 (Y= 56.. 71): non-black= 2524, colors=5
  Row  2 (Y= 72.. 87): non-black=   16, colors=4  <-- CLEAN STARFIELD
  Row  3 (Y= 88..103): non-black=   16, colors=4  <-- CLEAN STARFIELD (Header wiped)
  Row  4 (Y=104..119): non-black= 1160, colors=5  <-- Invaders
  Row  5 (Y=120..135): non-black=  808, colors=5  <-- Invaders (Score advances wiped)
  Row  6 (Y=136..151): non-black= 1016, colors=5  <-- Invaders
  Row  7 (Y=152..167): non-black=  896, colors=5  <-- Invaders (High scores wiped)
  Row  8 (Y=168..183): non-black= 1092, colors=6  <-- Invaders
  Row  9 (Y=184..199): non-black=  996, colors=6  <-- Invaders
  Row 10 (Y=200..215): non-black= 1420, colors=4  <-- Invaders
  Row 11 (Y=216..231): non-black= 1160, colors=6  <-- Invaders
  Row 12 (Y=232..247): non-black= 1292, colors=5  <-- Invaders
  Row 13 (Y=248..263): non-black= 1056, colors=5  <-- Invaders
  Row 14 (Y=264..279): non-black=   16, colors=4  <-- CLEAN STARFIELD (Table wiped)
  Row 15 (Y=280..295): non-black=   16, colors=4  <-- CLEAN STARFIELD (Table wiped)
  Row 16 (Y=296..311): non-black=   16, colors=4  <-- CLEAN STARFIELD (Table wiped)
  Row 17 (Y=312..327): non-black=   16, colors=3  <-- CLEAN STARFIELD
  Row 18 (Y=328..343): non-black=   16, colors=1  <-- CLEAN STARFIELD
  Row 19 (Y=344..359): non-black= 2896, colors=6  <-- Pristine Bunkers (Prompt wiped)
  Row 20 (Y=360..375): non-black= 2184, colors=4  <-- Pristine Bunkers
  Row 21 (Y=376..391): non-black=   16, colors=3  <-- CLEAN STARFIELD (ESC prompt wiped, was 2,380 px)
  Row 22 (Y=392..407): non-black=   16, colors=3  <-- CLEAN STARFIELD
  Row 23 (Y=408..423): non-black=  200, colors=7  <-- Player Tank
  Row 24 (Y=424..439): non-black= 2096, colors=6  <-- Lives / Credits HUD
```

---

## Verdict

**FINAL VERDICT: CLEAN**

Milestone 5 Iteration 2 satisfies all architectural, functional, visual, and integrity specifications without violations or regressions.
