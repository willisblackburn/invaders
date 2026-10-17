# Technical Survey: VC83 System Architecture, OS Loader, Keyboard, Build & Test Harness

**Author**: `survey_system_1` (Teamwork Explorer)  
**Date**: 2026-10-16  
**Target Workspace**: `/Users/wboyce/git/invaders`  
**Reference Repositories**: `/Users/wboyce/git/vc83computer` (and submodules `vc83os`, `vc83basic`)

---

## 1. VC83 System Architecture & Memory Map

### 1.1 Physical Bus Address Space (20-Bit Flat Architecture)

The VC83 computer implements a 20-bit physical bus address space ($00000–$FFFFF, 1 megabyte total). Wishbone slave interconnects map the physical bus as follows (verified in `/Users/wboyce/git/vc83computer/simulator/src/main.cpp:188-212` and `/Users/wboyce/git/vc83computer/rtl/wb_address_expander.sv`):

| Physical Bus Range | Size | Component / Device | Access Description |
| :--- | :--- | :--- | :--- |
| `$00000`–`$0FFFF` | 64 KB | **System RAM** | Main 64KB RAM. Native CPU access at `$0000`–`$9FFF`. |
| `$80000`–`$8FFFF` | 64 KB | **Video RAM (VRAM)** | Video framebuffers (Layers 0–3, bitmaps & tilemaps). |
| `$A0000`–`$A3FFF` | 16 KB | **Tile RAM** | 4 banks of 4KB each (`$A0`, `$A1`, `$A2`, `$A3`). |
| `$B0000`–`$B07FF` | 2 KB | **VCGA Control Registers** | Layer geometry, modes, coordinates, sprites. |
| `$B0800`–`$B0FFF` | 2 KB | **Palette RAM** | 4 palettes × 256 colors × 2 bytes (RGB555 format). |
| `$C0000`–`$C07FF` | 2 KB | **VCSS Synthesizer Registers** | 8 voices, 4 timbres, modulation, pitch, volumes. |
| `$C0800`–`$C0FFF` | 2 KB | **Wave RAM** | Wavetable samples for VCSS synthesis. |
| `$E0000`–`$E0FFF` | 4 KB | **Bank E Peripherals** | 16 slots × 256 bytes (Keyboard, UART, SD, SPI Flash, RTC, Joy). |
| `$FE000`–`$FFFFF` | 8 KB | **OS ROM** | Operating system ROM and vector table. |

#### Peripheral Slot Allocations in Bank E (`$E0000`–`$E0FFF`)
Per `/Users/wboyce/git/vc83computer/simulator/src/main.cpp:197-210`:
- **Slot 0 (`$E0000`–`$E00FF`)**: Keyboard Controller (`wb_keyboard`)
- **Slot 1 (`$E0100`–`$E01FF`)**: mikroBUS 1
- **Slot 2 (`$E0200`–`$E02FF`)**: mikroBUS 2
- **Slot 3 (`$E0300`–`$E03FF`)**: mikroBUS 3 / Pmod 3
- **Slot 4 (`$E0400`–`$E04FF`)**: mikroBUS 4 / Pmod 4
- **Slot 5 (`$E0500`–`$E05FF`)**: UART Controller
- **Slot 6 (`$E0600`–`$E06FF`)**: SD Card SPI Controller
- **Slot 7 (`$E0700`–`$E07FF`)**: Configuration Flash SPI Controller
- **Slot 8 (`$E0800`–`$E08FF`)**: 7-Segment Display / Debug Counter
- **Slot 9 (`$E0900`–`$E09FF`)**: RTC I2C Controller
- **Slot A (`$E0A00`–`$E0AFF`)**: Joystick 1 GPIO
- **Slot B (`$E0B00`–`$E0BFF`)**: Joystick 2 GPIO
- **Slot E (`$E0E00`–`$E0EFF`)**: LED Controller I2C

---

### 1.2 CPU Address Space & Banking Windows

The 65C02 CPU addresses 64 KB ($0000–$FFFF). Address expansion is performed synchronously in hardware by `wb_address_expander.sv` (`rtl/wb_address_expander.sv:118-129`):

