# vcga-hardware-init Specification

## Purpose

Defines complete, deterministic initialization of all writable VC83 Graphics Array (VCGA) layer, global, sprite, and palette registers on game startup so stale state left by prior programs cannot affect rendering or interrupts.

## Requirements

### Requirement: Complete VCGA layer register initialization
On VC83 graphics initialization, the graphics driver SHALL initialize every writable register (`+0..+19`: `L_X`, `L_Y`, `L_WIDTH`, `L_HEIGHT`, `L_BASE_ADDR`, `L_STRIDE`, `L_MODE`, `L_ATTR`, `L_STRETCH`, `L_COLOR_SHIFT`, `L_HSCROLL`, `L_VSCROLL`, and `L_ATTR_OFFSET`) for all 4 hardware layers (`$D000–$D07F`), and SHALL explicitly disable (`L_MODE = 0`) any layer not used in the active screen state.

#### Scenario: Pre-dirtied layer registers are fully reset on graphics init
- **WHEN** all 4 VCGA layer register blocks (`$D000–$D07F`, including `L_ATTR_OFFSET` at `+18..+19`) contain arbitrary non-zero values before startup and graphics initialization runs
- **THEN** every writable register of Layers 0–3 is explicitly set to its deterministic initial value, with `L_ATTR_OFFSET = 0`, `L_HSCROLL = 0`, and `L_VSCROLL = 0` on all 4 layers

#### Scenario: Unused layers are explicitly disabled
- **WHEN** the game transitions to a non-gameplay UI screen (such as Title, High-Score, Initials, or Game Over) or initializes a layer that is not active
- **THEN** every unused layer's `L_MODE` register (`+12`) is explicitly set to `0` (`LAYER_MODE_OFF`)

### Requirement: Complete VCGA global register initialization
On VC83 graphics initialization, the graphics driver SHALL initialize every writable VCGA global register (`$D080`, `$D081`, `$D085`, `$D086`, `$D087`, `$D088`, `$D089–$D08A`), including disabling scanline raster interrupts (`VCGA_IRQ_CTRL = 0`), acknowledging any latched raster interrupt (`VCGA_IRQ_STATUS = $01` W1C), and zeroing `VCGA_IRQ_LINE`.

#### Scenario: Prior raster IRQ configuration and background state are cleared on graphics init
- **WHEN** VCGA global registers contain non-zero background colors, sprite layer priority, meld mask, raster IRQ enable, pending IRQ status, and IRQ scanline before startup and graphics initialization runs
- **THEN** `VCGA_BG_PALETTE` (`$D080`), `VCGA_BG_COLOR` (`$D081`), `VCGA_SPRITE_LAYER` (`$D085`), `VCGA_IRQ_CTRL` (`$D087`), and `VCGA_IRQ_LINE` (`$D089–$D08A`) are `0`, `VCGA_SPRITE_MELD` (`$D086`) is `$7B`, and `VCGA_IRQ_STATUS` (`$D088`) has bit 0 cleared via write-1-to-clear

### Requirement: Complete VCGA sprite register initialization
On VC83 graphics initialization, the graphics driver SHALL initialize all 256 bytes of hardware sprite control registers (`$D100–$D1FF`, Sprites 0–31, offsets `+0..+7` including `S_COLOR_SHIFT`), explicitly disabling unused sprites and ensuring no sprite (including unmelded missiles, melded children, explosion groups, or unused slots `28..31`) retains stale coordinates, attributes, flags, or color/palette shift from prior programs.

#### Scenario: Pre-dirtied sprite color shift and attributes do not leak into missiles or unused sprites
- **WHEN** all 256 bytes of VCGA sprite register space (`$D100–$D1FF`) are filled with non-zero poison values (including non-zero `S_COLOR_SHIFT` on Sprites 8–11 and enabled flags on Sprites 28–31) and graphics initialization runs
- **THEN** every sprite `0..31` has `S_COLOR_SHIFT = 0`, Sprites `8..11` (player and invader missiles) have zeroed `S_X`, `S_Y`, and `S_COLOR_SHIFT`, melded child sprites and explosion slots have no stale register bytes, and unused Sprites `28..31` are completely zeroed and disabled (`S_FLAGS = 0`)
