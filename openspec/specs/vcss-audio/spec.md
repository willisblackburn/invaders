# vcss-audio Specification

## Purpose

Defines VC83 Sound Synthesizer (VCSS) register configuration for logarithmic `DUF4.3+8 (+1)` master, voice, timbre, and filter drive gains, 6-bit `UF4.2` envelope rates, and foreground-versus-background voice mix balance.

## Requirements

### Requirement: Unity master stereo output level
On VC83 audio initialization, the audio driver SHALL configure the VCSS global master left and right output level registers (`$C000` and `$C001`) to logarithmic unity gain (`63` in `DUF4.3+8 (+1)`, `1.0X`) rather than exceeding unity toward the `2.0X` mixer cap.

#### Scenario: Master volume registers initialize to unity
- **WHEN** the VC83 audio subsystem initializes
- **THEN** VCSS Master Left (`$C000`) and Master Right (`$C001`) are both set to `63` (`1.0X` unity) and all 8 voice velocity registers are `0`

### Requirement: Logarithmic voice mixer balance and dynamic fade
The VC83 audio driver SHALL configure all 8 voice left and right mix registers within the valid `DUF4.3+8 (+1)` mixer range (`0..71`), keeping Voices 0–3 background theme music attenuated below Voices 4–7 gameplay sound effects, setting Voice 7 explosion output to unity (`63`), and fading Voice 6 monotonically downward during the UFO crash spiral.

#### Scenario: Background music voices mix quieter than foreground march and SFX
- **WHEN** the VC83 audio subsystem initializes voice routing and stereo levels
- **THEN** Voices 0–3 left and right mix levels remain at or below `51` (`<= 0.375X`) while Voices 4–7 foreground gameplay channels use mix levels between `53` (`0.4375X`) and `63` (`1.0X`)

#### Scenario: Explosion voice mix uses exact unity gain
- **WHEN** the VC83 audio subsystem initializes or triggers an invader, player tank, or UFO blast on Voice 7
- **THEN** Voice 7 left and right mix registers are set to `63` (`1.0X` unity) without clamping at the `2.0X` mixer ceiling

#### Scenario: UFO crash spiral fades voice mix level downward without exceeding initial gain
- **WHEN** the Mystery UFO explosion crash spiral steps across its 44 active frames on Voice 6
- **THEN** Voice 6 left and right mix levels start at `53` and decrease by 1 `DUF4.3+8 (+1)` step per frame down to `10` before muting to `0` on completion

### Requirement: Valid 6-bit timbre levels and sustains
Across all resident and swapped VCSS timbre patches, oscillator output levels (`+5`, `+13`), sustain levels (`+3`, `+11`), noise level (`+16`), and ring modulator level (`+17`) SHALL encode their unsigned `DUF4.3+8 (+1)` gain in bits `5:0` (`0..63`, where `63 = 1.0X`), leaving reserved level bits clear while preserving bit 7 `auto_release` and `one_shot` control flags.

#### Scenario: Invader march timbre drives both oscillators in upper audible octave
- **WHEN** Timbre 1 holds the invader march patch
- **THEN** Oscillator 1 and Oscillator 2 output levels (`+5`, `+13`) are configured in `55..63` (`0.5X..1.0X`) with auto-release enabled (`$80`) on both sustain registers (`+3`, `+11`)

#### Scenario: Explosion timbre preserves non-zero sustain, noise, and ring modulation levels
- **WHEN** Timbre 3 holds the explosion patch
- **THEN** Oscillator 1 sustain (`+3`) enables auto-release with `0.5X` sustain (`$80 | 55`), Oscillator 2 sustain (`+11`) is `55` (`0.5X`), noise level (`+16`) is `49` (`0.3125X`), and ring modulator level (`+17`) is `55` (`0.5X`)

#### Scenario: UFO warble timbre sustains at full scale and restores march timbre on stop
- **WHEN** the Mystery UFO sound starts and later stops
- **THEN** Timbre 1 loads `63` (`1.0X`) sustain and non-attenuated dual-oscillator levels while active, and restores the invader march 6-bit level and rate configuration once the UFO stops

### Requirement: Valid 6-bit UF4.2 envelope rates
Across all VCSS timbre patches, Oscillator 1 and Oscillator 2 attack, decay, and release registers (`+1, +2, +4, +9, +10, +12`) SHALL encode 6-bit `UF4.2` logarithmic rates in `0..63` (with bits `7:6 = 0`) matched to each effect's intended transient and decay duration without wrapping non-zero legacy rates to `0`.