```verilog
always_comb begin
    case (wbm_adr_i[15:12])
        'hA: expanded_address = (bank_select[0] << 12) | wbm_adr_i[11:0]; // Window A ($A000-$AFFF)
        'hB: expanded_address = (bank_select[1] << 12) | wbm_adr_i[11:0]; // Window B ($B000-$BFFF)
        'hC: expanded_address = (bank_select[2] << 12) | wbm_adr_i[11:0]; // Window C ($C000-$CFFF)
        'hD: expanded_address = (bank_select[3] << 12) | wbm_adr_i[11:0]; // Window D ($D000-$DFFF)
        'hE: expanded_address = ('hFE << 12) | wbm_adr_i[11:0];           // OS ROM ($E000-$EFFF)
        'hF: expanded_address = ('hFF << 12) | wbm_adr_i[11:0];           // OS ROM ($F000-$FFFF)
        default: expanded_address = wbm_adr_i;                            // Direct RAM ($0000-$9FFF)
    endcase
end
```

The CPU memory map is structured as follows:

| CPU Address | Size | Mapping / Register | Description |
| :--- | :--- | :--- | :--- |
| `$0000`–`$0003` | 4 bytes | `BANK_SELECT_A` .. `D` | Hardware bank selection registers for Windows A, B, C, D. |
| `$0004`–`$001F` | 28 bytes | **Bus Accelerator** | Hardware pointers (`DST`, `SRC`), 32-bit multiply-add unit. |
| `$0020`–`$0038` | 25 bytes | **OS Zero-Page Allocations** | API argument slots `arg1`–`arg5`, dedicated I/O variables. |
| `$0039`–`$00FF` | 199 bytes | **User Zero-Page RAM** | Fast variables for game engine. |
| `$0100`–`$01FF` | 256 bytes | **CPU Stack** | Standard 6502 stack (`$0100`–`$01FF`). |
| `$0200`–`$02FF` | 256 bytes | **OS IOCBs** | 8 I/O channels × 32 bytes (`$0200`–`$02FF`). |
| `$0300`–`$033F` | 64 bytes | **OS Device Table** | 16 registered devices × 4 bytes (`$0300`–`$033F`). |
| `$0340`–`$07FF` | 1,216 bytes | **OS RAM / BSS** | Sector buffer allocation mask, FAT32 state. |
| `$0800`–`$9FFF` | 38 KB | **User Program RAM** | Contiguous main memory where `INVADERS.PRG` executes. |
| `$A000`–`$AFFF` | 4 KB | **Window A** | Banked via `BANK_SELECT_A` (`$00`). Space Invaders: Shields VRAM! |
| `$B000`–`$BFFF` | 4 KB | **Window B** | Banked via `BANK_SELECT_B` (`$01`). |
| `$C000`–`$CFFF` | 4 KB | **Window C** | Banked via `BANK_SELECT_C` (`$02`). |
| `$D000`–`$DFFF` | 4 KB | **Window D** | Banked via `BANK_SELECT_D` (`$03`). Used for Peripherals/VCGA/VCSS. |
| `$E000`–`$FFFF` | 8 KB | **OS ROM (Fixed)** | Fixed mapping to physical `$FE000`–`$FFFFF`. Contains API jump table. |

---

### 1.3 How to Access Subsystems via Bank Windows

1. **Accessing VRAM**:
   - VRAM resides physically at `$80000`–`$8FFFF` (16 banks of 4KB, banks `$80` through `$8F`).
   - To map a 4KB chunk of VRAM into Window A (`$A000`–`$AFFF`):
     ```ca65
     lda #$80                ; Base VRAM bank (physical $80000)
     sta BANK_SELECT_A
     ; $A000-$AFFF now reads/writes physical VRAM $80000-$80FFF
     ```
   - For Space Invaders shields: Layer 1 is a 2bpp bitmap located in VRAM. Setting `BANK_SELECT_A` to that VRAM bank allows the CPU to directly read pixels at `$A000` for collision detection and write zeros to erode craters.

2. **Accessing Keyboard Registers**:
   - Keyboard registers reside at physical `$E0000` (Slot 0 of Bank E).
   - Point Window D at Bank `$E0`:
     ```ca65
     lda #$E0
     sta BANK_SELECT_D
     ; Window D ($D000-$DFFF) now accesses $E0000-$E0FFF
     ; Slot 0 Keyboard appears at $D000-$D0FF
     ```

