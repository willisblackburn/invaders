# Design

## Context

See `proposal.md` for motivation. On VC83 hardware (and in `vc83_sim`), programs launched via `EXEC` inherit live VCGA (`$B0000–$B01FF`, mapped at `$D000–$D1FF` when `BANK_SELECT_D = $B0`) and VCSS (`$C0000–$C00FF`, mapped at `$C000–$C0FF` when `BANK_SELECT_C = $C0`) register contents from previously executed programs or BASIC.

Hardware register inventory from `vc83computer/rtl/wb_vcga_control.v` and `vc83computer/doc/vcss_quick_start.md`:
- **VCGA Layers (`$D000–$D07F`)**: 4 layers × 32-byte slots; bytes `+0..+19` are writable (`+18..+19` is `L_ATTR_OFFSET`, currently missing from `src/vc83/vcga.inc`). Bytes `+20..+31` are unused/ignored on write.
- **VCGA Globals (`$D080–$D08A`)**: `$D080` (`BG_PALETTE`), `$D081` (`BG_COLOR`), `$D082–$D084` (read-only `FRAME_CNT`), `$D085` (`SPRITE_LAYER`), `$D086` (`SPRITE_MELD`), `$D087` (`IRQ_CTRL`), `$D088` (`IRQ_STATUS`, W1C bit 0), `$D089–$D08A` (`IRQ_LINE`).
- **VCGA Sprites (`$D100–$D1FF`)**: 32 sprites × 8 bytes (`+0..+7`: `S_X`, `S_Y`, `S_TILE`, `S_ATTR`, `S_FLAGS`, `S_COLOR_SHIFT`).
- **VCGA Palettes (`$D800–$DFFF`)**: 4 palettes × 512 bytes = 2048 bytes (already completely written in `graphics_init`).
- **VCSS Globals (`$C000–$C00D`)**: `$C000–$C001` (`MASTER_LEFT/RIGHT`), `$C002` (`INT_ENABLE`), `$C003` (`INT_STATUS`, W1C bits `3:0`), `$C004–$C007` (`MOD_CTRL1..4`), `$C008–$C00D` (`LFO1/LFO2`). (`$C00E–$C00F` are read-only voice status masks.)
- **VCSS Voices (`$C040–$C07F`)**: 8 voices × 8 bytes (`+0..+5` writable; `+6` read-only status; `+7` unused). Already zeroed in `@init_voice_loop` before per-voice configuration.
- **VCSS Timbres (`$C080–$C0FF`)**: 4 timbres × 32 bytes = 128 bytes. Already completely written in `@load_timbres_loop`.

## Goals / Non-Goals

**Goals:**
- Guarantee zero leaked VCGA or VCSS register state from prior programs on boot, regardless of what registers a previous program configured.
- Keep `graphics_init` and `sound_init` compact and idiomatic 65C02 assembly with minimal code size growth.
- Verify complete register initialization in `sim65` unit tests by poisoning the full VCGA (`$D000–$D1FF`) and VCSS (`$C000–$C0FF`) register pages with non-zero bytes before calling `graphics_init` / `sound_init`.

