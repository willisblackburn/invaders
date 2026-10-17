# Milestone 1 Review & Adversarial Challenge Report

**Reviewer**: `m1_reviewer_1` (teamwork_preview_reviewer)  
**Roles**: Reviewer, Adversarial Critic  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Target Code**: `Makefile`, `invaders.cfg`, `tools/pack_prg.py`, `tools/generate_score_dat.py`, `src/invaders.s`, and stub modules  
**Date**: 2026-10-16  

---

## 1. Review Summary

**Verdict**: **APPROVE**

Milestone 1 deliverables establish a clean, robust, and authentic build and packaging infrastructure for VC83 Space Invaders. The multi-segment executable packaging strictly adheres to the VC83 OS `EXEC` loader contract. Zero-page and low RAM allocations in `invaders.cfg` and `src/invaders.s` completely preserve hardware and OS vectors without conflict. Build products (`build/INVADERS.PRG` and `build/sd.img`) build deterministically, pass all verification checks, and are ready for downstream Milestones M2 (Graphics) and M3 (Audio).

No integrity violations were detected.

---

## 2. Findings

### Finding 1 [Minor]: `Makefile` Target Alignment with `PROJECT.md` Feature #2
- **What**: In `PROJECT.md` Feature Inventory (#2), Makefile targets were listed as `all, clean, prg, disk, test, sim-test`. Currently, `Makefile` provides `all`, `clean`, `prg`, and `disk`. Calling `make test` returns `make: *** No rule to make target 'test'. Stop.`.
- **Where**: `/Users/wboyce/git/invaders/Makefile:28`
- **Why**: Milestone 6 is dedicated to the testing track (`sim65` C unit tests and simulator automation harness). The absence of tests in Milestone 1 is expected per the milestone dependency graph, but calling `make test` currently errors out.
- **Suggestion**: Milestone 6 should append `test` and `sim-test` targets to `Makefile`. A placeholder target emitting a note or deferred target in `Makefile` can be added when M6 begins.
- **Severity**: Minor (Non-blocking for M1).

### Finding 2 [Minor / Informational for M2]: Palette Asset Buffer Sizing
- **What**: `Makefile` generates the placeholder `palettes.bin` with 512 bytes (`b'\x00' * 512`).
- **Where**: `/Users/wboyce/git/invaders/Makefile:48`
- **Why**: The VCGA Palette RAM supports 4 palettes × 256 colors × 2 bytes = 2,048 bytes ($0800 bytes), mapped at `$B0:$0800`–`$B0:$0FFF` (Window D `$D800`–`$DFFF`). Streaming 512 bytes initializes only Palette 0 (HUD/Text). Palettes 1 (Shields), 2 (Invaders/UFO), and 3 (Starfield) must either be populated in `palettes.bin` (2048 bytes total) or initialized by code in `artwork.s`/`graphics.s`.
- **Suggestion**: When Milestone 2 implements custom artwork, ensure `palettes.bin` is generated with 2,048 bytes (or that `artwork.s` copies all 4 palettes).
- **Severity**: Minor / Informational for M2.

---

## 3. Verified Claims

| Claim (from `m1_worker_1`) | Verification Method | Result | Notes |
|---|---|---|---|
| Zero assembler or linker warnings/errors | Executed `make clean && make` | **PASS** | Clean build, returncode 0 |
| `build/INVADERS.PRG` valid multi-segment binary | `python3 tools/pack_prg.py --verify` and `--inspect` | **PASS** | Validated "VC83" magic, entry `$0800`, 4 segments |
| Segment memory bus addresses match specs | Inspected segment headers in `build/INVADERS.PRG` | **PASS** | Code: `$00:$0800`, Font: `$A2:$0000`, Tiles: `$A3:$0000`, Palettes: `$B0:$0800` |
| `INVSCORE.DAT` exact 50 bytes with `WBB` #1 | `python3 tools/generate_score_dat.py --inspect` | **PASS** | 50 bytes, 10 entries of 5 bytes, `WBB` with 10,000 pts (`57 42 42 10 27`) |
| `build/sd.img` valid FAT32 disk image | `mdir -i build/sd.img ::` and BPB sector parsing | **PASS** | 64MB FAT32 image, 32 reserved sectors, 512 B/sector |
| Files inside `sd.img` match built artifacts | Extracted files via `mcopy` and ran `cmp` | **PASS** | `cmp` verified 100% byte-for-byte identity |
| Hardware register addresses match RTL | Cross-referenced `config.inc`, `os.inc`, `vcga.inc`, `accel.inc`, `vcss.inc` against SystemVerilog/Verilog sources in `vc83computer/rtl` | **PASS** | 100% match with `wb_address_expander.sv`, `wb_vcga_control.v`, `wb_keyboard.sv`, `io_keyboard_block.sv` |
| Idempotency of build system | Ran `make` twice consecutively | **PASS** | Second invocation reports `Nothing to be done for 'all'` |
| Dependency tracking works | Touched `src/config.inc` and ran `make` | **PASS** | Properly recompiled `invaders.o`, `invaders.bin`, and repackaged PRG |

---

## 4. Adversarial Challenges & Stress Tests

### Challenge Summary
**Overall Risk Assessment**: **LOW**

### Adversarial Challenges

#### Challenge 1: Corrupted or Malformed Executable Verification
- **Assumption**: `tools/pack_prg.py --verify` and `--inspect` strictly reject malformed binaries and do not produce false positives.
- **Stress Test**: Tested `tools/pack_prg.py --verify` against 5 adversarial test cases:
  1. Corrupted magic (`b"VC84\x00\x08"`) -> **REJECTED (code 1)**
  2. Short file (< 6-byte header) -> **REJECTED (code 1)**
  3. Truncated segment header (3 bytes instead of 5) -> **REJECTED (code 1)**
  4. Truncated segment payload (declared 16 bytes, provided 2) -> **REJECTED (code 1)**
  5. Trailing garbage bytes appended after last segment -> **REJECTED (code 1)**
- **Result**: **PASS**. Packager validation logic is rigorous and genuine.

#### Challenge 2: Corrupted High Score Table Verification
- **Assumption**: `tools/generate_score_dat.py --inspect` detects invalid table size.
- **Stress Test**: Tested `--inspect` against:
  1. Truncated 45-byte file (9 entries) -> **REJECTED (code 1)**
  2. Oversized 55-byte file (11 entries) -> **REJECTED (code 1)**
- **Result**: **PASS**. Inspection requires exact 50-byte length.

#### Challenge 3: Hardware Memory & Banking Collision
- **Assumption**: Zero-page and low-RAM allocations avoid collisions with VC83 hardware and OS memory spaces.
- **Stress Test**: Audited `build/invaders.map`:
  - Zero Page allocated: `$0000`–`$00A2` (163 bytes).
  - Hardware banking registers (`$00`–`$03`) and Bus Accelerator (`$04`–`$1F`) are reserved via `zp_hardware_reserved: .res $20`.
  - OS API arguments (`$20`–`$27`) and I/O pointers (`$28`–`$38`) are reserved via `zp_os_api_reserved: .res $19`.
  - Game variables start cleanly at `$39` (`ptr1`), ending at `$A2`, leaving `$A3`–`$FF` free.
  - BSS allocated: `$0400`–`$0506` (263 bytes), comfortably inside the 1,024-byte `$0400`–`$07FF` window.
- **Result**: **PASS**. Zero memory collisions.

#### Challenge 4: OS EXEC Loader & FAT32 Mounting Compatibility
- **Assumption**: `build/sd.img` is compliant with `vc83os/fat32.s` mount and file read logic.
- **Stress Test**: Parsed Sector 0 BPB and root directory table:
  - Offset 82 ($52) contains `"FAT32   "` (matched by `fat32.s` line 267).
  - Bytes per sector: 512 (matched by `fat32.s` line 318).
  - Sectors per cluster: 1 (power of 2, non-zero, matched by `fat32.s` line 326).
  - Reserved sectors: 32 (matched by `fat32.s` line 352).
  - Root directory contains 8.3 short entries `INVADERSPRG` (11,363 bytes) and `INVSCOREDAT` (50 bytes).
- **Result**: **PASS**. Fully compliant with `vc83os`.

---

## 5. Coverage Gaps & Unverified Items

- **Coverage Gaps**:
  - `sim65` C unit tests: Out of scope for M1 (scheduled for Milestone 6).
  - Simulator graphical execution of gameplay: Out of scope for M1 (scheduled for Milestones 6 and 7).
- **Unverified Items**: None within the M1 review scope.

---

## 6. Conclusion

Milestone 1 is verified and approved without reservations. The implementation is genuine, strictly adheres to the hardware and operating system specifications, and provides a stable foundation for Milestones 2 through 7.
