# Milestone 1 Implementation Report: Build System, Packaging, & Project Skeleton

**Agent**: `m1_worker_1` (teamwork_preview_worker)  
**Role**: Implementer / QA / Specialist  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_worker_1`  
**Date**: 2026-10-16  

---

## 1. Executive Summary

Milestone 1 establishes the complete build system, executable packaging pipeline, SD card disk image generation, include architecture, top-level assembly translation unit, and 11 stub game modules for the VC83 Space Invaders game (`INVADERS.PRG`).

All deliverables specified in the dispatch instructions and `PROJECT.md` have been implemented cleanly, genuinely, and tested with zero warnings and zero errors.

---

## 2. Deliverables & Implementation Summary

### 2.1 Linker Configuration (`invaders.cfg`)
- Configured for `ca65`/`ld65` targeting the 65C02 CPU.
- Defines memory areas:
  - `ZEROPAGE`: `$0000`–`$00FF` (full 256-byte page, reserving hardware registers at `$00`–`$1F` and OS API scratch at `$20`–`$38`).
  - `BSS_RAM`: `$0400`–`$07FF` (1,024 bytes for high score tables, fleet grid, collision masks, and starfield buffers).
  - `MAIN`: `%S` (`$0800`) up to `$A000` (Window A boundary, giving 38 KB for program code, constant tables, and data).
- Segments: `ZEROPAGE` (`zp`), `BSS` (`bss`), `CODE` (`ro`), `RODATA` (`ro`), `DATA` (`rw`).

### 2.2 Multi-Segment Executable Packager (`tools/pack_prg.py`)
- Formats executable files strictly according to the VC83 OS `EXEC` loader contract:
  - 4-byte magic: `"VC83"` (`$56 $43 $38 $33`).
  - 2-byte execution entry point: `$0800` (little-endian).
  - Contiguous 5-byte segment headers: `[2B offset][1B segment][2B length][payload]`.
- Segments packaged for Space Invaders:
  - Segment 0: Code & Main Logic -> Bus `$00:$0800` (Physical `$00800`).
  - Segment 1: Custom Arcade Font & Lives Icons -> Bus `$A2:$0000` (Tile RAM Bank 2, Physical `$A2000`).
  - Segment 2: Invaders & Sprite Tiles -> Bus `$A3:$0000` (Tile RAM Bank 3, Physical `$A3000`).
  - Segment 3: VCGA Palette RAM -> Bus `$B0:$0800` (Physical `$B0800`).
- Features:
  - Pack mode: `-o`, `--entry`, `--code`, `--font`, `--tiles`, `--palettes`, and `--segment SEG:OFF:FILE`.
  - Inspection mode: `--inspect FILE` displays segment details and 20-bit physical address map.
  - Verification mode: `--verify FILE` programmatically verifies header magic, entry point, segment boundaries, non-truncation, and total byte count.

### 2.3 High Score Table Generator & Inspector (`tools/generate_score_dat.py`)
- Generates exact 50-byte binary file `INVSCORE.DAT` (10 entries × 5 bytes).
- Each entry: 3 uppercase ASCII initials + 16-bit little-endian integer score.
- Default seeded table:
  1. `WBB` with 10,000 points (`$57 $42 $42 $10 $27`)
  2. `AAA` (9,000 pts)
  3. `BBB` (8,000 pts)
  4. `CCC` (7,000 pts)
  5. `DDD` (6,000 pts)
  6. `EEE` (5,000 pts)
  7. `FFF` (4,000 pts)
  8. `GGG` (3,000 pts)
  9. `HHH` (2,000 pts)
  10. `III` (1,000 pts)
- Supports `--inspect` for table visualization and integrity validation.

### 2.4 System & Hardware Include Files (`src/*.inc`)
- `src/config.inc`: Banking selections (`$81`, `$A2`, `$A3`, `$C0`, `$B0`, `$E0`), display geometry (640×400 centered at X=40, Y=40, 2X stretch), layer word addresses/strides, sprite IDs, and gameplay tuning constants.
- `src/os.inc`: Banking registers (`$00`–`$03`), OS zero-page arguments (`$20`–`$38`), OS kernel API vectors (`$E003`–`$E02A`), file modes, error codes, and hardware keyboard registers (`$D080`–`$D08F` via Window D) with keycodes.
- `src/vcga.inc`: VCGA base `$D000`, 4 layer registers and relative field offsets, modes, stretch masks, global registers (`$D080`–`$D087`), sprite registers (`$D100`–`$D1FF`), sprite melding mask, and Palette RAM (`$D800`–`$DFFF`).
- `src/vcss.inc`: VCSS base `$C000`, global registers, 8 voice channel slices, 4 timbre parameter blocks, modulation matrix constants, and pre-calculated note pitch equates.
- `src/accel.inc`: Bus Accelerator zero-page coprocessor registers (`$04`–`$1F`), color depth modes (`MODE_4BPP = $01`), and assembly helper macros (`set_dst_ptr`, `set_src_ptr`).

### 2.5 Top-Level Translation Unit (`src/invaders.s`)
- Targets 65C02 CPU (`.setcpu "65C02"`).
- Single translation unit model concatenating all modules via `.include`.
- Allocates zero-page memory (`.segment "ZEROPAGE"`):
  - Hardware & OS reserved (`$00`–`$38`).
  - Game variables (`$39`–`$C7`): scratch pointers, game state, player tank, player missile, invader fleet formation engine, invader missiles (up to 3), mystery UFO, audio sequencer, shield scratch, and high score input.
- Allocates BSS buffers (`.segment "BSS"` at `$0400`–`$07FF`):
  - `hiscore_table` (50 bytes)
  - `invader_alive_grid` (55 bytes), `invader_pos_x` (55 bytes), `invader_pos_y` (55 bytes)
  - `crater_masks` (32 bytes)
  - `star_phase_offsets` (16 bytes)
- System bootstrap entry point (`start:` at `$0800`):
  - `sei`, `cld`, `ldx #$FF`, `txs`
  - Banking windows configuration:
    - Window A (`$A000`–`$AFFF`): `BANK_SHIELDS = $81`
    - Window C (`$C000`–`$CFFF`): `BANK_VCSS = $C0`
    - Window D (`$D000`–`$DFFF`): `BANK_VCGA = $B0`
  - Accelerator configuration: `MODE_4BPP`
  - Control handoff: `jmp game_boot`

### 2.6 Eleven Stub Modules in `src/`
1. `src/graphics.s`: `graphics_init`, `graphics_update_starfield`, `blit_invader`, `graphics_clear_layer2`, `update_player_sprite`, `update_ufo_sprite`, `update_missile_sprites`.
2. `src/artwork.s`: `artwork_init`, RGB555 palette tables (`palette_0_data` .. `palette_3_data`).
3. `src/sound.s`: `sound_init`, `sound_tick`, `sfx_play_march`, `sfx_play_laser`, `sfx_start_ufo`, `sfx_stop_ufo`, `sfx_play_invader_explosion`, `sfx_play_tank_explosion`.
4. `src/invaders_engine.s`: `invaders_init`, `invaders_step_one`, `invaders_check_low`, `invaders_kill`.
5. `src/player.s`: `player_init`, `player_read_controls`, `player_move_left`, `player_move_right`, `player_kill`.
6. `src/missiles.s`: `missiles_init`, `player_missile_fire`, `missiles_update`, `player_missile_remove`, `invader_missile_remove`.
7. `src/shields.s`: `shields_init`, `shield_check_collision`, `shield_erode_crater`.
8. `src/collisions.s`: `collisions_check_all`, `collision_player_missile_vs_shields`, `collision_player_missile_vs_invaders`, `collision_player_missile_vs_ufo`, `collision_invader_missiles_vs_shields`, `collision_invader_missiles_vs_player`, `collision_missile_vs_missile`.
9. `src/highscore.s`: `highscore_init`, `highscore_load`, `highscore_save`, `highscore_check`, `highscore_insert`, `highscore_enter_initials`.
10. `src/title.s`: `title_screen_init`, `title_screen_update`.
11. `src/game.s`: `game_boot`, `game_main_loop`, `game_start_new`, `game_next_wave`.

### 2.7 Top-Level `Makefile`
- Primary targets: `all`, `prg`, `disk`, `clean`.
- Compiles `src/invaders.s` with `ca65` and `ld65` against `invaders.cfg`.
- Packages `build/INVADERS.PRG` with `tools/pack_prg.py` and runs verification.
- Generates `build/INVSCORE.DAT` via `tools/generate_score_dat.py`.
- Formats 64MB FAT32 `build/sd.img` (`mformat -C -F -R 32 -T 131072 -i $@ ::`) and copies `INVADERS.PRG` and `INVSCORE.DAT` via `mcopy`.
- Supports automatic header dependency tracking (`.d` files).

---

## 3. Verification & Validation Evidence

### 3.1 Build Output (`make clean && make`)
```
$ make clean && make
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

### 3.2 PRG Binary Inspection (`tools/pack_prg.py --inspect build/INVADERS.PRG`)
```
$ python3 tools/pack_prg.py --inspect build/INVADERS.PRG
Inspecting VC83 PRG: build/INVADERS.PRG (11363 bytes)
Magic:       VC83
Entry Point: $0800
---------------------------------------------------------------------------
#   Bus Seg:Offset   Phys Addr    Length     File Range     
---------------------------------------------------------------------------
0   $00:$0800         $00800       2633       11..2643       
1   $A2:$0000         $A2000       4096       2649..6744     
2   $A3:$0000         $A3000       4096       6750..10845    
3   $B0:$0800         $B0800       512        10851..11362   
---------------------------------------------------------------------------
Validation successful: 4 segments, 100% valid OS EXEC format.
```

### 3.3 High Score Table Inspection (`tools/generate_score_dat.py --inspect build/INVSCORE.DAT`)
```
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

### 3.4 SD Image Contents (`mdir -i build/sd.img ::`)
```
$ mdir -i build/sd.img ::
 Volume in drive : has no label
 Volume Serial Number is 1F3C-A4E2
Directory for ::/

INVADERS PRG     11363 2026-10-16  13:54  INVADERS.PRG_
INVSCORE DAT        50 2026-10-16  13:54  INVSCORE.DAT
        2 files              11 413 bytes
                         66 046 464 bytes free
```

---

## 4. Status

Milestone 1 is complete. All files build cleanly and pass verification. Ready for Milestone 2 (Graphics Engine & Custom Artwork) and Milestone 3 (VCSS Sound Synthesizer & Audio Engine) workers.