3. **Accessing VCSS Synthesizer Registers & Wave RAM**:
   - VCSS Control is at `$C0000`–`$C07FF` (2KB); Wave RAM is at `$C0800`–`$C0FFF` (2KB). Both fit in a single 4KB page: Bank `$C0`.
   - Point Window D at Bank `$C0`:
     ```ca65
     lda #$C0
     sta BANK_SELECT_D
     ; $D000-$D7FF = VCSS Control Registers ($C0000-$C07FF)
     ; $D800-$DFFF = Wave RAM ($C0800-$C0FFF)
     ```

4. **Accessing VCGA Control Registers & Palette RAM**:
   - VCGA Control is at `$B0000`–`$B07FF` (2KB); Palette RAM is at `$B0800`–`$B0FFF` (2KB). Both fit in Bank `$B0`.
   - Point Window D at Bank `$B0`:
     ```ca65
     lda #$B0
     sta BANK_SELECT_D
     ; $D000-$D7FF = VCGA Control Registers (Layers 0-3, Sprites 0-31)
     ; $D800-$DFFF = Palette RAM (Palettes 0-3)
     ```

---

### 1.4 Bus Accelerator Zero-Page Registers (`$04`–`$1F`)

The Bus Accelerator is mapped directly into Zero Page at `$04`–`$1F` (`submodules/vc83os/os.inc:17-46` and `doc/bus_accelerator.md:31-55`). It operates by intercepting CPU bus cycles, requiring no CPU bank-switching to read or write anywhere in the 20-bit address space.

| Zero Page Address | Register Name | Size | Function & Behavior |
| :--- | :--- | :--- | :--- |
| `$04` | `DST_DATA` | 1 byte | Read/write byte at current `DST_ADDR`. |
| `$05` | `DST_DATA_INC` | 1 byte | Read/write byte at `DST_ADDR`, then auto-increment `DST_ADDR` by `DST_STEP`. |
| `$06`–`$08` | `DST_ADDR` | 3 bytes | Little-endian destination pointer: offset_l (`$06`), offset_h (`$07`), segment (`$08`). Effective address = `(segment << 12) + offset`. |
| `$09`–`$0A` | `DST_STEP` | 2 bytes | Signed 16-bit byte increment. Default 1. |
| `$0B` | `DST_FRAC` | 1 byte | Bits 2:0 = address fraction (sub-byte bit position); Bits 5:3 = step fraction. |
| `$0C` | `SRC_DATA` | 1 byte | Read/write byte at current `SRC_ADDR`. |
| `$0D` | `SRC_DATA_INC` | 1 byte | Read/write byte at `SRC_ADDR`, then auto-increment `SRC_ADDR` by `SRC_STEP`. |
| `$0E`–`$10` | `SRC_ADDR` | 3 bytes | Little-endian source pointer: offset_l (`$0E`), offset_h (`$0F`), segment (`$10`). In line mode: 24-bit error term. |
| `$11`–`$12` | `SRC_STEP` | 2 bytes | Signed 16-bit byte increment. In line mode: diagonal step. |
| `$13` | `SRC_FRAC` | 1 byte | Bits 2:0 = address fraction; Bits 5:3 = step fraction. In line mode: diagonal fraction. |
| `$14` | `DST_MASK` | 1 byte | Bitmask for `COPY_SRC_DST` writes (`merged = (latch & mask) \| (data & ~mask)`). |
| `$15` | `COPY_SRC_DST` | 1 byte | **Read**: fetches from `SRC_ADDR`, shifted to DST bit alignment; advances SRC.<br>**Write**: merges into `DST_ADDR` under `DST_MASK`; advances DST. |
| `$16` | `MODE` | 1 byte | Bits 1:0: Color depth (`00`=8bpp, `01`=4bpp, `10`=2bpp, `11`=1bpp).<br>Bit 2: Line mode flag.<br>**Critical**: Writing `MODE` automatically resets `DST_STEP=1`, `SRC_STEP=1`, `DST_FRAC=0`, `SRC_FRAC=0`, `DST_MASK=$00`. |
| `$18`–`$19` | `MUL_A` | 2 bytes | Multiplier input A (16-bit unsigned). |
| `$1A`–`$1B` | `MUL_B` | 2 bytes | Multiplier input B (16-bit unsigned). |
| `$1C`–`$1E` | `MUL_C` | 3 bytes | Multiplier accumulator C (24-bit unsigned). |
| `$1C`–`$1F` | `MUL_RESULT` | 4 bytes | Read-only product: `MUL_A * MUL_B + MUL_C` (32-bit unsigned dword). |
| `$1F` | `MUL_TO_DST` | 1 byte | **Write-only strobe**: copies `MUL_RESULT[15:0]` directly to `DST_ADDR[15:0]`. Data written is ignored. |

