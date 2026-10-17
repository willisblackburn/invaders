# VCGA 2.0 Graphics System & Bus Accelerator Specification Survey

**Author**: `survey_graphics_1` (teamwork_preview_spec_miner)  
**Date**: 2026-10-16  
**Target Environment**: VC83 Retrocomputer (FPGA XC7S25 / VC83 Simulator)  
**Deliverable for**: Space Invaders (`INVADERS.PRG`)  

---

## Executive Summary

This specification survey provides an exhaustive, authoritative reference for implementing the graphics subsystem of Space Invaders on the VC83 retrocomputer. The system utilizes:
1. **VCGA (VC83 Graphics Array)**: A 4-layer CEA-861 480p (720×480 @ 59.94 Hz) digital video engine with 64 KB Video RAM, 16 KB planar Tile RAM, 2 KB dual-port Palette RAM (4 palettes × 256 colors, 15-bit RGB 5/5/5), and 32 line-buffered hardware sprites with 2×2 composite melding.
2. **VC83 Bus Accelerator**: A zero-page coprocessor mapped at `$04`–`$1F` that enables single-cycle 20-bit streaming, sub-byte pixel read/modify/write (1, 2, 4 bpp), hardware bit-aligned block copying, Bresenham line stepping, and single-cycle DSP48E1 multiply-accumulate ($A \times B + C$).
3. **Display Framing**: A centered 640×400 active area at $X=40, Y=40$ with 2X horizontal and vertical pixel stretch, yielding an authentic 320×200 logical game coordinate space.

---

## Features Discovered

