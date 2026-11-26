# Tasks

## 1. VCGA Register Equates and Initialization Cleanup

- [x] 1.1 Remove deprecated `VCGA_SPRITE_LAYER` (`$D085`) from `src/vc83/vcga.inc` and add per-layer `L_SPRITES_BELOW = 20` (`$D014/$D034/$D054/$D074`); verify `make` builds cleanly with no references to `VCGA_SPRITE_LAYER`.
- [x] 1.2 Remove the obsolete `stz VCGA_SPRITE_LAYER` instruction from `src/vc83/graphics.s` and update `tests/vcga_init_test.c` to assert `L_SPRITES_BELOW` (`base + 20`) equals `0` on all 4 layers instead of checking `$D085`; verify `make test` passes.

## 2. End-to-End Verification

- [x] 2.1 Run `make`, `make test`, and `make sim-test` to verify the VC83 build, unit tests, and end-to-end simulator rendering pass cleanly.
