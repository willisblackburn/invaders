# Technical Report: Multi-Segment Binary Format & SD Image Tooling

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Agent**: `m1_explorer_3` (teamwork_preview_explorer)  
**Date**: 2026-10-16  
**Target Repository**: `/Users/wboyce/git/invaders`  
**Reference Environment**: VC83 Retrocomputer (`/Users/wboyce/git/vc83computer`)

---

## 1. Executive Summary & Concrete Recommendations

This investigation specifies the technical strategy for:
1. **Packaging `INVADERS.PRG` as a multi-segment VC83 executable** that loads directly into CPU RAM (`$00:$0800`), Tile RAM Banks 2 and 3 (`$A2:$0000`, `$A3:$0000`), and Palette RAM (`$B0:$0800`) via the VC83 OS `EXEC` loader.
2. **Generating the initial 50-byte `INVSCORE.DAT` file** seeded with `WBB` at #1 (10,000 points) and 9 descending default entries.
3. **Building the bootable 64MB FAT32 SD card image (`build/sd.img`)** using `mformat` and `mcopy` for seamless execution in `vc83_sim --sd build/sd.img`.

### Key Recommendations
1. **Packaging Tool (`tools/pack_prg.py`)**:
   Implement a Python packager `tools/pack_prg.py` as the primary tool in `tools/` with `--entry`, `--segment`, and `--inspect` modes. While `ld65` can natively emit multiple segments into a single file (as proven in our test harness), `tools/pack_prg.py` decouples 6502 code compilation from asset pipelines (font, tiles, palettes), allows independent asset validation, handles zero-length or placeholder segments gracefully during development, and provides automated format verification for tests.
2. **High-Score Generator (`tools/generate_score_dat.py`)**:
   Provide a standalone Python script to generate the exact 50-byte binary `build/INVSCORE.DAT` during `make`, and support `--inspect` for verifying table integrity.
3. **FAT32 Disk Tooling (`build/sd.img`)**:
   Format a 64 MB (131,072 sectors) FAT32 volume with 32 reserved sectors:
   ```makefile
   build/sd.img: build/INVADERS.PRG build/INVSCORE.DAT
   	@mkdir -p $(@D)
   	rm -f $@
   	mformat -C -F -R 32 -T 131072 -i $@ ::
   	mcopy -o -i $@ build/INVADERS.PRG ::INVADERS.PRG
   	mcopy -o -i $@ build/INVSCORE.DAT ::INVSCORE.DAT
   ```

---

## 2. OS EXEC Loader Analysis & Binary Format Specification

### 2.1 OS EXEC Loader Dissection (`vc83os/os.s:1321–1403`)

The VC83 OS Kernal implements the `EXEC` routine at `$E000` (dispatched via `os.s` line 1333). Tracing lines 1333–1403 reveals the exact contract expected of an executable file:

```ca65
exec:
        lda     #7
        jsr     close
        stz     arg1                    ; OPEN_READ = 0
        lda     #7
        jsr     open
        bcs     @ret_err

        ; 1. Validate 4-byte "VC83" magic header
        ldy     #0
@magic_loop:
        phy
        jsr     @get_byte_7
        ply
        bcs     @hdr_err
        cmp     exec_magic, y           ; exec_magic: .byte "VC83"
        bne     @hdr_bad
        iny
        cpy     #4
        bne     @magic_loop

        ; 2. Read 2-byte start address into dst_ptr ($34-$35)
        jsr     @get_byte_7
        bcs     @hdr_err
        sta     dst_ptr
        jsr     @get_byte_7
        bcs     @hdr_err
        sta     dst_ptr+1

        ; 3. Segment load loop until EOF
@seg_loop:
        jsr     @get_byte_7
        bcs     @seg_eof
        sta     io_ptr                  ; io_ptr low byte ($34)
        ldy     #1
@seg_hdr:
        phy
        jsr     @get_byte_7
        ply
        bcs     @io_fail
        sta     io_ptr, y               ; y=1: io_ptr high ($35), y=2: io_seg ($36),
        iny                             ; y=3: io_len low ($37),  y=4: io_len high ($38)
        cpy     #5
        bne     @seg_hdr

        lda     #7
        jsr     read                    ; Streams io_len bytes to [io_seg:io_ptr]
        bcs     @io_fail
        lda     io_len
        ora     io_len+1
        bne     @io_fail                ; Verifies all bytes were read (io_len == 0)
        bra     @seg_loop

@seg_eof:
        cmp     #ERR_EOF
        bne     @io_fail

        ; 4. Execution handoff
        lda     #7
        jsr     close                   ; Close file channel 7

        stz     BANK_SELECT_A           ; Reset all banking windows to 0
        stz     BANK_SELECT_B
        stz     BANK_SELECT_C
        stz     BANK_SELECT_D

        cld                             ; Clear decimal flag
        ldx     #$FF                    ; Reset CPU stack pointer to $FF
        txs
        jmp     (dst_ptr)               ; Indirect jump to entry point ($0800)
```

