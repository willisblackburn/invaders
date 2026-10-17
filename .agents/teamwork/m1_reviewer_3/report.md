# Milestone 1 (Iteration 2) Verification & Adversarial Review Report

**Reviewer**: `m1_reviewer_3` (teamwork_preview_reviewer)  
**Roles**: Reviewer (Quality & Verification), Critic (Adversarial Stress-Testing)  
**Milestone**: M1 (Iteration 2 Verification)  
**Target Codebase**: `/Users/wboyce/git/invaders`  
**Date**: 2026-10-16  

---

## 1. Review Summary

**Verdict**: **`APPROVE`**

### Summary Rationale
All three architectural issues flagged in Milestone 1 Iteration 1 have been resolved with high precision:
1. **Zero-Page Conflict**: `src/invaders.s` reserves `$00`–`$7F` (`zp_hardware_reserved: .res $20` and `zp_os_api_reserved: .res $60`), placing all game variables starting at `$0080` (`ptr1`). `build/invaders.map` confirms `ptr1` at `$000080` and `ZEROPAGE` spanning `$000000`–`$0000E9` (234 bytes), leaving 22 bytes of zero-page headroom ($EA–$FF) without colliding with OS Kernal/FAT32 driver variables ($20–$6B).
2. **Missing OS API Entry Vector**: `API_EXEC = $E000` is defined in `src/os.inc`, matching the VC83 OS entry vector at `$E000`.
3. **Window A Mapping**: `graphics_init` in `src/graphics.s` explicitly sets `BANK_SELECT_A = BANK_SHIELDS` ($81), ensuring Layer 1 bunker shields VRAM ($81000–$81FFF) is accessible via CPU Window A ($A000–$AFFF) upon initialization.
4. **Build & Integrity**: `make clean && make` compiles and links with zero warnings and zero errors. The multi-segment binary `INVADERS.PRG`, the FAT32 disk image `sd.img`, and the seeded score table `INVSCORE.DAT` pass automated validation. No integrity violations, facades, or test bypasses were detected.

---

## 2. Findings

### [Minor] Finding 1: Discrepancy in BSS Low-RAM Variable Alignment Comments
- **What**: In `src/invaders.s` lines 124–132, comments describe low-RAM variables as being at aligned addresses (`$0440`, `$0480`, `$04C0`, `$0500`, `$0580`), whereas the variables are actually packed contiguously (`invader_alive_grid` at `$0432`, `invader_pos_x` at `$0469`, `invader_pos_y` at `$04A0`, etc.).
- **Where**: `src/invaders.s`, lines 123–133.
- **Why**: While contiguous packing is valid and saves memory, developers implementing M2–M4 should rely on the symbol names rather than assuming hardcoded address offsets.
- **Suggestion**: In a future refactor, either align the arrays using `.align` if indexing tricks are intended, or update the comments to note that symbols are contiguously allocated. This does not block approval.

---

## 3. Verified Claims

| # | Claim | Verification Method | Result | Notes |
|---|-------|---------------------|--------|-------|
| 1 | Zero Page $00-$7F is reserved | Inspected `src/invaders.s` lines 22-24 (`zp_hardware_reserved: .res $20`, `zp_os_api_reserved: .res $60`) | **PASS** | Exactly 128 bytes ($00-$7F) reserved for HW & OS. |
| 2 | Game variables start at $0080 (`ptr1`) | Inspected `build/invaders.map` line 33 and 39 (`ptr1 000080 LZ`) | **PASS** | `ptr1` is exported at exact address `$000080`. |
| 3 | Total `ZEROPAGE` fits within $00FF | Inspected `build/invaders.map` line 17 (`ZEROPAGE 000000 0000E9 0000EA 00001`) | **PASS** | Size is 234 bytes ($EA), ending at `$00E9`; 22 bytes remain ($EA-$FF). |
| 4 | `API_EXEC = $E000` is defined in `src/os.inc` | Inspected `src/os.inc` line 27 | **PASS** | Matches `submodules/vc83os/os.s` line 94 (`EXEC: jmp exec`). |
| 5 | `graphics_init` sets `BANK_SELECT_A = BANK_SHIELDS` | Inspected `src/graphics.s` lines 7-8 (`lda #BANK_SHIELDS; sta BANK_SELECT_A`) | **PASS** | Maps Layer 1 Shields VRAM ($81000) to Window A ($A000-$AFFF). |
| 6 | `make clean && make` builds cleanly | Executed `make clean && make` in repo root | **PASS** | Exit code 0, 0 warnings, 0 errors. |
| 7 | Multi-segment packaging valid | Executed `python3 tools/pack_prg.py --verify build/INVADERS.PRG` | **PASS** | Magic `VC83`, Entry `$0800`, 4 segments (Code, Font, Tiles, Palettes). |
| 8 | Seeded high score table valid | Executed `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT` | **PASS** | 50 bytes, Rank 1: `WBB` (10,000 pts). |
| 9 | FAT32 SD disk image valid | Executed `mdir -i build/sd.img ::` | **PASS** | Contains `INVADERS.PRG` (11,367 bytes) and `INVSCORE.DAT` (50 bytes). |
| 10 | Integrity Check (no facades, dummy results, shortcuts) | Inspected all source, scripts, and build artifacts | **PASS** | Genuine assembly source, linker configuration, and packaging tools. |

