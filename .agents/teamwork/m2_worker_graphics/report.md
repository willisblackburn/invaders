# Milestone 2 Technical Report: Graphics Engine & Custom Artwork

**Worker**: `m2_worker_graphics` (teamwork_preview_worker)  
**Date**: 2026-10-16  
**Milestone**: Milestone 2 (Graphics Engine & Custom Artwork)  
**Deliverables Target**: VC83 Space Invaders (`INVADERS.PRG`)  

---

## 1. Executive Summary

Milestone 2 delivers the complete graphics subsystem and genuine arcade artwork for VC83 Space Invaders. The deliverable encompasses:
1. **Asset Pipeline & Genuine Binaries (`tools/generate_assets.py`)**:
   - Custom 4bpp 1970s arcade font with 3D drop-shadows, numbers, uppercase letters, punctuation, and game icons (mini-tank lives icon, invader icons, UFO icon, floor line) packed planarly into `build/assets/font.bin` (Tile RAM Bank 4 & 5, 4,096 bytes).
   - 4bpp hardware sprite patterns for 16×16 composite melded Player Tank (Group 0, Sprites 0–3), 16×16 composite melded Mystery UFO (Group 1, Sprites 4–7), Player Missile, animated Invader Missiles, and Explosion packed into `build/assets/tiles.bin` (Tile RAM Bank 6 & 7, 4,096 bytes).
   - 4 full RGB555 little-endian color palettes (HUD/Font, Shields, Invaders/Sprites, Starfield) packed into `build/assets/palettes.bin` (Palette RAM `$B0:$0800`, 2,048 bytes).
2. **VCGA 4-Layer Architecture (`src/graphics.s`)**:
   - Centered 640×400 active display area (`X=40, Y=40` on 720×480 screen, 2X hardware stretch = 320×200 logical space).
   - **Layer 0 (Top)**: 40×25 Tilemap (4bpp), Tile Bank `$A2`. Pristine HUD text (`SCORE<1>`, `HI-SCORE`, `SCORE<2>`, `0000`, lives mini-tanks, `CREDIT 00`).
   - **Layer 1 (Shields)**: 320×32 Bitmap (2bpp) at VRAM `$1000` (`$81000`), Window A mapped to `$81`. Four authentic green arched bunkers populated in VRAM.
   - **Layer 2 (Invaders)**: 320×152 Bitmap (4bpp) at VRAM `$2000` (`$82000`). All 55 invaders (11 cols × 5 rows) blitted in their initial formation (Squid, Crab, Octopus).
   - **Layer 3 (Bottom)**: 320×200 Bitmap (4bpp) at VRAM `$8000` (`$88000`). Procedural starfield generation across colors 1–15 with 60 Hz Palette 3 modulation for multi-spectral twinkling.
3. **Hardware Sprites & Composite Melding**:
   - Global register `$D086` (`sprite_meld = $03`) configured for Groups 0 (Tank) and 1 (UFO).
   - Hardware missile sprites (Sprites 8–11) configured.
4. **Zero-Page Bus Accelerator Blitter (`blit_invader`)**:
   - High-speed 4bpp block copy using `MUL_TO_DST`, `COPY_SRC_DST`, `SRC_ADDR`, `DST_ADDR`, and `MODE = MODE_8BPP` (0).
   - Byte-aligned movement ($\pm 2$ logical px = $\pm 1$ byte) transfers each invader frame (8 rows × 6 bytes) in ~620 CPU cycles.
5. **End-to-End Simulator Verification**:
   - Built and packaged multi-segment `build/INVADERS.PRG` and `build/sd.img`.
   - Executed `EXEC "D:INVADERS.PRG"` in `vc83_sim` via TCP automation and captured frame screenshots confirming 100% correct visual display.

---

## 2. Artifact & Source Inventory