#### Critical Observations from Loader Mechanics:
1. **Bus-Wide Direct DMA Streaming**: The `read` function (via `store_io_byte` in `os.s:1083-1088`) configures the Bus Accelerator `DST_DATA` register with destination bus address `(io_seg << 12) | io_ptr`. Data is streamed directly to anywhere in the 20-bit address space ($00000–$FFFFF) without CPU banking window intervention!
2. **Arbitrary Segment Count**: The loader continues reading 5-byte segment headers and payloads until `@get_byte_7` returns `ERR_EOF`. A file may contain 1, 4, 10, or more segments.
3. **Handoff State**:
   - `BANK_SELECT_A` through `BANK_SELECT_D` are all reset to `0`.
   - CPU stack pointer is set to `$FF`.
   - Decimal mode is cleared (`cld`).
   - Execution jumps to `(dst_ptr)`, which is `$0800` for `INVADERS.PRG`.

---

### 2.2 Binary File Layout (`INVADERS.PRG`)

An `EXEC`-compatible binary consists of a 6-byte file header followed by $N$ contiguous segment blocks:

```
+========================================================================+
| Offset (Hex) | Size    | Field Description                             |
+========================================================================+
| 0x0000       | 4 bytes | Magic ASCII string: "VC83" (56 43 38 33)      |
| 0x0004       | 2 bytes | Execution Entry Point (16-bit little-endian)  |
|              |         | e.g. $0800 -> [ 00 08 ]                       |
+------------------------------------------------------------------------+
| SEGMENT 0: Game Code & Main Logic ($00:$0800)                          |
| 0x0006       | 2 bytes | Load Offset (little-endian): $0800 -> [ 00 08]|
| 0x0008       | 1 byte  | Bus Segment: $00                              |
| 0x0009       | 2 bytes | Payload Length L0 (little-endian): e.g. [len] |
| 0x000B       | L0 bytes| 65C02 Game Executable Machine Code & Tables   |
+------------------------------------------------------------------------+
| SEGMENT 1: Custom Arcade Font & Glyph Tiles ($A2:$0000)                |
| Offset S1    | 2 bytes | Load Offset: $0000 -> [ 00 00 ]               |
| Offset S1+2  | 1 byte  | Bus Segment: $A2 (Tile RAM Bank 2)            |
| Offset S1+3  | 2 bytes | Payload Length L1 (little-endian): e.g. $1000 |
| Offset S1+5  | L1 bytes| Custom 4bpp 1970s Arcade Font & Lives Icons   |
+------------------------------------------------------------------------+
| SEGMENT 2: Invader Animation Frames & Sprites ($A3:$0000)              |
| Offset S2    | 2 bytes | Load Offset: $0000 -> [ 00 00 ]               |
| Offset S2+2  | 1 byte  | Bus Segment: $A3 (Tile RAM Bank 3)            |
| Offset S2+3  | 2 bytes | Payload Length L2 (little-endian): e.g. $1000 |
| Offset S2+5  | L2 bytes| Invader Bitmap Frames & HW Sprite Patterns    |
+------------------------------------------------------------------------+
| SEGMENT 3: VCGA Palettes 0–3 ($B0:$0800)                               |
| Offset S3    | 2 bytes | Load Offset: $0800 -> [ 00 08 ]               |
| Offset S3+2  | 1 byte  | Bus Segment: $B0 (VCGA Control & Palette RAM) |
| Offset S3+3  | 2 bytes | Payload Length L3 (little-endian): e.g. $0200 |
| Offset S3+5  | L3 bytes| Palettes 0-3 (RGB555 format, 512–2048 bytes)  |
+========================================================================+
```

