# Spec Delta

## ADDED Requirements

### Requirement: Complete VCSS global control register initialization
On VC83 audio initialization, the audio driver SHALL initialize every writable VCSS global control register (`$C000–$C00D`), including disabling oscillator phase interrupts (`VCSS_INT_ENABLE = 0`), acknowledging all latched phase interrupt flags (`VCSS_INT_STATUS = $0F` W1C), and zeroing all four software modulation control registers (`VCSS_MOD_CTRL1..4 = 0`), in addition to setting master stereo volumes, LFO 1/2 registers, all 8 voices (`$C040–$C07F`), and all 4 timbres (`$C080–$C0FF`).

#### Scenario: Pre-dirtied VCSS global IRQ and software CV registers are cleared on sound init
- **WHEN** VCSS global registers (`$C000–$C00D`) contain non-zero values (including enabled phase interrupts, pending interrupt status bits, and non-zero `VCSS_MOD_CTRL1..4`) before startup and audio initialization runs
- **THEN** `VCSS_INT_ENABLE` (`$C002`) is `0`, `VCSS_INT_STATUS` (`$C003`) is written with `$0F` to clear all pending phase interrupt bits, `VCSS_MOD_CTRL1..4` (`$C004–$C007`) are all `0`, LFO 1/2 are configured to their deterministic startup values, all 8 voices are silenced and configured, and all 4 timbres are loaded
