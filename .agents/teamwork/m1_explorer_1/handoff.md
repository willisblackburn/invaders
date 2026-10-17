# Handoff Report: Milestone 1 Build System & Linker Configuration

**Author**: `m1_explorer_1`  
**Date**: 2026-10-16  
**Type**: Hard (Task Complete)  
**Deliverable**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md`

---

## 1. Observation

1. **OS EXEC Loader**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1342-1386`, the loader reads a 4-byte magic `"VC83"`, 2-byte execution entry point (`dst_ptr`), and iteratively reads 5-byte segment headers: `io_ptr` (2 bytes, little-endian), `io_seg` (1 byte), and `io_len` (2 bytes, little-endian).
   - In `os.s:1379-1385`, `read` streams `io_len` bytes into physical bus address `(io_seg << 12) + io_ptr`.
   - In `os.s:676-681`, when `io_len == 0`, `read:` returns immediately with carry clear.
   - In `os.s:1394-1402`, on EOF, `BANK_SELECT_A..D` are zeroed, `CLD` is executed, CPU stack is reset (`LDX #$FF; TXS`), and control transfers via `JMP (dst_ptr)`.
2. **VC83 Basic PRG Implementation**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83basic/targets/vc83_serial/vc83_serial.cfg:12-26` and `vc83_serial_startup.s:8-15`, Willis Blackburn used ld65 directly to emit the `"VC83"` header and Segment 0 header into `%O` using symbols `__MAIN_START__` and `__ONCE_LOAD__ + __ONCE_SIZE__ - __MAIN_START__`.
3. **Multi-Segment Linker Behavior**:
   - Verified experimentally using `cl65` with multi-block memory configurations that `ld65` outputs consecutive memory blocks to `%O` without inter-block padding when `fill = no` (the default). A 4-segment binary with magic, start address, and 4 separate segment headers and payloads links cleanly and measures exactly the sum of its header and payload bytes.
4. **FAT32 Disk Formatting & Ingestion**:
   - `mformat -C -F -R 32 -T 131072 -i build/sd.img ::` creates a 64MB FAT32 image.
   - Tested experimentally: `mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG` and `mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT` successfully place files in the root directory, confirmed via `mdir`.
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/fat32.s:261-276`, `fat32_mount` validates the unpartitioned FAT32 volume signature `"FAT32   "` at offset 82 of sector 0.
5. **Toolchain Availability**:
   - `/usr/local/bin/cl65`, `/usr/local/bin/ca65`, `/usr/local/bin/ld65`, `/usr/local/bin/sim65` are installed.
   - `/opt/homebrew/bin/mformat`, `/opt/homebrew/bin/mcopy`, `/opt/homebrew/bin/python3` are installed.
   - `/Users/wboyce/git/vc83computer/simulator/build/vc83_sim` is available.

---

## 2. Logic Chain

1. **Direct `ld65` Multi-Segment Output**:
   - Because `ld65` concatenates `MEMORY` blocks destined for `%O` without padding (Observation 3), and because ca65 allows linker-defined segment symbols to be evaluated at link time into header tables (Observation 2), a single `invaders.cfg` file can emit the 6-byte file header, Segment 0 (Code), Segment 1 (Font -> `$A2:0000`), Segment 2 (Tiles -> `$A3:0000`), and Segment 3 (Palettes -> `$B0:0800`) in one build step.
2. **Robust Code Length Calculation via Sentinel**:
   - Segment 0 may contain multiple segments (`CODE`, `RODATA`, `DATA`). Placing a zero-byte sentinel segment (`SEG0_END`) at the very end of `CODE_MEM` ensures `__SEG0_END_LOAD__ - __CODE_LOAD__` calculates the exact code payload length dynamically regardless of segment composition (verified in test).