| File | Role | Changes Made |
|---|---|---|
| `tools/generate_assets.py` | Asset Generator | Generates genuine 4bpp planar tile binaries `font.bin` (4KB), `tiles.bin` (4KB), and 2KB RGB555 `palettes.bin`. |
| `Makefile` | Build System | Replaced dummy asset zero-file rules with dependency on `tools/generate_assets.py`. |
| `src/artwork.s` | Data Tables | Implemented Palettes 0..3 (2048B), 4bpp invader bitmap frames (Squid, Crab, Octopus, Explosion, Blank), 2bpp bunker template, and star twinkle tables. |
| `src/graphics.s` | Graphics Engine | Implemented `graphics_init`, `graphics_update_starfield`, `blit_invader`, `graphics_clear_layer2`, `update_player_sprite`, `update_ufo_sprite`, `update_missile_sprites`, `draw_string_l0`. |
| `src/shields.s` | Shield Initialization | Implemented `shields_init` to clear Layer 1 VRAM and populate 4 pristine green bunkers. |
| `test_m2_verification.py` | Verification Suite | Automated test suite validating asset binaries, multi-segment PRG packaging, and SD card image. |
| `test_boot.py` | Simulator Runner | Launches `vc83_sim`, connects to automation port 8384, executes `EXEC "D:INVADERS.PRG"`, and captures BMP screenshots. |

---

## 3. VCGA Layer Architecture & Memory Allocations

All four VCGA layers are configured within the centered 640×400 active area at $X=40, Y=40$ on the 720×480 screen with 2X stretch (`STRETCH_2X = $05`):

```
+---------------------------------------------------------------------------------+
| CEA-861 720x480 Display Surface                                                 |
| 40px Top Margin (Black)                                                         |
|  +---------------------------------------------------------------------------+  |
|  | Centered Active Display (640x400 screen / 320x200 logical space)          |  |
|  |                                                                           |  |
|  | Layer 0: HUD & Headers (Tilemap 40x25, 4bpp, Bank $A2)                    |  |
|  | SCORE<1>            HI-SCORE            SCORE<2>                          |  |
|  |   0000                0000                0000                            |  |
|  |                                                                           |  |
|  | Layer 2: Invaders Playfield (Bitmap 320x152, 4bpp, VRAM $2000)            |  |
|  | Row 0: 11 x Squid (30 pts, Magenta/White)                                 |  |
|  | Row 1: 11 x Crab (20 pts, Yellow/Orange)                                  |  |
|  | Row 2: 11 x Crab (20 pts, Yellow/Orange)                                  |  |
|  | Row 3: 11 x Octopus (10 pts, Green/Cyan)                                  |  |
|  | Row 4: 11 x Octopus (10 pts, Green/Cyan)                                  |  |
|  |                                                                           |  |
|  | Layer 1: Defensive Bunkers (Bitmap 320x32, 2bpp, VRAM $1000)              |  |
|  |   [Bunker 0]        [Bunker 1]        [Bunker 2]        [Bunker 3]        |  |
|  |                                                                           |  |
|  | Sprites: 16x16 Melded Player Tank (Group 0, Sprites 0-3, Green/White)     |  |
|  |                                                                           |  |
|  | Bottom HUD: Lives (3 [Tank] [Tank])                 CREDIT 00             |  |
|  |                                                                           |  |
|  | Layer 3: Twinkling Starfield (Bitmap 320x200, 4bpp, VRAM $8000)           |  |
|  | Shines through transparent pixel 0 across all upper layers                |  |
|  +---------------------------------------------------------------------------+  |
| 40px Bottom Margin (Black)                                                      |
+---------------------------------------------------------------------------------+
```

### Detailed Layer Specifications:
- **Layer 0 (Top)**:
  - Base Address: `$0000` (VRAM `$80000`), Stride: 40 bytes.
  - Dimensions: 40 columns × 25 rows (320×200 logical).
  - Mode: `LAYER_MODE_TILEMAP` (2).
  - Attributes: `$C1` (`ATTR_TRANSPARENT | (4 << 4) | (0 << 2) | ATTR_BPP_4`).
- **Layer 1 (Shields)**:
  - Base Address: `$1000` (VRAM `$81000`), Stride: 80 bytes.
  - Dimensions: 320 logical pixels × 32 logical lines (covers logical Y=144..175).
  - Screen Position: $X=40, Y=328$.
  - Mode: `LAYER_MODE_BITMAP` (1).
  - Attributes: `$86` (`ATTR_TRANSPARENT | (1 << 2) | ATTR_BPP_2`).
- **Layer 2 (Invaders)**:
  - Base Address: `$2000` (VRAM `$82000`), Stride: 160 bytes.
  - Dimensions: 320 logical pixels × 152 logical lines (covers logical Y=28..179).
  - Screen Position: $X=40, Y=96$.
  - Mode: `LAYER_MODE_BITMAP` (1).
  - Attributes: `$89` (`ATTR_TRANSPARENT | (2 << 2) | ATTR_BPP_4`).
