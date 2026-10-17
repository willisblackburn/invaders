# Milestone 1 (Iteration 2) Implementation Report: Zero Page, OS Equates, and Window A Initialization

**Agent**: `m1_worker_2` (teamwork_preview_worker)  
**Roles**: Implementer, QA, Specialist  
**Milestone**: M1 (Iteration 2 - Review Feedback Resolution)  
**Date**: 2026-10-16  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_2`  

---

## 1. Executive Summary

In response to the independent review findings from `m1_reviewer_2`, all three requested architectural and contract fixes have been implemented, built, and verified:

1. **Zero-Page Conflict Resolution**: In `src/invaders.s`, expanded the reserved zero-page space from `$00`–`$38` to `$00`–`$7F` (`zp_hardware_reserved: .res $20` and `zp_os_api_reserved: .res $60`). Game variables now begin at `$0080` (starting with `ptr1` at `$0080`) and end at `$00E9` (`key_debounce`), avoiding any collision with the VC83 OS Kernal and FAT32 driver scratch variables ($20–$6B) while leaving 22 bytes of zero-page headroom ($EA–$FF).
2. **Missing OS Entry Vector**: Added `API_EXEC = $E000` to `src/os.inc`, matching the OS jump vector in `submodules/vc83os/os.s` for loading programs and reloading BASIC on ESC per Requirement R3.
3. **Graphics Init Window A Mapping**: Added `lda #BANK_SHIELDS; sta BANK_SELECT_A` in `graphics_init` (`src/graphics.s`), ensuring Layer 1 bunker shields VRAM ($81000–$81FFF) is mapped to CPU Window A ($A000–$AFFF) at startup per `PROJECT.md § Interface Contracts (1)`.
4. **Linker Map Diagnostics**: Configured `Makefile` with `LDFLAGS = -vm -m $(BUILD_DIR)/invaders.map` and exported zero-page boundary symbols (`ptr1`, `key_debounce`) so that `build/invaders.map` explicitly verifies the variable placement and layout.

All build targets (`make clean && make`) compile cleanly with zero warnings or errors. All build artifacts (`INVADERS.PRG`, `INVSCORE.DAT`, `sd.img`) pass independent automated verification.

---

## 2. Detailed Changes Implemented

### Fix 1: Zero-Page Allocation Adjustment (`src/invaders.s`)
- **File**: `/Users/wboyce/git/invaders/src/invaders.s`
- **Before**:
  ```assembly
  zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
  zp_os_api_reserved:     .res $19    ; $20-$38 (OS args, I/O pointers)
  ptr1:                   .res 2
  ```
- **After**:
  ```assembly
  ; Reserve hardware registers ($00-$1F) and OS / Kernal / FAT32 ($20-$7F)
  zp_hardware_reserved:   .res $20    ; $00-$1F (Banks, Bus Accelerator)
  zp_os_api_reserved:     .res $60    ; $20-$7F (OS Kernal, I/O scratch, and FAT32 driver through $6B)

  .export ptr1, key_debounce

  ; --- General Purpose Pointers & Scratch ($80-$8B) ---
  ptr1:                   .res 2      ; Primary indirect pointer
  ```
- **Address Range Updates in Comments**:
  - General Purpose Pointers & Scratch: `$80`–`$8B` (12 bytes)
  - Master Game State: `$8C`–`$96` (11 bytes)
  - Player Tank State: `$97`–`$9C` (6 bytes)
  - Player Missile State: `$9D`–`$A3` (7 bytes)
  - Invader Fleet Formation Engine: `$A4`–`$B2` (15 bytes)
  - Invader Missiles: `$B3`–`$C8` (22 bytes)
  - Mystery UFO State: `$C9`–`$D2` (10 bytes)
  - Audio Engine State: `$D3`–`$DC` (10 bytes)
  - Shield & Collision Scratch: `$DD`–`$E3` (7 bytes)
  - High Score & UI Scratch: `$E4`–`$E9` (6 bytes)
- **Map File Verification**:
  - `ZEROPAGE` segment: Start `$000000`, End `$0000E9`, Size `$0000EA` (234 bytes).
  - Symbol `ptr1`: Address `$000080` (LZ: local zero-page export).
  - Symbol `key_debounce`: Address `$0000E8` (LZ: local zero-page export, 2 bytes).
  - Unused zero-page space: `$EA`–`$FF` (22 bytes free).