---

## 2. Hardware Keyboard Registers at `$E0000` via Window D

### 2.1 Hardware Architecture & Addressing

The keyboard controller (`rtl/wb_keyboard.sv`) wraps an I2C scanner (`io_keyboard_block.sv`) interfacing with a Texas Instruments TCA8418 key scanner IC. On the Wishbone bus, it occupies 256 bytes at `$E0000`–`$E00FF`.

When Window D is mapped to Bank `$E0` (`BANK_SELECT_D = $E0`), CPU addresses `$D000`–`$D0FF` communicate with the keyboard controller.

The peripheral core exposes its registers in the Wishbone extension window at `$80`–`$8F` (`wb_adr_i[7] = 1`), with a legacy alias at `$10`–`$1F` supported in the behavioral simulator (`keyboard_device.cpp:341-347`) and hardware driver:

| CPU Address (Window D) | Legacy Alias | Register Name | Access | Bit Definitions & Description |
| :--- | :--- | :--- | :--- | :--- |
| `$D080` | `$D010` | `FIFO_LEVEL` | R | **Bit 7**: Overflow flag (1 = FIFO full/overrun).<br>**Bits 6:0**: FIFO count (number of keystrokes currently waiting in FIFO, 0–8). |
| `$D081` | `$D011` | `FIFO_DATA` | R | **FIFO Data Pop**: Reading pops the oldest entry from the FIFO.<br>- *Normal mode*: returns translated ASCII byte.<br>- *Raw mode*: Bit 7 = key direction (1 = press, 0 = release), Bits 6:0 = matrix keycode (1..70).<br>Reading automatically clears `overflow` in `FIFO_LEVEL`. |
| `$D082` | `$D012` | `FIFO_BUCKY` | R | Modifier bits latched at the instant the popped FIFO key was pressed. |
| `$D083` | `$D013` | `INST_BUCKY` | R | **Instantaneous Live Modifiers**:<br>Bit 0: Shift Lock (Caps Lock toggle)<br>Bit 1: Left Shift (1 = currently held down)<br>Bit 2: Right Shift (1 = currently held down)<br>Bit 3: Control (1 = currently held down)<br>Bit 4: Alt (1 = currently held down)<br>Bits 7:5: Always 0. |
| `$D084` | `$D014` | `OPTIONS` | R/W | **Bit 0**: `raw_mode` (0 = ASCII translation mode [default], 1 = raw scancodes with press/release flags). Bits 7:1 reserved. |
| `$D085` | `$D015` | `STATUS` | R/W | Bit 0: `init_error` (TCA8418 I2C init failed)<br>Bit 1: `comb_irq` (Ctrl+Alt+ESC combination triggered)<br>Bit 2: `comb_rst_req` (Ctrl+Alt+Backspace warm reset triggered)<br>*Write-1-to-clear*: writing 1 to bit 1 or 2 clears the flag. |
| `$D086`–`$D08F` | `$D016`–`$D01F` | `KEY_STATES[0..9]` | R | **Instantaneous 80-Key Bitmask Array** (10 bytes = 80 bits). Bit *k* is 1 if matrix key *k* (1..70) is currently physically depressed, 0 if released. |

---

### 2.2 Matrix Keycodes & Key State Polling for Space Invaders

For arcade-style games, polling the `KEY_STATES` bitmask is superior to reading the FIFO:
1. It reports continuous key-down status across frames without key-repeat delays.
2. It allows simultaneous key detection (e.g., holding Left Arrow and Space bar at the same time).
3. It has zero FIFO latency and cannot overflow.

#### Matrix Bit Position Formula
Given a matrix keycode $k$ ($0 \le k \le 79$):
- **Byte Register Offset**: $\lfloor k / 8 \rfloor$ (addresses `$D086 + \lfloor k / 8 \rfloor`)
- **Bit Mask**: $1 \ll (k \pmod 8)$

#### Critical Matrix Key Codes (`simulator/src/devices/keyboard_device.cpp:77-150`):
- **Left Arrow**: Matrix Code **48**
  - Register: `KEY_STATES[6]` = `$D08C` (or `$D01C`)
  - Bit: $48 \pmod 8 = 0$ (`$01`)