| # | Category | Feature | Description | Inputs | Outputs | Error Behavior | Discovered Via |
|---|----------|---------|-------------|--------|---------|----------------|----------------|
| 1 | Memory Map | Remapped 20-Bit Bus | Remapped address space: System RAM (`$00000`), VRAM (`$80000`), Tile RAM (`$A0000`), VCGA Control (`$B0000`), Palette RAM (`$B0800`), VCSS (`$C0000`), Peripherals (`$E0000`), OS ROM (`$FE000`). | 20-bit address bus via Address Expander | Direct device mapping | Bus error (`wbm_err_o`) on unmapped addresses | `simulator/src/main.cpp`, `block_diagram_changes.md` |
| 2 | Memory Map | CPU Bank Switching Windows | Zero-page registers `$00`–`$03` map 4KB segments to CPU `$A000`–`$DFFF`. `BANK_SELECT_A`=`$81` (Shield VRAM), `BANK_SELECT_B`=`$A2`/`$A3` (Tile RAM), `BANK_SELECT_C`=`$C0` (VCSS), `BANK_SELECT_D`=`$B0` (VCGA/Palette). | Zero page `$00`–`$03` (1 byte each) | 4KB window remap | Out-of-range bank points to unmapped bus space | `doc/vcga_quick_start.md`, `os.inc` |
| 3 | Video Engine | CEA-861 480p Video Timing | 27.000 MHz pixel clock, 858 clocks/line, 525 lines/frame, 59.94 Hz progressive scan. Active display 720×480 ($h \in [0, 719]$, $v \in [0, 479]$). | System clock 27 MHz | Digital video syncs (`h_sync`, `v_sync`, `de`, RGB) | None (autonomous timing) | `doc/vcga.md` §2 |
| 4 | Layer Engine | 4 Independent Hardware Layers | Layers 0–3 with independent position ($X, Y$), size ($W, H$), VRAM base address, stride, stretch, mode, attributes, and color shift. | Registers `$D000` + $L \times 32$ | Composited pixel stream | Clamped / clipped outside bounding box | `doc/vcga.md` §4, `os.s` |
| 5 | Layer Engine | Layer Modes | `0` = Disabled, `1` = Bitmap mode (packed chunky VRAM), `2` = Tilemap mode (indices in VRAM, 8×8 patterns in Tile RAM). | Layer Mode register (offset 12) | Mode selection | Mode 3 reserved | `doc/vcga.md` §4, §5 |
| 6 | Layer Engine | Color Depth Selection | 1 bpp (2 colors), 2 bpp (4 colors), 4 bpp (16 colors), 8 bpp (256 colors) per layer and sprite. | Attributes register bits 1:0 (`bpp_select`) | Sub-byte pixel unpacking | None | `doc/vcga.md` §4, `rtl/vcga_bitmap_transformer.sv` |
| 7 | Layer Engine | Color 0 Transparency | When bit 7 of Attributes is 1, pixel value 0 is transparent, allowing underlying layers to show through. | Attributes register bit 7 | Compositor passthrough | None | `doc/vcga.md` §4, §8 |
| 8 | Layer Engine | Hardware Integer Scaling (Stretch) | Independent horizontal and vertical scaling: 1X (`00`), 2X (`01`), 4X (`10`), 8X (`11`). 2X stretch maps 320×200 logical space to 640×400 screen pixels. | Stretch register bits 1:0 (width), bits 3:2 (height) | Clock/line hold counters | None | `doc/vcga.md` §5.5 |
| 9 | Layer Engine | Sub-Tile & Pixel Scrolling | Fine horizontal pixel discard (0–63 pixels via `hscroll`) and vertical sub-tile row preset (0–7 scanlines via `vscroll`). | Registers offset 16 (`hscroll`), offset 17 (`vscroll`) | Shifted raster output | None | `doc/vcga.md` §5.4 |
| 10 | Tile RAM | Planar 8-Bank Tile Storage | 16 KB dual-port BRAM organized as 8 parallel 2KB banks (`mem0`–`mem7`). Reads return all 8 bitplanes concurrently (64 bits). | Address `{tile_index[7:0], row[2:0]}` | 64-bit planar word | None | `doc/vcga.md` §6 |
| 11 | Tile RAM | Tile Set Bank Shifting | `tile_set_select` (0–7) shifts the 64-bit word by $(N \times 8)$ bits. Set 0 uses bank 0 (ASCII font); Set 4 uses banks 4–7 (`$A2000`–`$A3FFF`) for custom 4bpp arcade font and sprites. | Attributes register bits 6:4 | Bitplane bank selection | Bank index wraps modulo 8 | `doc/vcga.md` §6.3 |
| 12 | Sprites | 32 Hardware Sprites | 32 sprites (0–31) rendered via 720×14 dual-port BRAM line buffer during H-blank. Base 8×8 tiles stretchable up to 64×64. | Registers `$D100 + S \times 8` | Line buffer pixels | Line buffer write clipped at screen bounds | `doc/vcga.md` §7 |
| 13 | Sprites | 2×2 Composite Sprite Melding | 8 groups of 4 sprites (Group $g$ = Sprites $4g$..$4g+3$). Root sprite $4g$ provides coordinates, stretch, flip, palette, bpp, and flags; children auto-offset in hardware. | Global register `$D086` (`sprite_meld` bitmask) | Unified 16×16 logical actor | None | `doc/vcga.md` §7.2, `rtl/wb_vcga_control.v` |
| 14 | Sprites | Sprite Layer Priority Slotting | Configures underlying layer depth for four 8-sprite groups: Group 0 (0–7), Group 1 (8–15), Group 2 (16–23), Group 3 (24–31). Value $N$ places group under Layer $N$. | Global register `$D085` (`sprite_layer`) | Compositor depth assignment | None | `doc/vcga.md` §8.2 |
| 15 | Sprites | Foreground Z-Override | When sprite flag bit 6 (`z`) is 1, sprite draws in front of all layers regardless of group depth setting. | Sprite Flags register bit 6 (`z`) | Top-level visual priority | None | `doc/vcga.md` §7.1, §8.1 |
| 16 | Compositor | Layer Priority Hierarchy | Strict priority: Sprite ($z=1$) > Layer 0 > Sprite (slot 0) > Layer 1 > Sprite (slot 1) > Layer 2 > Sprite (slot 2) > Layer 3 > Sprite (slot 3) > Background. | Layer & sprite pixel streams | 24-bit RGB output | Fallback to background color | `doc/vcga.md` §8.1 |
| 17 | Palette RAM | 4 Palettes of 256 Colors | 2 KB dual-port BRAM at `$B0800`–`$B0FFF` (Window D: `$D800`–`$DFFF`). 15-bit RGB 5/5/5 expanded linearly to 24-bit RGB 8/8/8. | Color index + Palette index | 16-bit RGB 5/5/5 word | None | `doc/vcga.md` §3.3 |
| 18 | Palette RAM | Dynamic Palette Modulation | Modulating Palette 3 entries 1–15 over time creates smooth, multi-speed starfield twinkling without redrawing VRAM. | Direct writes to `$DE02`–`$DE1F` | Altered on-screen star brightness | None | `ORIGINAL_REQUEST.md` R2, `doc/vcga.md` §9.1 |
| 19 | Synchronization | 24-Bit Frame Counter | Increments once per frame at V-blank start ($v = -45, h = -138$). Directly readable by CPU for 60Hz timing. | Registers `$D087`–`$D089` | 24-bit little-endian frame count | Read-only | `doc/vcga.md` §9.2, `rtl/vcga_timing_generator.sv` |
| 20 | Synchronization | Programmable Raster IRQ | Generates 6502 CPU interrupt at start of H-blank on designated scanline (-45 to 479). Cleared by accessing register `$D082`. | Registers `$D082` (enable/clear), `$D083` (line) | CPU IRQ asserted | Cleared by any read/write to `$D082` | `doc/vcga.md` §9.1 |
| 21 | Bus Accelerator | Streaming Pointers (DST, SRC) | Zero-page pointers (`$06` DST, `$0E` SRC) addressing 20-bit bus space (`offset + segment << 12`). Single-cycle access with auto-increment by signed Q16.3 step. | Data registers `$04`, `$05`, `$0C`, `$0D` | Direct memory bus transactions | Segment never changes on wrap; offset wraps modulo 64K | `doc/bus_accelerator.md` §3 |
| 22 | Bus Accelerator | Sub-Byte Pixel Packing & Latching | In 1, 2, 4 bpp modes, pixel data registers extract isolated pixels on read and merge bits into internal latch on write. | `DST_DATA`, `DST_DATA_INC` | Shifted/masked pixel | Requires latch priming (`BIT DST_DATA`) before write | `doc/bus_accelerator.md` §3 |
| 23 | Bus Accelerator | Block Copy Engine (`COPY_SRC_DST`) | Single zero-page register `$15`. Read reads SRC byte and shifts by $(d-s)\bmod 8$. Write merges into DST under `DST_MASK` and clears mask. | Register `$15` read/write | Shifted & masked byte transfer | Priming read required when $s > d$ (forward) | `doc/bus_accelerator.md` §5 |
| 24 | Bus Accelerator | Hardware Multiplier-Accumulator | Computes $\text{MUL\_RESULT} = \text{MUL\_A} \times \text{MUL\_B} + \text{MUL\_C}$ in a single cycle using FPGA DSP48E1 slice. `MUL_TO_DST` copies low 16 bits to `DST_ADDR`. | Registers `$18` (A), `$1A` (B), `$1C` (C), `$1F` (trigger) | 32-bit result at `$1C`–`$1F` | Result valid immediately on next instruction | `doc/bus_accelerator.md` §4 |
| 25 | Bus Accelerator | Hardware Line Mode | Bresenham line algorithm executed in hardware. Setting bit 2 of `MODE` repurposes SRC as line state; accessing `DST_DATA_INC` plots pixel and steps DST. | `MODE` bit 2, `DST_DATA_INC` | Auto-stepped line pixels | Don't access SRC registers while line mode active | `doc/bus_accelerator.md` §6 |
| 26 | Executable Loading | Multi-Segment VC83 PRG | Multi-segment format (`VC83` magic + 16-bit start address + 5-byte segment headers `[2B offset][1B segment][2B length]`) streams code and data to RAM, Tile RAM, and Palette RAM. | File on SD card (`sd.img`) | Loaded memory segments | Warm boot on I/O error; `ERR_ARGUMENT` on invalid magic | `submodules/vc83os/os.s` line 1321 |