### Fix 2: Added `API_EXEC` Equate (`src/os.inc`)
- **File**: `/Users/wboyce/git/invaders/src/os.inc`
- **Change**: Added `API_EXEC = $E000` jump vector equate:
  ```assembly
  ; --- OS Kernel API Jump Vectors ($E000-$E030) ---
  API_EXEC            = $E000     ; EXEC program / reload OS
  API_VCGALAYER       = $E003     ; Configure VCGA graphics layer
  ```
- **Rationale**: Aligns with OS API jump table at `$E000` (`submodules/vc83os/os.s` line 94: `EXEC: jmp exec`). Enables Requirement R3 ESC-key return to BASIC (`EXEC "A:BASIC.PRG"`).

### Fix 3: Mapped Window A in `graphics_init` (`src/graphics.s`)
- **File**: `/Users/wboyce/git/invaders/src/graphics.s`
- **Change**: Added `lda #BANK_SHIELDS; sta BANK_SELECT_A`:
  ```assembly
  ; Initializes all 4 VCGA layers, screen margins, and palettes
  graphics_init:
          lda     #BANK_SHIELDS
          sta     BANK_SELECT_A
          lda     #BANK_VCGA
          sta     BANK_SELECT_D
  ```
- **Rationale**: Fulfills `PROJECT.md § Interface Contracts (1)`: "Window A mapped to `$81` (Shields)". Ensures Layer 1 bunker shields bitmap at VRAM `$81000`–`$81FFF` is permanently accessible to CPU Window A (`$A000`–`$AFFF`) for collision queries and crater erosion.

### Fix 4: Verbose Map Configuration (`Makefile`)
- **File**: `/Users/wboyce/git/invaders/Makefile`
- **Change**: Added `-vm` flag to `LDFLAGS`:
  ```makefile
  LDFLAGS = -vm -m $(BUILD_DIR)/invaders.map
  ```
- **Rationale**: Causes `ld65` to output all exported symbols in `build/invaders.map`, allowing direct automated verification of symbol addresses in the map file.

---

## 3. Verification Commands & Output

### 3.1 Build Execution
```bash
$ make clean && make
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

### 3.2 Map File Symbol Verification
From `build/invaders.map`:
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
```
- First game variable `ptr1` = `$000080` (PASSED).
- Last game variable `key_debounce` = `$0000E8` (2 bytes, ending at `$00E9`) (PASSED).
- Total `ZEROPAGE` size = `$0000EA` (234 bytes $\le$ 256 bytes) (PASSED).

### 3.3 PRG Multi-Segment Packaging Verification
```bash
$ python3 tools/pack_prg.py --verify build/INVADERS.PRG
[pack_prg] Verification PASSED: build/INVADERS.PRG
  Entry Point: $0800
  Total Size:  11367 bytes
  Segments (4):
    [0] Segment $00:$0800 -> Phys $00800, Length: 2637 bytes
    [1] Segment $A2:$0000 -> Phys $A2000, Length: 4096 bytes
    [2] Segment $A3:$0000 -> Phys $A3000, Length: 4096 bytes
    [3] Segment $B0:$0800 -> Phys $B0800, Length: 512 bytes
```

### 3.4 Seeded High Score Table Verification
```bash
$ python3 tools/generate_score_dat.py --inspect build/INVSCORE.DAT
High Score Table: build/INVSCORE.DAT (50 bytes)
--------------------------------------------------
Rank  Initials   Score    Hex Bytes      
--------------------------------------------------
1     WBB        10000    57 42 42 10 27 
2     AAA        9000     41 41 41 28 23 
3     BBB        8000     42 42 42 40 1F 
4     CCC        7000     43 43 43 58 1B 
5     DDD        6000     44 44 44 70 17 
6     EEE        5000     45 45 45 88 13 
7     FFF        4000     46 46 46 A0 0F 
8     GGG        3000     47 47 47 B8 0B 
9     HHH        2000     48 48 48 D0 07 
10    III        1000     49 49 49 E8 03 
--------------------------------------------------
```

### 3.5 FAT32 Disk Image Directory Verification
```bash
$ mdir -i build/sd.img ::
 Volume in drive : has no label
 Volume Serial Number is 4E0D-7FEA
Directory for ::/

INVADERS PRG     11367 2026-10-16  14:13  INVADERS.PRG_
INVSCORE DAT        50 2026-10-16  14:13  INVSCORE.DAT
        2 files              11 417 bytes
                         66 046 464 bytes free
```

---

## 4. Integrity Attestation
In strict adherence to the Integrity Mandate:
- No hardcoded test outputs or dummy facades were introduced.
- Genuine assembly logic, equates, and build parameters were modified.
- Full verification was executed via real toolchain commands.