- **Right Arrow**: Matrix Code **50**
  - Register: `KEY_STATES[6]` = `$D08C` (or `$D01C`)
  - Bit: $50 \pmod 8 = 2$ (`$04`)
- **Down Arrow**: Matrix Code **49**
  - Register: `KEY_STATES[6]` = `$D08C` (or `$D01C`), Bit 1 (`$02`)
- **Up Arrow**: Matrix Code **69**
  - Register: `KEY_STATES[8]` = `$D08E` (or `$D01E`), Bit 5 (`$20`)
- **Space Bar**: Matrix Code **45**
  - Register: `KEY_STATES[5]` = `$D08B` (or `$D01B`)
  - Bit: $45 \pmod 8 = 5$ (`$20`)
- **Left Shift**: Matrix Code **31**
  - Register: `KEY_STATES[3]` = `$D089` (or `$D019`), Bit 7 (`$80`), and `INST_BUCKY` Bit 1 (`$02`).
- **Right Shift**: Matrix Code **68**
  - Register: `KEY_STATES[8]` = `$D08E` (or `$D01E`), Bit 4 (`$10`), and `INST_BUCKY` Bit 2 (`$04`).
- **Escape (ESC)**: Matrix Code **1**
  - Register: `KEY_STATES[0]` = `$D086` (or `$D016`), Bit 1 (`$02`).
- **Enter / Return**: Matrix Code **64**
  - Register: `KEY_STATES[8]` = `$D08E` (or `$D01E`), Bit 0 (`$01`).
- **Backspace**: Matrix Code **54**
  - Register: `KEY_STATES[6]` = `$D08C` (or `$D01C`), Bit 6 (`$40`).

#### Assembly Polling Example
```ca65
check_game_controls:
        lda     #$E0
        sta     BANK_SELECT_D           ; Window D -> $E0000

        ; Check Left Arrow (Key 48: $D08C bit 0)
        lda     $D08C
        lsr     A                       ; Carry = bit 0
        bcc     :+
        jsr     move_tank_left
:
        ; Check Right Arrow (Key 50: $D08C bit 2)
        lda     $D08C
        and     #$04
        beq     :+
        jsr     move_tank_right
:
        ; Check Fire: Space (Key 45: $D08B bit 5) or Left Shift (Key 31: $D089 bit 7)
        lda     $D08B
        and     #$20
        bne     @do_fire
        lda     $D089
        bpl     :+                      ; Bit 7 is N flag
@do_fire:
        jsr     fire_player_missile
:
        ; Check ESC (Key 1: $D086 bit 1)
        lda     $D086
        and     #$02
        beq     :+
        jmp     return_to_title_screen
:
        rts
```

---

## 3. OS EXEC Loader Format & Multi-Segment Packaging

### 3.1 OS EXEC Implementation Analysis

In `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1321-1403`, the `EXEC` function (`$E000`) loads and executes binary files:

```ca65
; 1. Open file on Channel 7 (OPEN_READ = 0)
; 2. Validate 4-byte magic: "VC83"
; 3. Read 2-byte little-endian start address -> dst_ptr ($34)
; 4. Segment load loop until EOF:
;      - Read 5 bytes into zero-page io_ptr ($34-$38):
;          io_ptr ($34-$35) = 16-bit offset (little-endian)
;          io_seg ($36)     = 8-bit bus segment
;          io_len ($37-$38) = 16-bit length (little-endian)
;      - Call READ on Channel 7: streams io_len bytes to bus address [io_seg : io_ptr]
; 5. On EOF:
;      - Close Channel 7
;      - Clear all bank selects: STZ BANK_SELECT_A, B, C, D
;      - Clear decimal mode: CLD
;      - Reset CPU stack pointer: LDX #$FF; TXS
;      - Jump to entry point: JMP (dst_ptr)
```

### 3.2 Executable Binary Format Specification (`INVADERS.PRG`)

An `EXEC`-compatible binary consists of a 6-byte file header followed by one or more data segments:

```
+-------------------------------------------------------------+
| Byte Offset | Size    | Description                         |
+=============================================================+
| 0..3        | 4 bytes | Magic ASCII string: "VC83"          |
|             |         | ($56, $43, $38, $33)                |
| 4..5        | 2 bytes | 16-bit execution start address      |
|             |         | (little-endian, e.g. $0800)         |
+-------------------------------------------------------------+
| Segment 0:                                                  |
| 6..7        | 2 bytes | 16-bit destination offset (io_ptr)  |
| 8           | 1 byte  | 8-bit bus segment (io_seg)          |
| 9..10       | 2 bytes | 16-bit payload length (io_len)      |
| 11..11+len-1| N bytes | Raw binary payload                  |
+-------------------------------------------------------------+
| Segment 1..N: (Repeats until end of file)                   |
+-------------------------------------------------------------+
```

