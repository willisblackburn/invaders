# Handoff Report: Milestone 1 Adversarial Stress Testing & Edge Cases

**Agent**: `m1_challenger_2` (teamwork_preview_challenger)  
**Roles**: Critic / Specialist  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Handoff Type**: Hard (Task Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_challenger_2`  
**Date**: 2026-10-16  
**Verdict**: **APPROVE**  

---

## 1. Observation

Direct empirical observations collected across 40 automated stress tests:

1. **`tools/pack_prg.py` Error Trapping & Diagnostics**:
   - Running `--verify` on a valid PRG (`build/INVADERS.PRG`, 11,363 bytes) outputs:
     `[pack_prg] Verification PASSED: build/INVADERS.PRG` with return code 0.
   - Mutating header magic bytes from `b"VC83"` to `b"BAD!"` produces verbatim stderr output:
     `Verification FAILED: Invalid magic b'BAD!', expected b'VC83'` with return code 1.
   - Supplying an empty (0 bytes) file to `--verify` produces verbatim stderr output:
     `Verification FAILED: File size 0 is smaller than 6-byte header` with return code 1.
   - Supplying a 4-byte truncated header produces verbatim stderr output:
     `Verification FAILED: File size 4 is smaller than 6-byte header` with return code 1.
   - Supplying a truncated segment header (6-byte base header + 3 bytes) produces verbatim stderr output:
     `Verification FAILED: Incomplete segment header at offset 6` with return code 1.
   - Supplying a truncated payload (header claims 100 bytes, only 20 bytes exist) produces verbatim stderr output:
     `Verification FAILED: Segment $00:$0800 payload truncated (expected 100 bytes, available 20)` with return code 1.
   - Appending trailing garbage bytes (4 extra bytes at EOF) produces verbatim stderr output:
     `Verification FAILED: Incomplete segment header at offset 11363` with return code 1.
   - Passing out-of-range parameters to `pack_prg.py`:
     - `--entry 0x10000` raises `ValueError: Entry point 0x10000 out of 16-bit range (0x0000-0xFFFF).`
     - `--entry -1` raises `ValueError: Entry point -0x1 out of 16-bit range (0x0000-0xFFFF).`
     - `--segment invalid:spec` raises `ValueError: Invalid segment specification: 'invalid:spec'. Expected 'SEGMENT:OFFSET:FILE'.`
     - `--segment 0x100:0x0000:dummy.bin` raises `ValueError: Segment ID 0x100 out of 8-bit range (0x00-0xFF).`
     - `--segment 0x00:0x10000:dummy.bin` raises `ValueError: Offset 0x10000 out of 16-bit range (0x0000-0xFFFF).`
     - `--code nonexistent.bin` raises `FileNotFoundError: Segment data file not found: nonexistent.bin`
     - Payload exceeding 65,535 bytes raises `ValueError: Segment data ... size 65536 bytes exceeds 65535 byte limit.`
     - Zero segments specified prints `Error: No segments specified` to stderr with return code 1.

2. **`Makefile` Idempotency & Incremental Rebuilds**:
   - Successive invocations of `make`, `make prg`, and `make disk` when all targets are up-to-date output:
     `make: Nothing to be done for 'all'.` / `make: Nothing to be done for 'prg'.` / `make: Nothing to be done for 'disk'.` with return code 0.
   - Executing `touch src/invaders.s` followed by `make` incrementally reassembled `build/invaders.o`, relinked `build/invaders.bin`, repacked `build/INVADERS.PRG`, and regenerated `build/sd.img`, leaving unmodified assets (`font.bin`, `tiles.bin`, `palettes.bin`, `INVSCORE.DAT`) untouched.
   - Executing `touch src/player.s` triggered reassembly of `build/invaders.o` via wildcard dependency `$(wildcard $(SRC_DIR)/*.s)`.
   - Executing `touch src/os.inc` triggered reassembly of `build/invaders.o` via `$(wildcard $(SRC_DIR)/*.inc)` and `build/invaders.d`.
   - Executing `touch invaders.cfg` triggered relinking of `build/invaders.bin`.
   - Executing `touch tools/pack_prg.py` triggered repacking of `build/INVADERS.PRG`.
   - Executing `touch tools/generate_score_dat.py` triggered regeneration of `build/INVSCORE.DAT`.
   - `make clean && make` successfully executed a clean full-cycle build from scratch with return code 0.

3. **Memory Boundary Allocations & Protection**:
   - `build/invaders.map` reports:
     `ZEROPAGE  000000  0000A2  0000A3  00001`
     Total zero-page allocation is 163 bytes (`$0000`–`$00A2`), leaving 93 bytes of headroom before `$00FF`.
   - `src/invaders.s` lines 23–24 allocate:
     `zp_hardware_reserved: .res $20` (`$0000`–`$001F`, 32 bytes)
     `zp_os_api_reserved:   .res $19` (`$0020`–`$0038`, 25 bytes)
   - First game variable `ptr1` is allocated at address `$0039`.
   - Comprehensive symbol inspection of all zero-page labels confirms 0 collisions with `$00`–`$38`.
   - Hardware stack memory area `$0100`–`$01FF` is completely unmapped in `invaders.cfg` and contains 0 game symbols. `src/invaders.s` lines 142–143 initialize the stack pointer via `ldx #$FF; txs`.
   - Adversarial linker test declaring `.res $101` in ZEROPAGE triggers `ld65: Error: Segment 'ZEROPAGE' overflows memory area 'ZEROPAGE' by 1 bytes`.
   - Adversarial linker test declaring `.res $9801` in CODE triggers `ld65: Error: Segment 'CODE' overflows memory area 'MAIN' by 1 bytes`.

---

## 2. Logic Chain

1. **Packaging Tool Robustness (Observation §1)**:
   The packaging tool `tools/pack_prg.py` enforces the multi-segment VC83 PRG contract. If input files are corrupted (e.g. truncated header, truncated payload, invalid magic bytes, trailing unparsed bytes), or if CLI arguments exceed 8-bit/16-bit ranges, the tool rejects the input with specific error diagnostics and non-zero exit codes. This guarantees that corrupted executables cannot silently pass verification or escape into disk images.

2. **Build System Determinism & Idempotency (Observation §2)**:
   The top-level `Makefile` correctly specifies prerequisites and automatic dependency tracking (`ca65 --create-dep`). Repeated executions without modifications perform zero unnecessary work, satisfying idempotency. Modifications to the translation unit, submodules, headers, linker script, or packaging scripts selectively trigger rebuilds of only dependent artifacts, avoiding redundant overhead.

3. **Memory Safety & Hardware Separation (Observation §3)**:
   The 65C02 address space is correctly partitioned according to the VC83 architecture specification. Hardware Banking/Bus Accelerator registers (`$00`–`$1F`) and OS API scratch areas (`$20`–`$38`) are strictly reserved before any game state variables are allocated at `$39`. Zero page allocations use 163 of 256 available bytes (`$A3` allocated, `$A2` max address), leaving 93 bytes of headroom without risk of page overflow. The 6502 hardware stack (`$0100`–`$01FF`) is completely isolated. Furthermore, `ld65` configuration actively halts builds upon zero-page or code boundary overflows.

---

## 3. Caveats

- **Placeholder Graphics & Palette Segments**: In Milestone 1, segments 1, 2, and 3 contain blank placeholder binaries matching the hardware buffer sizes (4KB font, 4KB tiles, 512B palettes). Real artwork and custom font glyphs will be introduced and validated in Milestone 2.
- **Stubbed Game Modules**: The 11 modular assembly files contain valid API entry points and `rts` returns. Subsystem gameplay mechanics (movement, collision, sound) will be fleshed out in Milestones 2 through 5.

---

## 4. Conclusion

The build system, executable packager, dependency tracking, and memory boundary protections in Milestone 1 are thoroughly verified, robust against adversarial corruptions, completely idempotent, and conformant with all project specifications.

**Verdict**: **APPROVE**

---

## 5. Verification Method

To independently reproduce and verify this assessment:

1. **Full Clean Build Verification**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   ```
   *Expected result*: Status 0, `build/INVADERS.PRG` and `build/sd.img` built cleanly with zero warnings.

2. **Idempotency Verification**:
   ```bash
   make
   ```
   *Expected result*: `make: Nothing to be done for 'all'.`

3. **PRG Verification & Inspection**:
   ```bash
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   python3 tools/pack_prg.py --inspect build/INVADERS.PRG
   ```
   *Expected result*: Reports 4 segments (`$00:$0800`, `$A2:$0000`, `$A3:$0000`, `$B0:$0800`), 11,363 bytes, status "100% valid OS EXEC format".

4. **Adversarial Corruption Trapping Test**:
   ```bash
   # Test corrupted magic rejection
   python3 -c "d = open('build/INVADERS.PRG', 'rb').read(); open('build/corrupt.prg', 'wb').write(b'BAD!' + d[4:])"
   python3 tools/pack_prg.py --verify build/corrupt.prg
   # Expected result: Exits 1 with "Verification FAILED: Invalid magic"
   rm -f build/corrupt.prg
   ```

5. **Memory Layout Inspection**:
   ```bash
   grep -E '^(ZEROPAGE|BSS|CODE)' build/invaders.map
   ```
   *Expected result*: `ZEROPAGE` starts at `000000`, size `0000A3` <= `0000FF`. `BSS` starts at `000400`, size `000107`. `CODE` starts at `000800`, size `000A49`.