### 2.3 Detailed Segment Specifications for Space Invaders

| Segment # | Target Physical Address | Segment (`io_seg`) | Offset (`io_ptr`) | Typical Size | Contents & Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **0: Main Code** | `$00800`–`$09FFF` | `$00` | `$0800` | ~8 KB–24 KB | 65C02 game engine, movement, collisions, sound sequencer, table buffers. |
| **1: Tile RAM Bank 2** | `$A2000`–`$A2FFF` | `$A2` | `$0000` | 4,096 bytes (`$1000`) | Layer 0 4bpp custom arcade font, digits, credits, and mini-tank lives icons (256 tiles × 16B). |
| **2: Tile RAM Bank 3** | `$A3000`–`$A3FFF` | `$A3` | `$0000` | 4,096 bytes (`$1000`) | Invader 4bpp bitmap frames (3 types × 2 frames), player tank (16×16 melded), UFO (16×16 melded), missile sprites, explosions. |
| **3: Palette RAM** | `$B0800`–`$B0FFF` | `$B0` | `$0800` | 512 bytes (`$0200`) | 16-color RGB555 palettes for Layer 0 (Pal 0), Layer 1 (Pal 1), Layer 2 (Pal 2), and Layer 3 (Pal 3). |

---

## 3. Packaging Approaches: Comparison & Strategy

### 3.1 Approach Comparison

| Criteria | Approach 1: Python Packager (`tools/pack_prg.py`) [RECOMMENDED] | Approach 2: Pure `ld65` Configuration |
| :--- | :--- | :--- |
| **Asset Pipeline Decoupling** | **High**: Graphics scripts (`png2tiles.py`, `generate_palette.py`) output raw binary files that are packaged directly. No 6502 reassembly required when updating artwork. | **Low**: Assets must be converted into assembly `.incbin` directives or `.byte` tables in `artwork.s`. |
| **Milestone 1 Stub Handling** | **Trivial**: Can package stub or placeholder binaries directly, or omit empty segments without touching linker scripts. | **Complex**: Linker scripts and assembly header sections must define dummy labels and compute sizes for all memory areas. |
| **Linker Complexity** | **Zero**: Standard single-segment `ld65` configuration emitting `build/invaders_code.bin`. | **High**: Requires custom `MEMORY` blocks (`file = %O`) and corresponding `HEADER` segments for each block with `__SEGMENT_SIZE__` calculations. |
| **Validation & Diagnostics** | **Built-in**: Script provides `--inspect` to validate magic, segment headers, byte ranges, and print a formatted memory map. | **None**: Requires manual `xxd` or `hexdump` inspection to debug byte alignment errors. |
| **Build Reproducibility** | **100%**: Pure standard Python 3 with `struct` module. Zero third-party Python dependencies. | **100%**: Pure cc65 toolchain. |

### 3.2 Proof of Native `ld65` Multi-Segment Generation
During our technical investigation, we assembled and linked a multi-segment test program directly with `ca65` and `ld65`. `ld65` successfully generated the exact `"VC83"` multi-segment format without padding when consecutive `MEMORY` areas share `file = %O`:

```ca65
; test_multiseg.cfg
MEMORY {
    HEADER:   file = %O, start = $0000, size = 11;
    MAIN:     file = %O, start = $0800, size = $9800;
    HDR_T2:   file = %O, start = $0000, size = 5;
    TILES2:   file = %O, start = $0000, size = $1000;
}
SEGMENTS {
    HEADER:   load = HEADER, type = ro;
    STARTUP:  load = MAIN,   type = ro, define = yes;
    CODE:     load = MAIN,   type = ro, define = yes;
    HDR_T2:   load = HDR_T2, type = ro;
    TILES_A2: load = TILES2, type = ro, define = yes;
}
```
**Hex Dump Output of resulting binary**:
```
00000000: 5643 3833 0008 0008 0004 00ea 60ea ea00  VC83........`...
00000010: 00a2 0400 1122 3344                      ....."3D
```
- `56 43 38 33`: `"VC83"`
- `00 08`: Entry point `$0800`
- `00 08 00 04 00`: Segment 0 header (offset `$0800`, seg `$00`, length 4)
- `ea 60 ea ea`: Code bytes
- `00 00 a2 04 00`: Segment 1 header (offset `$0000`, seg `$A2`, length 4)
- `11 22 33 44`: Tile bytes

**Verdict**: While `ld65` can do this natively, **Approach 1 (`tools/pack_prg.py`) is strongly recommended** because it decouples graphics asset generation from 65C02 assembly compilation and enables clean Milestone 1 stubbing and automated CI inspection.

---

## 4. Packaging Tool Implementation (`tools/pack_prg.py`)

Here is the complete, production-ready implementation of `tools/pack_prg.py`:

```python
#!/usr/bin/env python3
"""
tools/pack_prg.py - VC83 Multi-Segment PRG Executable Packager & Inspector

Formats an executable binary according to the VC83 OS EXEC loader specification:
  - 4 bytes magic: 'VC83' (0x56, 0x43, 0x38, 0x33)
  - 2 bytes start address (16-bit little-endian)
  - Segments (repeated until EOF):
      - 2 bytes destination offset (16-bit little-endian)
      - 1 byte  destination segment (8-bit bus segment)
      - 2 bytes payload length (16-bit little-endian)
      - N bytes payload data
"""

import sys
import os
import struct
import argparse

MAGIC = b"VC83"

def parse_int(val_str):
    """Parse integer from hex ('0x0800', '$0800') or decimal ('2048')."""
    val_str = val_str.strip()
    if val_str.startswith("$"):
        return int(val_str[1:], 16)
    elif val_str.startswith("0x") or val_str.startswith("0X"):
        return int(val_str, 16)
    else:
        return int(val_str, 0)

def parse_segment_spec(spec_str):
    """Parse 'segment:offset:file_path'."""
    parts = spec_str.split(":", 2)
    if len(parts) == 3:
        seg = parse_int(parts[0])
        off = parse_int(parts[1])
        filepath = parts[2]
        return seg, off, filepath
    raise ValueError(f"Invalid segment specification: '{spec_str}'. Expected 'SEGMENT:OFFSET:FILE'.")

def pack_prg(output_path, entry_point, segments):
    """Pack binary files into a VC83 multi-segment PRG."""
    if not (0 <= entry_point <= 0xFFFF):
        raise ValueError(f"Entry point 0x{entry_point:X} out of 16-bit range (0x0000-0xFFFF).")

    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)

    with open(output_path, "wb") as f_out:
        f_out.write(MAGIC)
        f_out.write(struct.pack("<H", entry_point))

        print(f"Packing VC83 PRG: {output_path}")
        print(f"  Magic:       {MAGIC.decode('ascii')}")
        print(f"  Entry Point: ${entry_point:04X}")
        print("  Segments:")

        total_bytes = 6
        for idx, (seg_id, offset, filepath) in enumerate(segments):
            if not (0 <= seg_id <= 0xFF):
                raise ValueError(f"Segment ID 0x{seg_id:X} out of 8-bit range (0x00-0xFF).")
            if not (0 <= offset <= 0xFFFF):
                raise ValueError(f"Offset 0x{offset:X} out of 16-bit range (0x0000-0xFFFF).")

            if not os.path.exists(filepath):
                raise FileNotFoundError(f"Segment data file not found: {filepath}")

            with open(filepath, "rb") as f_in:
                data = f_in.read()

            length = len(data)
            if length == 0:
                print(f"    [{idx}] Segment ${seg_id:02X}:${offset:04X}: EMPTY (skipped)")
                continue

            if length > 0xFFFF:
                raise ValueError(f"Segment data {filepath} size {length} bytes exceeds 65535 byte limit.")

            if offset + length > 0x10000:
                print(f"    WARNING: Segment ${seg_id:02X}:${offset:04X} size {length} bytes wraps past 64KB boundary!", file=sys.stderr)

            seg_hdr = struct.pack("<HBH", offset, seg_id, length)
            f_out.write(seg_hdr)
            f_out.write(data)

            total_bytes += 5 + length
            phys_addr = (seg_id << 12) + offset
            print(f"    [{idx}] Bus ${seg_id:02X}:${offset:04X} (phys ${phys_addr:05X}) len={length:5d} (${length:04X}) from {filepath}")

        print(f"Total PRG size: {total_bytes} bytes written.")

