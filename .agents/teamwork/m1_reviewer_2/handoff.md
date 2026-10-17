# Handoff Report: Milestone 1 Independent Review & Adversarial Challenge

**Agent**: `m1_reviewer_2` (teamwork_preview_reviewer)  
**Roles**: Reviewer, Adversarial Critic  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Handoff Type**: Hard (Review Complete)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_reviewer_2`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Independent Build Execution**:
   - Executed `make clean && make` in `/Users/wboyce/git/invaders`.
   - Result: Exited status 0. Built `build/invaders.bin` (2,633 bytes), `build/INVADERS.PRG` (11,363 bytes), `build/INVSCORE.DAT` (50 bytes), and `build/sd.img` (67,108,864 bytes).
2. **PRG Multi-Segment Packaging**:
   - `python3 tools/pack_prg.py --verify build/INVADERS.PRG`:
     ```
     [pack_prg] Verification PASSED: build/INVADERS.PRG
       Entry Point: $0800
       Total Size:  11363 bytes
       Segments (4):
         [0] Segment $00:$0800 -> Phys $00800, Length: 2633 bytes
         [1] Segment $A2:$0000 -> Phys $A2000, Length: 4096 bytes
         [2] Segment $A3:$0000 -> Phys $A3000, Length: 4096 bytes
         [3] Segment $B0:$0800 -> Phys $B0800, Length: 512 bytes
     ```
   - Inspected `submodules/vc83os/os.s` line 1321 (`exec:`): confirmed magic `"VC83"`, entry point `$0800`, and segment header format `[2B offset][1B segment][2B length]`.
3. **High Score Data Generation**:
   - `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT`: confirmed 50 bytes, 10 entries of 5 bytes each, with entry 1 `WBB` having score 10,000 (`$57 $42 $42 $10 $27`).
4. **FAT32 Disk Image**:
   - `mdir -i build/sd.img ::`: confirmed `INVADERS.PRG` (11,363 bytes) and `INVSCORE.DAT` (50 bytes) present in root directory.
5. **Zero-Page Allocations & OS Variables Conflict**:
   - In `src/invaders.s` lines 22–34:
     ```assembly
     zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
     zp_os_api_reserved:     .res $19    ; $20-$38 (OS args, I/O pointers)

     ; --- General Purpose Pointers & Scratch ($39-$44) ---
     ptr1:                   .res 2      ; Primary indirect pointer
     ...
     invaders_alive_cnt:     .res 1      ; starts at $5D
     ```
   - In `submodules/vc83os/os.map` line 18:
     ```
     ZEROPAGE  000020  00006B  00004C  00001
     ```
   - In `submodules/vc83os/os.s` lines 45–73: OS Kernal allocates zero-page scratch variables `open_dev_letter` ($39), `open_unit` ($3A), `open_drv_vectors` ($3B-$3C), `free_dev_slot` ($3D), `dst_ptr` ($3E-$3F), `io_count` ($40-$41), and layer geometry scratch ($42-$5A).
   - In `submodules/vc83os/fat32.s` lines 20–28: FAT32 driver allocates zero-page variables `fat32_clus` ($5B-$5E), `fat32_tmp` ($5F-$62), `fat32_buf_hi` ($63), `fat32_sec_in_clus` ($64), `fat32_write_val` ($65), `fat32_scan_clus` ($66-$69).
   - In `submodules/vc83basic/targets/vc83_serial/vc83_serial.cfg` line 13: standard user zero page starts at `$0080` (`ZEROPAGE: file = "", start = $0080, size = $0080;`).
6. **API Vector for EXEC**:
   - In `submodules/vc83os/os.s` line 94: `EXEC: jmp exec ; $E000`.
   - In `src/os.inc` line 26: vectors start at `$E003` (`API_VCGALAYER`); vector `$E000` is omitted.
7. **Graphics Init Window A**:
   - In `src/graphics.s` lines 6–8: sets `BANK_SELECT_D = BANK_VCGA` but does not set `BANK_SELECT_A = BANK_SHIELDS`, which is part of the `graphics_init` contract in `PROJECT.md § Interface Contracts (1)`.

---

## 2. Logic Chain

1. **Build and Packaging Fidelity (Observations §1, §2, §3, §4)**:
   The Makefile, packaging scripts, and linker scripts successfully produce functional, verifiable build artifacts. The packaging tool correctly implements the VC83 loader format. There are no integrity violations, fake test scripts, or facade implementations.
2. **Zero-Page Conflict and Blast Radius (Observation §5)**:
   `m1_worker_1` assumed that the OS only uses `$20`–`$38` based on public API equates. However, the OS Kernal and its FAT32 driver actively use Zero Page up to `$6B`. When Milestone 5 executes `highscore_load` or `highscore_save` via OS APIs (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`), the FAT32 driver will overwrite memory locations `$5B`–`$69`, clobbering game engine variables (`invaders_alive_cnt`, `invader_cursor`, `invader_origin_x`, etc.), and `os.s` will overwrite `$39`–`$41`, clobbering indirect pointers.
   Because game variables currently take 106 bytes ($6A bytes), reserving `$00`–`$7F` (128 bytes) leaves 128 bytes ($80–$FF), which comfortably accommodates all 106 bytes of game state with 22 bytes of headroom. This change must be made in Milestone 1 before downstream code is written.
