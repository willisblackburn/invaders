# Proposal

## Why

A recent `vc83computer` update removed the global `VCGA_SPRITE_LAYER` register (`$D085`, now reserved/read-zero) and replaced it with per-layer `sprites_below` registers at layer offset `+20` (`$D014`, `$D034`, `$D054`, `$D074`). Invaders' VCGA headers, initialization code, unit tests, and specification still reference `$D085` instead of the per-layer `L_SPRITES_BELOW` registers.

## What Changes

- Remove the deprecated `VCGA_SPRITE_LAYER` (`$D085`) equate from `src/vc83/vcga.inc` and add the per-layer `L_SPRITES_BELOW` (`+20`) register offset equate.
- Remove the obsolete `stz VCGA_SPRITE_LAYER` instruction from `src/vc83/graphics.s` (the `$D000..$D08A` clear loop already zeros `L_SPRITES_BELOW` on all 4 layers, keeping all sprites above all layers).
- Update `tests/vcga_init_test.c` to assert `L_SPRITES_BELOW == 0` on all 4 layers (`+20`) instead of checking removed global `$D085`.
- Update the `vcga-hardware-init` specification to cover per-layer `L_SPRITES_BELOW` (`+20`) initialization and remove global `$D085`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `vcga-hardware-init`: Replace deprecated global `VCGA_SPRITE_LAYER` (`$D085`) initialization requirement with per-layer `L_SPRITES_BELOW` (`+20`) initialization across Layers 0–3.

## Impact

- `src/vc83/vcga.inc` — Layer offset and global register equates.
- `src/vc83/graphics.s` — VCGA global initialization cleanup.
- `tests/vcga_init_test.c` — Layer and global register init assertions.
- `openspec/specs/vcga-hardware-init/spec.md` — Updated VCGA hardware init specification via delta spec.
