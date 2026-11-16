# Proposal

## Why

The VC83 Sound Synthesizer (VCSS) in `vc83computer` standardized all level, sustain, mixer, and filter drive registers onto the logarithmic `DUF4.3+8 (+1)` scale (`63 = 1.0X` unity) and narrowed envelope attack/decay/release rates from 8-bit `UF4.4` (`0..255`) to 6-bit `UF4.2` (`0..63`). Because `src/vc83/sound.s` still writes legacy linear `UQ0.7`/`UQ1.7`/`UQ2.6` gains and 8-bit envelope rates, high bits are masked off (`& $3F`) or clamped—rendering the invader march nearly inaudible (`-25 dB` to `-36 dB` with a truncated 42 ms decay), muting explosion ring modulation (`64 & $3F = 0`) with 21.85-second `0`-rate decays (`128 & $3F = 0`), overdriving laser filter modulation to `16X`, and clamping master/explosion mixer gains at `2.0X` (`+6 dB`).

## What Changes

- Convert global master stereo volume registers (`VCSS_MASTER_LEFT`, `VCSS_MASTER_RIGHT`) in `src/vc83/sound.s` from legacy linear unity (`128`) to `DUF4.3+8 (+1)` unity (`63`).
- Convert per-voice stereo mix levels (`V_LEFT_LVL`, `V_RIGHT_LVL` across Voices 0–7, including dynamic UFO crash-spiral fade levels) from `UQ1.7` (`128 = 1.0X`) to `DUF4.3+8 (+1)` (`0..71`, `63 = 1.0X`), preserving the quiet background music mix on Voices 0–3 relative to foreground gameplay march and SFX on Voices 4–7.
- Convert all 4 resident VCSS timbre patches (`TIMBRE_MUSIC`, `TIMBRE_MARCH`, `TIMBRE_SWEEP`, `TIMBRE_EXPLOSION`) and the swapped `SFX_UFO` patch (`timbre_ufo_data`) to:
  - 6-bit `UF4.2` (`0..63`) envelope `attack`, `decay`, and `release` rates preserving original stage durations,
  - 6-bit `DUF4.3+8 (+1)` (`0..63`, `63 = 1.0X`) oscillator, noise, ring, and sustain levels (preserving bit 7 `auto_release`),
  - 7-bit `DUF4.3+8 (+1)` (`0..95`, `63 = 1.0X`, `95 = 16.0X`) `filter_drive` values and matching modulation matrix `MOD_DST_DRIVE` depth on `TIMBRE_SWEEP`.
- Update VCSS hardware register documentation and symbolic constants in `src/vc83/vcss.inc` and update VCSS register assertions and bounds checks in `tests/sound_test.c` and `tests/m7_adversarial_test.c`.

## Capabilities

### New Capabilities
- `vcss-audio`: VCSS synthesizer initialization, logarithmic `DUF4.3+8 (+1)` master/voice/timbre/drive gain configuration, 6-bit `UF4.2` envelope rate presets, and relative foreground/background voice balance on VC83.

### Modified Capabilities

## Impact

- **VC83 Audio Driver (`src/vc83/sound.s`, `src/vc83/vcss.inc`)**: Master volume, per-voice mixer levels, UFO spiral fade, all 5 32-byte timbre tables, and VCSS register comments/constants.
- **Unit & Adversarial Tests (`tests/sound_test.c`, `tests/m7_adversarial_test.c`)**: VCSS master, voice mixer, and timbre register assertions updated for `DUF4.3+8 (+1)` and `UF4.2` bounds.
- **AC6502 Port (`src/ac6502/`)**: Unaffected (uses MOS 6581/8580 SID).