### 3.3 Segment Plan for Space Invaders

To maximize game startup efficiency and eliminate runtime file loading, `INVADERS.PRG` packages code, tile graphics, and palettes as 4 distinct segments in a single binary:

| Segment | Target Bus Address | Segment (`io_seg`) | Offset (`io_ptr`) | Contents |
| :--- | :--- | :--- | :--- | :--- |
| **0: Main Code** | `$000800` | `$00` | `$0800` | 65C02 game engine, logic, tables, sound routines. |
| **1: Tile RAM Bank 2** | `$A2000` | `$A2` | `$0000` | Custom 1970s arcade font & mini-tank tiles (4bpp). |
| **2: Tile RAM Bank 3** | `$A3000` | `$A3` | `$0000` | Invader bitmap patterns and sprite tiles. |
| **3: Palette RAM** | `$B00800` | `$B0` | `$0800` | Palettes 0–3 (RGB555 colors, 512 bytes total). |

When `EXEC "D:INVADERS.PRG"` runs from BASIC, the OS automatically streams the game code to `$0800`, deposits custom glyphs/sprites directly into VRAM Tile RAM banks 2 and 3, writes custom colors into Palette RAM, resets the bank select registers to 0, and jumps straight to `$0800`.

---

## 4. Build System & Disk Image Packaging

### 4.1 Disk Image Architecture (`build/sd.img`)

The VC83 OS SD card driver (`submodules/vc83os/sd_driver.s`) and FAT32 subsystem (`fat32.s`) require a valid FAT32 volume with 512-byte sectors and 8.3 space-padded uppercase filenames.

Using `mtools` (`mformat` and `mcopy`), the disk image is created with:
```makefile
build/sd.img: build/INVADERS.PRG build/INVSCORE.DAT
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ build/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ build/INVSCORE.DAT ::INVSCORE.DAT
```
- `-C`: Create the image file.
- `-F`: Format as FAT32.
- `-R 32`: 32 reserved sectors (standard for FAT32 BPB + FSInfo).
- `-T 131072`: 131,072 sectors of 512 bytes = 64 MB virtual SD card.

### 4.2 High Score Table File Format (`INVSCORE.DAT`)

Per requirement R4:
- File size: **50 bytes fixed**.
- Layout: 10 score entries × 5 bytes per entry.
- Entry structure:
  - Bytes 0..2: 3 uppercase ASCII initials (e.g. `'W'`, `'B'`, `'B'`).
  - Bytes 3..4: 16-bit unsigned little-endian integer score (`score_lo`, `score_hi`).

#### Default Seed Data (`INVSCORE.DAT`)
```
Rank  Initials  Score (Dec)  Hex Bytes
 1    WBB       10,000       57 42 42 10 27
 2    AAA        9,000       41 41 41 28 23
 3    BBB        8,000       42 42 42 40 1F
 4    CCC        7,000       43 43 43 58 1B
 5    DDD        6,000       44 44 44 70 17
 6    EEE        5,000       45 45 45 88 13
 7    FFF        4,000       46 46 46 A0 0F
 8    GGG        3,000       47 47 47 B8 0B
 9    HHH        2,000       48 48 48 D0 07
10    III        1,000       49 49 49 E8 03
```
A small Python script `scripts/generate_score_dat.py` generates this exact 50-byte file during the build.

---

## 5. Unit Testing Architecture (`sim65` & `tests/`)

### 5.1 Architecture Matching `vc83basic`

In `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile:150-167`, the unit test harness is constructed with:
1. **Target**: `sim6502` using cc65's `sim65` CPU instruction simulator.
2. **C Test Suites** (`tests/*_test.c`): Standard C tests with `main()` executing assertion macros (`ASSERT_EQ`, `ASSERT_MEMORY_EQ`, `ASSERT_TRUE`) defined in `tests/test.h`.
3. **Assembly Bridge** (`tests/c_wrappers.s`): Converts cc65 `__fastcall__` calling convention to 65C02 assembly routines.
4. **Linker Config** (`targets/sim6502/sim6502.cfg`): Allocates zero-page and main memory space avoiding clashing with the cc65 runtime stack pointer (`c_sp`).
5. **Execution**: Built test binaries in `build/tests/` are run directly via `sim65 build/tests/<name>_test`.

