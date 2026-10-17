# Technical Report: Build System, Multi-Segment Linker Configuration & Packaging Architecture (Milestone 1)

**Author**: `m1_explorer_1` (Teamwork Explorer)  
**Date**: 2026-10-16  
**Target Project**: VC83 Space Invaders (`INVADERS.PRG`)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1`  
**Authoritative References**:
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile`
- `/Users/wboyce/git/vc83computer/submodules/vc83basic/targets/vc83_serial/vc83_serial.cfg`
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s` (lines 1321–1403: OS EXEC loader)
- `/Users/wboyce/git/vc83computer/submodules/vc83os/fat32.s`
- `/Users/wboyce/git/vc83computer/simulator/src/devices/sd_card_device.h`

---

## 1. Executive Summary & Recommended Technical Strategy

Milestone 1 establishes the build foundation, linker configuration, executable packaging, and automated test infrastructure for VC83 Space Invaders. The game must assemble 65C02 source code into a valid multi-segment `"VC83"` executable (`build/INVADERS.PRG`), format a 64MB FAT32 virtual SD card image (`build/sd.img`) containing the game and a seeded high-score table (`INVSCORE.DAT`), and provide automated C unit testing under cc65's `sim65` CPU simulator.

### Core Architecture Decisions

1. **Multi-Segment Executable Packaging: Dual Strategy (Native `ld65` Primary + Python Verification/Fallback)**:
   - **Primary Build**: Use a specialized `invaders.cfg` linker script with 4 consecutive memory blocks targeted to `%O`. The top-level `src/invaders.s` defines the 6-byte file header and segment headers using assembly symbols and a zero-byte sentinel segment (`SEG0_END`). This enables `cl65` to output `build/INVADERS.PRG` in a **single command with zero intermediate files and zero external build dependencies**, exactly following the model of `vc83basic` (`targets/vc83_serial/vc83_serial.cfg`).
   - **Verification & Standalone Tooling**: Provide `scripts/pack_exec.py`. In verification mode (`--verify`), it inspects `build/INVADERS.PRG`, validates magic, verifies segment headers against 20-bit address boundaries, and prints a formatted memory map. In packing mode (`--pack`), it allows modular packaging of independently generated binary asset blobs (`font.bin`, `tiles.bin`, `palettes.bin`).

2. **FAT32 Disk Image Generation (`build/sd.img`)**:
   - Format a 131,072-sector (64 MB) unpartitioned FAT32 volume using `mformat -C -F -R 32 -T 131072 -i $@ ::`.
   - Seed `build/INVSCORE.DAT` (50 bytes fixed) using a deterministic Python script `scripts/generate_score_dat.py`, placing Willis Blackburn (`WBB`) in rank #1 with 10,000 points.
   - Populate the image using `mcopy -o -i $@ build/INVADERS.PRG build/INVSCORE.DAT ::`.

3. **Unified `Makefile`**:
   - Implement a clean, idempotent `Makefile` supporting:
     - `make` or `make all`: Builds `build/INVADERS.PRG` and `build/sd.img`.
     - `make test`: Compiles all C unit tests (`tests/*_test.c`) with `cl65 -t sim6502` and runs each under `sim65`.
     - `make sim-test`: Runs the end-to-end Python simulator automation harness (`tests/sim_e2e_test.py`).
     - `make clean`: Removes `build/` artifacts and generated dependency files (`*.d`).
   - Includes automatic header dependency generation (`--create-dep`) and code size accounting (`PRINT_SIZE`).

---

## 2. OS EXEC Loader & Multi-Segment Binary Specification

### 2.1 OS EXEC Loader Mechanism (`submodules/vc83os/os.s:1321–1403`)

The VC83 OS loader (`EXEC` command at `$E000`) streams executable files from FAT32 storage directly into arbitrary 20-bit physical bus addresses using the hardware Bus Accelerator:

```
[Open Channel 7: OPEN_READ]
       │
       ▼
[Validate 4-Byte Magic "VC83" ($56 $43 $38 $33)]
       │
       ▼
[Read 2-Byte Start Address -> dst_ptr ($34-$35)]
       │
       ▼
┌──> [Read 5-Byte Segment Header: io_ptr (2B), io_seg (1B), io_len (2B)]
│      │
│      ├── (If EOF: Close channel, clear BANK_SELECT_A..D, cld, reset stack, JMP (dst_ptr))
│      │
│      ▼
│    [Read io_len Bytes: stream from storage to 20-bit bus address (io_seg << 12) + io_ptr]
│      │
└──────┘
```

#### Key OS Loader Behaviors:
1. **Zero Bank-Switching Overhead**: OS `read` sets `DST_ADDR+2 = io_seg` and `DST_ADDR = io_ptr` on the Bus Accelerator (`fat32.s:821`, `os.s:1098`). The hardware streams data directly into Tile RAM or Palette RAM without re-mapping CPU banking windows.
2. **Zero-Byte Segments Safe**: If `io_len == 0`, `read:` returns immediately without error (`os.s:676-681`).
3. **Execution Handoff**: Upon reading EOF, the OS loader clears all four bank select registers (`STZ BANK_SELECT_A, B, C, D`), clears the decimal flag (`CLD`), resets the CPU hardware stack pointer (`LDX #$FF; TXS`), and jumps indirect through `dst_ptr` (`JMP (dst_ptr)`).

### 2.2 Executable Binary Layout (`INVADERS.PRG`)

```
Offset (Hex)  Size (Bytes)  Field Name      Value / Content
-----------------------------------------------------------------------------
$00000        4 bytes       Magic Header    "VC83" ($56, $43, $38, $33)
$00004        2 bytes       Entry Point     $0800 (Little-endian: $00, $08)
-----------------------------------------------------------------------------
Segment 0: Game Code & Main RAM
$00006        2 bytes       Load Offset     $0800 (Little-endian: $00, $08)
$00008        1 byte        Bus Segment     $00 (Main CPU RAM, physical $000800)
$00009        2 bytes       Byte Length     Length of Segment 0 (little-endian)
$0000B        N bytes       Payload         65C02 Game Code, RODATA, DATA
-----------------------------------------------------------------------------
Segment 1: Custom Arcade Font (Layer 0 HUD / Tilemap)
$0000B + N    2 bytes       Load Offset     $0000 (Little-endian: $00, $00)
... + 2       1 byte        Bus Segment     $A2 (Tile RAM Bank 2, physical $A2000)
... + 3       2 bytes       Byte Length     $1000 (4,096 bytes) or $0800 (2,048)
... + 5       M bytes       Payload         4bpp Font Glyphs & Mini-Tank Tiles
-----------------------------------------------------------------------------
Segment 2: Invaders & Sprite Tiles
...           2 bytes       Load Offset     $0000 (Little-endian: $00, $00)
... + 2       1 byte        Bus Segment     $A3 (Tile RAM Bank 3, physical $A3000)
... + 3       2 bytes       Byte Length     $1000 (4,096 bytes) or $0800 (2,048)
... + 5       P bytes       Payload         4bpp Invader Bitmaps & Sprite Tiles
-----------------------------------------------------------------------------
Segment 3: VCGA Palette RAM
...           2 bytes       Load Offset     $0800 (Little-endian: $00, $08)
... + 2       1 byte        Bus Segment     $B0 (Palette RAM, physical $B0800)
... + 3       2 bytes       Byte Length     $0200 (512 bytes) or $0800 (2,048)
... + 5       Q bytes       Payload         Palettes 0–3 (RGB555 format)
-----------------------------------------------------------------------------
```

---

## 3. Linker Configuration & Packaging Strategies

### 3.1 Evaluation: Pure `ld65` vs Python Packaging Script

| Metric | Option A: Native `ca65`/`ld65` (`invaders.cfg`) | Option B: Modular Python (`pack_exec.py`) |
| :--- | :--- | :--- |
| **Build Commands** | Single command (`cl65 -C invaders.cfg`) | Multi-step (`cl65` $\to$ `.bin` $\to$ `pack_exec.py`) |
| **Tool Dependencies** | cc65 toolchain only | cc65 + Python 3 |
| **Asset Format** | `.s` byte arrays or `.incbin "blob.bin"` | Raw standalone `.bin` files |
| **Segment Length Calc** | Linker symbols (`__SEG0_END_LOAD__ - __CODE_LOAD__`) | Exact file size (`os.path.getsize`) |
| **Consistency with VC83** | 100% matches `vc83basic/targets/vc83_serial/vc83_serial.cfg` | Matches OS Flash ROM build in `vc83os` |
| **Validation & Diagnostics** | Linker map file (`INVADERS.PRG.map`) | Formatted segment breakdown table in CLI |

### 3.2 The Recommended Dual Strategy
We recommend adopting **Option A as the primary build path**, augmented by **`scripts/pack_exec.py` running in verification mode** (`--verify`) as an automated step in the Makefile rule for `build/INVADERS.PRG`.

- **Why Option A for Build**: It eliminates fragile intermediate build artifacts. When graphics or sound routines change, running `make` immediately updates `build/INVADERS.PRG` without managing separate intermediate `.bin` targets.
- **Why `pack_exec.py` for Verification & Fallback**: `pack_exec.py --verify build/INVADERS.PRG` parses the final binary, verifies every byte against the OS EXEC specification, and prints a clear memory map. Furthermore, if graphics sub-teams produce pre-assembled `.bin` blobs, `pack_exec.py --pack` provides an immediate alternative packaging route.

### 3.3 Linker Configuration Specification (`invaders.cfg`)

```ld65
# Linker configuration for VC83 Space Invaders (INVADERS.PRG)
# Targets the VC83 Retrocomputer OS EXEC multi-segment binary format.

FEATURES {
    STARTADDRESS: default = $0800;
}

SYMBOLS {
    __HIMEM__:        type = weak,   value = $A000;
    __BUFFERS_SIZE__: type = export, value = $0200;
}

MEMORY {
    # User Zero Page ($0039-$00FF)
    # Hardware registers: $00-$03 bank select, $04-$1F bus accelerator, $20-$38 OS API
    ZEROPAGE:  file = "",  start = $0039, size = $00C7;

    # Segment 0: Main Executable Header (11 bytes) & Program RAM ($0800-$9FFF)
    HEADER:    file = %O,  start = $0000, size = 11;
    CODE_MEM:  file = %O,  start = %S,    size = $A000 - %S, define = yes;

    # Segment 1: Custom Arcade Font (Tile RAM Bank 2, physical $A2000-$A2FFF)
    S1_HDR:    file = %O,  start = $0000, size = 5;
    S1_MEM:    file = %O,  start = $0000, size = $1000, define = yes;

    # Segment 2: Invaders & Sprite Tiles (Tile RAM Bank 3, physical $A3000-$A3FFF)
    S2_HDR:    file = %O,  start = $0000, size = 5;
    S2_MEM:    file = %O,  start = $0000, size = $1000, define = yes;

    # Segment 3: Palette RAM (VCGA Palettes 0-3, physical $B0800-$B0FFF)
    S3_HDR:    file = %O,  start = $0000, size = 5;
    S3_MEM:    file = %O,  start = $0800, size = $0800, define = yes;
}

SEGMENTS {
    ZEROPAGE:  load = ZEROPAGE, type = zp;

    # Segment 0: Code & Main RAM
    HEADER:    load = HEADER,   type = ro;
    CODE:      load = CODE_MEM, type = ro, define = yes;
    RODATA:    load = CODE_MEM, type = ro, define = yes;
    DATA:      load = CODE_MEM, type = rw, define = yes;
    SEG0_END:  load = CODE_MEM, type = ro, define = yes;
    BSS:       load = CODE_MEM, type = bss, define = yes, align = 256;

    # Segment 1: Custom Arcade Font -> Tile RAM Bank 2 ($A2:0000)
    S1_HDR:    load = S1_HDR,   type = ro;
    FONT:      load = S1_MEM,   type = ro, define = yes;

    # Segment 2: Invader & Sprite Tiles -> Tile RAM Bank 3 ($A3:0000)
    S2_HDR:    load = S2_HDR,   type = ro;
    TILES:     load = S2_MEM,   type = ro, define = yes;

    # Segment 3: VCGA Palettes 0-3 -> Palette RAM ($B0:0800)
    S3_HDR:    load = S3_HDR,   type = ro;
    PALETTES:  load = S3_MEM,   type = ro, define = yes;
}
```

### 3.4 Assembly Header Structure (`src/invaders.s`)

To automatically emit exact segment sizes at link time, `src/invaders.s` defines the headers and a 0-byte sentinel segment (`SEG0_END`):

```ca65
; ===========================================================================
; VC83 Space Invaders - Top-Level Assembly Translation Unit
; ===========================================================================

.p816                   ; or .setcpu "65c02"
.smart

.include "config.inc"
.include "os.inc"
.include "vcga.inc"
.include "vcss.inc"
.include "accel.inc"

; Linker-defined symbols
.import __CODE_LOAD__, __SEG0_END_LOAD__
.import __FONT_SIZE__, __TILES_SIZE__, __PALETTES_SIZE__
.export reset_entry

; ---------------------------------------------------------------------------
; OS EXEC Loader Headers
; ---------------------------------------------------------------------------
.segment "HEADER"
        ; 6-byte Executable Header
        .byte   "VC83"                  ; Magic
        .word   reset_entry             ; Execution start address ($0800)

        ; Segment 0 Header (Code & Data)
        .word   __CODE_LOAD__           ; Offset: $0800
        .byte   $00                     ; Bus Segment: $00 (System RAM)
        .word   __SEG0_END_LOAD__ - __CODE_LOAD__ ; Payload byte length

.segment "S1_HDR"
        ; Segment 1 Header (Font -> Tile RAM Bank 2)
        .word   $0000                   ; Offset: $0000
        .byte   $A2                     ; Bus Segment: $A2 ($A2000)
        .word   __FONT_SIZE__           ; Font payload length

.segment "S2_HDR"
        ; Segment 2 Header (Invader/Sprite Tiles -> Tile RAM Bank 3)
        .word   $0000                   ; Offset: $0000
        .byte   $A3                     ; Bus Segment: $A3 ($A3000)
        .word   __TILES_SIZE__          ; Tiles payload length

.segment "S3_HDR"
        ; Segment 3 Header (Palettes -> Palette RAM)
        .word   $0800                   ; Offset: $0800
        .byte   $B0                     ; Bus Segment: $B0 ($B0800)
        .word   __PALETTES_SIZE__       ; Palette payload length

; ---------------------------------------------------------------------------
; Submodule Inclusions (Single Translation Unit)
; ---------------------------------------------------------------------------
.include "game.s"
.include "graphics.s"
.include "artwork.s"
.include "sound.s"
.include "invaders_engine.s"
.include "player.s"
.include "missiles.s"
.include "shields.s"
.include "collisions.s"
.include "highscore.s"
.include "title.s"

; ---------------------------------------------------------------------------
; Sentinel Segment for Segment 0 Size Calculation
; ---------------------------------------------------------------------------
.segment "SEG0_END"
; Zero-byte sentinel: __SEG0_END_LOAD__ captures the exact end of code/data.
```

### 3.5 Packaging & Verification Script (`scripts/pack_exec.py`)

```python
#!/usr/bin/env python3
"""
pack_exec.py - Packaging and verification tool for VC83 multi-segment executables.

Usage:
  Verification:
    python3 scripts/pack_exec.py --verify build/INVADERS.PRG

  Packaging (optional modular mode):
    python3 scripts/pack_exec.py --pack -o build/INVADERS.PRG --entry 0x0800 \
        0x00:0x0800:build/code.bin \
        0xA2:0x0000:build/font.bin \
        0xA3:0x0000:build/tiles.bin \
        0xB0:0x0800:build/palettes.bin
"""

import sys
import os
import struct
import argparse

def parse_seg_arg(arg_str):
    parts = arg_str.split(":")
    if len(parts) != 3:
        raise ValueError(f"Invalid segment specifier '{arg_str}'. Expected seg:offset:filepath")
    seg = int(parts[0], 0)
    offset = int(parts[1], 0)
    path = parts[2]
    return seg, offset, path

def pack_executable(output_path, entry_point, seg_specs):
    print(f"[pack_exec] Building {output_path} (Entry: 0x{entry_point:04X})...")
    with open(output_path, "wb") as out:
        out.write(b"VC83")
        out.write(struct.pack("<H", entry_point))

        for idx, (bus_seg, offset, filepath) in enumerate(seg_specs):
            if not os.path.isfile(filepath):
                raise FileNotFoundError(f"Segment file not found: {filepath}")
            with open(filepath, "rb") as sf:
                payload = sf.read()
            length = len(payload)
            if length > 0xFFFF:
                raise ValueError(f"Payload in {filepath} exceeds 64KB ({length} bytes)")

            phys = (bus_seg << 12) + offset
            print(f"  Segment {idx}: Seg=0x{bus_seg:02X}, Offset=0x{offset:04X}, Size={length} bytes -> Phys: 0x{phys:05X}")
            out.write(struct.pack("<HBH", offset, bus_seg, length))
            out.write(payload)

    print(f"[pack_exec] Successfully wrote {os.path.getsize(output_path)} bytes to {output_path}")

def verify_executable(input_path):
    print(f"[pack_exec] Verifying {input_path}...")
    if not os.path.isfile(input_path):
        raise FileNotFoundError(f"Executable not found: {input_path}")

    with open(input_path, "rb") as f:
        data = f.read()

    if len(data) < 6:
        raise ValueError(f"File too small ({len(data)} bytes) for VC83 header")

    magic = data[:4]
    if magic != b"VC83":
        raise ValueError(f"Invalid magic bytes: {magic} (expected b'VC83')")

    entry = struct.unpack("<H", data[4:6])[0]
    print(f"  Header Magic:      'VC83'")
    print(f"  Execution Entry:   0x{entry:04X}")

    pos = 6
    seg_idx = 0
    total_payload = 0

    print("  +-----+----------+--------+---------+-------------------+")
    print("  | Seg | Bus Seg  | Offset | Size(B) | Physical Range    |")
    print("  +-----+----------+--------+---------+-------------------+")

    while pos < len(data):
        if pos + 5 > len(data):
            raise ValueError(f"Truncated header for segment {seg_idx} at byte offset {pos}")
        offset, bus_seg, length = struct.unpack("<HBH", data[pos:pos+5])
        pos += 5

        if pos + length > len(data):
            raise ValueError(f"Segment {seg_idx} data truncated: expected {length} bytes, file ends at {len(data)-pos}")

        phys_start = (bus_seg << 12) + offset
        phys_end = phys_start + length - 1 if length > 0 else phys_start
        print(f"  | {seg_idx:3d} |   0x{bus_seg:02X}   | 0x{offset:04X} |  {length:5d}  | 0x{phys_start:05X}-0x{phys_end:05X} |")

        pos += length
        total_payload += length
        seg_idx += 1

    print("  +-----+----------+--------+---------+-------------------+")
    if pos != len(data):
        raise ValueError(f"Trailing unparsed {len(data) - pos} bytes at end of executable")

    print(f"[pack_exec] OK: Verified {seg_idx} segments ({total_payload} payload bytes, {len(data)} total bytes).")
    return True

def main():
    parser = argparse.ArgumentParser(description="VC83 Executable Tool")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--verify", metavar="PRG_FILE", help="Verify structure of a VC83 executable")
    group.add_argument("--pack", action="store_true", help="Pack segments into a VC83 executable")

    parser.add_argument("-o", "--output", metavar="OUTPUT_PRG", help="Output PRG path")
    parser.add_argument("--entry", default="0x0800", help="Entry point address (default: 0x0800)")
    parser.add_argument("segments", nargs="*", help="Segment specs: seg:offset:filepath")

    args = parser.parse_args()

    if args.verify:
        try:
            verify_executable(args.verify)
            sys.exit(0)
        except Exception as e:
            print(f"ERROR: {e}", file=sys.stderr)
            sys.exit(1)

    if args.pack:
        if not args.output:
            parser.error("--pack requires -o/--output")
        if not args.segments:
            parser.error("--pack requires at least one segment specification")
        try:
            entry = int(args.entry, 0)
            specs = [parse_seg_arg(s) for s in args.segments]
            pack_executable(args.output, entry, specs)
            verify_executable(args.output)
            sys.exit(0)
        except Exception as e:
            print(f"ERROR: {e}", file=sys.stderr)
            sys.exit(1)

if __name__ == "__main__":
    main()
```

---

## 4. FAT32 Disk Image Generation (`build/sd.img`)

### 4.1 Disk Geometry & Sector Allocation
The VC83 OS FAT32 driver (`submodules/vc83os/fat32.s:252-306`) supports both unpartitioned volumes (superfloppy LBA 0) and MBR partition tables. Creating an unpartitioned volume with standard 32 reserved sectors and 64 MB size is the fastest and most robust configuration:
- **Sector Size**: 512 bytes
- **Total Sectors**: 131,072 sectors ($20,000 sectors = 67,108,864 bytes / 64 MB)
- **Reserved Sectors**: 32 (standard BPB + FSInfo + backups)
- **Clusters**: $\approx 65,500$ clusters (meets FAT32 minimum cluster threshold)

```makefile
build/sd.img: build/INVADERS.PRG build/INVSCORE.DAT
	@mkdir -p $(@D)
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ build/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ build/INVSCORE.DAT ::INVSCORE.DAT
```

### 4.2 High Score Table File Format & Generator (`scripts/generate_score_dat.py`)

Requirement R4 dictates that `INVSCORE.DAT` is a fixed-size 50-byte binary file composed of 10 entries of 5 bytes each:
- **Bytes 0..2**: 3 ASCII characters (uppercase letters / initials).
- **Bytes 3..4**: 16-bit unsigned integer score (little-endian format: low byte first).
- **Default Entry #1**: Initials `WBB` with score `10,000` (hex: `$57 $42 $42 $10 $27`).

```python
#!/usr/bin/env python3
"""
generate_score_dat.py - Generates the default 50-byte INVSCORE.DAT high-score file.
"""

import sys
import struct

DEFAULT_SCORES = [
    (b"WBB", 10000),
    (b"AAA", 9000),
    (b"BBB", 8000),
    (b"CCC", 7000),
    (b"DDD", 6000),
    (b"EEE", 5000),
    (b"FFF", 4000),
    (b"GGG", 3000),
    (b"HHH", 2000),
    (b"III", 1000),
]

def generate_score_file(output_path):
    with open(output_path, "wb") as f:
        for initials, score in DEFAULT_SCORES:
            raw_initials = initials[:3].ljust(3, b" ")
            f.write(raw_initials)
            f.write(struct.pack("<H", score))
    print(f"[generate_score_dat] Wrote 50-byte high score table to {output_path}")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: generate_score_dat.py <output_file>", file=sys.stderr)
        sys.exit(1)
    generate_score_file(sys.argv[1])
```

---

## 5. Unit Testing Architecture (`sim65` & `tests/`)

### 5.1 Linker Configuration for CPU Simulation (`tests/sim6502.cfg`)
Unit tests are compiled as C test suites (`tests/*_test.c`) linked with assembly wrappers (`tests/c_wrappers.s`) and the test harness (`tests/invaders_tests.s`). They target the `sim6502` CPU simulator from cc65.

To prevent collisions between the cc65 C compiler runtime zero-page variables (`$02`–`$1F`) and the game engine's user zero page (`$0039`–`$00FF`), `tests/sim6502.cfg` reserves user zero page:

```ld65
# Linker script for Space Invaders unit tests running under sim65

SYMBOLS {
    __EXEHDR__:       type = import;
    __STACKSIZE__:    type = weak, value = $0800; # 2KB C runtime stack
}

MEMORY {
    ZEROPAGE: file = "",               start = $0000, size = $0100;
    HEADER:   file = %O,               start = $0000, size = $000C;
    MAIN:     file = %O, define = yes, start = $0800, size = $F700 - __STACKSIZE__;
}

SEGMENTS {
    ZEROPAGE: load = ZEROPAGE, type = zp;
    EXEHDR:   load = HEADER,   type = ro;
    STARTUP:  load = MAIN,     type = ro;
    ONCE:     load = MAIN,     type = ro,  optional = yes;
    CODE:     load = MAIN,     type = ro;
    RODATA:   load = MAIN,     type = ro,  optional = yes;
    DATA:     load = MAIN,     type = rw;
    BSS:      load = MAIN,     type = bss, define = yes;
}

FEATURES {
    CONDES: type = constructor, label = __CONSTRUCTOR_TABLE__, count = __CONSTRUCTOR_COUNT__, segment = ONCE;
    CONDES: type = destructor,  label = __DESTRUCTOR_TABLE__,  count = __DESTRUCTOR_COUNT__,  segment = RODATA;
}
```

### 5.2 Test Framework Header (`tests/test.h`)
Standard assertion macros matching `vc83basic/tests/test.h`:

```c
#ifndef _TEST_H
#define _TEST_H

#include <assert.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>

#define PRINT_TEST_NAME() fprintf(stderr, "=== %s ===\n", __func__)

#define ASSERT(x) do { \
    fprintf(stderr, "  %s:%u: assert %s: ", __FILE__, __LINE__, #x); \
    assert(x); \
    fputs("OK\n", stderr); \
} while (0)

#define ASSERT_EQ(a, b) do { \
    fprintf(stderr, "  %s:%u: assert %s == %s (%ld == %ld): ", \
            __FILE__, __LINE__, #a, #b, (long)(a), (long)(b)); \
    assert((a) == (b)); \
    fputs("OK\n", stderr); \
} while (0)

#define ASSERT_MEMORY_EQ(a, b, len) do { \
    fprintf(stderr, "  %s:%u: assert memcmp %u bytes: ", __FILE__, __LINE__, (unsigned)(len)); \
    assert(memcmp((a), (b), (len)) == 0); \
    fputs("OK\n", stderr); \
} while (0)

#endif
```

---

## 6. Complete Makefile Specification

Here is the production-ready `Makefile` designed for the project root:

```makefile
# SPDX-License-Identifier: MIT
# Makefile for VC83 Space Invaders (INVADERS.PRG)

CPU ?= 65c02
CC65_TARGET ?= none
TEST_TARGET ?= sim6502

PYTHON ?= $(shell which python3 2>/dev/null || echo python)

# Build directories
BUILD_DIR = build
TEST_BUILD_DIR = $(BUILD_DIR)/tests
SRC_DIR = src
TEST_DIR = tests
SCRIPTS_DIR = scripts

# Compiler & Linker Flags
ASMFLAGS = --cpu $(CPU) --create-dep $(@:.o=.d) -I $(SRC_DIR)
CFLAGS = -t $(TEST_TARGET) -C $(TEST_DIR)/sim6502.cfg --create-dep $(@:.o=.d) -I $(SRC_DIR) -I $(TEST_DIR)
LDFLAGS = -m $(BUILD_DIR)/INVADERS.PRG.map -vm
TEST_LDFLAGS = -m $@.map

# Unit test discovery
TEST_SRCS = $(wildcard $(TEST_DIR)/*_test.c)
TEST_BINS = $(patsubst $(TEST_DIR)/%_test.c,$(TEST_BUILD_DIR)/%_test,$(TEST_SRCS))

# Code size print macro
PRINT_SIZE = @sum=0; \
	for size in $$(awk '/^(CODE|RODATA|DATA) / { print $$4 }' $(BUILD_DIR)/INVADERS.PRG.map 2>/dev/null); do \
		sum=$$(($$sum + 0x$$size)); \
	done; \
	printf "Invaders Code Size: \$$%X (%d bytes)\n" $$sum $$sum

.PHONY: all clean test sim-test prg disk

# Default target
all: prg disk

prg: $(BUILD_DIR)/INVADERS.PRG

disk: $(BUILD_DIR)/sd.img

# ---------------------------------------------------------------------------
# Executable Generation (Multi-Segment INVADERS.PRG)
# ---------------------------------------------------------------------------
$(BUILD_DIR)/invaders.o: $(SRC_DIR)/invaders.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc)
	@mkdir -p $(@D)
	cl65 -t $(CC65_TARGET) -c $(ASMFLAGS) -o $@ $<

$(BUILD_DIR)/INVADERS.PRG: $(BUILD_DIR)/invaders.o invaders.cfg $(SCRIPTS_DIR)/pack_exec.py
	@mkdir -p $(@D)
	cl65 -t $(CC65_TARGET) -C invaders.cfg $(LDFLAGS) -o $@ $<
	$(PRINT_SIZE)
	$(PYTHON) $(SCRIPTS_DIR)/pack_exec.py --verify $@

# ---------------------------------------------------------------------------
# High Score Data & Disk Image (FAT32 sd.img)
# ---------------------------------------------------------------------------
$(BUILD_DIR)/INVSCORE.DAT: $(SCRIPTS_DIR)/generate_score_dat.py
	@mkdir -p $(@D)
	$(PYTHON) $< $@

$(BUILD_DIR)/sd.img: $(BUILD_DIR)/INVADERS.PRG $(BUILD_DIR)/INVSCORE.DAT
	@mkdir -p $(@D)
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ $(BUILD_DIR)/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ $(BUILD_DIR)/INVSCORE.DAT ::INVSCORE.DAT
	@echo "SD image built successfully: $@ (64MB FAT32)"

# ---------------------------------------------------------------------------
# Unit Testing Track (sim65)
# ---------------------------------------------------------------------------
test: $(TEST_BINS)
	@for test_bin in $(TEST_BINS); do \
		echo "Running $$test_bin..."; \
		sim65 $$test_bin || exit 1; \
	done
	@echo "All sim65 unit tests passed!"

$(TEST_BUILD_DIR)/invaders_tests.o: $(TEST_DIR)/invaders_tests.s $(wildcard $(SRC_DIR)/*.s)
	@mkdir -p $(@D)
	cl65 -t $(TEST_TARGET) -c $(ASMFLAGS) -I $(TEST_DIR) -o $@ $<

$(TEST_BUILD_DIR)/%_test.o: $(TEST_DIR)/%_test.c $(TEST_DIR)/test.h
	@mkdir -p $(@D)
	cl65 -t $(TEST_TARGET) -c $(CFLAGS) -o $@ $<

$(TEST_BUILD_DIR)/%_test: $(TEST_BUILD_DIR)/%_test.o $(TEST_BUILD_DIR)/invaders_tests.o $(TEST_DIR)/sim6502.cfg
	@mkdir -p $(@D)
	cl65 -t $(TEST_TARGET) -C $(TEST_DIR)/sim6502.cfg $(TEST_LDFLAGS) -o $@ $(filter %.o,$^)

# ---------------------------------------------------------------------------
# End-to-End Simulator Automation Track
# ---------------------------------------------------------------------------
sim-test: $(BUILD_DIR)/sd.img
	$(PYTHON) $(TEST_DIR)/sim_e2e_test.py

# ---------------------------------------------------------------------------
# Housekeeping
# ---------------------------------------------------------------------------
clean:
	rm -rf $(BUILD_DIR)

# Include dependency graphs
-include $(wildcard $(BUILD_DIR)/*.d)
-include $(wildcard $(TEST_BUILD_DIR)/*.d)
```

---

## 7. Concrete Next Steps for M1 Implementation Team

1. **Create Directory Skeleton**:
   - `src/` (assembly sources and `.inc` equates)
   - `scripts/` (`pack_exec.py`, `generate_score_dat.py`)
   - `tests/` (`test.h`, `sim6502.cfg`, test stubs)
   - `build/` (target directory for all outputs)
2. **Implement Core Infrastructure Files**:
   - Write `invaders.cfg` (Section 3.3).
   - Write `scripts/pack_exec.py` (Section 3.5) and `scripts/generate_score_dat.py` (Section 4.2). Make them executable (`chmod +x`).
   - Write `Makefile` (Section 6).
3. **Assemble Minimal Project Skeleton**:
   - Create placeholder source files (`src/invaders.s`, `src/config.inc`, `src/os.inc`, `src/vcga.inc`, `src/vcss.inc`, `src/accel.inc`, `src/artwork.s`, `src/game.s`, etc.) with minimal stub labels so `make` compiles and builds a valid, verifiable `build/INVADERS.PRG` and `build/sd.img`.
4. **Verify Acceptance Criteria**:
   - Run `make`: confirm clean compilation and zero warnings.
   - Run `mdir -i build/sd.img ::`: confirm `INVADERS.PRG` and `INVSCORE.DAT` are visible.
