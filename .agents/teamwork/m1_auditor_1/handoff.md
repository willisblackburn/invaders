# Forensic Audit Handoff Report: Milestone 1

**Agent**: `m1_auditor_1` (teamwork_preview_auditor)  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Handoff Type**: Hard (Audit Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_auditor_1`  
**Verdict**: **CLEAN** (Zero Integrity Violations Detected)  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Independent Clean Build**:
   Executed `make clean && make` in `/Users/wboyce/git/invaders`. Return code 0.
   - `ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s`
   - `ld65 -C invaders.cfg -m build/invaders.map -o build/invaders.bin build/invaders.o`
   - `Invaders Code Size: $A49 (2633 bytes)`
   - Generated `build/INVADERS.PRG` (11,363 bytes), `build/INVSCORE.DAT` (50 bytes), and `build/sd.img` (67,108,864 bytes).

2. **Machine Code Authenticity via `da65` Disassembly**:
   Disassembled `build/invaders.bin` using `da65 --start-addr 0x0800 --cpu 65c02 build/invaders.bin`.
   - Entry point `$0800` executes:
     `sei`, `cld`, `ldx #$FF`, `txs`, `lda #$81`, `sta $00`, `lda #$C0`, `sta $02`, `lda #$B0`, `sta $03`, `lda #$01`, `sta $16`, `jmp L11F0`.
   - Function `graphics_init` at offset `$1019` configures VCGA Layer 0-3 registers matching constants in `src/config.inc` and `src/vcga.inc`.
   - No mocked or uncompiled machine code sequences detected.

3. **Multi-Segment PRG Binary Integrity**:
   Verified `build/INVADERS.PRG` against the VC83 OS `EXEC` loader format specification:
   - Bytes 0..3: `b"VC83"` (`$56 $43 $38 $33`)
   - Bytes 4..5: Entry address `$0800` (`$00 $08` little-endian)
   - Segment 0: Offset `$0800`, Bus Segment `$00`, Length `2633` bytes (`$49 $0A`). Data is byte-for-byte identical to `build/invaders.bin`.
   - Segment 1: Offset `$0000`, Bus Segment `$A2` (Tile RAM 2), Length `4096` bytes.
   - Segment 2: Offset `$0000`, Bus Segment `$A3` (Tile RAM 3), Length `4096` bytes.
   - Segment 3: Offset `$0800`, Bus Segment `$B0` (Palette RAM), Length `512` bytes.
   - Total file size: `6 + (4 * 5) + 2633 + 4096 + 4096 + 512 = 11,363` bytes.

4. **High Score Data File (`build/INVSCORE.DAT`)**:
   Inspected binary content of `build/INVSCORE.DAT`:
   - Exact length: 50 bytes (10 entries × 5 bytes each).
   - Entry 1: Initials `WBB` (`$57 $42 $42`), Score 10,000 (`$10 $27` little-endian).
   - Entries 2–10: `AAA` (9,000) down to `III` (1,000).

5. **FAT32 SD Card Image (`build/sd.img`)**:
   - `file build/sd.img` reported: `DOS/MBR boot sector, OEM-ID "MTOO4049", sectors 131072, FAT (32 bit), sectors/FAT 1009, serial number 0x67b78eeb, unlabeled`.
   - Boot sector binary validation confirmed: 512 bytes/sector, 1 sector/cluster, 32 reserved sectors, 2 FAT copies, 131,072 total sectors (64MB), root cluster 2, signature `$55AA`.
   - Executed `mdir -i build/sd.img ::`: confirmed `INVADERS.PRG` (11,363 bytes) and `INVSCORE.DAT` (50 bytes) present in root directory.
   - Extracted `INVADERS.PRG` and `INVSCORE.DAT` from `sd.img` via `mcopy`: SHA-256 hashes matched `build/` files with 100% identity (`b3ee2bdf1c1c8f7da8b50d82f2a4c0fc1dd8663285673afa359beaeffc9dfaad` and `4947f3b5682f2c64615e535d5efc4cfd73b9f8b2c6339c711592422fa5dc5865`).

6. **Adversarial Tool Robustness**:
   - `tools/pack_prg.py` was tested against custom segments, truncated payload headers, corrupt magic headers, and trailing unparsed bytes. Handled dynamically and threw proper validation errors.
   - `tools/generate_score_dat.py` correctly identified and rejected non-50-byte corrupt files in `--inspect` mode.
   - Grep search for cheat/bypass/fake/dummy backdoor strings across all source files returned zero matches.

---

## 2. Logic Chain

1. **Compilation Authenticity (Observation §1, §2)**:
   The Makefile invokes the standard toolchain `ca65` and `ld65` directly on `src/invaders.s`. The resulting binary was independently disassembled using `da65`, proving that the machine code corresponds directly to the source statements in `src/invaders.s`, `src/graphics.s`, `src/artwork.s`, and `src/sound.s`. There are no pre-compiled binary blobs or bypass scripts.
2. **Packaging Authenticity (Observation §3, §6)**:
   `tools/pack_prg.py` reads individual segment files and serializes them with explicit segment headers conforming to the VC83 loader format. The Segment 0 payload is identical to `build/invaders.bin`. Adversarial inputs showed that the script dynamically processes inputs rather than hardcoding static outputs.
3. **Data Integrity (Observation §4)**:
   `build/INVSCORE.DAT` conforms to Requirement R4 (50 bytes, 10 entries, little-endian binary score, seeded with `WBB` at #1).
4. **Disk Image Integrity (Observation §5)**:
   The SD image is formatted via `mformat` and populated via `mcopy`. Direct inspection of the FAT32 boot sector and directory table confirms authentic filesystem layout, and file extraction confirmed cryptographic identity with the build artifacts.
5. **Integrity Mode Compliance (Observation §1–§6)**:
   Under Demo Mode rules (as specified in `ORIGINAL_REQUEST.md`), there are zero hardcoded test outputs, zero facade implementations, zero fabricated verification outputs, and no external code borrowing.

---

## 3. Caveats

- **Milestone 1 Scope**: In Milestone 1, the font, tile, and palette asset segments in `build/assets/` contain zero-filled placeholder bytes matching expected hardware buffer lengths (4KB font, 4KB tiles, 512B palettes). The 11 assembly submodules in `src/` contain entry points and initial stubs (`rts` / default returns) establishing interface contracts for M2–M5. This is consistent with Milestone 1 scope (Build System, Packaging, & Project Skeleton).

---

## 4. Conclusion

Milestone 1 is completely genuine, authentic, and verified. The verdict is **CLEAN**. All acceptance criteria for Milestone 1 are satisfied. Milestone 1 is approved for milestone completion.

---

## 5. Verification Method

To independently reproduce this forensic audit:

1. **Clean Rebuild**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   ```
   *Expected*: Exits with code 0.

2. **Verify PRG Structure & Disassembly**:
   ```bash
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   da65 --start-addr 0x0800 --cpu 65c02 build/invaders.bin | head -n 30
   ```
   *Expected*: PRG verification passes with 4 segments; `da65` outputs entry point matching `start:` in `src/invaders.s`.

3. **Verify High Score Data**:
   ```bash
   python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT
   ```
   *Expected*: Shows 10 entries, 50 bytes, `WBB` rank 1 with 10,000 points.

4. **Verify FAT32 SD Card Image**:
   ```bash
   mdir -i build/sd.img ::
   ```
   *Expected*: Lists `INVADERS.PRG` and `INVSCORE.DAT` in root directory.
