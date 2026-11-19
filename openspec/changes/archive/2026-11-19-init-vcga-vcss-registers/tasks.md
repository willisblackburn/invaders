# Tasks

## 1. Complete VCGA Register Initialization

- [x] 1.1 Add `L_ATTR_OFFSET = 18` to `src/vc83/vcga.inc` and update `graphics_init` in `src/vc83/graphics.s` to bulk-zero all layer/global registers (`$D000–$D08A`) and all 256 sprite register bytes (`$D100–$D1FF`), explicitly disable raster IRQs (`VCGA_IRQ_CTRL = 0`, `VCGA_IRQ_STATUS = #$01` W1C, `VCGA_IRQ_LINE = 0`), and configure active layers and sprites cleanly; verify `make vc83` builds cleanly.
- [x] 1.2 Export `_graphics_init` in `tests/c_wrappers.s`, declare `graphics_init()` in `tests/test.h`, and add a `sim65` unit test (registered in `tests/Makefile`) that poisons `$D000–$D1FF` with non-zero bytes, calls `graphics_init()`, and verifies every writable layer (`+0..+19`), global (`$D080..$D08A`), and sprite (`$D100..$D1FF`, including `S_COLOR_SHIFT = 0` on Sprites `0..31` and `S_FLAGS = 0` on Sprites `28..31`) register; verify `make test` passes.

## 2. Complete VCSS Global Register Initialization

- [x] 2.1 Update `sound_init` in `src/vc83/sound.s` to explicitly clear `VCSS_INT_ENABLE` (`$C002 = 0`), W1C-clear `VCSS_INT_STATUS` (`$C003 = $0F`), and zero `VCSS_MOD_CTRL1..4` (`$C004–$C007 = 0`); verify `make vc83` builds cleanly.
- [x] 2.2 Update `test_sound_init` in `tests/sound_test.c` to poison `$C000–$C0FF` before calling `sound_init()` and assert all writable global (`$C000–$C00D`), voice (`$C040–$C07F`), and timbre (`$C080–$C0FF`) registers are initialized; verify `make test` passes.

## 3. End-to-End Verification

- [x] 3.1 Run `make all`, `make test`, `make sim-test`, and `make ac6502-test` and verify all builds, unit tests, and end-to-end simulator checks pass.