#### Scenario: All timbre envelope rate registers fit within 6-bit UF4.2 range
- **WHEN** the VC83 audio subsystem loads the 4 resident timbres or swaps in the UFO timbre
- **THEN** every timbre register at offsets `+1, +2, +4, +9, +10, +12` has value `<= 63`

#### Scenario: March and explosion envelopes avoid multi-second zero-rate truncation
- **WHEN** the invader march or explosion sound triggers
- **THEN** their decay and release rates are non-zero `UF4.2` values (`>= 14`) so notes decay cleanly within their gameplay window instead of hanging for 21.85 seconds at rate `0`

### Requirement: Logarithmic filter drive and drive modulation scaling
Across all VCSS timbre patches, filter drive (`+22`) SHALL use 7-bit `DUF4.3+8 (+1)` encoding in `0..95` (where `63 = 1.0X` unity and `95 = 16.0X` max), and any modulation matrix route targeting filter drive SHALL scale its depth for `DUF4.3+8 (+1)` steps rather than linear `UQ2.6` counts.

#### Scenario: Background music timbre sets unity filter drive
- **WHEN** Timbre 0 (`MUSIC_ATMOSPHERE`) is loaded
- **THEN** its filter drive register (`+22`) is set to `63` (`1.0X` unity)

#### Scenario: Player laser timbre sweeps filter drive into moderate wavefolding without pegging 16X cap
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) is loaded with `EG2` routed to `MOD_DST_DRIVE`
- **THEN** base filter drive (`+22`) is `66` (`1.375X`) and Slot 2 modulation depth (`+27`) is `+14` so peak `EG2` modulation reaches `~4.0X` drive rather than saturating at the `16.0X` ceiling

### Requirement: Player missile timbre preserves pre-migration audible decay and noise balance
Timbre 2 (`SFX_MISSILE_SHOT`, `$C0C0`) SHALL configure its `UF4.2` `EG1` and `EG2` decay and release rates and `EG2` noise routing so the player missile launch sound maintains an audible ~150–250 ms noisy filter-sweep body rather than collapsing into a ~50 ms double-attenuated transient.

#### Scenario: Player missile envelopes use logarithmic half-life matched to original blast
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) is loaded into VCSS Timbre RAM (`$C0C0..$C0DF`)
- **THEN** `OSC1_DECAY` (`+2`) and `OSC1_RELEASE` (`+4`) are configured in `14..16` (and `OSC2_DECAY` (`+10`) / `OSC2_RELEASE` (`+12`) in `15..17`) with auto-release enabled (`$80`) and sustain `0`, placing the `-6 dB` half-life in the ~150–250 ms range while remaining valid 6-bit `UF4.2` rates

#### Scenario: Player missile noise is not double-choked ahead of oscillator body
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) triggers on Voice 5
- **THEN** `T_EG2_DEST_MASK` (`+23`) is `0` so the LFSR noise component decays with the `EG1` VCA at the same rate as the oscillators instead of dropping at double dB/sec while `EG2` continues sweeping filter cutoff (`+125`), drive (`+14`), and resonance (`+95`)

### Requirement: Complete VCSS global control register initialization
On VC83 audio initialization, the audio driver SHALL initialize every writable VCSS global control register (`$C000–$C00D`), including disabling oscillator phase interrupts (`VCSS_INT_ENABLE = 0`), acknowledging all latched phase interrupt flags (`VCSS_INT_STATUS = $0F` W1C), and zeroing all four software modulation control registers (`VCSS_MOD_CTRL1..4 = 0`), in addition to setting master stereo volumes, LFO 1/2 registers, all 8 voices (`$C040–$C07F`), and all 4 timbres (`$C080–$C0FF`).

#### Scenario: Pre-dirtied VCSS global IRQ and software CV registers are cleared on sound init
- **WHEN** VCSS global registers (`$C000–$C00D`) contain non-zero values (including enabled phase interrupts, pending interrupt status bits, and non-zero `VCSS_MOD_CTRL1..4`) before startup and audio initialization runs
- **THEN** `VCSS_INT_ENABLE` (`$C002`) is `0`, `VCSS_INT_STATUS` (`$C003`) is written with `$0F` to clear all pending phase interrupt bits, `VCSS_MOD_CTRL1..4` (`$C004–$C007`) are all `0`, LFO 1/2 are configured to their deterministic startup values, all 8 voices are silenced and configured, and all 4 timbres are loaded