3. **Dual Strategy for Verification**:
   - While `invaders.cfg` handles primary compilation without external dependencies, having `scripts/pack_exec.py` run `--verify build/INVADERS.PRG` as part of the Makefile target guarantees that any structural defect (truncated segment, misaligned header, size overflow) is caught immediately at build time.
4. **Disk Image Reproducibility**:
   - `mformat` with `-T 131072` (64 MB) creates sufficient clusters for a valid FAT32 filesystem (Observation 4). Seeding `INVSCORE.DAT` via a 50-byte Python generator guarantees that `WBB` with 10,000 points is always initialized at #1 on the SD card image.

---

## 3. Caveats

1. **Artwork Payload Sizing**: The maximum Tile RAM bank capacity is 4KB (`$1000` bytes). The font (Segment 1) and invader/sprite tiles (Segment 2) must not exceed 4,096 bytes each. `invaders.cfg` defines `size = $1000` for these memory areas, so `ld65` will raise a linker error if the artwork exceeds 4KB.
2. **Palette RAM Offset**: Palette RAM resides at `$B0800`–`$B0FFF` (2KB total for 4 palettes × 256 colors × 2 bytes RGB555). The segment offset must be `$0800`, not `$0000`, because `$B0000`–`$B07FF` is the VCGA control and sprite register block.

---

## 4. Conclusion

1. Adopt the dual build architecture:
   - Primary: `invaders.cfg` multi-segment ca65/ld65 configuration.
   - Verification: `scripts/pack_exec.py --verify`.
2. Generate `build/sd.img` using `mformat -C -F -R 32 -T 131072` and `mcopy`.
3. Generate `build/INVSCORE.DAT` using `scripts/generate_score_dat.py` (50 bytes fixed).
4. Full specifications, code, and Makefile rules are provided in `report.md`.

---

## 5. Verification Method

To independently verify the recommendations:
1. **Inspect Report**:
   ```bash
   cat /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_1/report.md
   ```
2. **Verify Multi-Segment Linking**:
   Execute the test script verifying ld65 multi-segment packaging:
   ```bash
   python3 -c '
   import subprocess, tempfile
   with tempfile.TemporaryDirectory() as td:
       cfg = """
   MEMORY {
       HDR: file = %O, start = 0, size = 11;
       MEM: file = %O, start = $0800, size = $8000;
       S1_HDR: file = %O, start = 0, size = 5;
       S1: file = %O, start = 0, size = $1000;
   }
   SEGMENTS {
       HEADER: load = HDR, type = ro;
       CODE: load = MEM, type = ro, define = yes;
       SEG0_END: load = MEM, type = ro, define = yes;
       S1_HDR: load = S1_HDR, type = ro;
       FONT: load = S1, type = ro, define = yes;
   }
   """
       asm = """
   .import __CODE_LOAD__, __SEG0_END_LOAD__, __FONT_SIZE__
   .segment "HEADER"
       .byte "VC83"
       .word $0800
       .word __CODE_LOAD__
       .byte $00
       .word __SEG0_END_LOAD__ - __CODE_LOAD__
   .segment "CODE"
       nop
   .segment "SEG0_END"
   .segment "S1_HDR"
       .word $0000
       .byte $A2
       .word __FONT_SIZE__
   .segment "FONT"
       .res 64, $AA
   """
       with open(f"{td}/t.cfg", "w") as f: f.write(cfg)
       with open(f"{td}/t.s", "w") as f: f.write(asm)
       subprocess.run(["cl65", "-t", "none", "-C", f"{td}/t.cfg", "-o", f"{td}/out.prg", f"{td}/t.s"], check=True)
       data = open(f"{td}/out.prg", "rb").read()
       assert data[:4] == b"VC83"
       print("Verified! Generated size:", len(data))
   '
   ```
3. **Verify Disk Image Creation**:
   ```bash
   mformat -C -F -R 32 -T 131072 -i /tmp/test_sd.img ::
   mdir -i /tmp/test_sd.img ::
   rm -f /tmp/test_sd.img
   ```