### 5.2 Hardware Mock & Stub Strategy for `sim65`

Because `sim65` simulates only the 65C02 CPU and has no Wishbone bus, no VCGA, no VCSS, and no bank expander, all hardware dependencies must be cleanly stubbed:

1. **Shield VRAM Collision & Erosion**:
   - Provide a 4KB RAM buffer in BSS: `mock_shield_vram: .res 4096`.
   - In production, shield routines access `$A000`–`$AFFF` via `BANK_SELECT_A`.
   - In `sim65` unit tests, point the shield pointer directly to `mock_shield_vram`. The 2bpp pixel-read collision test and crater erosion write logic are identical and fully testable in C.
2. **Bus Accelerator Emulation**:
   - For `sim65`, provide software zero-page registers `$04`–`$1F` and C/assembly mock functions for `MODE`, `MUL_A`, `MUL_B`, `MUL_RESULT`.
3. **Sound Synthesizer (VCSS)**:
   - SFX functions write frequency/volume commands into memory buffers.
   - In tests, verify the sequencer's state machine, timer ticks, pitch decrements, and priority overrides by inspecting the written state arrays.

### 5.3 Required C Test Suites

| Test Suite | File | What It Verifies |
| :--- | :--- | :--- |
| **Invader Movement** | `tests/invader_test.c` | One-by-one stepping cursor, skipping dead invaders, edge detection, direction reversal, and 8-pixel descent. |
| **Missiles & Collisions** | `tests/collision_test.c` | Player missile & 3 invader missiles movement, hitboxes against invaders, UFO, tank, and opposing missiles. |
| **Shield Erosion** | `tests/shield_test.c` | 2bpp bitmap pixel read, hit detection, and circular crater bitmask zeroing in mapped RAM. |
| **Scoring & Progression** | `tests/score_test.c` | Row point awards (10/20/30), mystery UFO scores (50/100/150/300), 1,500 bonus tank award, and wave progression. |
| **High Score Table** | `tests/hiscore_test.c` | Top-10 score qualification, binary search/insertion, sorting, name entry state machine, and 50-byte serialization. |
| **Audio Sequencer** | `tests/audio_test.c` | Sound effect priority, pitch sweep steps, noise timers, and tempo acceleration of the 4-note march. |

---

## 6. Simulator Automation Protocol & End-to-End Testing

### 6.1 Automation Server (`simulator/src/devices/automation_server.cpp`)

When `vc83_sim` is launched with `--automation [port]`, it creates a non-blocking TCP socket server (default port **8384**).

#### Command Protocol Specification
Commands are ASCII strings terminated with `\n` or `\r\n`:

| Command | Arguments | Simulator Response | Action Description |
| :--- | :--- | :--- | :--- |
| `ping` | — | `pong\n` | Health-check / liveness probe. |
| `keypress` | `<key>` | `ok\n` or `error unknown key\n` | Sends a keydown immediately followed by keyup.<br>If `<key>` is a quoted shifted char (e.g. `'"'`), automatically wraps with Left Shift! |
| `keydown` | `<key>` | `ok\n` or `error unknown key\n` | Presses and holds a key down in the keyboard device. |
| `keyup` | `<key>` | `ok\n` or `error unknown key\n` | Releases a previously pressed key. |
| `sd_insert` | `<path>` | `ok\n` or `error could not open image\n` | Mounts an SD card disk image file dynamically. |
| `sd_eject` | — | `ok\n` | Unmounts the current SD card image. |

#### Accepted Key Representations
1. **Quoted Characters**: `'a'`, `'B'`, `'1'`, `'!'`, `'"'`, `' '`, `'\''`, etc.
2. **Named Special Keys**:
   - `return` or `enter` (matrix 64)
   - `space` or `spc` (matrix 45)
   - `backspace` or `bs` (matrix 54)
   - `tab` (matrix 11)
   - `escape` or `esc` (matrix 1)
   - `left_shift` or `lshift` (matrix 31)
   - `right_shift` or `rshift` (matrix 68)
   - `ctrl` / `lctrl` / `rctrl` (matrix 21)
   - `alt` / `lalt` / `ralt` (matrix 42)
   - `caps` / `capslock` (matrix 41)
   - `up` (matrix 69)
   - `down` (matrix 49)
   - `left` (matrix 48)
   - `right` (matrix 50)
