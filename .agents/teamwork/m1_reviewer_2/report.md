# Milestone 1 Review & Adversarial Challenge Report: Assembly Architecture & Equates

**Reviewer**: `m1_reviewer_2` (teamwork_preview_reviewer)  
**Roles**: Reviewer (Quality & Verification), Critic (Adversarial Stress-Testing)  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Target Codebase**: `/Users/wboyce/git/invaders`  
**Date**: 2026-10-16  

---

## 1. Review Summary

**Verdict**: **`REQUEST_CHANGES`**

### Summary Rationale
The build system, packaging tools, linker script, and hardware include equates demonstrate high technical skill and fidelity to the hardware specifications. The build executes cleanly, `tools/pack_prg.py` formats the binary to the exact OS `EXEC` specification, `tools/generate_score_dat.py` outputs the exact 50-byte score file, `mformat`/`mcopy` create a valid FAT32 disk image, and all 11 game modules adhere to `PROJECT.md § Interface Contracts`.

However, adversarial memory analysis revealed a **Critical Zero-Page Collision**: `src/invaders.s` allocates game variables starting at `$39`, assuming the OS only uses `$20`–`$38`. Cross-verification with the authoritative OS source code and memory map (`submodules/vc83os/os.map`) proves that the OS FAT32 file system driver and I/O subsystem actively use Zero Page up to `$6B`. When Milestone 5 implements `highscore_load` or `highscore_save` to read/write `D:INVSCORE.DAT`, the OS FAT32 driver will overwrite game state variables ($39–$6B), causing catastrophic state corruption during gameplay and file access.

This must be corrected in Milestone 1 by reserving `$00`–`$7F` and placing game Zero Page variables at `$80`–`$FF` before downstream workers (M2–M5) write code referencing these addresses.

---

## 2. Findings

