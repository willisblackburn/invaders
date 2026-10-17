# Milestone 1 Adversarial Stress Test & Edge Case Report

**Agent**: `m1_challenger_2` (teamwork_preview_challenger)  
**Roles**: Critic / Specialist  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Date**: 2026-10-16  
**Verdict**: **APPROVE**  

---

## 1. Executive Summary

As an adversarial challenger, I performed comprehensive empirical stress testing of the Milestone 1 deliverables for VC83 Space Invaders:
1. **`tools/pack_prg.py` Error Handling & Corruption Detection**: 22 automated stress tests covering corrupt magic headers, truncated headers, truncated segment payloads, trailing unparsed bytes, out-of-range entry points, out-of-range segment IDs/offsets, malformed segment syntax, non-existent files, and oversized payloads.
2. **`Makefile` Idempotency & Incremental Rebuilds**: 11 automated build harness tests verifying repeated execution idempotency (`make`, `make prg`, `make disk`), selective incremental rebuilding upon touching `src/invaders.s`, submodules (`src/player.s`), headers (`src/os.inc`), linker config (`invaders.cfg`), and packager tools, while ensuring untouched assets are not redundantly regenerated.
3. **Memory Boundary Protection**: 7 validation tests verifying strict zero page protection ($00–$1F hardware registers, $20–$38 OS API arguments, $39+ game variables, zero collisions, $A2 top address with 93 bytes headroom), total hardware stack isolation ($0100–$01FF unmapped with zero symbols allocated), and empirical verification that `ld65` actively blocks zero page and main code overflow.

All 40 stress tests passed with 100% compliance. Zero blocking defects or regressions were detected.

---

## 2. Challenge Summary

**Overall risk assessment**: **LOW**

The M1 implementation shows defensive engineering across the board:
- Packaging tool implements strict bounds checking, length validation, and descriptive error diagnostics with non-zero exit codes.
- The build system uses precise GNU Make prerequisite DAGs with automatic `.d` dependency tracking from `ca65`.
- Memory partitioning strictly isolates hardware registers, OS scratch vectors, CPU hardware stack, BSS RAM, and user program memory.

---

## 3. Empirical Stress Testing Results

### 3.1 Suite 1: `tools/pack_prg.py` Error Handling & Corruption Detection (22 Tests)

