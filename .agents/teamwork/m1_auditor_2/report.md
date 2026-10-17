# Forensic Audit Report: Milestone 1 (Iteration 2)

**Work Product**: Milestone 1 Iteration 2 Deliverables (Zero Page Reallocation, OS Jump Equates, Window A Initialization, Multi-Segment PRG Packaging, FAT32 SD Disk Image)  
**Profile**: General Project  
**Integrity Mode**: Demo Mode (per `ORIGINAL_REQUEST.md`)  
**Verdict**: **CLEAN**

---

### Executive Summary

A comprehensive, adversarial forensic audit was conducted on Milestone 1 Iteration 2 to verify that all review items raised in Iteration 1 review were resolved authentically, robustly, and without shortcuts or facade implementations.

Every check was empirically performed by the auditor:
1. **Authentic ca65/ld65 Compilation**: Clean build with zero warnings or errors.
2. **Zero Page Conflict Resolution**: Hardware registers ($00–$1F) and OS / Kernal / FAT32 ($20–$7F) are strictly reserved. Game zero-page variables start at `$0080` (`ptr1`) and terminate at `$00E9` (`key_debounce`), leaving 22 bytes of headroom ($EA–$FF) and zero overlap with OS / FAT32 scratch memory.
3. **Disassembly & Banking Verification**: Disassembly of `build/invaders.bin` via `da65` verifies genuine 65C02 instructions configuring CPU Window A (`BANK_SELECT_A = $81`, Shields), Window C (`BANK_SELECT_C = $C0`, VCSS), Window D (`BANK_SELECT_D = $B0`, VCGA), and Bus Accelerator `MODE = $01` (4bpp) at both entry point ($0800) and `graphics_init` ($1019).
4. **OS Equate Validation**: `API_EXEC = $E000` is defined in `src/os.inc`, accurately matching the OS jump table in `submodules/vc83os/os.s`.
5. **Binary Integrity & File Validation**:
   - `build/INVADERS.PRG`: 11,367 bytes, valid `"VC83"` magic, entry point `$0800`, 4 segments matching VC83 OS `EXEC` format, with Segment 0 byte-for-byte identical to `build/invaders.bin`.
   - `build/INVSCORE.DAT`: Exactly 50 bytes, 10 entries of 5 bytes each, seeded with `WBB` at #1 (10,000 pts).
   - `build/sd.img`: 64MB FAT32 image. Files extracted from `sd.img` have identical SHA-256 hashes to `build/` files.
6. **Tooling & Adversarial Testing**: `tools/pack_prg.py` and `tools/generate_score_dat.py` reliably detect and reject truncated files, corrupted magics, and invalid segment sizes.

---

### Phase Results

| # | Forensic Check | Status | Details |
|---|----------------|:------:|---------|
| 1 | Hardcoded Output Detection | **PASS** | No hardcoded test outputs or fake verification strings in source or tooling. |
| 2 | Facade Implementation Detection | **PASS** | `pack_prg.py` and `generate_score_dat.py` perform full binary serialization/deserialization. Skeleton assembly subroutines match `PROJECT.md` contracts. |
| 3 | Pre-Populated Artifact Detection | **PASS** | No stale log, result, or output files present in workspace prior to build. |
| 4 | Authentic Compilation (`ca65`/`ld65`) | **PASS** | `ca65` and `ld65` successfully compile and link `src/invaders.s` against `invaders.cfg`. |
| 5 | Zero Page Layout Audit | **PASS** | `$00`–`$7F` reserved. `ptr1` exported at `$0080`. `key_debounce` exported at `$00E8` (ending `$00E9`). 22 bytes free ($EA–$FF). No collision with OS/FAT32 ($20–$6B). |
| 6 | Banking Disassembly Audit | **PASS** | Disassembly of `build/invaders.bin` via `da65` verifies genuine 65C02 instructions at entry ($0800) and `graphics_init` ($1019) setting `BANK_SELECT_A = $81`, `BANK_SELECT_C = $C0`, `BANK_SELECT_D = $B0`. |
| 7 | OS Equate Audit | **PASS** | `API_EXEC = $E000` verified against `submodules/vc83os/os.s` line 94 (`EXEC: jmp exec`). |
| 8 | Multi-Segment PRG Packaging | **PASS** | `build/INVADERS.PRG` verified via dynamic binary parser and Python assertions: Segment 0 byte-for-byte matches `build/invaders.bin`. |
| 9 | High Score Table Binary Format | **PASS** | `build/INVSCORE.DAT` verified: exactly 50 bytes, Rank 1 `WBB` (10,000 pts). |
| 10 | FAT32 Disk Image Generation | **PASS** | `build/sd.img` verified: valid 64MB FAT32 image. Extracted files match SHA-256 hashes of `build/` artifacts. |
| 11 | Adversarial Stress Testing | **PASS** | Corrupted magic, truncated headers, truncated segments, and invalid score file sizes are properly rejected with error exit codes. |

