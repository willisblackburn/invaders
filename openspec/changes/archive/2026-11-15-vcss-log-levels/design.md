# Design

## Context

See `proposal.md` for motivation and `specs/vcss-audio/spec.md` for behavioral requirements. In `vc83computer` (`vcss-log-levels`), VCSS hardware and `vc83_sim` latch audio gains and envelope rates as follows:
- **6-bit Timbre Levels & Sustains** (`+3, +5, +11, +13, +16, +17` bits `5:0`): CPU `0 -> 0` (`0.0X`), `u in 1..63 -> c = u + 1` in `DUF4.3+8` (`63 -> c = 64 = 1.0X` unity, `55 -> c = 56 = 0.50X`, `47 -> c = 48 = 0.25X`; `0.75 dB` average step). Bit 7 on `+3/+11` (`auto_release`) and `+5/+13` (`one_shot`) is unchanged.
- **8-bit Stereo Mixer Levels** (`Global +0, +1`, `Voice +4, +5`): `0 -> 0`, `u in 1..71 -> c = u + 1` in `DUF4.3+8`, `u > 71` clamped to `c = 72` (`2.0X`). `63` is `1.0X` unity.
- **7-bit Filter Drive** (`Timbre +22` bits `6:0`): `0 -> 0`, `u > 0 -> c = u + 1` in `DUF4.3+8`, clamped post-modulation at `c = 96` (CPU `95` = `16.0X`). `63` is `1.0X` unity, `79` is `4.0X`.
- **6-bit Envelope Rates** (`Timbre +1, +2, +4, +9, +10, +12` bits `5:0`): `UF4.2` (`0..63`, 4-bit exponent `[5:2]`, 2-bit significand `[1:0]`), spanning the identical 16 time octaves (`21.85 s` at `0` down to `0.38 ms` at `63`) as the legacy 8-bit `UF4.4` format (`0..255`).
- **Modulation Matrix `MOD_DST_DRIVE`** (`dest = 9`): Initial drive `c` is placed at `c << 8` in `Q1.15` (`64 -> 16384`, `80 -> 20480`, clamped at `96 -> 24576`), with `mod = (S * depth) >> 7` (`~256` per unit of `depth` at full-scale `S = 32767`, i.e., `1` `DUF4.3+8` step per unit of `depth`).

## Goals / Non-Goals

**Goals:**
- Preserve the original linear gain balance (`< 0.3 dB` deviation across every non-zero level, mixer, sustain, and drive setting) and envelope stage durations across all 8 voices and 5 timbre patches.
- Keep `src/vc83/sound.s` sequencer control flow—including Voices 0–3 continuous quiet background theme music alongside Voices 4–7 gameplay march and SFX—unchanged.
- Add explicit VCSS register bitfield bounds verification in `sim65` unit tests (`tests/sound_test.c` and `tests/m7_adversarial_test.c`).

**Non-Goals:**
- Modifying note velocity values (`Voice +3[6:0]`, `1..127`), pitch tables, LFO rates, filter cutoff/resonance encodings, or FM/feedback depths (unchanged in VCSS).
- Changing `game_state` gating of the background music sequencer or altering AC6502 SID audio (`src/ac6502/sound.s`).

## Decisions