| # | Test Scenario | Input / Mutated Condition | Expected Behavior | Actual Behavior | Result |
|---|---------------|---------------------------|-------------------|-----------------|:------:|
| 1 | Baseline Verification | `build/INVADERS.PRG` (11,363 bytes) | Verification passes, exit code 0 | `[pack_prg] Verification PASSED`, exit 0 | **PASS** |
| 2 | Baseline Inspection | `build/INVADERS.PRG` | Inspection table output, exit 0 | `Validation successful: 4 segments`, exit 0 | **PASS** |
| 3 | Non-existent File (`--verify`) | `build/nonexistent.prg` | Error message to stderr, exit 1 | `Verification FAILED: File not found`, exit 1 | **PASS** |
| 4 | Non-existent File (`--inspect`) | `build/nonexistent.prg` | Error message to stderr, exit 1 | `Error: file not found`, exit 1 | **PASS** |
| 5 | Empty File (0 Bytes) | `empty.prg` (0 bytes) | Caught as smaller than 6B header, exit 1 | `Verification FAILED: File size 0 is smaller than 6-byte header`, exit 1 | **PASS** |
| 6 | Truncated Header (<6 Bytes) | `short.prg` (4 bytes: `b"VC83"`) | Caught as smaller than 6B header, exit 1 | `Verification FAILED: File size 4 is smaller than 6-byte header`, exit 1 | **PASS** |
| 7 | Corrupted Magic (`--verify`) | Magic bytes set to `b"BAD!"` | Caught as invalid magic, exit 1 | `Verification FAILED: Invalid magic b'BAD!', expected b'VC83'`, exit 1 | **PASS** |
| 8 | Corrupted Magic (`--inspect`) | Magic bytes set to `b"BAD!"` | Caught as invalid magic, exit 1 | `Error: Invalid magic header: b'BAD!'`, exit 1 | **PASS** |
| 9 | Incomplete Segment Header | 6B header + 3B segment header | Caught as incomplete segment header, exit 1 | `Verification FAILED: Incomplete segment header at offset 6`, exit 1 | **PASS** |
| 10 | Truncated Segment Payload (`--verify`) | Segment header specifies 100B, file has 20B | Caught as truncated payload, exit 1 | `Verification FAILED: Segment $00:$0800 payload truncated (expected 100 bytes, available 20)`, exit 1 | **PASS** |
| 11 | Truncated Segment Payload (`--inspect`) | Segment header specifies 100B, file has 20B | Caught as truncated payload, exit 1 | `Error: truncated segment payload at file offset 11`, exit 1 | **PASS** |
| 12 | Trailing Unparsed Garbage | Valid PRG + 4 extra bytes appended | Caught as incomplete segment header / trailing bytes, exit 1 | `Verification FAILED: Incomplete segment header at offset 11363`, exit 1 | **PASS** |
| 13 | Entry Point Out of Range (>0xFFFF) | `--entry 0x10000` | ValueError raised, exit 1 | `ValueError: Entry point 0x10000 out of 16-bit range`, exit 1 | **PASS** |
| 14 | Negative Entry Point | `--entry -1` | ValueError raised, exit 1 | `ValueError: Entry point -0x1 out of 16-bit range`, exit 1 | **PASS** |
| 15 | Malformed Segment Spec | `--segment invalid:spec` | ValueError raised, exit 1 | `ValueError: Invalid segment specification: 'invalid:spec'`, exit 1 | **PASS** |
| 16 | Segment ID Out of Range (>0xFF) | `--segment 0x100:0x0000:dummy.bin` | ValueError raised, exit 1 | `ValueError: Segment ID 0x100 out of 8-bit range`, exit 1 | **PASS** |
| 17 | Offset Out of Range (>0xFFFF) | `--segment 0x00:0x10000:dummy.bin` | ValueError raised, exit 1 | `ValueError: Offset 0x10000 out of 16-bit range`, exit 1 | **PASS** |
| 18 | Non-existent Segment Data File | `--code nonexistent_file.bin` | FileNotFoundError raised, exit 1 | `FileNotFoundError: Segment data file not found`, exit 1 | **PASS** |
| 19 | Oversized Segment Payload (>65,535B) | Segment payload length 65,536 bytes | ValueError raised, exit 1 | `ValueError: Segment data ... size 65536 bytes exceeds 65535 byte limit`, exit 1 | **PASS** |
| 20 | Missing Segments | Run with only `-o out.prg` | Error message to stderr, exit 1 | `Error: No segments specified`, exit 1 | **PASS** |
| 21 | Empty Segment File Handling | File with 0 bytes passed to `--segment` | Skipped cleanly, outputs valid PRG | Notice: `Segment $01:$0000: EMPTY (skipped)`, PRG verifies with 1 segment, exit 0 | **PASS** |
| 22 | 64KB Address Boundary Wrap | Segment offset + length > 0x10000 | Warning logged to stderr | `WARNING: Segment $00:$FFF8 size 16 bytes wraps past 64KB boundary!`, exit 0 | **PASS** |

---

### 3.2 Suite 2: `Makefile` Idempotency & Incremental Rebuilds (11 Tests)

| # | Test Scenario | Trigger Action | Observed Behavior | Result |
|---|---------------|----------------|-------------------|:------:|
| 1 | Successive `make` Idempotency | Run `make` immediately after build | `make: Nothing to be done for 'all'.` (exit 0) | **PASS** |
| 2 | Target `make prg` Idempotency | Run `make prg` when up-to-date | `make: Nothing to be done for 'prg'.` (exit 0) | **PASS** |
| 3 | Target `make disk` Idempotency | Run `make disk` when up-to-date | `make: Nothing to be done for 'disk'.` (exit 0) | **PASS** |
| 4 | Incremental Root Assembly Rebuild | `touch src/invaders.s` | Only `invaders.o`, `invaders.bin`, `INVADERS.PRG`, and `sd.img` rebuilt; unchanged assets (`font.bin`, `score.dat`) untouched | **PASS** |
| 5 | Post-Rebuild Idempotency | Run `make` immediately following test 4 | `make: Nothing to be done for 'all'.` (exit 0) | **PASS** |
| 6 | Submodule Dependency Rebuild | `touch src/player.s` | `invaders.o` reassembled via wildcard prerequisite `$(wildcard $(SRC_DIR)/*.s)` | **PASS** |
| 7 | Header Dependency Rebuild | `touch src/os.inc` | `invaders.o` reassembled via `$(wildcard $(SRC_DIR)/*.inc)` and `invaders.d` | **PASS** |
| 8 | Linker Script Dependency Rebuild | `touch invaders.cfg` | `invaders.bin` relinked via `$(BUILD_DIR)/invaders.bin: ... invaders.cfg` | **PASS** |
| 9 | Packager Script Dependency Rebuild | `touch tools/pack_prg.py` | `INVADERS.PRG` repacked via `$(BUILD_DIR)/INVADERS.PRG: ... $(TOOLS_DIR)/pack_prg.py` | **PASS** |
| 10 | Score Generator Dependency Rebuild | `touch tools/generate_score_dat.py` | `INVSCORE.DAT` regenerated via `$(BUILD_DIR)/INVSCORE.DAT: ... $(TOOLS_DIR)/generate_score_dat.py` | **PASS** |
| 11 | Clean & Rebuild Cycle | `make clean && make` | Entire `build/` tree removed and recreated; all products valid and verified | **PASS** |