---

## Edge Cases

| # | Feature | Input | Observed Behavior |
|---|---------|-------|-------------------|
| 1 | Bus Accelerator `MODE` | Writing any value to `MODE` (`$16`) | Hardware automatically resets `DST_STEP` and `SRC_STEP` to 1, `DST_FRAC` and `SRC_FRAC` to 0, and `DST_MASK` to `$00`. Programming rule: ALWAYS configure `MODE` before setting steps, fractions, or masks. |
| 2 | Bus Accelerator Addressing | Read-modify-write (`INC`, `ASL`) or indexed crossing page (`abs,X`, `(zp),Y`) on data registers | Generates dummy read cycles that prematurely advance `DST_ADDR` or `SRC_ADDR`. Programming rule: ONLY use `zp`, `zp,X`, `zp,Y`, `abs`, `(zp)`, or `(zp,X)`. |
| 3 | Bus Accelerator Sub-Byte Write | Writing to `DST_DATA` or `DST_DATA_INC` in 1, 2, 4 bpp without reading first | Writes corrupt adjacent pixels in the same byte because the accelerator latch holds stale data. Programming rule: Always execute `BIT DST_DATA` before the first store to a new byte. |
| 4 | Block Copy Priming Read | Forward copy with $s > d$ (source fraction > destination fraction) | Destination byte requires bits from two source bytes, but first read only has bits from the first. Programming rule: Discard one initial priming read (`LDA COPY_SRC_DST`) before entering the write loop. |
| 5 | Block Copy Last-Byte Mask | Final byte of a row does not end on a byte boundary ($e = (d + W) \ \& \ 7 \neq 0$) | Next write would overwrite subsequent pixels in memory. Programming rule: Explicitly write last-byte mask into `DST_MASK` before the final `COPY_SRC_DST` store. |
| 6 | Melded Sprite Coordinate Wrapping | Moving root sprite off-screen ($X < 0$ or $X > 720$) | Hardware automatically applies signed 16-bit arithmetic to child offsets. If off-screen, line buffer clips sprite scanline without CPU crash or display corruption. |
| 7 | Tile RAM 4bpp Alignment | Setting `tile_set_select` to an odd bank number (e.g. 1, 3, 5) in 4 bpp mode | 4bpp tile decoding shifts by $(N \times 8)$ bits and wraps across the 8-bank ring buffer. To maintain cleanly aligned bitplanes 0–3, 4bpp tile sets should start on bank boundaries 0 or 4. |
| 8 | Shield Erosion Byte Boundary | Missiles eroding crater across a byte boundary in Layer 1 (2 bpp) | A 4-pixel or 6-pixel wide crater spans across two adjacent bytes in VRAM. The collision/erosion routine must split the bitmask across the boundary. |
| 9 | Invader Movement Alignment | Stepping invaders by $\pm 2$ logical pixels in 4 bpp bitmap | In 4 bpp, 2 logical pixels = exactly 8 bits = 1 whole byte. Invaders starting on even pixel boundaries NEVER require sub-byte bit shifting or masks; pure byte copies suffice. |
| 10 | VRAM Address Wrap | Pointer advancing past `$FFFF` in segment `$80` | Offset wraps modulo 64K back to `$0000` within VRAM. Segment `$80` never increments, preventing runaway pointers from corrupting Tile RAM or OS space. |

---

## Detailed Survey & Technical Specifications

### 1. VCGA Memory Architecture & Addressing

#### 1.1 Physical Bus Address Space (20-Bit Addressing)
The VC83 computer features a flat 1 MB (20-bit) physical address space managed by the Address Expander:

```
+-------------------+ $FFFFF (1024 KB)
| OS ROM (8 KB)     |
+-------------------+ $FE000
| Unmapped          |
+-------------------+ $E1000
| Peripherals       | $E0000 (Keyboard at $E0000, SD Card at $E0600)
+-------------------+ $DFFFF
| Unmapped          |
+-------------------+ $C1000
| Wave RAM (2 KB)   | $C0800
+-------------------+ $C0800
| VCSS Synth (2 KB) | $C0000
+-------------------+ $B1000
| Palette RAM (2 KB)| $B0800 (Palettes 0-3, 1024 x 16-bit RGB 5/5/5)
+-------------------+ $B0800
| VCGA Ctrl (2 KB)  | $B0000 (Layers at $B0000, Sprites at $B0100)
+-------------------+ $A4000
| Tile RAM (16 KB)  | $A0000 (Banks 0-7, 8 x 2 KB planar BRAM)
+-------------------+ $90000
| Video RAM (64 KB) | $80000 (Bitmap and Tilemap framebuffers)
+-------------------+ $10000
| System RAM (64 KB)| $00000 (Code, stack, zero page, offscreen buffers)
+-------------------+ $00000
```

#### 1.2 CPU Banking Windows (`$A000`–`$DFFF`)
The 65C02 CPU accesses physical memory outside its 64KB address space through four 4KB banking windows controlled by Zero-Page registers `$00`–`$03`:
- **`BANK_SELECT_A` (`$00`) $\to$ Window A (`$A000`–`$AFFF`)**:
  - Configured to **`$81`** for Space Invaders.
  - Maps VRAM Bank 1 (`$81000`–`$81FFF`), where the Layer 1 Shields 2bpp bitmap resides.
  - Allows single-cycle direct read/write collision testing and crater erosion with standard 65C02 instructions without bank switching.
- **`BANK_SELECT_B` (`$01`) $\to$ Window B (`$B000`–`$BFFF`)**:
  - Used for Tile RAM inspection (`$A0`–`$A3`) or Palette RAM (`$B0`).
- **`BANK_SELECT_C` (`$02`) $\to$ Window C (`$C000`–`$CFFF`)**:
  - Configured to **`$C0`** to access VCSS Audio Synthesizer control registers (`$C000`–`$C07F`) and Waveform RAM (`$C800`–`$CFFF`).
- **`BANK_SELECT_D` (`$03`) $\to$ Window D (`$D000`–`$DFFF`)**:
  - Configured to **`$B0`** to map VCGA Control Registers and Palette RAM:
    - `$D000`–`$D07F`: VCGA Layer 0–3 Control Registers
    - `$D080`–`$D089`: VCGA Global Control Registers
    - `$D100`–`$D1FF`: Hardware Sprites 0–31 Control Registers
    - `$D800`–`$DFFF`: Palette RAM (Palette 0 at `$D800`, Palette 1 at `$DA00`, Palette 2 at `$DC00`, Palette 3 at `$DE00`)
  - Alternatively, set to **`$E0`** during keyboard polling to read the hardware keyboard controller at `$D000` (`$E0000`).

---

### 2. VCGA Layer Configuration for Space Invaders

#### 2.1 Video Coordinate Framing
- Native screen resolution: CEA-861 480p ($720 \times 480$ pixels).
- Active centered display: $640 \times 400$ pixels.
  - Horizontal margin: 40 screen pixels left and right ($X = 40 \dots 679$).
  - Vertical margin: 40 screen pixels top and bottom ($Y = 40 \dots 439$).
- Integer 2X Stretch:
  - Both width and height stretch registers set to $2^1 = 2\text{X}$ (`stretch_width = 1`, `stretch_height = 1`, combined value = `$05`).
  - Produces an authentic logical game canvas of **$320 \times 200$ pixels**.
  - Formula: $\text{Screen } X = 40 + (\text{Logical } X \times 2)$, $\text{Screen } Y = 40 + (\text{Logical } Y \times 2)$.

#### 2.2 Layer 0: HUD & Title/High-Score Screen (Top Layer)
- **Role**: Top-priority HUD during gameplay (Score, Wave, Lives mini-tank icons) and full-screen Title / Top 10 High-Scores screen.
- **Mode**: Tilemap (`Mode = 2`).
- **Dimensions**: 40 columns $\times$ 25 rows (Unstretched: 320 pixels wide, 200 pixels high).
- **Position**: $X = 40$ (`$0028`), $Y = 40$ (`$0028`).
- **Stretch**: 2X horizontal, 2X vertical (`Stretch = $05`).
- **Color Depth**: 4 bpp (16 colors per tile).
- **Tile Set**: Bank 4 in Tile RAM (`tile_set_select = 4`, physical address `$A2000`). Custom 4bpp 1970s arcade font with shaded/beveled glyphs and mini-tank icon. OS default ASCII font in bank 0 is preserved intact.
- **Palette**: Palette 0 (`palette_select = 0`).
- **Transparency**: Enabled (`Bit 7 = 1`). Tile index 0 or space character is transparent; underlying bunkers, invaders, and stars show through.
- **Attributes Register**: `$C1` (`%11000001` $\to$ Transparency=1, TileSet=4, Palette=0, 4bpp=1).
- **Base Address Register**: VRAM offset `$0000` $\to$ Word address `$0000`.
- **Stride Register**: 40 bytes per row $\to$ Word stride $40 / 8 = 5$ (`$0005`).
- **VRAM Allocation**: $40 \times 25 = 1,000$ bytes (`$0000`–`$03E7`).

