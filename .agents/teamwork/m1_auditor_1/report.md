# Forensic Audit Report: Milestone 1

**Work Product**: VC83 Space Invaders Build System, Packaging Pipeline, & Project Skeleton  
**Profile**: General Project (Integrity Mode: Demo)  
**Verdict**: CLEAN  

---

### Executive Summary

An exhaustive, adversarial forensic audit was conducted on all Milestone 1 deliverables. The work product was built from scratch and verified empirically across static source analysis, machine code disassembly, multi-segment PRG binary parsing, FAT32 filesystem validation, and adversarial stress testing.

All deliverables were found to be completely genuine, robust, and free of hardcoded test results, facade shortcuts, backdoor patterns, or pre-populated artifacts.

---

### Phase Results

| # | Forensic Check | Status | Details |
|---|----------------|:------:|---------|
| 1 | Hardcoded Output Detection | **PASS** | No hardcoded test strings or fake PASS/FAIL patterns exist. |
| 2 | Facade Implementation Detection | **PASS** | `tools/pack_prg.py` and `tools/generate_score_dat.py` implement full, dynamic binary serialization/deserialization. Assembly stub modules in `src/` correctly define interface contracts and subroutines required for M1 skeleton. |
| 3 | Pre-Populated Artifact Detection | **PASS** | Workspace contains zero stale or pre-generated `.log`, `*result*`, or binary artifacts. Clean build reconstructs all targets from source. |
| 4 | Authentic Compilation (`ca65`/`ld65`) | **PASS** | `src/invaders.s` compiles cleanly via `ca65` and links via `ld65` against `invaders.cfg`. Disassembly via `da65` verifies genuine 65C02 machine code. |
| 5 | Multi-Segment PRG Packaging (`pack_prg.py`) | **PASS** | `build/INVADERS.PRG` contains valid `"VC83"` magic, `$0800` entry point, and 4 correctly formatted segments matching VC83 OS `EXEC` loader specification. Segment 0 byte-for-byte matches `build/invaders.bin`. |
| 6 | High Score Binary Format (`generate_score_dat.py`) | **PASS** | `build/INVSCORE.DAT` is exactly 50 bytes (10 entries × 5 bytes) with little-endian scores, seeded with `WBB` at #1 (10,000 pts). |
| 7 | FAT32 Disk Image Generation (`mformat`/`mcopy`) | **PASS** | `build/sd.img` is a genuine 64MB FAT32 image formatted with 32 reserved sectors and root cluster 2. SHA-256 hashes of files extracted from `sd.img` match `build/` artifacts byte-for-byte. |
| 8 | Adversarial Stress Testing | **PASS** | `pack_prg.py` and `generate_score_dat.py` reliably detect and reject truncated headers, corrupted magic, and invalid file lengths. |

---

### Evidence

#### 1. Clean Build Execution Log (`make clean && make`)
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

#### 2. Disassembly Verification (`da65 --cpu 65c02 build/invaders.bin`)
Independent disassembly of `build/invaders.bin` matches the source code in `src/invaders.s` and `src/graphics.s`:
```assembly
        sei
        cld
        ldx     #$FF
        txs
        lda     #$81        ; BANK_SHIELDS -> Window A
        sta     $00
        lda     #$C0        ; BANK_VCSS -> Window C
        sta     $02
        lda     #$B0        ; BANK_VCGA -> Window D
        sta     $03
        lda     #$01        ; MODE_4BPP
        sta     $16
        jmp     L11F0       ; jmp game_boot

; graphics_init disassembly at $1019:
L1019:  lda     #$B0        ; BANK_VCGA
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
...
```

#### 3. PRG Segment 0 Byte-for-Byte Match
Empirical test verifying `build/INVADERS.PRG` Segment 0 matches `build/invaders.bin`:
```python
with open('build/INVADERS.PRG', 'rb') as f:
  prg_data = f.read()
with open('build/invaders.bin', 'rb') as f:
  bin_data = f.read()

assert prg_data[:4] == b'VC83'
assert prg_data[4:6] == b'\x00\x08'
assert prg_data[6:11] == b'\x00\x08\x00\x49\x0a'  # offset $0800, seg 0, len 2633
assert prg_data[11 : 11 + 2633] == bin_data
# Result: Verification PASSED - Segment 0 exactly matches compiled invaders.bin
```

#### 4. FAT32 Boot Sector Inspection
Direct binary inspection of `build/sd.img` MBR boot sector:
```
Bytes per sector:    512
Sectors per cluster: 1
Reserved sectors:    32
Number of FATs:      2
Total sectors:       131072 (64 MB)
Sectors per FAT:     1009
Root cluster:        2
Boot signature:      0x55AA
OEM-ID:              "MTOO4049" (mtools 4.0.49)
```

#### 5. SHA-256 Hash Matching of Extracted Disk Files
Files extracted directly from `build/sd.img` via `mcopy`:
- `INVADERS.PRG`: `b3ee2bdf1c1c8f7da8b50d82f2a4c0fc1dd8663285673afa359beaeffc9dfaad` (Identical to `build/INVADERS.PRG`)
- `INVSCORE.DAT`: `4947f3b5682f2c64615e535d5efc4cfd73b9f8b2c6339c711592422fa5dc5865` (Identical to `build/INVSCORE.DAT`)

#### 6. Hexdump of `build/INVSCORE.DAT`
```
00000000  57 42 42 10 27 41 41 41  28 23 42 42 42 40 1f 43  |WBB.'AAA(#BBB@.C|
00000010  43 43 58 1b 44 44 44 70  17 45 45 45 88 13 46 46  |CCX.DDDp.EEE..FF|
00000020  46 a0 0f 47 47 47 b8 0b  48 48 48 d0 07 49 49 49  |F..GGG..HHH..III|
00000030  e8 03                                             |..|
Total size: 50 bytes (10 entries x 5 bytes)
Entry #1: WBB with score 10,000 (0x2710)
```

#### 7. Adversarial Tests on Tooling
- `tools/pack_prg.py` tested against corrupt magic (`b"BAD!"`), truncated payloads, and custom segment offsets: all handled cleanly with appropriate error exit codes.
- `tools/generate_score_dat.py` tested against non-50-byte inputs: correctly detected and rejected invalid file sizes.

---

### Conclusion

The Milestone 1 work product passes all forensic integrity checks under Demo Mode rules. The build system, linker configuration, packaging tool, score table generator, skeleton modules, and SD image are authentic, functional, and fully verified.