---

### Evidence

#### 1. Clean Build Execution Output (`make clean && make`)
```
rm -rf build
ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s
ld65 -C invaders.cfg -vm -m build/invaders.map -o build/invaders.bin build/invaders.o
Invaders Code Size: $A4D (2637 bytes)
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
    [0] Bus $00:$0800 (phys $00800) len= 2637 ($0A4D) from build/invaders.bin
    [1] Bus $A2:$0000 (phys $A2000) len= 4096 ($1000) from build/assets/font.bin
    [2] Bus $A3:$0000 (phys $A3000) len= 4096 ($1000) from build/assets/tiles.bin
    [3] Bus $B0:$0800 (phys $B0800) len=  512 ($0200) from build/assets/palettes.bin
Total PRG size: 11367 bytes written.
python3 tools/pack_prg.py --verify build/INVADERS.PRG
[pack_prg] Verification PASSED: build/INVADERS.PRG
  Entry Point: $0800
  Total Size:  11367 bytes
  Segments (4):
    [0] Segment $00:$0800 -> Phys $00800, Length: 2637 bytes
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

#### 2. Linker Map File Diagnostics (`build/invaders.map`)
```
Segment list:
-------------
Name                   Start     End    Size  Align
----------------------------------------------------
NULL                  000000  000000  000000  00001
ZEROPAGE              000000  0000E9  0000EA  00001
BSS                   000400  000506  000107  00001
CODE                  000800  00124C  000A4D  00001
DATA                  00124D  00124D  000000  00001
RODATA                00124D  00124D  000000  00001