def inspect_prg(file_path):
    """Parse and inspect an existing VC83 PRG binary."""
    if not os.path.exists(file_path):
        print(f"Error: file not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    file_len = len(data)
    print(f"Inspecting VC83 PRG: {file_path} ({file_len} bytes)")

    if file_len < 6:
        print(f"Error: file too short ({file_len} bytes, minimum header is 6 bytes).", file=sys.stderr)
        return False

    magic = data[0:4]
    if magic != MAGIC:
        print(f"Error: Invalid magic header: {magic!r} (expected {MAGIC!r})", file=sys.stderr)
        return False

    entry_point = struct.unpack("<H", data[4:6])[0]
    print(f"Magic:       {magic.decode('ascii')}")
    print(f"Entry Point: ${entry_point:04X}")

    pos = 6
    seg_idx = 0
    print("-" * 70)
    print(f"{'#':<3} {'Bus Seg:Offset':<16} {'Phys Addr':<12} {'Length':<10} {'File Range':<15}")
    print("-" * 70)

    while pos < file_len:
        if pos + 5 > file_len:
            print(f"Error: truncated segment header at file offset {pos}.", file=sys.stderr)
            return False

        offset, seg_id, length = struct.unpack("<HBH", data[pos:pos+5])
        pos += 5

        if pos + length > file_len:
            print(f"Error: truncated segment payload at file offset {pos} (expected {length} bytes, found {file_len - pos}).", file=sys.stderr)
            return False

        phys_addr = (seg_id << 12) + offset
        file_range = f"{pos}..{pos+length-1}"
        print(f"{seg_idx:<3} ${seg_id:02X}:${offset:04X}         ${phys_addr:05X}       {length:<10} {file_range:<15}")
        pos += length
        seg_idx += 1

    print("-" * 70)
    print(f"Validation successful: {seg_idx} segments, 100% valid OS EXEC format.")
    return True

def main():
    parser = argparse.ArgumentParser(description="VC83 Multi-Segment PRG Packager & Inspector")
    parser.add_argument("-o", "--output", help="Output .PRG file path")
    parser.add_argument("-e", "--entry", help="16-bit start address (e.g. 0x0800 or $0800)", default="0x0800")
    parser.add_argument("-s", "--segment", action="append", default=[], help="Segment in format 'SEGMENT:OFFSET:FILE'")
    parser.add_argument("-i", "--inspect", help="Inspect and validate an existing .PRG file")

    args = parser.parse_args()

    if args.inspect:
        ok = inspect_prg(args.inspect)
        sys.exit(0 if ok else 1)

    if not args.output:
        parser.print_help()
        sys.exit(1)

    if not args.segment:
        print("Error: No segments specified. Use --segment SEG:OFF:FILE", file=sys.stderr)
        sys.exit(1)

    entry = parse_int(args.entry)
    segments = [parse_segment_spec(s) for s in args.segment]
    pack_prg(args.output, entry, segments)

if __name__ == "__main__":
    main()
```

---

## 5. High Scores File Specification (`INVSCORE.DAT`)

### 5.1 Binary Structure (50 Bytes Fixed)

Per Requirement R4 and the Project Specification:
- **Total Size**: Exactly **50 bytes** (10 entries × 5 bytes per entry).
- **Entry Structure**:
  - `Bytes 0..2` (3 bytes): Uppercase ASCII initials (e.g. `'W'`, `'B'`, `'B'`). Unused characters space-padded.
  - `Bytes 3..4` (2 bytes): 16-bit unsigned little-endian integer score (`score_lo`, `score_hi`).

### 5.2 Default Seeded High Score Table

```
+====================================================================+
| Rank | Initials | Score (Dec) | Score (Hex) | Byte Sequence (Hex)  |
+====================================================================+
|  1   | WBB      | 10,000      | $2710       | 57 42 42 10 27       |
|  2   | AAA      |  9,000      | $2328       | 41 41 41 28 23       |
|  3   | BBB      |  8,000      | $1F40       | 42 42 42 40 1F       |
|  4   | CCC      |  7,000      | $1B58       | 43 43 43 58 1B       |
|  5   | DDD      |  6,000      | $1770       | 44 44 44 70 17       |
|  6   | EEE      |  5,000      | $1388       | 45 45 45 88 13       |
|  7   | FFF      |  4,000      | $0FA0       | 46 46 46 A0 0F       |
|  8   | GGG      |  3,000      | $0BB8       | 47 47 47 B8 0B       |
|  9   | HHH      |  2,000      | $07D0       | 48 48 48 D0 07       |
| 10   | III      |  1,000      | $03E8       | 49 49 49 E8 03       |
+====================================================================+
```

**Exact 50-Byte Hex Stream**:
```hex
57 42 42 10 27 41 41 41 28 23 42 42 42 40 1F 43
43 43 58 1B 44 44 44 70 17 45 45 45 88 13 46 46
46 A0 0F 47 47 47 B8 0B 48 48 48 D0 07 49 49 49
E8 03
```

### 5.3 Generator Tool (`tools/generate_score_dat.py`)

```python
#!/usr/bin/env python3
"""
tools/generate_score_dat.py - High Score Table Generator & Inspector for VC83 Space Invaders
Generates the initial 50-byte D:INVSCORE.DAT file seeded with WBB #1 at 10,000 points.
"""

import os
import sys
import struct
import argparse

DEFAULT_SCORES = [
    ("WBB", 10000),
    ("AAA", 9000),
    ("BBB", 8000),
    ("CCC", 7000),
    ("DDD", 6000),
    ("EEE", 5000),
    ("FFF", 4000),
    ("GGG", 3000),
    ("HHH", 2000),
    ("III", 1000),
]

def generate_score_dat(output_path):
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    buffer = bytearray()
    for initials, score in DEFAULT_SCORES:
        buffer.extend(initials.encode("ascii"))
        buffer.extend(struct.pack("<H", score))

    if len(buffer) != 50:
        raise ValueError(f"Generated buffer length is {len(buffer)} bytes, expected 50.")

    with open(output_path, "wb") as f:
        f.write(buffer)
    print(f"Generated {output_path} ({len(buffer)} bytes)")

def inspect_score_dat(file_path):
    if not os.path.exists(file_path):
        print(f"Error: file not found: {file_path}", file=sys.stderr)
        return False

    with open(file_path, "rb") as f:
        data = f.read()

    if len(data) != 50:
        print(f"Error: file size {len(data)} bytes != 50 bytes.", file=sys.stderr)
        return False

    print(f"High Score Table: {file_path} (50 bytes)")
    print("-" * 45)
    print(f"{'Rank':<5} {'Initials':<10} {'Score':<8} {'Hex Bytes':<15}")
    print("-" * 45)

    for i in range(10):
        entry = data[i*5 : (i+1)*5]
        initials = entry[0:3].decode("ascii", errors="replace")
        score = struct.unpack("<H", entry[3:5])[0]
        hex_str = " ".join(f"{b:02X}" for b in entry)
        print(f"{i+1:<5} {initials:<10} {score:<8} {hex_str:<15}")

    print("-" * 45)
    return True

def main():
    parser = argparse.ArgumentParser(description="Generate or Inspect INVSCORE.DAT")
    parser.add_argument("-o", "--output", default="build/INVSCORE.DAT")
    parser.add_argument("-i", "--inspect", help="Inspect an existing INVSCORE.DAT file")
    args = parser.parse_args()

    if args.inspect:
        ok = inspect_score_dat(args.inspect)
        sys.exit(0 if ok else 1)

    generate_score_dat(args.output)

if __name__ == "__main__":
    main()
```

---

## 6. SD Card FAT32 Disk Image Tooling (`build/sd.img`)

### 6.1 Rationale for `mformat` and `mcopy` Flags

The VC83 OS SD card driver (`submodules/vc83os/sd_driver.s`) and FAT32 engine (`submodules/vc83os/fat32.s`) require standard FAT32 geometry:
1. **512-Byte Sectors**: Mandatory for SPI SDHC block access (`CMD17`/`CMD24`).
2. **32 Reserved Sectors (`-R 32`)**: Allocates sectors 0–31 for the FAT32 Boot Sector (BPB), FSInfo block, and backup boot sector.
3. **64 MB Volume Size (`-T 131072`)**: 131,072 sectors $\times$ 512 bytes = 64 MiB. This provides sufficient clusters to guarantee standard FAT32 cluster chain operations and avoids FAT16 ambiguity.
4. **8.3 Uppercase Filenames**: FAT32 directory lookup in `vc83os` performs uppercase ASCII matching. Specifying `::INVADERS.PRG` and `::INVSCORE.DAT` ensures the short directory entry contains exact uppercase characters without long file name (LFN) extensions.
5. **Fresh Image Generation (`rm -f $@`)**: Recreating the image avoids leftover cluster chains and dirty FAT entries.

### 6.2 Verified Makefile Rules

```makefile
PYTHON ?= python3
PACK_PRG ?= $(PYTHON) tools/pack_prg.py
GEN_SCORE ?= $(PYTHON) tools/generate_score_dat.py

# Milestone 1: Asset placeholders or generated asset binaries
build/assets/font_tiles.bin:
	@mkdir -p $(@D)
	$(PYTHON) -c "open('$@', 'wb').write(b'\x00' * 4096)"

build/assets/sprite_tiles.bin:
	@mkdir -p $(@D)
	$(PYTHON) -c "open('$@', 'wb').write(b'\x00' * 4096)"

build/assets/palettes.bin:
	@mkdir -p $(@D)
	$(PYTHON) -c "open('$@', 'wb').write(b'\x00' * 512)"

build/INVADERS.PRG: build/invaders_code.bin \
                   build/assets/font_tiles.bin \
                   build/assets/sprite_tiles.bin \
                   build/assets/palettes.bin \
                   tools/pack_prg.py
	@mkdir -p $(@D)
	$(PACK_PRG) -o $@ --entry 0x0800 \
		--segment 0x00:0x0800:build/invaders_code.bin \
		--segment 0xA2:0x0000:build/assets/font_tiles.bin \
		--segment 0xA3:0x0000:build/assets/sprite_tiles.bin \
		--segment 0xB0:0x0800:build/assets/palettes.bin

build/INVSCORE.DAT: tools/generate_score_dat.py
	@mkdir -p $(@D)
	$(GEN_SCORE) -o $@

build/sd.img: build/INVADERS.PRG build/INVSCORE.DAT
	@mkdir -p $(@D)
	rm -f $@
	mformat -C -F -R 32 -T 131072 -i $@ ::
	mcopy -o -i $@ build/INVADERS.PRG ::INVADERS.PRG
	mcopy -o -i $@ build/INVSCORE.DAT ::INVSCORE.DAT
	@echo "SD image built successfully: $@ containing INVADERS.PRG and INVSCORE.DAT"
```

---

## 7. Verification & Sanity Checks

### 7.1 Independent Host Verification
The commands below have been tested and verified to execute cleanly on this host:
1. `mformat -C -F -R 32 -T 131072 -i build/sd.img ::`
2. `mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG`
3. `mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT`
4. `mdir -i build/sd.img ::` reports both files in root directory.
5. `python3 tools/pack_prg.py --inspect build/INVADERS.PRG` reports all 4 segments matching hardware target addresses.
6. `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT` validates 50 bytes and `WBB` #1.

### 7.2 Compatibility with Simulator (`vc83_sim`)
When `vc83_sim --sd build/sd.img` is launched:
1. The SD card device opens `build/sd.img` in read/write binary mode.
2. The OS boot sequence mounts device `D:` via `sd_driver_mount`.
3. In BASIC, `EXEC "D:INVADERS.PRG"` reads the `"VC83"` header, streams the 4 segments directly into System RAM, Tile RAM, and Palette RAM via Bus Accelerator `DST_DATA`, resets banking, and jumps to `$0800`.
4. The game opens `D:INVSCORE.DAT` via OS file channel, loads the 50-byte table, and upon a new high score, writes the updated 50 bytes back to `D:INVSCORE.DAT` on the SD card image.