#### 2.3 Layer 1: Shields / Bunkers (Second Layer)
- **Role**: 4 classic defensive bunkers subject to progressive missile erosion and invader biting.
- **Mode**: Bitmap (`Mode = 1`).
- **Dimensions**: Unstretched width 320 logical pixels (`$0140`), height 32 logical lines (`$0020`). Covers logical $Y = 144$ to $175$.
- **Screen Position**: $X = 40$ (`$0028`), $Y = 40 + (144 \times 2) = 328$ (`$0148`).
- **Stretch**: 2X horizontal, 2X vertical (`Stretch = $05`).
- **Color Depth**: 2 bpp (4 colors).
  - Color 0: Transparent (eroded / empty space).
  - Colors 1–3: Solid green bunker shades (e.g. 1=Dark green shadow, 2=Classic arcade green, 3=Highlight green).
- **Palette**: Palette 1 (`palette_select = 1`).
- **Transparency**: Enabled (`Bit 7 = 1`).
- **Attributes Register**: `$86` (`%10000110` $\to$ Transparency=1, TileSet=0, Palette=1, 2bpp=2).
- **Base Address Register**: VRAM offset `$1000` (byte 4096) $\to$ Word address $4096 / 8 = 512$ (`$0200`).
- **Stride Register**: 320 pixels / 4 pixels per byte = 80 bytes per line $\to$ Word stride $80 / 8 = 10$ (`$000A`).
- **VRAM Allocation**: $80 \times 32 = 2,560$ bytes (`$1000`–`$19FF`).
- **Direct CPU Access**: Entire shield bitmap resides within VRAM Bank 1 (`$81000`–`$81FFF`). With `BANK_SELECT_A = $81`, CPU Window A (`$A000`–`$AFFF`) provides instantaneous zero-overhead pixel collision testing and crater writes.

#### 2.4 Layer 2: Invaders Playfield (Third Layer)
- **Role**: The 55 invaders (11 columns $\times$ 5 rows) and invader explosion animations.
- **Mode**: Bitmap (`Mode = 1`).
- **Dimensions**: Unstretched width 320 logical pixels (`$0140`), height 152 logical lines (`$0098`). Covers logical $Y = 28$ to $179$ (excluding top HUD/UFO and bottom tank area).
- **Screen Position**: $X = 40$ (`$0028`), $Y = 40 + (28 \times 2) = 96$ (`$0060`).
- **Stretch**: 2X horizontal, 2X vertical (`Stretch = $05`).
- **Color Depth**: 4 bpp (16 colors). Allows colorful, multi-shaded invader artwork.
- **Palette**: Palette 2 (`palette_select = 2`).
- **Transparency**: Enabled (`Bit 7 = 1`). Color 0 is transparent space; stars on Layer 3 show through between invaders.
- **Attributes Register**: `$89` (`%10001001` $\to$ Transparency=1, TileSet=0, Palette=2, 4bpp=1).
- **Base Address Register**: VRAM offset `$2000` (byte 8192) $\to$ Word address $8192 / 8 = 1024$ (`$0400`).
- **Stride Register**: 320 pixels / 2 pixels per byte = 160 bytes per line $\to$ Word stride $160 / 8 = 20$ (`$0014`).
- **VRAM Allocation**: $160 \times 152 = 24,320$ bytes (`$2000`–`$7EFF`).

#### 2.5 Layer 3: Twinkling Starfield (Bottom Layer)
- **Role**: Atmospheric background starfield with procedurally placed stars that twinkle via palette cycling.
- **Mode**: Bitmap (`Mode = 1`).
- **Dimensions**: Full screen 320 logical pixels wide, 200 logical lines high (`Width = $0140`, `Height = $00C8`).
- **Screen Position**: $X = 40$ (`$0028`), $Y = 40$ (`$0028`).
- **Stretch**: 2X horizontal, 2X vertical (`Stretch = $05`).
- **Color Depth**: 4 bpp (16 colors). Stars are plotted using color indices 1–15; empty space is color 0.
- **Palette**: Palette 3 (`palette_select = 3`).
- **Transparency**: Disabled (`Bit 7 = 0`) or Enabled with black background color.
- **Attributes Register**: `$0D` (`%00001101` $\to$ Transparency=0, TileSet=0, Palette=3, 4bpp=1).
- **Base Address Register**: VRAM offset `$8000` (byte 32768) $\to$ Word address $32768 / 8 = 4096$ (`$1000`).
- **Stride Register**: 160 bytes per line $\to$ Word stride $160 / 8 = 20$ (`$0014`).
- **VRAM Allocation**: $160 \times 200 = 32,000$ bytes (`$8000`–`$FD1F`).
- **Total VRAM Footprint Across All Layers**: $1,000 + 2,560 + 24,320 + 32,000 = 59,880$ bytes (leaving 5,656 bytes of VRAM spare).

---

### 3. Hardware Sprites & 2×2 Composite Melding

#### 3.1 Sprite Architecture & Register Map
VCGA provides 32 hardware sprites rendered via a 720×14 line buffer during H-blank. Sprite registers start at `$D100` (when `BANK_SELECT_D = $B0`), with 8 bytes per sprite:
- `+0`: X Position (16-bit signed, little-endian, screen coordinate).
- `+2`: Y Position (16-bit signed, little-endian, screen coordinate).
- `+4`: Tile Index (8-bit unsigned, 0–255).
- `+5`: Attributes:
  - Bits 1:0 (`bpp_select`): `00`=8bpp, `01`=4bpp, `10`=2bpp, `11`=1bpp.
  - Bits 3:2 (`palette_select`): 0–3.
  - Bits 6:4 (`tile_set_select`): 0–7 (Bank 4 selects `$A2000`).
  - Bit 7 (`transparency`): 1 = Pixel 0 transparent.