Exports list by value:
----------------------
__RODATA_SIZE__           000000  EA    __DATA_SIZE__             000000  EA    
ptr1                      000080  LZ    key_debounce              0000E8  LZ    
__BSS_SIZE__              000107  EA    __BSS_LOAD__              000400  LA    
__BSS_RUN__               000400  LA    __CODE_LOAD__             000800  LA    
__CODE_RUN__              000800  LA    __CODE_SIZE__             000A4D  EA    
__DATA_RUN__              00124D  LA    __RODATA_RUN__            00124D  LA    
__DATA_LOAD__             00124D  LA    __RODATA_LOAD__           00124D  LA    
__HIMEM__                 00A000  EA    
```

#### 3. Machine Code Disassembly Verification (`da65 --cpu 65c02 --start-addr 0x0800 build/invaders.bin`)
- **Entry Point ($0800)**:
  ```assembly
          sei
          cld
          ldx     #$FF
          txs
          lda     #$81        ; BANK_SHIELDS -> BANK_SELECT_A ($00)
          sta     $00
          lda     #$C0        ; BANK_VCSS -> BANK_SELECT_C ($02)
          sta     $02
          lda     #$B0        ; BANK_VCGA -> BANK_SELECT_D ($03)
          sta     $03
          lda     #$01        ; MODE_4BPP -> MODE ($16)
          sta     $16
          jmp     L11F4       ; jmp game_boot
  ```
- **Graphics Init Subroutine ($1019)**:
  ```assembly
  L1019:  lda     #$81        ; BANK_SHIELDS -> BANK_SELECT_A ($00)
          sta     $00
          lda     #$B0        ; BANK_VCGA -> BANK_SELECT_D ($03)
          sta     $03
          lda     #$28        ; ACTIVE_X low (40)
          sta     $D000
          lda     #$00        ; ACTIVE_X high
          sta     $D001
          lda     #$28        ; ACTIVE_Y low (40)
          sta     $D002
          lda     #$00        ; ACTIVE_Y high
          sta     $D003
          lda     #$40        ; WIDTH low (320)
          sta     $D004
          lda     #$01        ; WIDTH high
          sta     $D005
          lda     #$C8        ; HEIGHT low (200)
          sta     $D006
          lda     #$00        ; HEIGHT high
          sta     $D007
  ```

#### 4. Byte-for-Byte Binary PRG Verification
Empirical Python test verifying `build/INVADERS.PRG`:
- Total length: 11,367 bytes.
- Magic: `VC83`.
- Entry point: `0x0800`.
- Segment 0: Offset `$0800`, Bus Segment `$00`, Length `2637` ($0A4D) bytes $\to$ matches `build/invaders.bin` byte-for-byte.
- Segment 1: Offset `$0000`, Bus Segment `$A2`, Length `4096` bytes.
- Segment 2: Offset `$0000`, Bus Segment `$A3`, Length `4096` bytes.
- Segment 3: Offset `$0800`, Bus Segment `$B0`, Length `512` bytes.

#### 5. High Score Table Hexdump (`build/INVSCORE.DAT`)
```
00000000  57 42 42 10 27 41 41 41  28 23 42 42 42 40 1f 43  |WBB.'AAA(#BBB@.C|
00000010  43 43 58 1b 44 44 44 70  17 45 45 45 88 13 46 46  |CCX.DDDp.EEE..FF|
00000020  46 a0 0f 47 47 47 b8 0b  48 48 48 d0 07 49 49 49  |F..GGG..HHH..III|
00000030  e8 03                                             |..|
Total size: 50 bytes (10 entries x 5 bytes)
Entry #1: WBB with score 10,000 (0x2710)
```

#### 6. FAT32 Boot Sector Inspection (`build/sd.img`)
```
Bytes/sec:        512
Sec/clus:         1
Reserved sec:     32
Number of FATs:   2
Total sectors:    131072 (64.0 MB)
Sectors per FAT:  1009
Root cluster:     2
Boot signature:   0xAA55
OEM ID:           MTOO4049
```

#### 7. SHA-256 Hash Matching of Extracted Files
- `INVADERS.PRG` extracted from `build/sd.img`: `66d869143170ad054af73b4944606e63cdf5531aecb59edfe65c4d2026a5c01b` (Identical to `build/INVADERS.PRG`).
- `INVSCORE.DAT` extracted from `build/sd.img`: `4947f3b5682f2c64615e535d5efc4cfd73b9f8b2c6339c711592422fa5dc5865` (Identical to `build/INVSCORE.DAT`).

#### 8. Adversarial Stress Test Results
- `pack_prg.py` with corrupted magic (`b"NOPE"`): rejected with error `Verification FAILED: Invalid magic b'NOPE', expected b'VC83'` (exit code 1).
- `pack_prg.py` with truncated header (5 bytes): rejected with error `Verification FAILED: File size 5 is smaller than 6-byte header` (exit code 1).
- `pack_prg.py` with truncated segment payload: rejected with error `Verification FAILED: Segment $00:$0800 payload truncated (expected 16 bytes, available 2)` (exit code 1).
- `generate_score_dat.py` with 5-byte file: rejected with error `Error: file size 5 bytes != 50 bytes.` (exit code 1).

---

### Conclusion

The Milestone 1 Iteration 2 work product is completely authentic and satisfies all architectural constraints and review recommendations. No integrity violations exist. The verdict is **CLEAN**.