---

### 3.3 Suite 3: Memory Boundary Limits & Protection (7 Tests)

| # | Test Scenario | Criteria & Verification Method | Observation / Result | Result |
|---|---------------|--------------------------------|----------------------|:------:|
| 1 | Zero Page Allocation Bounds | Zero Page allocations in `src/invaders.s` must not exceed `$FF` (256 bytes) | `ZEROPAGE` segment starts at `$000000`, ends at `$0000A2`, size `$0000A3` (163 bytes). 93 bytes of headroom remain before `$FF`. | **PASS** |
| 2 | Hardware Register & OS Vector Protection | Variables must not collide with `$00`–`$1F` (hardware/accel) or `$20`–`$38` (OS API arguments) | `zp_hardware_reserved` = `$0000`..`$001F` (32 bytes). `zp_os_api_reserved` = `$0020`..`$0038` (25 bytes). First game variable `ptr1` = `$0039`. Zero game variables allocated in `$00`–`$38`. | **PASS** |
| 3 | Hardware Stack Area Isolation | `$0100`–`$01FF` must be unmapped in `invaders.cfg` and contain 0 game symbols | `invaders.cfg` does not map `$0100`–`$01FF`. Label file inspection shows 0 symbols in `$0100`–`$01FF`. Bootstrap code resets `txs` to `$FF` (`$01FF`). | **PASS** |
| 4 | Low RAM BSS Buffer Bounds | BSS buffers must reside in `$0400`–`$07FF` (1,024 bytes) | `BSS` segment starts at `$000400`, ends at `$000506`, size `$000107` (263 bytes). 761 bytes of headroom remain before `$07FF`. | **PASS** |
| 5 | Code Segment Memory Bounds | Code payload must reside in `$0800`–`$9FFF` (38,912 bytes) before Window A (`$A000`) | `CODE` segment starts at `$000800`, ends at `$001248`, size `$000A49` (2,633 bytes). 36,279 bytes of headroom remain before `$A000`. | **PASS** |
| 6 | Linker ZEROPAGE Overflow Trapping | Adversarially declare `.res $101` (257 bytes) in ZEROPAGE | `ld65` actively halts with `ld65: Error: Segment 'ZEROPAGE' overflows memory area 'ZEROPAGE' by 1 bytes`. | **PASS** |
| 7 | Linker CODE Overflow Trapping | Adversarially declare `.res $9801` (38,913 bytes) in CODE | `ld65` actively halts with `ld65: Error: Segment 'CODE' overflows memory area 'MAIN' by 1 bytes`. | **PASS** |

---

## 4. Challenges & Analysis

### 4.1 Challenge 1: Empty Segment Handling in PRG Packager
- **Observation**: When `--segment` is passed an empty 0-byte file (e.g. placeholder asset), writing an empty segment might confuse downstream loaders or inflate segment counts.
- **Analysis**: `pack_prg.py` detects `length == 0` and explicitly logs `[idx] Segment ... EMPTY (skipped)`, advancing to the next segment without writing an invalid header.
- **Verdict**: Handled gracefully.

### 4.2 Challenge 2: Trailing Bytes in Executable Files
- **Observation**: If an executable binary is corrupted with trailing garbage bytes (e.g. from network or filesystem corruption), the loader might attempt to parse partial headers.
- **Analysis**: Both `--verify` and `--inspect` track exact byte offsets and assert `pos == file_len`. Any trailing unparsed bytes trigger a verification failure and exit code 1.
- **Verdict**: Handled robustly.

### 4.3 Challenge 3: Makefile Incremental Dependency Chain
- **Observation**: A common bug in multi-file assembly builds is that modifying an included module (e.g. `src/player.s`) does not trigger reassembly of `src/invaders.s` unless explicit dependencies exist.
- **Analysis**: The Makefile incorporates two layers of protection:
  1. Coarse-grained wildcards: `$(BUILD_DIR)/invaders.o: $(SRC_DIR)/invaders.s $(wildcard $(SRC_DIR)/*.s) $(wildcard $(SRC_DIR)/*.inc)`
  2. Fine-grained compiler-generated dependency file: `ca65 --create-dep build/invaders.d` and `-include $(wildcard $(BUILD_DIR)/*.d)`.
  Empirical touch testing verified that touching any individual submodule or header instantly and selectively triggers the exact necessary rebuild.
- **Verdict**: Completely sound and robust.

---

## 5. Final Verdict

**VERDICT**: **APPROVE**

Milestone 1 satisfies all requirements for build pipeline stability, packager corruption detection, Makefile idempotency, and memory boundary protection. The codebase is thoroughly sound and ready for downstream milestone integration.
