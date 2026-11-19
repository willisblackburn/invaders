# Proposal

## Why

When VCSS was migrated from linear envelope accumulators to logarithmic `DUF4.23+8` envelopes (`UF4.2` rates) in commit `a57bb30`, Timbre 2 (`SFX_MISSILE_SHOT`) was converted by dividing its legacy decay and release rates by 4 (`88 -> 22` and `90 -> 23`). While that preserved total decay time to `-54 dB` silence (~455 ms), logarithmic decay drops `-6 dB` every ~57 ms (and `-12 dB` every ~57 ms on the noise source because `EG2_DST_NOISE` subtracts `EG2` in log space on top of the `EG1` VCA), collapsing the original ~227 ms noisy blast into a short ~50 ms resonant "squirt" or "crunch".

## What Changes

- Re-tune Timbre 2 (`SFX_MISSILE_SHOT`, `$C0C0`) `EG1` and `EG2` decay/release rates and `EG2_DST_NOISE` behavior in `src/vc83/sound.s` so the player missile launch sound restores its pre-migration audible decay body, noise prominence, and filter sweep duration under logarithmic VCSS envelopes.
- Update the `vcss-audio` specification to define the player missile timbre's logarithmic envelope and noise-balance requirements.
- Update the `tests/sound_test.c` Timbre 2 fixture to match the restored missile preset.

## Capabilities

### New Capabilities

### Modified Capabilities
- `vcss-audio`: Add requirements for Timbre 2 (`SFX_MISSILE_SHOT`) logarithmic `UF4.2` envelope rates and noise-decay balance so the player missile launch effect maintains its intended audible duration and noise character without double-attenuating noise in ~50 ms.

## Impact

- `src/vc83/sound.s` (`timbre_preset_data`, Timbre 2 `SFX_MISSILE_SHOT`)
- `tests/sound_test.c` (`expected_timbres` Timbre 2 bytes)
- `openspec/specs/vcss-audio/spec.md`