3. **Missing Equates & Contract Edge Cases (Observations §6, §7)**:
   `API_EXEC = $E000` is required by Requirement R3 to reload BASIC on ESC. Adding it now prevents friction in M5. Adding `BANK_SELECT_A` initialization to `graphics_init` satisfies Interface Contract 1.

---

## 3. Caveats

- **Test Suite Deferral**: Unit tests under `sim65` and simulator automation tests are formally scheduled for Milestone 6. In Milestone 1, verification is limited to assembler/linker success, binary packaging validation, data format inspection, and static equates checking against hardware documentation and RTL.
- **Asset Placeholders**: Placeholder binary blobs (4KB font, 4KB tiles, 512B palettes) are zero-filled as intended for M1; actual pixel and font data will be populated in Milestone 2.

---

## 4. Conclusion

**Verdict: `REQUEST_CHANGES`**

Milestone 1 is well-architected and 95% complete. However, the Zero-Page overlap between the game variables ($39–$A2) and the OS FAT32 driver ($39–$6B) constitutes a Critical architectural flaw that will cause severe state corruption during high-score disk I/O. 

`m1_worker_1` must implement these three straightforward fixes:
1. Reserve `$00`–`$7F` in `src/invaders.s` so game variables start at `$80` (`.res $60` for `zp_os_api_reserved`).
2. Add `API_EXEC = $E000` to `src/os.inc`.
3. Add `lda #BANK_SHIELDS; sta BANK_SELECT_A` to `graphics_init` in `src/graphics.s`.

Once these changes are made, Milestone 1 will be ready for immediate `APPROVE`.

---

## 5. Verification Method

To independently verify the findings and any subsequent fixes:

1. **Verify OS Zero-Page Map**:
   ```bash
   grep -n "ZEROPAGE" /Users/wboyce/git/vc83computer/submodules/vc83os/os.map
   # Observe: ZEROPAGE starts at 000020 and ends at 00006B (size 00004C)
   ```
2. **Verify OS FAT32 Zero-Page Usage**:
   ```bash
   head -n 30 /Users/wboyce/git/vc83computer/submodules/vc83os/fat32.s
   # Observe: fat32_clus, fat32_tmp, fat32_scan_clus declared in .segment "ZEROPAGE"
   ```
3. **Verify Build After Fix**:
   ```bash
   cd /Users/wboyce/git/invaders
   make clean && make
   python3 tools/pack_prg.py --verify build/INVADERS.PRG
   python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT
   ```
   *Expected result*: Build succeeds with status 0, `build/invaders.map` shows `ZEROPAGE` size $\le \$0100$, and game variables begin at $\ge \$0080$.