**Non-Goals:**
- Changing AC6502 hardware initialization (AC6502 does not have VCGA or VCSS).
- Changing `hal_exit_to_system` behavior (BASIC's own startup handles post-exit display setup).

## Decisions

### 1. Bulk-Zero VCGA Control & Sprite Pages Upfront in `graphics_init`
- **Choice**: At the start of `graphics_init` (immediately after setting `BANK_SELECT_D = #BANK_VCGA`), run two small 65C02 zeroing loops:
  1. Zero `$D000–$D08A` (all 4 layer slots `$D000–$D07F` including `L_ATTR_OFFSET` and `L_MODE = 0`, plus global registers `$D080–$D08A` — writes to read-only `$D082–$D084` are harmlessly ignored by hardware, and `$D088` is then explicitly written with `#1` to W1C-clear any pending raster IRQ).
  2. Zero `$D100–$D1FF` (all 256 bytes of Sprite 0..31 control registers, clearing `S_X`, `S_Y`, `S_TILE`, `S_ATTR`, `S_FLAGS`, and `S_COLOR_SHIFT` for every sprite).
  Then explicitly write all active global, layer, and sprite configuration values on top of the clean slate (including setting `L_ATTR_OFFSET = 0` via the upfront zeroing and `VCGA_IRQ_STATUS = #$01` to clear any latched raster IRQ).
- **Rationale**: Zeroing the entire `$D000–$D08A` and `$D100–$D1FF` ranges first takes ~25 bytes of code and guarantees that no future or currently unused layer, unused sprite (`28..31`), melded child sprite (`1..3`, `5..7`, `13..15`, etc.), or missile register (`S_X`, `S_Y`, `S_COLOR_SHIFT` on Sprites `8..11`) can ever retain stale bytes. It also lets us remove the now-redundant `@disable_sprites` loop for Sprites `28..31` and redundant `stz` calls on zero-valued fields if desired, while keeping explicit comments documenting every initialized register.
- **Alternatives considered**:
  - Manually adding `stz` instructions for every missing register field (4 × 2 `L_ATTR_OFFSET` bytes + 4 × 5 missile bytes + 12 explosion child slots × 7 bytes + 4 unused sprites × 7 bytes + 4 global IRQ bytes): much larger code size, easy to miss a byte, and harder to audit.

### 2. Explicit `VCGA_IRQ_STATUS` W1C Clear After Disabling `VCGA_IRQ_CTRL`
- **Choice**: Clear `VCGA_IRQ_CTRL` (`$D087`) to `0` first, then write `#$01` to `VCGA_IRQ_STATUS` (`$D088`) to acknowledge any previously latched raster interrupt, and zero `VCGA_IRQ_LINE` (`$D089–$D08A`).
- **Rationale**: In `wb_vcga_control.v`, `irq_status` is a write-1-to-clear flip-flop (`if (line_irq && irq_enable) irq_status <= 1; else if (irq_status_w1c) irq_status <= 0;`). Writing `0` does *not* clear a pending latch; writing `1` after `irq_enable = 0` guarantees `irq_status` is cleared and cannot re-latch.

### 3. Explicit VCSS Global Register Initialization in `sound_init`
- **Choice**: In `sound_init`, right after setting `VCSS_MASTER_LEFT` and `VCSS_MASTER_RIGHT`:
  - `stz VCSS_INT_ENABLE` (`$C002 = 0`)
  - `lda #$0F` / `sta VCSS_INT_STATUS` (`$C003 = $0F`, W1C bits `3:0` for Voice 0/1 phase crossings)
  - `stz VCSS_MOD_CTRL1`, `stz VCSS_MOD_CTRL2`, `stz VCSS_MOD_CTRL3`, `stz VCSS_MOD_CTRL4` (`$C004–$C007 = 0`)
- **Rationale**: Completes initialization of all 14 writable bytes in `$C000–$C00D` (`$C00E–$C00F` are read-only), matching the W1C semantics of `VCSS_INT_STATUS`.

### 4. Unit Testing VCGA & VCSS Register Initialization Under `sim65`
- **Choice**:
  - Export `_graphics_init` in `tests/c_wrappers.s` and declare `graphics_init()` in `tests/test.h`.
  - In `tests/sound_test.c`, poison `$C000–$C0FF` with `$AA` before calling `sound_init()` and assert every writable global, voice, and timbre register has its expected value (including `$C002 = 0`, `$C003 = $0F`, `$C004..$C007 = 0`).
  - Add a dedicated unit test in `tests/` (or extend an existing graphics/init test registered in `tests/Makefile`) that poisons `$D000–$D1FF` with `$A5` before calling `graphics_init()`, and asserts every writable VCGA layer register (`L0..L3`, `+0..+19`), global register (`$D080..$D08A`), and sprite register (`$D100..$D1FF`, specifically including `S_COLOR_SHIFT = 0` on Sprites `0..31` and `S_FLAGS = 0` on unused Sprites `28..31`).
- **Rationale**: In `sim65`, `$C000–$C0FF` and `$D000–$D1FF` are plain RAM, so poisoning them with non-zero bytes before calling `sound_init()` / `graphics_init()` catches any missed byte immediately. (Note: `graphics_init` calls `draw_string_l0`, `shields_init`, `graphics_clear_layer2`, `generate_procedural_starfield`, and `graphics_init_invaders`, which write to Bus Accelerator ZP registers `$04–$1F` and `$A000–$AFFF`; all of those are already safe under `sim65` as used by existing tests, though we should verify `graphics_init()` runs cleanly without overflowing `sim65` memory.)

## Risks / Trade-offs

- **[`graphics_init()` in `sim65` touches `$D800–$DFFF` Palette RAM]** → In `tests/sim6502.cfg`, `MAIN` is capped below `$9FF0` and `$D000–$DFFF` is outside `MAIN`/`STACK`, so writing `$D000–$DFFF` is safe in `sim65` as long as nothing in the test harness maps code/data there (OS stubs are at `$E000`).
- **[Writing `$01` to `VCGA_IRQ_STATUS` and `$0F` to `VCSS_INT_STATUS` in `sim65`]** → In `sim65` (plain RAM), reading back `$D088` sees `$01` and `$C003` sees `$0F` (proving the W1C write occurred), whereas on real hardware/VC83 simulator the W1C latch clears to `0`. Unit test assertions should explicitly expect the W1C clear value written by the driver (`$01` / `$0F`).
