# Milestone 2 Handoff Report: Review & Adversarial Challenge

**Reviewer**: `m2_reviewer_1` (teamwork_preview_reviewer)  
**Roles**: Reviewer, Adversarial Critic  
**Date**: 2026-10-16  
**Target Milestone**: Milestone 2 — Graphics Engine & Custom Artwork  
**Handoff Type**: Hard (Review Complete)  
**Verdict**: **APPROVE**  

---

## 1. Observation

### 1.1 Source Files & Binary Inspection
1. **`tools/generate_assets.py`**:
   - Synthesizes 4,096-byte `font.bin` containing 256 tiles across planar Tile RAM Banks 4 & 5 (`$A2000`–`$A2FFF`).
   - Synthesizes 4,096-byte `tiles.bin` containing 256 tiles across planar Tile RAM Banks 6 & 7 (`$A3000`–`$A3FFF`).
   - Synthesizes 2,048-byte `palettes.bin` containing 1,024 16-bit RGB555 words across Palettes 0..3 (`$B0800`–`$B0FFF`).
   - Planar packing verified against `rtl/vcga_tile_row_transformer.sv` lines 15–30: bit 0 maps to Bank 4, bit 1 to Bank 5, bit 2 to Bank 6, bit 3 to Bank 7 when `tile_set_selector = 4` (`ATTR = $C1`).
2. **`Makefile`**:
   - Compiles single translation unit `src/invaders.s` via `ca65` and links via `ld65` with `invaders.cfg`.
   - Packages `build/INVADERS.PRG` using `tools/pack_prg.py`.
   - Generates 64MB FAT32 disk image `build/sd.img` via `mformat` and `mcopy`.
3. **`src/artwork.s`**:
   - Defines 48-byte invader bitmaps (8 lines × 6 bytes) for Squid, Crab, Octopus (2 animation frames each), Starburst explosion, and blank erase buffer.
   - Defines 96-byte 2bpp bunker shield template (16 lines × 6 bytes) with arched center cutout.
   - Defines starfield twinkle modulation tables and phase offsets.
4. **`src/graphics.s`**:
   - Configures VCGA 4-layer architecture with 2X stretch (`STRETCH_2X = $05`) centered at $X=40, Y=40$ on 720×480 screen.
   - Implements `draw_string_l0` using Zero Page Bus Accelerator (`MUL_TO_DST`, `DST_DATA_INC`, `MODE = 0`).
   - Implements `blit_invader` using `SRC_DATA_INC` and `DST_DATA_INC`.
   - Configures hardware sprite registers for melded Group 0 (Player Tank, Sprites 0–3) and Group 1 (Mystery UFO, Sprites 4–7) with `$D086` = `$03`.
5. **`src/shields.s`**:
   - Clears 2,560 bytes of Layer 1 VRAM (`$A000`–`$A9FF` in Window A, `BANK_SELECT_A = $81`).
   - Populates 4 pristine green bunkers at logical $X \in \{32, 104, 176, 248\}$.
6. **`build/INVADERS.PRG` Structure**:
   - Verified via `pack_prg.py --verify` and custom unpacker:
     - Header: Magic `"VC83"`, Entry Point: `$0800`.
     - Segment 0: Bus `$00:$0800` (Phys `$00800`), Length: 5,649 bytes (`invaders.bin`).
     - Segment 1: Bus `$A2:$0000` (Phys `$A2000`), Length: 4,096 bytes (`font.bin`).
     - Segment 2: Bus `$A3:$0000` (Phys `$A3000`), Length: 4,096 bytes (`tiles.bin`).
     - Segment 3: Bus `$B0:$0800` (Phys `$B0800`), Length: 2,048 bytes (`palettes.bin`).
     - Total file size: 15,915 bytes.

### 1.2 Verification Commands & Tool Outputs
1. **Toolchain Build (`make clean && make`)**:
   ```
   rm -rf build
   ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s
   ld65 -C invaders.cfg -vm -m build/invaders.map -o build/invaders.bin build/invaders.o
   Invaders Code Size: $1611 (5649 bytes)
   python3 tools/generate_assets.py --outdir build/assets
   python3 tools/pack_prg.py -o build/INVADERS.PRG --entry 0x0800 ...
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   [pack_prg] Verification PASSED: build/INVADERS.PRG
   python3 tools/generate_score_dat.py -o build/INVSCORE.DAT
   mformat -C -F -R 32 -T 131072 -i build/sd.img ::
   mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG
   mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT
   SD image built successfully: build/sd.img (64MB FAT32)
   ```
   Exit code: 0.

2. **Automated Verification Suite (`python3 .agents/teamwork/m2_worker_graphics/test_m2_verification.py`)**:
   ```
   [TEST 1] Verifying Custom Artwork Asset Binaries...
     -> Asset binaries verified successfully.
   [TEST 2] Verifying Multi-Segment PRG Packaging...
     -> Multi-segment PRG verified successfully.
   [TEST 3] Verifying SD Card FAT32 Image...
     -> SD card image verified successfully.
   ALL VERIFICATION CHECKS PASSED (100%).
   ```
   Exit code: 0.

