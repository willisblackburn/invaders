# Handoff Report: Forensic Integrity Audit of Milestone 1 Iteration 2

**Agent**: `m1_auditor_2` (teamwork_preview_auditor)  
**Roles**: Critic, Specialist, Auditor  
**Milestone**: M1 (Iteration 2 Audit)  
**Handoff Type**: Hard (Audit Complete & Final Verdict Rendered)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_auditor_2`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Clean Build Toolchain Execution**:
   - `make clean && make` executed cleanly, exiting status 0.
   - Assembler: `ca65 --cpu 65c02 --create-dep build/invaders.d -I src -o build/invaders.o src/invaders.s`
   - Linker: `ld65 -C invaders.cfg -vm -m build/invaders.map -o build/invaders.bin build/invaders.o`
   - Output binary `build/invaders.bin` code size: `$A4D` (2,637 bytes) spanning `$0800` to `$124C`.

2. **Zero-Page Allocation and Memory Isolation**:
   - In `src/invaders.s` lines 22–26:
     ```assembly
     zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
     zp_os_api_reserved:     .res $60    ; $20-$7F (OS Kernal, I/O scratch, and FAT32 driver through $6B)

     .export ptr1, key_debounce
     ```
   - In `build/invaders.map`:
     ```
     Segment list:
     ZEROPAGE              000000  0000E9  0000EA  00001
     Exports list by value:
     ptr1                      000080  LZ    key_debounce              0000E8  LZ
     ```
   - Hardware ($00–$1F) and OS / FAT32 ($20–$7F) are reserved. Game variables occupy `$0080`–`$00E9` (106 bytes). `$EA`–`$FF` (22 bytes) are free.

3. **Disassembly of Banking Logic**:
   - Disassembly of `build/invaders.bin` via `da65` at `$0800`:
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
             jmp     L11F4       ; jmp game_boot
     ```
   - Disassembly of `graphics_init` at `$1019`:
     ```assembly
     L1019:  lda     #$81        ; BANK_SHIELDS -> Window A
             sta     $00
             lda     #$B0        ; BANK_VCGA -> Window D
             sta     $03
     ```
     Explicitly sets `BANK_SELECT_A = $81` (Shields VRAM) and `BANK_SELECT_D = $B0` (VCGA registers).

4. **OS Jump Table Equate**:
   - In `src/os.inc` line 27: `API_EXEC = $E000`. Matches `submodules/vc83os/os.s` line 94: `EXEC: jmp exec` at `$E000`.

5. **Multi-Segment PRG & Disk Artifacts**:
   - `build/INVADERS.PRG`: 11,367 bytes. Magic `VC83`, entry point `$0800`. Segment 0 is 2,637 bytes at `$00:$0800` matching `build/invaders.bin` byte-for-byte.
   - `build/INVSCORE.DAT`: 50 bytes (10 entries × 5 bytes). Rank 1 is `WBB` with 10,000 points (`0x2710`).
   - `build/sd.img`: 64MB FAT32 image. Files extracted from `sd.img` via `mcopy` match `build/` files byte-for-byte with identical SHA-256 hashes (`66d869...` and `4947f3...`).

6. **Absence of Pre-populated Artifacts & Facades**:
   - `find . -name '*.log' -o -name '*result*' -o -name '*output*'` returned empty.
   - `tools/pack_prg.py` and `tools/generate_score_dat.py` actively parse, serialize, and validate data, rejecting corrupt or truncated files during adversarial testing.

---

## 2. Logic Chain

1. **Resolution of OS FAT32 Scratch Collision**:
   The OS FAT32 driver actively writes to zero page addresses `$20`–`$6B`. In Iteration 1, game variables began at `$39`, causing collisions during FAT32 file operations. In Iteration 2, by allocating 96 bytes (`$60`) to `zp_os_api_reserved`, the total reserved space spans `$00`–`$7F`. The game engine variables start at `$80` (`ptr1`), leaving 20 bytes of margin past the end of OS scratch ($6B), and terminate at `$E9` (`key_debounce`), leaving 22 bytes of zero-page headroom. This completely eliminates any risk of memory corruption during file I/O operations.

2. **Self-Contained Banking Initialization**:
   `PROJECT.md § Interface Contracts (1)` mandates that `graphics_init` guarantees Window A is mapped to `$81` (Shields). Adding `lda #BANK_SHIELDS; sta BANK_SELECT_A` at the start of `graphics_init` ensures that any future standalone calls or reinitializations will restore Window A mapping properly. Disassembly proves the instructions are present and execute before any VCGA register writes.

3. **OS Vector Completeness**:
   The definition `API_EXEC = $E000` accurately reflects the OS kernal jump table at `$E000`. Downstream Title Screen logic (Milestone 5) can reliably jump or call `API_EXEC` to exit to BASIC when the player presses ESC.

4. **Multi-Segment Integrity**:
   Because Segment 0 of `build/INVADERS.PRG` byte-for-byte matches `build/invaders.bin`, the packaging script did not mutate or corrupt the machine code output from `ld65`.

5. **Adversarial Integrity**:
   Negative tests confirmed that `pack_prg.py` and `generate_score_dat.py` are genuine dynamic utilities and not static facades: corrupted magic, truncated headers, truncated segments, and non-50-byte score files are promptly caught and rejected.

---

## 3. Caveats

- **Graphic Asset Blobs**: As expected for Milestone 1, `font.bin`, `tiles.bin`, and `palettes.bin` are zero-filled placeholder payloads. The actual pixel art and custom 4bpp font are scheduled for implementation in Milestone 2.
- **Unit and E2E Tests**: Milestone 6 is dedicated to C unit test implementation under `sim65` and simulator automation under `vc83_sim`.

---

## 4. Conclusion

**Verdict: CLEAN**

Milestone 1 Iteration 2 is fully compliant with all architectural requirements, zero-page conventions, and integrity standards. No hardcoded test shortcuts, facades, or clobbered memory layouts were detected. Milestone 1 is verified and approved.

---

## 5. Verification Method

To reproduce and independently verify the audit findings:

1. **Rebuild Cleanly**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   ```
   *Expected outcome*: Exits 0, generates `build/INVADERS.PRG`, `build/INVSCORE.DAT`, and `build/sd.img`.

2. **Verify Zero-Page Symbols in Map File**:
   ```bash
   grep -E "ZEROPAGE|ptr1|key_debounce" build/invaders.map
   ```
   *Expected outcome*: `ptr1` at `000080`, `key_debounce` at `0000E8`, size `0000EA`.

3. **Verify Banking Instructions via Disassembly**:
   ```bash
   da65 --cpu 65c02 --start-addr 0x0800 build/invaders.bin | head -n 25
   da65 --cpu 65c02 --start-addr 0x0800 build/invaders.bin | grep -n -B 1 -A 5 "lda     #\$81"
   ```
   *Expected outcome*: Entry point ($0800) and `graphics_init` ($1019) both load `#$81` and store to `$00`.

4. **Verify PRG Structure & Matching**:
   ```bash
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   ```
   *Expected outcome*: `[pack_prg] Verification PASSED: build/INVADERS.PRG` with 4 segments and 11,367 bytes.

5. **Verify High Score Table & Disk Contents**:
   ```bash
   python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT
   mdir -i build/sd.img ::
   ```
   *Expected outcome*: Shows 50-byte table with `WBB` at Rank 1 (10,000 pts) and directory containing `INVADERS.PRG` and `INVSCORE.DAT`.
