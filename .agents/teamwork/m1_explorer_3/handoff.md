# Handoff Report: Multi-Segment Binary Packaging & SD Image Tooling

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Agent**: `m1_explorer_3` (teamwork_preview_explorer)  
**Date**: 2026-10-16  
**Type**: Hard Handoff (Investigation & Specification Complete)  

---

## 1. Observation

1. **OS EXEC Loader**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1342-1386`:
     - Line 1342: Validates 4-byte header `exec_magic` (`"VC83"`).
     - Line 1355: Reads 2-byte start address into `dst_ptr` (`$34-$35`).
     - Line 1364: Enters segment load loop until EOF:
       - First byte read into `io_ptr` (`$34`).
       - Lines 1369–1377: Reads 4 bytes into `io_ptr+1` (`$35`), `io_seg` (`$36`), `io_len` low (`$37`), and `io_len` high (`$38`).
       - Line 1380: Calls `read` on channel 7, which streams `io_len` bytes into physical bus address `(io_seg << 12) + io_ptr` using the Bus Accelerator `DST_DATA`.
       - Lines 1382–1384: Validates that `io_len` reached 0 (`lda io_len; ora io_len+1; bne @io_fail`).
       - Loops back to `@seg_loop`.
     - Lines 1394–1402: Upon `ERR_EOF`, closes channel 7, clears `BANK_SELECT_A..D` to 0, clears decimal flag (`cld`), sets stack pointer to `$FF`, and executes `jmp (dst_ptr)`.
2. **`basic_vc83_serial` Single-Segment Binary Reference**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83basic/targets/vc83_serial/vc83_serial_startup.s:8-15`:
     - Line 10: `.byte "VC83"`
     - Line 11: `.word startup`
     - Line 12: `.word __MAIN_START__` ($0800)
     - Line 13: `.byte $00`
     - Line 14: `.word __ONCE_LOAD__ + __ONCE_SIZE__ - __MAIN_START__`
   - Inspection of `/Users/wboyce/git/vc83computer/submodules/vc83basic/build/basic_vc83_serial` (`12401` bytes):
     - Bytes 0..3: `56 43 38 33` (`"VC83"`)
     - Bytes 4..5: `00 08` (entry `$0800`)
     - Bytes 6..10: `00 08 00 66 30` (offset `$0800`, segment `$00`, length `$3066` = 12,390 bytes).
     - Bytes 11..12400: Executable code (`cld` = `$D8`, `ldx #$FF` = `$A2 $FF`, etc.).
3. **`ld65` Multi-Segment Capability**:
   - In a test program compiled with `ca65` and `ld65` using multiple `MEMORY` areas sharing `file = %O` and explicit header segments, `ld65` generated:
     `56 43 38 33 00 08 00 08 00 04 00 ea 60 ea ea 00 00 a2 04 00 11 22 33 44`
     This confirmed `ld65` concatenates `MEMORY` blocks to `%O` without inter-region padding when `fill = no` (the default).
4. **Toolchain Availability**:
   - `which ca65 ld65 sim65 mformat mcopy python3` confirmed all six tools are installed and operational on the host system (`ca65`, `ld65`, `sim65` in `/usr/local/bin`; `mformat`, `mcopy`, `python3` in `/opt/homebrew/bin`).
5. **SD Card Subsystem**:
   - In `/Users/wboyce/git/vc83computer/simulator/src/devices/sd_card_device.h:44-58`: `open_image` opens the SD card image with `std::ios::in | std::ios::out | std::ios::binary` and processes `CMD17` (Read) and `CMD24` (Write) sectors of 512 bytes.
   - Host test command `mformat -C -F -R 32 -T 131072 -i test_sd.img ::` created a 64 MB FAT32 disk image in 0.05s, and `mcopy` cleanly copied files into the root directory.

---

## 2. Logic Chain

1. **Compatibility Requirement (from Obs 1)**: The VC83 OS `EXEC` loader parses any binary matching `"VC83"` + 2B entry point + repeating `[2B offset][1B segment][2B length][data...]` until EOF. It uses Bus Accelerator `DST_DATA` to write to any 20-bit address.
2. **Segment Mapping (from Obs 1 & PROJECT.md)**: Space Invaders requires 4 segments:
   - Segment 0: Code at `$00:$0800` (length ~8KB-24KB).
   - Segment 1: Tile RAM Bank 2 at `$A2:$0000` (length 4096 bytes, custom arcade font).
   - Segment 2: Tile RAM Bank 3 at `$A3:$0000` (length 4096 bytes, invader animation frames & sprites).
   - Segment 3: Palette RAM at `$B0:$0800` (length 512 bytes, Palettes 0–3 RGB555).
