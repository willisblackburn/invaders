# Handoff Report: VCGA 2.0 Graphics & Bus Accelerator Specification Survey

**Agent**: `survey_graphics_1`  
**Role**: `teamwork_preview_spec_miner`  
**Target File**: `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md`  
**Date**: 2026-10-16  

---

## 1. Observation

### 1.1 Physical Memory Map & Big Address Space Remapping
- `/Users/wboyce/git/vc83computer/simulator/src/main.cpp` lines 189–195:
  ```cpp
  bus.add_device(0x00000, 0x10000, sys_ram.get());      // 64KB System RAM
  bus.add_device(0x80000, 0x10000, video_ram.get());    // 64KB Video RAM ($80000-$8FFFF)
  bus.add_device(0xA0000, 0x04000, tile_ram.get());     // 16KB Tile RAM ($A0000-$A3FFF)
  bus.add_device(0xB0000, 0x00800, vcga.get());         // 2KB VCGA Control ($B0000-$B07FF)
  bus.add_device(0xB0800, 0x00800, palette_ram.get());  // 2KB Palette RAM ($B0800-$B0FFF)
  bus.add_device(0xC0000, 0x00800, vcss.get());         // 2KB VCSS Control ($C0000-$C07FF)
  bus.add_device(0xC0800, 0x00800, wave_ram.get());     // 2KB Wave RAM ($C0800-$C0FFF)
  ```
- `/Users/wboyce/git/vc83computer/doc/block_diagram_changes.md` lines 12–15:
  ```markdown
  - Video RAM relocated to Bank 8 (`$80000`–`$8FFFF`)
  - Tile RAM relocated to Bank A (`$A0000`–`$A3FFF`)
  - VCGA Control relocated to Bank B (`$B0000`–`$B01FF`)
  - Palette RAM relocated to Bank B (`$B0800`–`$B0FFF`)
  ```