---

## 4. Coverage Gaps

- **Placeholders for Graphics Blobs**: Font (4KB), Tiles (4KB), and Palettes (512B) are currently filled with zero bytes.
  - *Risk Level*: Low.
  - *Recommendation*: Accept risk; this is expected for Milestone 1. Milestone 2 is dedicated to custom artwork and font generation.
- **Unit and Integration Test Infrastructure**: `tests/` directory and test harnesses will be implemented in Milestone 6.
  - *Risk Level*: Low.
  - *Recommendation*: Accept risk; this aligns with the phased milestone roadmap.

---

## 5. Unverified Items

- None. All Milestone 1 deliverables and requested fixes have been directly verified.

---

## 6. Adversarial Challenge Report

### 6.1 Challenge Summary
**Overall risk assessment**: **LOW**

### 6.2 Challenges

#### [Low] Challenge 1: Zero-Page Exhaustion under Downstream Feature Growth
- **Assumption challenged**: 22 bytes of free zero-page space ($EA–$FF) is sufficient for future milestones.
- **Attack scenario**: Milestones 2 through 5 might add additional pointers, scratch registers, or timers directly to `ZEROPAGE`, overflowing past `$00FF` and failing link-time checks.
- **Blast radius**: Linker error during `ld65` compilation (`Memory area overflow`).
- **Mitigation**: Downstream workers must place non-time-critical variables in Low System RAM BSS (`$0400`–`$07FF`), where more than 750 bytes remain unused, reserving `ZEROPAGE` strictly for indirect pointers (`ptr1`, `ptr2`) and Bus Accelerator registers.

#### [Low] Challenge 2: FAT32 Directory Name Truncation
- **Assumption challenged**: `INVADERS.PRG` and `INVSCORE.DAT` conform to FAT32 8.3 filename conventions.
- **Attack scenario**: If filenames exceed 8 characters or have lower-case extensions, FAT drivers or retrocomputer OS loaders may fail to match the file or require VFAT LFN support.
- **Verification**: `INVADERS.PRG` is 8.3 (8 letters + 3 extension); `INVSCORE.DAT` is 8.3 (8 letters + 3 extension). Both match exact 8.3 short names.

### 6.3 Stress Test Results

| Scenario | Expected Behavior | Actual Behavior | Result |
|---|---|---|---|
| Full clean rebuild (`make clean && make`) | Complete recompilation and packaging with exit 0 | Clean build, code size 2,637 bytes, valid PRG and SD image | **PASS** |
| Zero Page bounds test | Segment ZEROPAGE size $\le$ 256 bytes | Size = 234 bytes, ends at $00E9 | **PASS** |
| Map file symbol presence | `ptr1` exported and visible in symbol map | `ptr1` at $000080 in `build/invaders.map` | **PASS** |
| OS vector check | `API_EXEC` equals $E000 | `API_EXEC = $E000` in `src/os.inc` | **PASS** |
| Window A initialization | `graphics_init` sets `BANK_SELECT_A` to `BANK_SHIELDS` | `lda #BANK_SHIELDS; sta BANK_SELECT_A` at function entry | **PASS** |