### 1. Nearest-Step Gain Conversion into `DUF4.3+8 (+1)`
- **Choice**: Map each legacy linear gain ratio $g$ ($x / 128$ for `UQ0.7`/`UQ1.7`, with $127/128 \to 1.0$; $x / 64$ for `UQ2.6` filter drive) to the CPU code $u$ whose decoded `DUF4.3+8` multiplier $\operatorname{decode}(u + 1)$ minimizes $|\text{dB}|$ error ($0 \mapsto 0$):
  - **Master Left/Right**: `128` (`1.000X`) $\to$ **`63`** (`1.000X`).
  - **Voice Mixer Levels**:
    - Voice 0 (Music Bass): `45` (`0.352X`) $\to$ **`50`** (`0.344X`)
    - Voice 1 (Music Arp L/R): `50 / 35` (`0.391X / 0.273X`) $\to$ **`51 / 48`** (`0.375X / 0.281X`)
    - Voice 2 (Music Pad L/R): `35 / 50` $\to$ **`48 / 51`** (`0.281X / 0.375X`)
    - Voice 3 (Music Accent): `40` (`0.3125X`) $\to$ **`49`** (`0.3125X` exact)
    - Voice 4 (March): `62` (`0.484X`) $\to$ **`55`** (`0.500X`)
    - Voice 5 (Laser): `64` (`0.500X`) $\to$ **`55`** (`0.500X` exact)
    - Voice 6 (UFO): `55` (`0.430X`) $\to$ **`53`** (`0.4375X`), with crash-spiral fade `sfx_ufo_timer + 9` (`53..10` across ticks `44..1`, `-0.75 dB`/frame)
    - Voice 7 (Explosion): `127` (`0.992X`) $\to$ **`63`** (`1.000X`)
  - **Timbre Levels, Sustains & Drives**:
    - `TIMBRE_MUSIC` (`$C080`): `S1/S2 = 60` (`0.46875X`) $\to$ **`54`** (`0.46875X` exact); `Lvl1 = 100` (`0.781X`) $\to$ **`59`** (`0.750X`); `Lvl2 = 50` (`0.391X`) $\to$ **`51`** (`0.375X`); `Drive = 64` (`1.00X`) $\to$ **`63`** (`1.00X`).
    - `TIMBRE_MARCH` (`$C0A0`): `S1/S2 = $80 | 0` (`128`); `Lvl1 = 95` (`0.742X`) $\to$ **`59`** (`0.750X`); `Lvl2 = 80` (`0.625X`) $\to$ **`57`** (`0.625X` exact); `Drive = 90` (`1.406X`) $\to$ **`66`** (`1.375X`).
    - `TIMBRE_SWEEP` (`$C0C0`): `S1/S2 = $80 | 0` (`128`); `Lvl1 = 85` (`0.664X`) $\to$ **`58`** (`0.6875X`); `Lvl2 = 35` (`0.273X`) $\to$ **`48`** (`0.28125X`); `Noise = 127` $\to$ **`63`** (`1.00X`); `Ring = 60` $\to$ **`54`** (`0.46875X` exact); `Drive = 90` $\to$ **`66`** (`1.375X`).
    - `TIMBRE_EXPLOSION` (`$C0E0`): `S1 = $80 | 64` $\to$ **`$80 | 55`** (`183`, `0.50X` exact); `S2 = 64` $\to$ **`55`** (`0.50X` exact); `Noise = 40` $\to$ **`49`** (`0.3125X` exact); `Ring = 64` $\to$ **`55`** (`0.50X` exact).
    - `SFX_UFO` (`timbre_ufo_data`): `S1/S2 = 127` $\to$ **`63`** (`1.00X`); `Lvl1 = 115` (`0.898X`) $\to$ **`61`** (`0.875X`); `Lvl2 = 80` $\to$ **`57`** (`0.625X` exact); `Drive = 75` (`1.172X`) $\to$ **`64`** (`1.125X`).
- **Rationale**: Preserves exact stereo imaging and foreground-over-background separation while keeping every register inside its hardware bitfield without clamping.
- **Alternatives considered**: Naive bit-shifting (`val >> 1`) maps `128 -> 64` (`+1 dB` over unity) and maps `64/128 = 0.5X` to `32` (`0.066X`, `-23.6 dB`), which fails because `DUF4.3+8` is logarithmic (`-6 dB` = `-8` steps), not linear.