3. **Numeric Matrix Keycodes**: `1` through `70`.

---

### 6.2 Simulator Screenshot Capture Mechanisms

Per `/Users/wboyce/git/vc83computer/simulator/src/devices/vcga/vcga_device.cpp:214-288`:

1. **File Watcher (`.snapshot`)**:
   When `--screenshot-dir <dir>` is configured, a background watcher thread checks every 250 ms for `<dir>/.snapshot`. When detected, it removes the trigger file and captures the current 720×480 framebuffer.
   ```bash
   touch build/screenshots/.snapshot
   ```
2. **POSIX Signal (`SIGUSR1`)**:
   Sending `SIGUSR1` to the simulator process triggers an immediate screenshot capture (`main.cpp:45-51`):
   ```bash
   kill -USR1 <sim_pid>
   ```
3. **Periodic Interval (`--screenshot-interval N`)**:
   Saves a screenshot automatically every $N$ frames.

All screenshots are saved as standard uncompressed Windows BMP files:
`<screenshot_dir>/frame_<frame_number>.bmp`.

---

### 6.3 Automated End-to-End Test Workflow

The end-to-end integration test (`tests/e2e_sim_test.py`) automates full-game verification:

1. **Launch**: Spawns `vc83_sim --sd build/sd.img --automation 8384 --screenshot-dir build/screenshots`.
2. **Connect**: Connects via Python `socket` to `localhost:8384`, verifies `ping` -> `pong`.
3. **Boot Wait**: Sleeps 1.5 seconds for bootloader to display logo, load OS, and launch BASIC REPL.
4. **Launch Game**: Types `EXEC "D:INVADERS.PRG"` into BASIC:
   ```python
   for char in 'EXEC "D:INVADERS.PRG"':
       sock.sendall(f"keypress '{char}'\n".encode())
       time.sleep(0.04)
   sock.sendall(b"keypress return\n")
   ```
5. **Title Screen Verification**:
   - Waits 1.0 second for OS loader to stream multi-segment binary and start the game.
   - Creates `build/screenshots/.snapshot`.
   - Waits for BMP generation and verifies that the Title Screen BMP is generated with valid 720×480 dimensions.
6. **Gameplay Interaction**:
   - Sends `keypress space\n` to start a new game.
   - Sends `keydown left\n`, waits 150ms, sends `keyup left\n`.
   - Sends `keypress space\n` to launch player missile.
   - Waits 500ms while invaders step and theme music plays.
   - Creates `build/screenshots/.snapshot` to capture active gameplay.
7. **Clean Exit**:
   - Sends `keypress esc\n` to return to Title Screen.
   - Closes socket and sends `SIGTERM` to `vc83_sim`.
   - Asserts all screenshots exist and game runs without simulator crash.

---

## 7. Summary & Recommendations for Invaders Architecture

1. **Single Compilation Unit (`src/invaders.s`)**:
   Include all subsystems (`graphics.s`, `invaders_engine.s`, `missiles.s`, `shields.s`, `sound.s`, `hiscore.s`) within `src/invaders.s`. This matches the ca65 architecture of `vc83os` and eliminates cumbersome multi-file `.import`/`.export` overhead.
2. **Multi-Segment Header Tool (`scripts/pack_exec.py`)**:
   Write a lightweight Python script in `scripts/` to package the compiled `invaders.bin`, custom font/tile binary, and palette binary into `build/INVADERS.PRG` with the exact 5-byte segment headers expected by `EXEC`.
3. **Keyboard Input Direct Polling**:
   Use `KEY_STATES[6]` ($D08C) and `KEY_STATES[5]` ($D08B) via Window D (`BANK_SELECT_D = $E0`) for tank movement and fire control. Use FIFO only for text typing on the High-Score initial entry screen.
4. **Shield Erosion**:
   Keep `BANK_SELECT_A` pointed at the shields VRAM segment. Perform all crater erosion by direct CPU read/mask/write at `$A000`–`$AFFF`.
5. **Invader Blitting**:
   Set `MODE` before blitting, then use the Bus Accelerator's `SRC`, `DST`, and `COPY_SRC_DST` pointers to blit the colorful 15-color invader frames from offscreen buffers.