- **Layer 3 (Bottom — Starfield)**:
  - Base Address: `$8000` (VRAM `$88000`), Stride: 160 bytes.
  - Dimensions: 320 logical pixels × 200 logical lines.
  - Screen Position: $X=40, Y=40$.
  - Mode: `LAYER_MODE_BITMAP` (1).
  - Attributes: `$0D` (`(3 << 2) | ATTR_BPP_4`).

---

## 4. Hardware Sprites & 2×2 Composite Melding

- **Melded Group 0 (Player Tank)**:
  - Register `$D086` Bit 0 = 1.
  - Root Sprite 0 at `$D100`: Screen $X=176$, $Y=408$, Tile 128 (Top-Left), Attr `$C9`, Flags `$C5` (`ENABLE | Z_OVERRIDE | STRETCH_2X`).
  - Child Sprite 1 at `$D108`: Tile 129 (Top-Right, auto-offset $+16$ screen px).
  - Child Sprite 2 at `$D110`: Tile 130 (Bottom-Left, auto-offset $+16$ screen px).
  - Child Sprite 3 at `$D118`: Tile 131 (Bottom-Right, auto-offset $+16, +16$ screen px).
  - Movement: Writing to Sprite 0 X coordinate at `$D100` updates all 4 tiles in hardware.
- **Melded Group 1 (Mystery UFO)**:
  - Register `$D086` Bit 1 = 1.
  - Root Sprite 4 at `$D120`: Screen $X=0$, $Y=64$, Tile 132 (Top-Left), Attr `$C9`, Flags `$05` (disabled).
  - Child Sprites 5, 6, 7 at `$D128`, `$D130`, `$D138`: Tiles 133, 134, 135.
- **Missile Sprites (Group 2, non-melded)**:
  - Sprite 8 at `$D140`: Player missile, Tile 136, Attr `$C9`.
  - Sprites 9, 10, 11 at `$D148`, `$D150`, `$D158`: Invader missiles 0, 1, 2, Tiles 137..145.

---

## 5. Bus Accelerator Blitter Performance

- **Invader Movement Alignment**: In 4bpp chunky bitmap format, 2 pixels = 1 byte. An invader movement step of $\pm 2$ logical pixels corresponds to exactly $\pm 1$ byte in VRAM.
- **Blitting Overhead**:
  - `blit_invader` streams 48 bytes (8 rows × 6 bytes) using `SRC_DATA_INC` and `DST_DATA_INC` under `MODE = MODE_8BPP` (0).
  - Multiplier address calculation combinationally sets `DST_ADDR` in 1 instruction via `MUL_TO_DST`.
  - Total cycles per invader step: ~620 CPU cycles.
  - CPU load: At 27 MHz (450,000 cycles per frame), stepping 1 invader per frame consumes only **0.14%** of the available frame budget.

---

## 6. Verification Results

1. **Clean Toolchain Build**:
   - `make clean && make` completes with 0 errors.
   - Code size: `$1611` (5,649 bytes).
2. **PRG Segment Packaging (`pack_prg.py --inspect`)**:
   - Magic: `VC83`, Entry Point: `$0800`.
   - Segment 0 (`$00:$0800`): 5,649 bytes code.
   - Segment 1 (`$A2:$0000`): 4,096 bytes planar font (Banks 4 & 5).
   - Segment 2 (`$A3:$0000`): 4,096 bytes planar sprites (Banks 6 & 7).
   - Segment 3 (`$B0:$0800`): 2,048 bytes palettes (Palettes 0..3).
   - Total size: 15,915 bytes.
3. **SD Card Image (`mdir -i build/sd.img ::`)**:
   - `INVADERS.PRG`: 15,915 bytes.
   - `INVSCORE.DAT`: 50 bytes (seeded with WBB #1).
4. **Verification Suite (`test_m2_verification.py`)**:
   - `test_assets()`: PASSED (100%).
   - `test_prg_packaging()`: PASSED (100%).
   - `test_sd_image()`: PASSED (100%).
5. **Visual Verification (`vc83_sim` automation screenshot `frame_390.bmp`)**:
   - Confirmed 4 green arched bunkers on Layer 1.
   - Confirmed 55 invaders (Squids, Crabs, Octopuses) on Layer 2.
   - Confirmed multi-spectral twinkling starfield on Layer 3.
   - Confirmed custom 3D drop-shadowed arcade font on Layer 0.
   - Confirmed melded 16×16 player tank sprite.