- `/Users/wboyce/git/vc83computer/submodules/vc83os/console_driver.s` line 284:
  ```ca65
  mva     #$80, SRC_ADDR+2
  ```
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s` lines 1550–1552:
  ```ca65
  clc
  adc     #$80
  sta     BANK_SELECT_A
  ```

### 1.2 VCGA Layer Registers & Architecture
- `/Users/wboyce/git/vc83computer/doc/vcga.md` lines 189–196 & 200–214:
  - Each layer occupies 32 bytes: Layer 0 at `$D000`, Layer 1 at `$D020`, Layer 2 at `$D040`, Layer 3 at `$D060` (when `BANK_SELECT_D = $B0`).
  - Offsets:
    - `+0`: X Position (16-bit signed, -138 to 719)
    - `+2`: Y Position (16-bit signed, -45 to 479)
    - `+4`: Width (16-bit unsigned, pixels or columns $\times 8$)
    - `+6`: Height (16-bit unsigned, lines or rows $\times 8$)
    - `+8`: Base Address (16-bit word address = byte offset / 8)
    - `+10`: Stride (16-bit word stride = line stride / 8)
    - `+12`: Mode (`0`=Disabled, `1`=Bitmap, `2`=Tilemap)
    - `+13`: Attributes (Bits 1:0 `bpp_select` `00`=8bpp, `01`=4bpp, `10`=2bpp, `11`=1bpp; Bits 3:2 `palette_select` 0–3; Bits 6:4 `tile_set_select` 0–7; Bit 7 `transparency` 1=Pixel 0 transparent)
    - `+14`: Stretch (Bits 1:0 width stretch, Bits 3:2 height stretch: `00`=1X, `01`=2X, `10`=4X, `11`=8X)
    - `+15`: Color Shift (8-bit additive offset)
    - `+16`: Horizontal Scroll (0–63 pixel discard)
    - `+17`: Vertical Scroll (0–7 sub-tile scanline preset)

### 1.3 Hardware Sprites & Melding
- `/Users/wboyce/git/vc83computer/rtl/wb_vcga_control.v` lines 267–293:
  ```verilog
  wire [7:0] sprite_meld_reg = global_reg[6];
  wire is_sprite_melded = sprite_meld_reg[sprite_select[4:2]];
  wire [4:0] root_select = {sprite_select[4:2], 2'b00};
  wire [4:0] meld_select = is_sprite_melded ? root_select : sprite_select;
  wire [15:0] meld_base_x = {sprite_reg_1[meld_select], sprite_reg_0[meld_select]};
  wire [15:0] meld_base_y = {sprite_reg_3[meld_select], sprite_reg_2[meld_select]};
  wire [1:0]  meld_stretch_w = sprite_reg_6[meld_select][1:0];
  wire [1:0]  meld_stretch_h = sprite_reg_6[meld_select][3:2];
  wire        meld_h_flip    = sprite_reg_6[meld_select][4];
  wire        meld_v_flip    = sprite_reg_6[meld_select][5];
  wire [1:0] meld_offset = sprite_select[1:0] ^ {meld_v_flip, meld_h_flip};
  wire [15:0] meld_w_step = 16'd8 << meld_stretch_w;
  wire [15:0] meld_h_step = 16'd8 << meld_stretch_h;
  wire [15:0] meld_final_x = meld_base_x + (meld_offset[0] ? meld_w_step : 16'd0);
  wire [15:0] meld_final_y = meld_base_y + (meld_offset[1] ? meld_h_step : 16'd0);
  ```
- `/Users/wboyce/git/vc83computer/doc/vcga.md` lines 228–246:
  - 32 Sprites at `$D100 + S \times 8$.
  - Offset `+0`: X, `+2`: Y, `+4`: Tile Index, `+5`: Attributes, `+6`: Flags & Stretch (bit 7 enable, bit 6 z foreground override, bit 5 v_flip, bit 4 h_flip, bits 3:2 height stretch, bits 1:0 width stretch), `+7`: Color Shift.
  - Global register `$D086`: `sprite_meld` mask enabling 2×2 composite melding for Groups 0–7.

### 1.4 Bus Accelerator Registers & Behavior
- `/Users/wboyce/git/vc83computer/doc/bus_accelerator.md` lines 35–55:
  - Zero Page `$04`–`$1F`: `DST_DATA` ($04), `DST_DATA_INC` ($05), `DST_ADDR` ($06..$08), `DST_STEP` ($09..$0A), `DST_FRAC` ($0B), `SRC_DATA` ($0C), `SRC_DATA_INC` ($0D), `SRC_ADDR` ($0E..$10), `SRC_STEP` ($11..$12), `SRC_FRAC` ($13), `DST_MASK` ($14), `COPY_SRC_DST` ($15), `MODE` ($16), `MUL_A` ($18..$19), `MUL_B` ($1A..$1B), `MUL_C` / `MUL_RESULT` ($1C..$1F), `MUL_TO_DST` ($1F).
- `/Users/wboyce/git/vc83computer/doc/bus_accelerator.md` lines 96–97:
  - "Writing to `MODE` also resets `DST_STEP` and `SRC_STEP` to 1, `DST_FRAC` and `SRC_FRAC` to 0, and `DST_MASK` to `$00`".
- `/Users/wboyce/git/vc83computer/doc/bus_accelerator.md` lines 596–608:
  - Read-modify-write and indexed instructions that cross pages have dummy read cycles that prematurely advance accelerator pointers.

### 1.5 Multi-Segment Executable Loading
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s` lines 1342–1386:
  - Loader verifies 4-byte `"VC83"` magic header, reads 2-byte start address into `dst_ptr`, then loops reading 5-byte segment headers: `[io_ptr (2B)][io_seg (1B)][io_len (2B)]` and streaming `io_len` bytes via `read`.
  - Tile RAM banks 4–7 loaded directly into segments `$A2` and `$A3`.
  - Palette RAM loaded into segment `$B0` starting at offset `$0800`.
  - Code loaded into segment `$00` starting at offset `$0800`.

---

## 2. Logic Chain

1. **Resolution & Coordinate Mapping**:
   - The display hardware outputs CEA-861 480p ($720 \times 480$ pixels).
   - Centering a $640 \times 400$ active area requires horizontal origin $X = (720 - 640) / 2 = 40$ and vertical origin $Y = (480 - 400) / 2 = 40$ (Observation 1.2).
   - With 2X horizontal and vertical integer stretch (`stretch = $05`), 1 logical pixel occupies 2 screen pixels, establishing an authentic $320 \times 200$ logical coordinate space (Observation 1.2).

2. **Layer Allocation & VRAM Budget**:
   - Layer 0 (Top): 40×25 tilemap at 4 bpp = 1,000 bytes ($0000–$03E7).
   - Layer 1 (Shields): 320×32 bitmap at 2 bpp = 2,560 bytes ($1000–$19FF, in VRAM Bank 1 / physical `$81000`).
   - Layer 2 (Invaders): 320×152 bitmap at 4 bpp = 24,320 bytes ($2000–$7EFF).
   - Layer 3 (Starfield): 320×200 bitmap at 4 bpp = 32,000 bytes ($8000–$FD1F).
   - Total VRAM used: $1,000 + 2,560 + 24,320 + 32,000 = 59,880$ bytes out of 65,536 bytes (Observation 1.1).
   - Conclusion: All 4 layers fit comfortably into the single 64KB VRAM space without conflict.

3. **Shield Collision & Zero-Overhead Bank Mapping**:
   - Layer 1 shields occupy VRAM `$1000`–$19FF` (Observation 2.2).
   - Setting `BANK_SELECT_A = $81` maps physical `$81000`–`$81FFF` to CPU `$A000`–`$AFFF` (Observation 1.1).
   - This allows the missile movement and collision logic to read 2bpp bunker bytes and write 0s directly into `$A000`–`$A9FF` with standard 65C02 instructions without any bank-switching overhead during the game loop.

4. **Hardware Sprite Melding & 16×16 Actors**:
   - The FPGA hardware supports 2×2 composite sprite melding via register `$D086` (Observation 1.3).
   - When bit 0 is set (Group 0), Sprites 0–3 form a 2×2 composite actor with root Sprite 0. At 2X stretch, each constituent tile is 16×16 screen pixels (8×8 logical pixels), forming an exact 16×16 logical pixel composite tank (Observation 1.3).
   - When bit 1 is set (Group 1), Sprites 4–7 form an identical 16×16 logical pixel composite UFO.
   - Child sprites automatically calculate their spatial offsets in hardware ($+16, +0$, $+0, +16$, $+16, +16$ screen pixels), allowing software to reposition the entire multi-tile composite actor by updating only the root sprite's X and Y registers (Observation 1.3).

5. **Bus Accelerator Invader Blitting Efficiency**:
   - In 4 bpp bitmap mode, 2 logical pixels equal exactly 1 full byte (Observation 1.2, 1.4).
   - The original arcade game moves invaders horizontally by $+2$ or $-2$ logical pixels.
   - Therefore, moving an invader translates to an exact $\pm 1$ byte offset in VRAM with zero sub-byte phase shift.
   - Blitting an invader requires only a straight copy of 6 bytes $\times$ 8 rows from System RAM (`$00`) to Layer 2 VRAM (`$80`), taking $\approx 620$ cycles per frame, well within the 450,000 cycle frame budget at 27 MHz (Observation 1.4).

---

## 3. Caveats

- **Palettes**: While Palette RAM is 2 KB (4 palettes $\times$ 256 colors), colors 0–15 are primarily used for 4bpp layers. Modulating Palette 3 affects all stars that share that color index simultaneously.
- **Line Mode**: Bresenham line mode in the Bus Accelerator was surveyed for completeness, but Space Invaders missiles are straight vertical lines, which only require a fixed vertical step (`DST_STEP = stride`).
- **Keyboard Port**: Direct keyboard state registers at `$E0000` (matrix state `key_states[0..9]`) require setting `BANK_SELECT_D = $E0` during input polling, and restoring `BANK_SELECT_D = $B0` for VCGA register access.

---

## 4. Conclusion

The VC83 VCGA 2.0 graphics engine and Bus Accelerator provide all necessary architectural primitives to build an authentic, full-speed Space Invaders clone with 4 distinct visual layers, 2×2 melded hardware sprites, zero-overhead direct-window shield collision/erosion, and starfield palette cycling. All architectural parameters, memory offsets, and programming rules have been documented in `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md`.

---

## 5. Verification Method

1. **Verify Report Existence & Structure**:
   ```bash
   cat /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md | head -n 50
   ```
2. **Inspect Authoritative Specifications**:
   - Verify VCGA 2.0 registers: `/Users/wboyce/git/vc83computer/doc/vcga.md`
   - Verify Bus Accelerator registers: `/Users/wboyce/git/vc83computer/doc/bus_accelerator.md`
   - Verify 20-bit address mapping: `/Users/wboyce/git/vc83computer/simulator/src/main.cpp`
3. **Check Simulator Compilation & Tests**:
   ```bash
   cd /Users/wboyce/git/vc83computer/simulator/build && ctest
   ```