- `+6`: Flags & Stretch:
  - Bits 1:0 (`stretch_width`): `01` = 2X.
  - Bits 3:2 (`stretch_height`): `01` = 2X.
  - Bit 4 (`h_flip`): 1 = mirror horizontally.
  - Bit 5 (`v_flip`): 1 = mirror vertically.
  - Bit 6 (`z`): 1 = foreground override (draws over all layers).
  - Bit 7 (`enable`): 1 = display sprite, 0 = hide.
- `+7`: Color Shift (8-bit additive offset).

#### 3.2 2×2 Composite Sprite Melding (`sprite_meld`)
Global register `$D086` (`sprite_meld`) enables composite melding for 8 groups:
- **Group 0 (Sprites 0–3)**: Player Tank. Bit 0 of `$D086` = 1.
- **Group 1 (Sprites 4–7)**: Mystery UFO. Bit 1 of `$D086` = 1.
- **Hardware Behavior**:
  - The root sprite ($4g$) controls position, scaling, flip, palette, bpp, z, and enable for all 4 sprites in the group.
  - Each sprite retains its own independent `tile_index` (offset 4).
  - The hardware automatically calculates spatial offsets:
    - Root ($+0, +0$): Top-left tile
    - Child 1 ($+W, +0$): Top-right tile ($W = 8 \ll \text{stretch\_width} = 16$ screen pixels)
    - Child 2 ($+0, +H$): Bottom-left tile ($H = 8 \ll \text{stretch\_height} = 16$ screen pixels)
    - Child 3 ($+W, +H$): Bottom-right tile ($+16, +16$ screen pixels)
  - At 2X stretch, 4 tiles of 8×8 pixels form a unified **16×16 logical pixel actor** (32×32 screen pixels).
  - To move the tank or UFO, software simply writes the X and Y coordinates to the root sprite (`$D100` for Tank, `$D120` for UFO) with two 16-bit stores!

#### 3.3 Missile Sprites
- Sprites 8–11 (Group 2, non-melded):
  - **Sprite 8**: Player missile (laser beam).
  - **Sprites 9, 10, 11**: Up to 3 active invader missiles (animated via tile index cycling).
  - Single 8×8 tiles at 2X stretch.
  - Group 2 meld bit in `$D086` remains 0.

#### 3.4 Depth Slotting & Compositor Priority
- Global register `$D085` (`sprite_layer`):
  - Bits 1:0 = 0 (Group 0 Tank/UFO under Layer 0 HUD, over Layers 1, 2, 3).
  - Bits 3:2 = 0 (Group 1 Missiles under Layer 0 HUD, over Layers 1, 2, 3).
  - Or set `z = 1` on root sprites to force foreground rendering over all layers.

---

### 4. Bus Accelerator Architecture & Operations

#### 4.1 Zero-Page Register Map (`$04`–`$1F`)
The Bus Accelerator coprocessor occupies Zero Page `$04`–`$1F`:

| Address | Name | Size | Read / Write Operation |
|:---:|:---:|:---:|:---|
| `$04` | `DST_DATA` | 1 | Read/write data at `DST_ADDR`. Sub-byte modes unpack/merge via latch. |
| `$05` | `DST_DATA_INC` | 1 | Read/write data at `DST_ADDR`, then advance `DST_ADDR` by `DST_STEP`. |
| `$06` | `DST_ADDR` | 3 | 24-bit address (`offset_l`, `offset_h`, `segment`). Writing arms `DST_MASK`. |
| `$09` | `DST_STEP` | 2 | 16-bit signed byte step. Writing arms `DST_MASK`. |
| `$0B` | `DST_FRAC` | 1 | Bits [2:0] address fraction, bits [5:3] step fraction. Writing arms `DST_MASK`. |
| `$0C` | `SRC_DATA` | 1 | Read/write data at `SRC_ADDR`. |
| `$0D` | `SRC_DATA_INC` | 1 | Read/write data at `SRC_ADDR`, then advance `SRC_ADDR` by `SRC_STEP`. |
| `$0E` | `SRC_ADDR` | 3 | 24-bit address (`offset_l`, `offset_h`, `segment`). In line mode: `DST_LINE_ERROR`. |
| `$11` | `SRC_STEP` | 2 | 16-bit signed byte step. In line mode: `DST_LINE_DIAG_STEP`. |
| `$13` | `SRC_FRAC` | 1 | Bits [2:0] address fraction, bits [5:3] step fraction. In line mode: `DST_LINE_DIAG_FRAC`. |
| `$14` | `DST_MASK` | 1 | One-shot mask for next `COPY_SRC_DST` write (0=allow, 1=protect). |
| `$15` | `COPY_SRC_DST` | 1 | Read: shifted SRC byte, advances SRC. Write: merge under mask, advances DST, clears mask. |
| `$16` | `MODE` | 1 | Bits 1:0 color depth (`00`=8bpp, `01`=4bpp, `10`=2bpp, `11`=1bpp), bit 2 line mode. **Resets steps to 1, fracs to 0, mask to 0.** |
| `$18` | `MUL_A` | 2 | 16-bit unsigned multiplicand A. |
| `$1A` | `MUL_B` | 2 | 16-bit unsigned multiplier B. |
| `$1C` | `MUL_C` / `MUL_RESULT` | 3 / 4 | Write: 24-bit accumulator C (`$1C`–`$1E`). Read: 32-bit result $A \times B + C$ (`$1C`–`$1F`). |
| `$1F` | `MUL_TO_DST` | 1 | Write copies `MUL_RESULT[15:0]` to `DST_ADDR[15:0]`. Arms `DST_MASK`. |