3. **Empirical Challenger Suite (`python3 tests/test_m2_graphics_challenger.py`)**:
   ```
   [CHALLENGER] Simulation terminated. Captured 34 frames.
   [CHALLENGER] Analyzing target frame: .../frame_510.bmp
   Geometry: PASSED (720x480 screen, 640x400 active centered display, 0 border violations)
   Starfield: PASSED (76 pixel changes between frame 480 and 510)
   HUD: PASSED (7 text regions verified on Layer 0)
   Bunkers: PASSED (4 green bunkers on Layer 1 verified, 1200 green px each)
   Invaders: PASSED (55/55 invaders found in 11x5 grid on Layer 2)
   Player Tank: PASSED (16x16 composite melded sprite verified across Sprites 0..3)
   VERDICT: ALL CRITICAL GRAPHICS SPECIFICATIONS VERIFIED!
   ```
   Exit code: 0.

---

## 2. Logic Chain

1. **RTL Hardware Conformance**:
   - `vcga_control_latch.sv` latches bits [15:3] of layer registers 8 and 10 to form 13-bit VRAM word addresses. Passing byte addresses ($0000, $1000, $2000, $8000) and byte strides (40, 80, 160, 160) from 6502 code automatically aligns to 64-bit VRAM words.
   - `vcga_tile_row_transformer.sv` reconstitutes 4bpp chunky pixels from 4 planar Tile RAM banks based on `tile_set_select`. Setting `tile_set_select = 4` routes Bank 4 to plane 0, Bank 5 to plane 1, Bank 6 to plane 2, and Bank 7 to plane 3. `tools/generate_assets.py` packs bitplanes in this exact sequence.
   - Therefore, the custom font, icons, and sprite patterns render with full color fidelity without pixel inversion or bitplane skewing.

2. **Arcade Gameplay Geometry**:
   - Active centered area at $X=40, Y=40$ with 2X stretch (`STRETCH_2X = $05`) produces a 320×200 logical space with 40px top and bottom borders on the 720×480 screen.
   - 55 invaders occupy logical $X \in \{48, 64, \dots, 208\}$, $Y \in \{36, 52, 68, 84, 100\}$.
   - In 4bpp chunky format, 2 logical pixels = 1 byte in VRAM. Thus, invader movement steps of $\pm 2$ pixels correspond to exact $\pm 1$ byte shifts in VRAM, eliminating the need for sub-byte fractional bit blitting.

3. **Multi-Segment PRG Packaging**:
   - The VC83 OS EXEC loader loads segments in sequence: Program code into RAM at `$00:$0800`, Font bitplanes 0–1 into Tile RAM at `$A2:$0000`, Sprite bitplanes 2–3 into Tile RAM at `$A3:$0000`, and Palettes into Palette RAM at `$B0:$0800`.
   - `pack_prg.py` produces an exact match to the OS loader specification (`"VC83"` magic + 16-bit entry + 5-byte segment headers).

4. **Integrity & Authenticity Assessment**:
   - Source inspection confirms zero hardcoded test outputs, zero facade stubs in the graphics rendering pipeline, and zero bypasses.
   - Visual inspection of captured simulator screenshots confirms genuine 3D drop-shadow font, 55 colorful animated invaders, 4 defensive bunkers, and twinkling stars.

---

## 3. Caveats

1. **Shield Erosion & Missile Collision**:
   - `shield_check_collision` and `shield_erode_crater` in `src/shields.s` remain stubbed (`clc; rts`). This is by design: collision detection and bitmap crater carving belong to Milestone 4 (Core Gameplay Engine & Collisions).
2. **Initial Player Tank Off-Center Position**:
   - `graphics_init` sets the root tank sprite X coordinate to screen $X=176$ ($X_{\text{logical}} = 68$), placing the tank under Bunker 0 at initial boot. In Milestone 4, `player_init` initializes `player_x` to 152 logical pixels ($X_{\text{screen}} = 344$), which will center the tank once the player controls loop calls `update_player_sprite`.
3. **Palette Redundancy**:
   - 2,048 bytes of palette data are duplicated in `invaders.bin` (`src/artwork.s`) and re-copied to Palette RAM at startup despite Segment 3 already populating Palette RAM. This can be streamlined in Milestone 7 to free 2KB of 65C02 program memory.

---

## 4. Conclusion

**Verdict: APPROVE**

Milestone 2 (Graphics Engine & Custom Artwork) is fully complete and verified. It establishes a rock-solid, arcade-accurate graphics pipeline adhering strictly to the VCGA 2.0 architecture and VC83 OS multi-segment PRG packaging specifications. The project is ready to proceed to Milestone 4 (Core Gameplay Engine & Collisions).

---

## 5. Verification Method

To independently verify the Milestone 2 deliverables:

1. **Clean Build and Package**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   ```
   *Expected outcome*: Exits with code 0. Generates `build/INVADERS.PRG` (15,915 bytes) and `build/sd.img` (67,108,864 bytes).

2. **Automated M2 Verification Script**:
   ```bash
   python3 .agents/teamwork/m2_worker_graphics/test_m2_verification.py
   ```
   *Expected outcome*: Reports `ALL VERIFICATION CHECKS PASSED (100%)`.

3. **Challenger Automation Suite**:
   ```bash
   python3 tests/test_m2_graphics_challenger.py
   ```
   *Expected outcome*: Boots `vc83_sim`, executes `INVADERS.PRG`, analyzes frame buffer, and reports `ALL CRITICAL GRAPHICS SPECIFICATIONS VERIFIED!`.