### 2. Nearest `UF4.2` Rate Rounding (`min(63, (old_rate + 2) >> 2)`)
- **Choice**: Convert every legacy 8-bit `UF4.4` rate (`0..255`) via `min(63, (old_rate + 2) >> 2)`:
  - `TIMBRE_MUSIC`: `A=220 -> 55`, `D=140 -> 35`, `R=100 -> 25` (both oscillators)
  - `TIMBRE_MARCH`: Osc 1 `A=245 -> 61`, `D=100 -> 25`, `R=100 -> 25`; Osc 2 `A=245 -> 61`, `D=108 -> 27`, `R=108 -> 27`
  - `TIMBRE_SWEEP`: Osc 1 `A=250 -> 63`, `D=88 -> 22`, `R=88 -> 22`; Osc 2 `A=250 -> 63`, `D=90 -> 23`, `R=90 -> 23`
  - `TIMBRE_EXPLOSION`: Osc 1 `A=240 -> 60`, `D=128 -> 32`, `R=54 -> 14`; Osc 2 `A=255 -> 63`, `D=128 -> 32`, `R=128 -> 32`
  - `SFX_UFO`: `A=240 -> 60`, `D=100 -> 25`, `R=100 -> 25` (both oscillators)
- **Rationale**: In `vcss_envelope_generator`, both octave-accelerated `ST_ATTACK` and full-scale `ST_DECAY_SUSTAIN`/`ST_RELEASE` preserve identical total duration $T(r) = 21.845\text{ s} / ((1 + (r \bmod 4)/4) \cdot 2^{\lfloor r/4 \rfloor})$ to the legacy 8-bit `UF4.4` generator, differing only in trimming 2 sub-perceptual significand bits. For `TIMBRE_EXPLOSION` `OSC1_RELEASE = 14`, releasing from `0.5X` (`c = 56`) drops by `30.7 dB` (to `-36.7 dB`) within the 70-frame (`1.17 s`) tank destruction window.
- **Alternatives considered**: Re-tuning envelope times from scratch was rejected because the existing durations were already balanced against 60 Hz gameplay timers (`sfx_laser_timer = 20`, `sfx_explosion_timer = 8 / 45 / 70`, march tempo `4..55`).

### 3. Re-Scaling `TIMBRE_SWEEP` Slot 2 `EG2 -> MOD_DST_DRIVE` Depth
- **Choice**: Change `TIMBRE_SWEEP` byte `+27` (`T_MOD_DEPTH2`, routed `$94` = `EG2 -> MOD_DST_DRIVE`) from `85` to **`14`**, and convert `timbre_march_data`, `TIMBRE_SWEEP`, and `timbre_ufo_data` from raw unnamed byte rows to symbolic expressions matching `TIMBRE_MUSIC` and `TIMBRE_EXPLOSION`.
- **Rationale**: Legacy `TIMBRE_SWEEP` modulated linear `UQ2.6` drive from `90` (`1.41X`) up to `255` (`3.98X` at `EG2` peak). In `DUF4.3+8` mod-matrix space (`code << 8`), base drive `66` latches to `c = 67` (`17,152`), and `depth = 14` adds `(32767 * 14) >> 7 = +3,583` (`20,735 >> 8 = 80` = exact `4.00X` peak drive), whereas leaving `depth = 85` (`+21,759`) pegs the `24,576` (`16.0X`) clamp for most of the laser envelope. Using symbolic constants (`T_SUSTAIN_AUTO_REL`, `WAVE_*`, `FILTER_*`, `MOD_*`) prevents future magic-number bitmask errors.
- **Alternatives considered**: Leaving raw decimal byte arrays in `timbre_march_data`, `TIMBRE_SWEEP`, and `timbre_ufo_data` keeps patch maintenance error-prone.

## Risks / Trade-offs

- **[Constant-dB/sec vs. linear envelope curvature]** $\to$ Logarithmic `DUF` decay/release reaches `-6 dB` (`0.5X`) earlier and tails off smoothly in decibels rather than dropping abruptly near zero; this improves naturalness on laser, march, and explosion tails without altering total `IDLE` completion time.
- **[UFO crash-spiral fade step size]** $\to$ `sfx_ufo_timer + 9` steps `53..10` (`43` steps $\times 0.75\text{ dB} \approx 32.3\text{ dB}$ attenuation across 44 frames), starting seamlessly at the initial `53` UFO voice level and reaching `-39 dB` right before `sfx_stop_ufo` mutes to `0`.