3. **Packaging Strategy Selection (from Obs 2 & Obs 3)**:
   - While `ld65` can natively emit multiple segments into `%O` (Obs 3), it couples 6502 code compilation to asset binary definitions and complicates size calculations.
   - A dedicated Python script `tools/pack_prg.py` decouples 65C02 code compilation from graphics asset generation, allows validating segment bounds, supports inspecting/unpacking binaries, and handles placeholder assets in Milestone 1 without touching linker scripts.
4. **High-Score Table Strategy (from ORIGINAL_REQUEST.md R4)**:
   - Fixed 50-byte layout (10 entries × 5 bytes: 3 ASCII chars + 16-bit LE score).
   - Seed table: Rank 1 `"WBB"` at 10,000 pts (`57 42 42 10 27`), down to Rank 10 `"III"` at 1,000 pts (`49 49 49 E8 03`).
   - `tools/generate_score_dat.py` generates this exact 50-byte file during the build.
5. **Disk Image Construction (from Obs 4 & Obs 5)**:
   - `mformat -C -F -R 32 -T 131072 -i build/sd.img ::` creates a 64MB FAT32 image matching the geometry expected by `vc83os` and `sd_card_device.h`.
   - `mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG` and `mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT` populate the image with 8.3 uppercase filenames.

---

## 3. Caveats

1. **Asset Finalization**: In Milestone 1, graphics assets (custom font, invader sprites, palettes) are stubbed or generated as placeholder zero-filled buffers. Full pixel art will be finalized in Milestone 2 by the graphics track.
2. **Cluster Size**: The 64 MB disk image formatted with `-T 131072` produces a cluster size supported by the VC83 FAT32 driver. Smaller images (e.g. < 32 MB) can trigger FAT16 fallback in some formatting utilities; `-T 131072` avoids this entirely.

---

## 4. Conclusion

1. **Binary Packaging**: `INVADERS.PRG` should be packaged using `tools/pack_prg.py` combining `build/invaders_code.bin` (`$00:$0800`), `build/assets/font_tiles.bin` (`$A2:$0000`), `build/assets/sprite_tiles.bin` (`$A3:$0000`), and `build/assets/palettes.bin` (`$B0:$0800`).
2. **Score Persistence**: `build/INVSCORE.DAT` must be generated by `tools/generate_score_dat.py` as an exact 50-byte binary seeded with `WBB` at #1 (10,000 pts).
3. **SD Card Image**: `build/sd.img` should be built by `mformat` and `mcopy` with 64MB FAT32 volume geometry, containing `INVADERS.PRG` and `INVSCORE.DAT`.
4. Detailed specifications and full tool implementations are provided in `report.md`.

---

## 5. Verification Method

1. **Verify `pack_prg.py` Inspector**:
   ```bash
   python3 .agents/teamwork/m1_explorer_3/pack_prg.py --inspect /Users/wboyce/git/vc83computer/submodules/vc83basic/build/basic_vc83_serial
   ```
   *Expected*: Reports Magic `VC83`, Entry Point `$0800`, 1 segment at `$00:$0800` of length 12390 bytes.

2. **Verify `generate_score_dat.py` Generator**:
   ```bash
   python3 .agents/teamwork/m1_explorer_3/generate_score_dat.py -o /tmp/test_score.dat
   xxd /tmp/test_score.dat
   ```
   *Expected*: Exactly 50 bytes. First 5 bytes are `57 42 42 10 27` (`"WBB"`, 10000).

3. **Verify FAT32 SD Image Generation**:
   ```bash
   rm -f /tmp/test_sd.img
   mformat -C -F -R 32 -T 131072 -i /tmp/test_sd.img ::
   mcopy -o -i /tmp/test_sd.img /tmp/test_score.dat ::INVSCORE.DAT
   mdir -i /tmp/test_sd.img ::
   ```
   *Expected*: `mdir` lists `INVSCORE.DAT` with size 50 bytes.
