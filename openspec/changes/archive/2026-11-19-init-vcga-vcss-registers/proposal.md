# Proposal

## Why

VC83 Invaders currently leaves several VCGA and VCSS hardware registers uninitialized during boot—most visibly sprite `S_COLOR_SHIFT` (`+7`) on the player and alien missile sprites (`8..11`), per-layer `L_ATTR_OFFSET` (`+18..+19`), VCGA raster IRQ registers (`$D087–$D08A`), melded child and unused sprite slots, and VCSS global IRQ/modulation-control registers (`$C002–$C007`). When another program runs before Invaders and leaves non-zero state in those registers (such as a sprite palette/color shift, an active raster IRQ, or stale layer/sprite attributes), it leaks into Invaders and corrupts rendering or audio.

## What Changes

- Update `graphics_init` in `src/vc83/graphics.s` (and register equates in `src/vc83/vcga.inc`) to explicitly initialize every writable VCGA register:
  - Clear all 4 layer register blocks (`$D000–$D07F`, including `L_ATTR_OFFSET` at `+18..+19` and disabling all layers before configuring active ones, leaving inactive layers explicitly disabled).
  - Initialize all writable global VCGA registers (`$D080–$D08A`), including disabling raster IRQs (`VCGA_IRQ_CTRL = 0`), clearing any pending IRQ latch (`VCGA_IRQ_STATUS = 1`), and zeroing `VCGA_IRQ_LINE`.
  - Clear all 32 sprite register slots (`$D100–$D1FF`, 256 bytes, covering `S_X`, `S_Y`, `S_TILE`, `S_ATTR`, `S_FLAGS`, and `S_COLOR_SHIFT` for every root, melded child, missile, explosion, and unused sprite) before configuring active sprites.
- Update `sound_init` in `src/vc83/sound.s` to explicitly initialize every writable VCSS global, voice, and timbre register, including disabling and clearing VCSS phase IRQs (`VCSS_INT_ENABLE = 0`, `VCSS_INT_STATUS = $0F` W1C) and zeroing global software modulation controls (`VCSS_MOD_CTRL1..4 = 0`).
- Add unit tests verifying that pre-dirtying all VCGA (`$D000–$D1FF`) and VCSS (`$C000–$C0FF`) register ranges with non-zero poison values leaves zero leaked state after `graphics_init` and `sound_init`.

## Capabilities

### New Capabilities
- `vcga-hardware-init`: Full deterministic initialization of all writable VCGA layer, global, sprite, and palette registers on startup, including explicit disabling of unused layers, unused sprites, and raster interrupts.

### Modified Capabilities
- `vcss-audio`: Require `sound_init` to initialize all writable VCSS global control registers (interrupt enable/status and software modulation controls `VCSS_MOD_CTRL1..4`) in addition to master volumes, LFOs, voices, and timbres.

## Impact

- `src/vc83/vcga.inc` (add `L_ATTR_OFFSET` and layer/sprite block size constants as needed)
- `src/vc83/graphics.s` (`graphics_init`)
- `src/vc83/sound.s` (`sound_init`)
- `tests/sound_test.c` and `tests/c_wrappers.s` / `tests/test.h` (plus a dedicated VCGA register-init unit test or graphics init test coverage)
- `openspec/specs/vcga-hardware-init/spec.md` (new) and `openspec/specs/vcss-audio/spec.md` (modified)