#### 4.2 Multiply-Accumulate Address Calculation
To compute the linear byte address of coordinate $(x, y)$ on a bitmap with base address `base` and line stride `stride`:
```ca65
        lda     #<y_coord
        sta     MUL_A
        stz     MUL_A+1                 ; MUL_A = y
        lda     #<STRIDE_BYTES
        sta     MUL_B
        stz     MUL_B+1                 ; MUL_B = stride
        clc
        lda     #<VRAM_BASE_OFFSET
        adc     x_byte_offset
        sta     MUL_C
        lda     #>VRAM_BASE_OFFSET
        adc     #0
        sta     MUL_C+1
        stz     MUL_C+2                 ; MUL_C = base + (x * bpp >> 3)
        sta     MUL_TO_DST              ; Copies MUL_RESULT[15:0] directly to DST_ADDR!
```
The calculation completes combinationally in 1 cycle with zero 6502 shift/multiply loops.

---

### 5. Palette Architecture & Starfield Palette Cycling

#### 5.1 Palette RAM Layout
Palette RAM occupies physical addresses `$B0800`–`$B0FFF` (Window D: `$D800`–`$DFFF`):
- **Palette 0 (`$D800`–`$D9FF`)**: Layer 0 HUD & Arcade Font.
- **Palette 1 (`$DA00`–`$DBFF`)**: Layer 1 Shields (Green shades).
- **Palette 2 (`$DC00`–`$DDFF`)**: Layer 2 Invaders (15 vibrant colors for Octopus, Crab, Squid, and UFO).
- **Palette 3 (`$DE00`–`$DFFF`)**: Layer 3 Starfield.

#### 5.2 15-Bit RGB Format
Colors are stored as 16-bit little-endian words (`0 rrrrr ggggg bbbbb`):
- Even byte: `((Green & 7) << 5) | Blue`
- Odd byte: `(Red << 2) | (Green >> 3)`

#### 5.3 Starfield Palette Cycling Technique
- The starfield bitmap is populated once at startup in Layer 3 VRAM (`$8000`–`$FD1F`).
- Approximately 150–200 stars are scattered procedurally using color indices 1 through 15 (index 0 is black space).
- Each frame (or every 2 frames), the game routine modulates the 15-bit RGB values of Palette 3 colors 1–15:
  ```ca65
  update_starfield_palette:
          inc     star_phase
          ldx     #1                      ; Color indices 1..15
  @star_loop:
          txa
          asl
          tay                             ; Y = color * 2 (offset in Palette 3)
          lda     star_phase
          clc
          adc     star_phase_offset, x    ; Staggered brightness phase
          jsr     calc_star_rgb           ; Returns RGB555 in AX
          sta     $DE00, y                ; Low byte of Palette 3 entry
          txa
          sta     $DE01, y                ; High byte of Palette 3 entry
          inx
          cpx     #16
          bne     @star_loop
          rts
  ```
- Because the VCGA compositor references Palette RAM every pixel, stars smoothly pulsate, twinkle, and fade in and out with zero VRAM writes.

---

### 6. Shield Erosion Mechanics & Collision Detection

#### 6.1 2bpp Bitmap Structure
- Each byte contains 4 pixels:
  - Bits [7:6]: Pixel 0 (leftmost)
  - Bits [5:4]: Pixel 1
  - Bits [3:2]: Pixel 2
  - Bits [1:0]: Pixel 3 (rightmost)
- Bitmask table for extracting pixels:
  - Pixel 0: Mask `$C0`, Shift 6
  - Pixel 1: Mask `$30`, Shift 4
  - Pixel 2: Mask `$0C`, Shift 2
  - Pixel 3: Mask `$03`, Shift 0

#### 6.2 Direct CPU Memory Window Collision Reading
- Layer 1 Shields bitmap resides at VRAM offset `$1000` (Bank 1, `$81000`).
- By keeping `BANK_SELECT_A = $81`, CPU addresses `$A000`–`$A9FF` map directly to the shield buffer.
- When testing a missile at logical $(x, y)$:
  ```ca65
  check_shield_hit:
          ; Check vertical bounds (logical Y 144..175)
          lda     missile_y
          sec
          sbc     #144
          bcc     @no_hit
          cmp     #32
          bcs     @no_hit
          sta     tmp_y                   ; Relative Y (0..31)

          ; Compute address: $A000 + (tmp_y * 80) + (x >> 2)
          lda     tmp_y
          sta     MUL_A
          stz     MUL_A+1
          lda     #80
          sta     MUL_B
          stz     MUL_B+1
          lda     missile_x
          lsr
          lsr                             ; x >> 2
          sta     MUL_C
          stz     MUL_C+1
          stz     MUL_C+2
          ; MUL_RESULT holds offset 0..2559
          ldy     MUL_RESULT
          lda     MUL_RESULT+1
          ora     #$A0                    ; Map to $A000 window
          sta     ptr+1
          lda     (ptr), y                ; Read 2bpp byte directly from VRAM!
          ldx     missile_x
          txa
          and     #3
          tax
          and     pixel_mask, x           ; Non-zero means solid shield pixel hit!
          beq     @no_hit
          ; Collision confirmed!
          sec
          rts
  @no_hit:
          clc
          rts
  ```

