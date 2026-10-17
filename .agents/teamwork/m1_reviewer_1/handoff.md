# Handoff Report: Milestone 1 Verification & Adversarial Review

**Agent**: `m1_reviewer_1` (teamwork_preview_reviewer)  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Handoff Type**: Hard (Review Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_1`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Build Execution (`make clean && make`)**:
   - Command: `make clean && make`
   - Exit Code: 0
   - Output snippet:
     ```
     rm -rf build
     ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s
     ld65 -C invaders.cfg -m build/invaders.map -o build/invaders.bin build/invaders.o
     Invaders Code Size: $A49 (2633 bytes)
     python3 -c "open('build/assets/font.bin', 'wb').write(b'\x00' * 4096)"
     python3 -c "open('build/assets/tiles.bin', 'wb').write(b'\x00' * 4096)"
     python3 -c "open('build/assets/palettes.bin', 'wb').write(b'\x00' * 512)"
     python3 tools/pack_prg.py -o build/INVADERS.PRG --entry 0x0800 \
             --code build/invaders.bin \
             --font build/assets/font.bin \
             --tiles build/assets/tiles.bin \
             --palettes build/assets/palettes.bin
     Packing VC83 PRG: build/INVADERS.PRG
       Magic:       VC83
       Entry Point: $0800
       Segments:
         [0] Bus $00:$0800 (phys $00800) len= 2633 ($0A49) from build/invaders.bin
         [1] Bus $A2:$0000 (phys $A2000) len= 4096 ($1000) from build/assets/font.bin
         [2] Bus $A3:$0000 (phys $A3000) len= 4096 ($1000) from build/assets/tiles.bin
         [3] Bus $B0:$0800 (phys $B0800) len=  512 ($0200) from build/assets/palettes.bin
     Total PRG size: 11363 bytes written.
     python3 tools/pack_prg.py --verify build/INVADERS.PRG
     [pack_prg] Verification PASSED: build/INVADERS.PRG
       Entry Point: $0800
       Total Size:  11363 bytes
       Segments (4):
         [0] Segment $00:$0800 -> Phys $00800, Length: 2633 bytes
         [1] Segment $A2:$0000 -> Phys $A2000, Length: 4096 bytes
         [2] Segment $A3:$0000 -> Phys $A3000, Length: 4096 bytes
         [3] Segment $B0:$0800 -> Phys $B0800, Length: 512 bytes
     python3 tools/generate_score_dat.py -o build/INVSCORE.DAT
     Generated build/INVSCORE.DAT (50 bytes, 10 entries)
     rm -f build/sd.img
     mformat -C -F -R 32 -T 131072 -i build/sd.img ::
     mcopy -o -i build/sd.img build/INVADERS.PRG ::INVADERS.PRG
     mcopy -o -i build/sd.img build/INVSCORE.DAT ::INVSCORE.DAT
     SD image built successfully: build/sd.img (64MB FAT32)
     ```

2. **PRG Inspection & Verification**:
   - Command: `python3 tools/pack_prg.py --inspect build/INVADERS.PRG`
   - Result:
     ```
     Inspecting VC83 PRG: build/INVADERS.PRG (11363 bytes)
     Magic:       VC83
     Entry Point: $0800
     ---------------------------------------------------------------------------
     #   Bus Seg:Offset   Phys Addr    Length     File Range     
     ---------------------------------------------------------------------------
     0   $00:$0800         $00800       2633       11..2643       
     1   $A2:$0000         $A2000       4096       2649..6744     
     2   $A3:$0000         $A3000       4096       6750..10845    
     3   $B0:$0800         $B0800       512        10851..11362   
     ---------------------------------------------------------------------------
     Validation successful: 4 segments, 100% valid OS EXEC format.
     ```

3. **High Score Inspection**:
   - Command: `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT`
   - Result: File size exactly 50 bytes, 10 entries, Entry 1: Initials `WBB`, score 10,000, hex `57 42 42 10 27`.

4. **FAT32 Disk Image & File Identity**:
   - Command: `mdir -i build/sd.img ::`
   - Result: Reports `INVADERS.PRG` (11,363 bytes) and `INVSCORE.DAT` (50 bytes).
   - Command: `mcopy -i build/sd.img ::INVADERS.PRG build/test_extracted.prg && cmp build/INVADERS.PRG build/test_extracted.prg`
   - Result: Exited 0 with empty diff (100% byte-for-byte exact match).
   - Command: `mcopy -i build/sd.img ::INVSCORE.DAT build/test_extracted.dat && cmp build/INVSCORE.DAT build/test_extracted.dat`
   - Result: Exited 0 with empty diff (100% byte-for-byte exact match).

5. **Adversarial Stress Testing of Verification Scripts**:
   - `tools/pack_prg.py --verify` was subjected to bad magic, short headers, truncated segment headers, truncated payloads, and trailing garbage. All 5 test cases were rejected with exit code 1.
   - `tools/generate_score_dat.py --inspect` was tested with truncated (45-byte) and oversized (55-byte) tables. Both were rejected with exit code 1.

6. **Memory Map Verification**:
   - `build/invaders.map`:
     - `ZEROPAGE`: `$0000`–`$00A2` (163 bytes allocated). Reserved range `$00`–`$38` protects hardware registers and OS API arguments; game variables occupy `$39`–`$A2`.
     - `BSS`: `$0400`–`$0506` (263 bytes allocated in `$0400`–`$07FF` buffer).
     - `CODE`: `$0800`–`$1248` (2,633 bytes).

7. **Hardware Register Mapping Cross-Check**:
   - Verified `config.inc`, `os.inc`, `vcga.inc`, `vcss.inc`, and `accel.inc` against SystemVerilog/Verilog source code:
     - `wb_address_expander.sv`: Bank selects at `$00`–`$03`, Bus Accelerator at `$04`–`$1F`, mode at `$16`.
     - `wb_vcga_control.v`: Layer base at `N * 32`, offsets +0 (X), +2 (Y), +4 (W), +6 (H), +8 (Base), +10 (Stride), +12 (Mode), +13 (Attr), +14 (Stretch), Palette at `$D800` (phys `$B0800`).
     - `wb_keyboard.sv` & `io_keyboard_block.sv`: Key matrix at `$D086`–`$D08F` via Window D mapped to Bank `$E0`.

---

## 2. Logic Chain

1. **Build Repeatability & Packaging Soundness (from Observation §1 & §2)**:
   The toolchain compiles the unified assembly root `src/invaders.s` into an object file, links it with `ld65` using `invaders.cfg`, and invokes `tools/pack_prg.py` to produce `build/INVADERS.PRG`. Inspection confirmed that all 4 required segments (Code at `$00:$0800`, Font at `$A2:$0000`, Tiles at `$A3:$0000`, and Palettes at `$B0:$0800`) are packed with valid headers matching `os.s` line 1342–1386.
2. **Data Integrity & Storage (from Observation §3 & §4)**:
   The high-score table `build/INVSCORE.DAT` contains exactly 50 bytes formatted in 5-byte records (3 ASCII initials + 16-bit little-endian score) with `WBB` at #1 (10,000 pts). The FAT32 image `build/sd.img` contains both files with bit-for-bit fidelity to the build outputs.
3. **No Memory Collisions (from Observation §6 & §7)**:
   The Zero Page map reserves `$00`–`$1F` for hardware banking and Bus Accelerator registers and `$20`–`$38` for OS Kernal arguments. Game variables start at `$39`, preventing any clobbering of system state. BSS buffers reside in `$0400`–`$07FF`, and code executes at `$0800`, leaving hardware windows untouched until explicitly selected.
4. **Adversarial Resilience (from Observation §5)**:
   Verification tooling does not self-certify or emit false positives; corrupted files are actively rejected.

---

## 3. Caveats

- **Placeholder Asset Data**: In Milestone 1, `assets/font.bin`, `assets/tiles.bin`, and `assets/palettes.bin` contain zero-filled placeholder bytes. Milestone 2 (Graphics Engine & Custom Artwork) will provide the actual glyphs, sprites, and palettes. Note that Palette RAM supports up to 2,048 bytes (4 palettes × 512 bytes), so M2 should ensure the full 4-palette data is supplied or initialized.
- **Stub Modules**: All 11 game modules in `src/` contain initial entry points with `rts` returns conforming to their defined contracts. Functional logic will be implemented across Milestones M2–M5.
- **Unit Test Infrastructure**: `tests/` and test harness are assigned to Milestone 6 per the project plan; `make test` is not yet defined in `Makefile`.

---

## 4. Conclusion

**Verdict: APPROVE**

Milestone 1 satisfies all acceptance criteria set forth in `PROJECT.md` and `DISPATCH.md`. The build system, linker configuration, multi-segment PRG packager, FAT32 disk image generator, include architecture, and project skeleton are completely and authentically implemented.

The repository is fully ready for Milestone 2 (Graphics Engine & Custom Artwork) and Milestone 3 (VCSS Sound Synthesizer & Audio Engine).

---

## 5. Verification Method

To independently verify this evaluation:

1. **Clean and Build**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   ```
   *Expected outcome*: Exits 0 with zero warnings and zero errors.

2. **Verify Multi-Segment Executable**:
   ```bash
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   python3 tools/pack_prg.py --inspect build/INVADERS.PRG
   ```
   *Expected outcome*: Reports 4 segments (`$00:$0800`, `$A2:$0000`, `$A3:$0000`, `$B0:$0800`), 11,363 bytes, status "100% valid OS EXEC format".

3. **Verify High Score Table**:
   ```bash
   python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT
   ```
   *Expected outcome*: Reports 50 bytes, 10 entries, entry #1 `WBB` with 10,000 points.

4. **Verify SD Card FAT32 Image**:
   ```bash
   mdir -i build/sd.img ::
   ```
   *Expected outcome*: Shows `INVADERS.PRG` (11,363 bytes) and `INVSCORE.DAT` (50 bytes) in root directory.

5. **Adversarial Integrity Validation**:
   ```bash
   python3 -c "
   import subprocess, sys
   bad = open('build/INVADERS.PRG', 'rb').read() + b'GARBAGE'
   open('build/test_bad.prg', 'wb').write(bad)
   res = subprocess.run([sys.executable, 'tools/pack_prg.py', '--verify', 'build/test_bad.prg'])
   assert res.returncode != 0, 'Packager failed to reject corrupted file!'
   import os; os.remove('build/test_bad.prg')
   print('Verification logic confirmed robust.')
   "
   ```
   *Expected outcome*: Prints "Verification logic confirmed robust."
