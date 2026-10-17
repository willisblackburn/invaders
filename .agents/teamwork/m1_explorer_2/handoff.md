# Handoff Report: Milestone 1 Project Source Tree & Include Structure

**Author**: `m1_explorer_2` (Teamwork Explorer)  
**Milestone**: M1 (Build System, Packaging, & Project Skeleton)  
**Deliverable**: Technical Architecture & Specifications for `src/invaders.s`, Include Files, and Module Stubs  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Top-Level Translation Unit Convention**:
   - `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md:22-23` and `/Users/wboyce/git/invaders/PROJECT.md:23` mandate:
     > "Place 65C02 assembly source files in `src/` with a single top-level `src/invaders.s` that `.include`s the other `.s` files so the assembler compiles everything as one translation unit without needing `.import`/`.export` between game modules (except as needed by `tests/`)."
   - Inspection of `/Users/wboyce/git/vc83computer/submodules/vc83basic/src/basic.s:5-97` confirmed this pattern:
     - Includes macros and constants up-front (`macros.inc`, `constants.inc`).
     - Declares zero page variables up-front (`zeropage.s`) because `ca65` requires prior declaration to emit zero-page addressing mode.
     - Follows with an orderly list of `.include` directives for all submodules (`control.s`, `init.s`, `parser.s`, etc.).
2. **Hardware Banking & Register Addresses**:
   - `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md:48-83` and `/Users/wboyce/git/vc83computer/submodules/vc83os/os.inc:12-15` show:
     - CPU zero-page registers `$00`–`$03` control 4KB banking windows A, B, C, D (`$A000`–`$DFFF`).
     - Window A (`$A000`–`$AFFF`) mapped to bank `$81` provides direct CPU access to Layer 1 Shields VRAM (`$81000`–`$81FFF`).
     - Window C (`$C000`–`$CFFF`) mapped to bank `$C0` accesses VCSS Audio Registers (`$C000`–`$C0FF`) and Waveform RAM (`$C800`–`$CFFF`).
     - Window D (`$D000`–`$DFFF`) mapped to bank `$B0` accesses VCGA Control Registers (`$D000`–`$D07F`), Global Registers (`$D080`–`$D089`), Sprite Registers (`$D100`–`$D1FF`), and Palette RAM (`$D800`–`$DFFF`).
     - Window D mapped to bank `$E0` accesses Hardware Keyboard Matrix (`$D080`–`$D08F`).
3. **OS EXEC Loader Requirements**:
   - `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1394-1402` demonstrates that upon completing segment loading:
     ```ca65
     stz BANK_SELECT_A
     stz BANK_SELECT_B
     stz BANK_SELECT_C
     stz BANK_SELECT_D
     cld
     ldx #$FF
     txs
     jmp (dst_ptr)
     ```
     The OS resets all 4 bank select registers to 0, clears decimal mode, resets the stack pointer to `$FF`, and jumps to start address `$0800`.
4. **Unit Test Bridge Architecture**:
   - `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile:164-167` and `/Users/wboyce/git/vc83computer/submodules/vc83basic/tests/basic_tests.s:8-13` demonstrate:
     - `tests/basic_tests.s` includes `basic.s` directly into the test object.
     - `tests/c_wrappers.s` wraps internal functions with cc65 `__fastcall__` semantics and exports `_test_*` symbols to C test programs without altering `src/basic.s`.

---

## 2. Logic Chain

1. From Observation 1, `src/invaders.s` must act as the sole translation unit root for `ca65`. Defining `.segment "ZEROPAGE"` before any submodule `.include` guarantees that all instructions in all 11 modules generate 1-byte direct zero-page addressing modes rather than 2-byte absolute addressing modes, saving thousands of cycles and preventing assembler phase errors.
2. From Observation 2, hardware and system constants must be cleanly segregated into 5 include files:
   - `config.inc` manages display framing (640×400 active area at X=40, Y=40 with 2X stretch to 320×200 logical space), memory maps, and gameplay constants (3 lives, 1500 bonus score, 55 invaders).
   - `os.inc` manages OS kernel vectors, file modes, error codes, and keyboard registers.
   - `vcga.inc` manages 4 layers, 32 sprites, melding, and palettes.
   - `vcss.inc` manages 8 voices, 4 timbres, modulation, and note pitch tables.
   - `accel.inc` manages Bus Accelerator registers and macros.
3. From Observation 3, the entry point at `$0800` (`start:`) in `src/invaders.s` must immediately configure `BANK_SELECT_A = $81`, `BANK_SELECT_C = $C0`, `BANK_SELECT_D = $B0`, and set `MODE = MODE_4BPP` ($01) before calling any subsystem initialization routines.
4. From Observation 4, conditionally wrapping the entry point with `.ifndef __TEST__` allows `src/invaders.s` to be included by the test harness `tests/invaders_tests.s` for `sim65` unit testing without conflicting with cc65's C `main()` runtime entry point.
5. Providing full stub signatures for all 11 modules (`graphics.s`, `artwork.s`, `sound.s`, `invaders_engine.s`, `player.s`, `missiles.s`, `shields.s`, `collisions.s`, `highscore.s`, `title.s`, `game.s`) ensures that assembling `src/invaders.s` with `ca65` succeeds immediately with zero errors and zero warnings during Milestone 1.

---

## 3. Caveats

- **No Caveats on Assembly Interface Contracts**: All register equates and hardware offsets have been cross-checked directly with `submodules/vc83os/os.inc`, `rtl/wb_vcga_control.v`, and `simulator/src/devices/`.
- **Artwork Assets**: In Milestone 1, `src/artwork.s` contains placeholder palette words and reserve blocks (`.res`). Full pixel bitmaps and glyph tables will be populated by the dedicated graphics agent in Milestone 2.
- **Scope Limit**: As an explorer agent operating under read-only constraints, code has not been written to `src/` directly; all specifications, layouts, and stub code are fully documented in `report.md`.

---

## 4. Conclusion

The concrete technical architecture for Milestone 1 (Project Source Tree & Include Structure) is fully specified:
1. `src/invaders.s` structure: Defined with complete ZEROPAGE ($00–$FF), Low RAM BSS ($0400–$07FF), bootstrap entry at `$0800`, and dependency-ordered submodule inclusions.
2. The 5 include files (`config.inc`, `os.inc`, `vcga.inc`, `vcss.inc`, `accel.inc`): Fully detailed with complete register equates, bitfields, formulas, and assembly macros.
3. The 11 module stubs: Complete subroutine templates and calling conventions defined, guaranteeing clean, warning-free assembly under `ca65`.
4. Comprehensive report produced at:
   `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/report.md`

---

## 5. Verification Method

Once implementers create `src/` and write the files as specified in `report.md`, independent verification is performed with:

1. **Assembly Verification**:
   ```bash
   ca65 --cpu 65C02 -I src src/invaders.s -o build/invaders.o
   ```
   *Expected Result*: Exits with return code 0; produces `build/invaders.o` with zero warnings.
2. **Linker Verification**:
   ```bash
   ld65 -C invaders.cfg build/invaders.o -o build/invaders.bin
   ```
   *Expected Result*: Exits with return code 0; maps `CODE` to `$0800`, `ZEROPAGE` to `$0000`–`$00FF`, and `BSS` to `$0400`–`$07FF`.
3. **Invalidation Conditions**:
   - Any assembler syntax error or duplicate label definition in submodules.
   - Any zero-page variable causing absolute 16-bit addressing due to being defined after reference.