#### 6.3 Crater Erosion
- Upon collision, a jagged crater mask (e.g. 4×4 pixels for player missiles, 6×6 for alien bombs) is carved into the bitmap by ANDing the inverted crater pattern into the VRAM bytes:
  $$\text{VRAM}[addr] = \text{VRAM}[addr] \ \& \ (\sim\text{CraterMask})$$
- Because color 0 is transparent in Layer 1 attributes, the erased pixels immediately reveal the background starfield, exactly mimicking the arcade original.

---

### 7. Invader Bitmap Blitting & Movement Engine

#### 7.1 Authentic One-by-One Movement Mechanics
- Standard Space Invaders animation does **not** erase and redraw all 55 invaders simultaneously.
- Instead, the game maintains an invader cursor ($0 \dots 54$). Each 60Hz frame:
  1. The cursor advances to the next living invader.
  2. The old bounding box of that single invader is erased (filled with 0).
  3. The invader's animation frame alternates (Frame A $\leftrightarrow$ Frame B).
  4. The updated position ($x \pm 2$, or $y + 8$ on row drop) is blitted.
- **Natural Acceleration**: As invaders are destroyed, dead slots are skipped instantaneously, causing the remaining invaders to step faster and faster until the last invader moves every frame!

#### 7.2 Byte-Aligned 4bpp Blitting Optimization
- At 4 bpp, each byte holds 2 pixels.
- The standard invader step is **$\pm 2$ logical pixels**, which corresponds to **exactly $\pm 1$ full byte**:
  $$\Delta x = \pm 2 \text{ pixels} \implies \Delta \text{byte} = \frac{2 \text{ pixels} \times 4 \text{ bits}}{8 \text{ bits/byte}} = \pm 1 \text{ byte}$$
- Because invaders remain permanently byte-aligned, blitting never requires runtime fractional bit shifting or masking!

#### 7.3 High-Speed Blitting Implementation via Bus Accelerator
```ca65
; Blit single invader: 6 bytes wide x 8 rows high
blit_invader:
        ; 1. Set SRC pointer to offscreen sprite data in System RAM ($00)
        lda     sprite_ptr
        sta     SRC_ADDR
        lda     sprite_ptr+1
        sta     SRC_ADDR+1
        stz     SRC_ADDR+2              ; Segment $00 (System RAM)

        ; 2. Compute DST address in Layer 2 VRAM ($80)
        lda     invader_y
        sta     MUL_A
        stz     MUL_A+1
        lda     #160                    ; Layer 2 stride (bytes/line)
        sta     MUL_B
        stz     MUL_B+1
        lda     invader_x_byte          ; invader_x >> 1
        clc
        adc     #<$2000                 ; Layer 2 VRAM base
        sta     MUL_C
        lda     #>$2000
        adc     #0
        sta     MUL_C+1
        stz     MUL_C+2
        sta     MUL_TO_DST              ; DST_ADDR = MUL_RESULT[15:0]
        lda     #$80
        sta     DST_ADDR+2              ; Segment $80 (VRAM)

        ; 3. Blit 8 rows
        ldy     #8
@row_loop:
        .repeat 6
        lda     SRC_DATA_INC            ; Stream from System RAM
        sta     DST_DATA_INC            ; Stream to Video RAM
        .endrepeat

        ; Advance DST to next line (+160 - 6 = +154 bytes)
        clc
        lda     DST_ADDR
        adc     #154
        sta     DST_ADDR
        bcc     :+
        inc     DST_ADDR+1
:       dey
        bne     @row_loop
        rts
```
- **Cycle Count**:
  - Erasing 48 bytes: $\approx 240$ cycles.
  - Blitting 48 bytes: $\approx 380$ cycles.
  - Total overhead per frame: $\approx 620$ CPU cycles.
  - Frame budget at 27 MHz: **450,000 cycles**.
  - Invader movement consumes less than **0.15%** of available CPU time, leaving 99.85% of CPU time for VCSS sound synthesis, collision detection, and missile management.

---

## Conclusion & Architecture Recommendations

1. **Memory Budget**: All 4 layers (HUD, Shields, Invaders, Starfield) comfortably consume 59,880 bytes out of 65,536 bytes in Video RAM, fitting entirely into VRAM.
2. **Tile RAM Allocation**: Banks 4–7 (`$A2000`–`$A3FFF`) in Tile RAM provide 8 KB of planar storage for the custom 4bpp arcade font and hardware sprite tiles without altering the system font in Bank 0.
3. **Shield Windowing**: Pointing `BANK_SELECT_A` at `$81` maps the entire shield VRAM to `$A000`–`$AFFF`, eliminating bank switching during collision routines.
4. **Sprite Melding**: Enabling melding for Group 0 (Tank) and Group 1 (UFO) reduces composite 16×16 sprite handling to writing a single $(X, Y)$ coordinate pair per entity.
5. **Bus Accelerator Discipline**: Always ensure `MODE` is initialized before setting pointer steps, fractions, or masks, and avoid read-modify-write instructions on accelerator data registers.