### [Critical] Finding 1: Zero Page Collision with VC83 OS Internal Variables ($39–$6B)
- **What**: `src/invaders.s` allocates game variables (`ptr1`, `ptr2`, `tmp1`, `tmp2`, `game_state`, `player_score`, `player_lives`, `invaders_alive_cnt`, `invader_cursor`, `invader_origin_x`, etc.) starting at address `$39`.
- **Where**: `src/invaders.s`, lines 22–71; `src/os.inc`, lines 11–25.
- **Why**: `m1_worker_1` reserved `$20`–`$38` based solely on public API argument equates (`arg1` through `io_len`). However, the VC83 OS Kernal (`submodules/vc83os/os.s`, `submodules/vc83os/fat32.s`, `submodules/vc83os/console_driver.s`) allocates internal driver scratch variables in `ZEROPAGE` spanning `$39` through `$6B`:
  - `os.s`: `open_dev_letter` ($39), `open_unit` ($3A), `open_drv_vectors` ($3B-$3C), `free_dev_slot` ($3D), `dst_ptr` ($3E-$3F), `io_count` ($40-$41), and layer calculation scratch ($42-$5A).
  - `fat32.s`: `fat32_clus` ($5B-$5E), `fat32_tmp` ($5F-$62), `fat32_buf_hi` ($63), `fat32_sec_in_clus` ($64), `fat32_write_val` ($65), `fat32_scan_clus` ($66-$69).
  - `console_driver.s`: `con_count` ($6A-$6B).
  Confirmed directly in `submodules/vc83os/os.map`:
  ```
  ZEROPAGE  000020  00006B  00004C  00001
  ```
  When the game calls OS file APIs (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`) to persist `D:INVSCORE.DAT`, the OS FAT32 driver will overwrite memory from `$39` to `$69`, destroying `ptr1`, `tmp1`, `game_state`, `player_score`, `invaders_alive_cnt`, `invader_cursor`, and `invader_origin_x`.
  In authoritative VC83 user programs (e.g. `submodules/vc83basic/targets/vc83_serial/vc83_serial.cfg`), user zero-page space starts at `$0080`:
  ```
  ZEROPAGE: file = "", start = $0080, size = $0080;
  ```
- **Suggestion**:
  In `src/invaders.s`, update the reservations to allocate `$00`–`$7F` for hardware ($00-$1F) and OS ($20-$7F):
  ```assembly
  zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
  zp_os_api_reserved:     .res $60    ; $20-$7F (OS args, FAT32 driver, I/O registers)
  ```
  Game variables will then occupy `$80`–`$E9` (106 bytes), safely within the 128 bytes of available space ($80-$FF) with 22 bytes remaining.

---

### [Minor] Finding 2: Missing `API_EXEC` Equate in `src/os.inc`
- **What**: Vector `$E000` is missing from `src/os.inc`.
- **Where**: `src/os.inc`, line 26 (`OS Kernel API Jump Vectors`).
- **Why**: Requirement R3 and `PROJECT.md § Feature 40` specify: "`ESC` on the Title screen reloads BASIC (`EXEC "A:BASIC.PRG"`)." In `submodules/vc83os/os.s` line 94:
  ```assembly
  EXEC:       jmp     exec            ; $E000
  ```
  Downstream workers implementing Title Screen logic in Milestone 5 need `API_EXEC = $E000` to invoke the loader.
- **Suggestion**: Add `API_EXEC = $E000` to `src/os.inc`.

---

### [Minor] Finding 3: `graphics_init` Window A Mapping Self-Containment
- **What**: `graphics_init` does not explicitly set `BANK_SELECT_A = BANK_SHIELDS`.
- **Where**: `src/graphics.s`, line 6.
- **Why**: `PROJECT.md § Interface Contracts (1)` states:
  > `graphics_init`: Sets up VCGA layers 0–3, active display window (X=40, Y=40, 640×400), loads palettes, generates starfield. Outputs: VCGA configured, Window A mapped to `$81` (Shields).
  While `start:` in `src/invaders.s` sets `BANK_SELECT_A`, `graphics_init` only maps `BANK_SELECT_D = BANK_VCGA`. If called standalone (e.g., during tests or state resets), Window A is not guaranteed to be mapped.
- **Suggestion**: Add `lda #BANK_SHIELDS; sta BANK_SELECT_A` at the beginning of `graphics_init`.

---

### [Minor] Finding 4: BSS Memory Allocation Comments vs Contiguous Placement
- **What**: Comments in `src/invaders.s` lines 122–130 specify aligned addresses (`$0440`, `$0480`, `$04C0`, `$0500`, `$0580`), but variables are packed contiguously starting at `$0400` (`$0400`, `$0432`, `$0469`, `$04A0`, etc.).
- **Where**: `src/invaders.s`, lines 118–131.
- **Why**: Contiguous packing is efficient and saves RAM, but misleading comment addresses may confuse developers writing assembly routines that assume aligned base addresses.
- **Suggestion**: Update comment addresses to reflect actual contiguous offsets or explicitly align if fixed offsets were intended.

---

## 3. Verified Claims

| # | Claim | Verification Method | Result | Notes |
|---|-------|---------------------|--------|-------|
| 1 | Toolchain builds cleanly with zero errors | Executed `make clean && make` in repo root | **PASS** | Exit code 0, all build targets succeed. |
| 2 | Multi-segment PRG packaging matches OS EXEC spec | Executed `python3 tools/pack_prg.py --verify build/INVADERS.PRG` and checked `submodules/vc83os/os.s:1321` | **PASS** | Magic `"VC83"`, entry `$0800`, 4 segments: Code (`$00:$0800`), Font (`$A2:$0000`), Tiles (`$A3:$0000`), Palettes (`$B0:$0800`). Matches loader byte-for-byte. |
| 3 | INVSCORE.DAT generates 50 bytes with WBB at #1 | Executed `python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT` | **PASS** | 50 bytes, 10 entries of 5 bytes each, entry 1: `WBB` (10,000 pts, `57 42 42 10 27`). |
| 4 | SD card image is valid 64MB FAT32 volume | Executed `mdir -i build/sd.img ::` | **PASS** | Contains `INVADERS.PRG` (11,363 bytes) and `INVSCORE.DAT` (50 bytes). |
| 5 | Bus Accelerator equates match hardware RTL | Checked `src/accel.inc` against `submodules/vc83os/os.inc` and `rtl/wb_address_expander.sv` | **PASS** | Registers `$04`–`$1F` and color depth modes match RTL 100%. |
| 6 | VCGA 2.0 equates match hardware spec | Checked `src/vcga.inc` against `doc/vcga.md` | **PASS** | Layer bases, relative offsets, stretch, sprite registers, and palette RAM offsets verified. |
| 7 | VCSS registers match hardware RTL | Checked `src/vcss.inc` against `rtl/wb_vcss_control.v` | **PASS** | Note: Google Doc had a typo swapping Velocity and Timbre; `src/vcss.inc` correctly matches the RTL implementation (+2 Timbre/Style, +3 Velocity/Trigger). |
| 8 | VCSS note pitch equates are mathematically accurate | Verified formula $(F / 192000) \times 1048576$ for all precalculated notes | **PASS** | All 11 notes (NOTE_G1..NOTE_A4) are accurate to nearest integer. |
| 9 | Hardware keyboard registers & scancodes match simulator | Checked `src/os.inc` against `simulator/src/devices/keyboard_device.cpp` | **PASS** | Registers `$D080`–`$D08F` and matrix formulas (`KBD_KEY_STATES + (code >> 3)`, `1 << (code & 7)`) verified. |
| 10 | VCGA Layer VRAM allocations do not overlap | Checked `src/config.inc` layer offsets and strides | **PASS** | L0 ($0000-$03E7), L1 ($1000-$19FF), L2 ($2000-$7EFF), L3 ($8000-$FD1F) are completely disjoint in 64KB VRAM. |
| 11 | 11 Stub modules conform to Interface Contracts | Inspected all 11 files in `src/` against `PROJECT.md § Interface Contracts` | **PASS** | All required function labels, parameters, and return signatures are present. |

---

## 4. Adversarial Stress-Testing & Attack Surface Analysis

### 4.1 Attack Scenario: FAT32 Write Operation During High Score Save
- **Scenario**: Player achieves a top-10 score. Game state machine transitions to `HISCORE_ENTER`, player enters initials, and `highscore_save` calls `API_OPEN`, `API_WRITE`, and `API_CLOSE` on `D:INVSCORE.DAT`.
- **Failure Mode**: The OS FAT32 write routine executes in ROM. As observed in `submodules/vc83os/fat32.s`, the cluster allocation and sector scan loops write active cluster numbers, temporary calculation buffers, and directory state into Zero Page locations `$5B`–`$69`. Under the current layout in `src/invaders.s`:
  - `$5B`: `p_missile_tile`
  - `$5C`: `p_missile_cooldown`
  - `$5D`: `invaders_alive_cnt` (corrupted!)
  - `$5E`: `invader_cursor` (corrupted!)
  - `$5F`–`$60`: `invader_dir`, `invader_edge_hit` (corrupted!)
  - `$61`–`$62`: `invader_origin_x` (corrupted!)
- **Impact**: Upon returning to the game or starting a new wave, the invader fleet cursor, alive count, and coordinates are completely corrupt, causing crashes or game freeze.
- **Defense**: Move all game zero-page variables to `$80`–`$FF`.

### 4.2 Attack Scenario: Bus Bank Multiplexing in Window D
- **Scenario**: During gameplay, the main loop calls `player_read_controls` to poll the keyboard matrix.
- **Analysis**: The keyboard matrix registers reside at physical `$E0080`–`$E008F` (Window D with `BANK_SELECT_D = $E0`), while VCGA registers reside at `$B0000`–`$B0FFF` (Window D with `BANK_SELECT_D = $B0`).
- **Verification**: Inspected `src/player.s`:
  ```assembly
  player_read_controls:
          lda     #BANK_KEYBOARD
          sta     BANK_SELECT_D
          ...
          lda     #BANK_VCGA
          sta     BANK_SELECT_D
          rts
  ```
  `player_read_controls` properly switches to `BANK_KEYBOARD`, reads the keys, and restores `BANK_VCGA` before returning. This is safe and prevents desynchronizing the graphics engine.

### 4.3 Attack Scenario: VBLANK Polling Livelock
- **Scenario**: The game loop polls `VCGA_FRAME_CNT` ($D087) to synchronize to 60 Hz VBLANK:
  ```assembly
  @vblank_wait:
          cmp     VCGA_FRAME_CNT
          beq     @vblank_wait
  ```
- **Analysis**: In `doc/vcga.md § 2.1`, `VCGA_FRAME_CNT` is an asynchronous 24-bit hardware counter incremented once per frame at vertical blank start. Reading the least-significant byte at `$D087` will reliably detect the frame advance. If interrupts are disabled (`sei` executed in `start:`), no IRQ can preempt this loop. The loop is sound and deterministic.

---

## 5. Required Actions for Approval

To achieve `APPROVE`, `m1_worker_1` needs to make the following targeted adjustments:

1. **Fix Zero Page Allocation in `src/invaders.s`**:
   - Change `zp_os_api_reserved: .res $19` to reserve `$20`–`$7F` (`.res $60`).
   - Allow game variables (`ptr1`, `game_state`, etc.) to start at `$80`.
   - Update `build/invaders.map` and verify total ZP size does not exceed `$0100`.
2. **Add `API_EXEC` to `src/os.inc`**:
   - Add `API_EXEC = $E000` to `src/os.inc`.
3. **Add Window A Mapping in `src/graphics.s`**:
   - Add `lda #BANK_SHIELDS; sta BANK_SELECT_A` in `graphics_init`.

Once these items are updated, Milestone 1 will be fully approved.
