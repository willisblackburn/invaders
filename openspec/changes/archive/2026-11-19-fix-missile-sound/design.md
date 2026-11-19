# Design

## Context

See `proposal.md` for motivation. Under VCSS's logarithmic `DUF4.23+8` envelope generator (`vcss_envelope_generator.sv`), decay and release step by `-(16 + 4*sig) << (exp + 2)` per 48 kHz sample across a `2^26` accumulator spanning 9 octaves (`54 dB`, 6 dB per `2^23` octave).

Before the `vcss-log-levels` migration, Timbre 2 (`SFX_MISSILE_SHOT`) used linear envelope rates `88` (`EG1`: ~455 ms total, `-6 dB` at ~227 ms) and `90` (`EG2`: ~420 ms total, `-6 dB` at ~210 ms) with `EG2_DST_NOISE = $10` (linear multiplication by `EG2`). Commit `a57bb30` divided the rates by 4 (`22` and `23`), preserving total time to `-54 dB` (~455 ms) while shrinking the `-6 dB` half-life to ~57 ms. Because `vcss_voice.sv` also changed `EG2_DST_NOISE` from linear multiplication to log-domain subtraction (`64 - eg2[10:4]`), the noise component dropped by `-12 dB` every ~57 ms (`EG1_dB + EG2_dB`), starving the sound of noise within ~50 ms and leaving a pinched resonant filter squirt.

## Goals / Non-Goals

**Goals:**
- Restore the pre-migration audible decay duration (~160–225 ms `-6 dB` half-life) and prominent broadband noise character of Timbre 2 (`SFX_MISSILE_SHOT`).
- Preserve the existing Stage-2 Peak filter sweep (`EG2 -> Cutoff +125`, `EG2 -> Drive +14`, `EG2 -> Res +95`) and `Noise -> Osc1 Detune +100` modulation character.
- Keep all Timbre 2 register values strictly within valid 6-bit `UF4.2` and `DUF4.3+8 (+1)` bounds.

**Non-Goals:**
- Modifying VCSS RTL or simulator DSP behavior.
- Changing any other timbre (`MUSIC_ATMOSPHERE`, `SFX_MARCH`, `SFX_UFO`, `SFX_EXPLOSION`) or Voice 5 mix level (`55`).

## Decisions

### 1. Slow `EG1` and `EG2` Decay/Release Rates to Match Original Audible Half-Life
- **Choice**: Change Timbre 2 `OSC1_DECAY` / `OSC1_RELEASE` (`+2`, `+4`) from `22` to `15` (`exp = 3, sig = 28`, `-6 dB` every ~195 ms) and `OSC2_DECAY` / `OSC2_RELEASE` (`+10`, `+12`) from `23` to `16` (`exp = 4, sig = 16`, `-6 dB` every ~171 ms).
- **Rationale**: In `vcss_envelope_generator.sv`, one `-6 dB` octave (`2^23` accumulator counts) takes `2^23 / ((16 + 4*sig) * 2^(exp+2)) / 48000` seconds:
  - Rate `22` (`exp=5, sig=24`): `57 ms / octave` (current — 4x too fast).
  - Rate `16` (`exp=4, sig=16`): `171 ms / octave` (matches old `EG2` ~210 ms half-life closely, keeping the cutoff/drive/resonance sweep lively).
  - Rate `15` (`exp=3, sig=28`): `195 ms / octave` (matches old `EG1` ~227 ms half-life closely while finishing cleanly without a sluggish tail).
- **Alternatives considered**:
  - Rate `14` (`exp=3, sig=24`, `227 ms / octave`): matches `-6 dB` at 227 ms exactly, but the tail to `-36 dB` extends to ~1.36 s, which can overlap rapid successive shots more than rate `15`.

### 2. Clear `T_EG2_DEST_MASK` (`+23 = 0`) on Timbre 2
- **Choice**: Set `T_EG2_DEST_MASK` (`+23`) from `EG2_DST_NOISE` (`$10`) to `0` so noise decays solely through the post-filter `EG1` VCA.
- **Rationale**: Under linear envelopes, `EG1 * EG2` at 57 ms was `0.87 * 0.86 = 0.75` (`-2.5 dB`). Under logarithmic envelopes, `EG1 + EG2` attenuation in dB doubles the dB/sec decay rate on noise relative to the oscillators, making the oscillators dominate early and turning the sound into a tonal squirt/crunch. Clearing `EG2_DST_NOISE` keeps the `1.0X` noise level locked to the same `EG1` envelope as the oscillators, restoring the broadband blast character while `EG2` still drives the Cutoff/Drive/Resonance mod-matrix sweep.
- **Alternatives considered**:
  - Keeping `EG2_DST_NOISE` enabled and slowing `EG2` further (e.g., rate `12`): that would slow the filter cutoff/drive/resonance sweep too much, losing the snappy downward laser sweep.

## Risks / Trade-offs

- **[Longer logarithmic tail at low volume]** → With `EG1` rate `15`, the `-36 dB` tail reaches ~1.17 s if no new shot fires, though inaudible below ~`-30 dB` under background music and immediately retriggered on the next shot (`Voice 5` is dedicated to player laser).
- **[Exact ear-match vs. mathematical match]** → Rates `15` / `16` and `EG2_DST_NOISE = 0` are derived directly from the pre- and post-migration RTL equations; if fine-tuning is desired after listening on hardware/simulator, only those 5 bytes in `timbre_preset_data` need adjustment.
