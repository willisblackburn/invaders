# Spec Delta

## ADDED Requirements

### Requirement: Q2.15 potentiometer modulation matrix routing and quadratic depth scaling
All VCSS timbre modulation routes (`+24..+31`) SHALL encode 4-bit source and destination IDs using the `vc83computer` `Q2.15` potentiometer roster (`MOD_SRC_EG2 = 6`, `MOD_SRC_LFO1 = 7`, `MOD_DST_CUTOFF = 8`, `MOD_DST_PITCH = 13`) with signed depths scaled for the normalized quadratic entry-depth taper `(|d| * (|d| + 2)) << 1`.

#### Scenario: Invader march timbre routes EG2 to Filter Cutoff with quadratic depth
- **WHEN** Timbre 1 (`SFX_MARCH`, `$C0A0`) is loaded into VCSS Timbre RAM
- **THEN** Slot 1 (`+24..+25`) routes `MOD_SRC_EG2` (`6`) to `MOD_DST_CUTOFF` (`8`) (`$86`) with depth `+43`, and Slots 2–4 are `0`

#### Scenario: Mystery UFO timbre uses a single LFO1 to PITCH route and LFO1 to Cutoff route
- **WHEN** the Mystery UFO sound starts or triggers its crash spiral and loads `timbre_ufo_data` into Timbre 1 (`$C0A0`)
- **THEN** Slot 1 (`+24..+25`) routes `MOD_SRC_LFO1` (`7`) to `MOD_DST_PITCH` (`13`) (`$D7`) with depth `+72`, Slot 2 (`+26..+27`) routes `MOD_SRC_LFO1` (`7`) to `MOD_DST_CUTOFF` (`8`) (`$87`) with depth `+64`, and Slots 3–4 are `0`

### Requirement: Staged pitch legato commit during UFO crash spiral
During the Mystery UFO explosion crash spiral (`sfx_ufo_state == 2`), each frame's downward pitch update on Voice 6 SHALL commit the staged 16-bit pitch (`V_PITCH_LO`, `V_PITCH_HI`) by writing `V_VELOCITY` with the legato flag set (`$80 | 110`) so the hardware updates `target_note` immediately without restarting Voice 6 envelopes.

#### Scenario: UFO crash spiral commits staged pitch with legato velocity on every active step
- **WHEN** `sfx_play_ufo_explosion` starts the crash spiral and `sound_tick` advances across its 44 active frames
- **THEN** on each active step Voice 6 `V_PITCH_LO`/`V_PITCH_HI` steps strictly downward and Voice 6 `V_VELOCITY` is written with `$80 | 110` (`$EE`)

## MODIFIED Requirements

### Requirement: Logarithmic voice mixer balance and dynamic fade
The VC83 audio driver SHALL configure all 8 voice left and right mix registers within the valid `DUF4.3+8 (+1)` mixer range (`0..71`), dynamically setting Voices 0–3 background theme music louder on the Title screen (`game_state == 0`, levels `53..56`) and softer in all other game states (`game_state != 0`, levels `42..45`) so Voice 4 invader march (`65`) sits clearly above gameplay music; setting Voice 7 mix to `71` (`2.0X`) for UFO and player tank explosions and `55` (`0.50X`) for invader explosions; and fading Voice 6 monotonically downward during the UFO crash spiral.

#### Scenario: Background music voices mix quieter than foreground march and SFX
- **WHEN** `sound_tick` executes while `game_state != 0` (Gameplay, Initials, or Game Over)
- **THEN** Voices 0–3 left and right mix levels are configured at ducked levels (`44/44`, `45/42`, `42/45`, `43/43`) while Voice 4 invader march remains at `65/65`

#### Scenario: Title screen music mixes louder than gameplay music
- **WHEN** `sound_init` runs or `sound_tick` executes while `game_state == 0` (Title)
- **THEN** Voices 0–3 left and right mix levels are configured at Title levels (`55/55`, `56/53`, `53/56`, `54/54`)

#### Scenario: Explosion voice mix uses +6 dB headroom boost
- **WHEN** `sfx_play_ufo_explosion` or `sfx_play_tank_explosion` triggers on Voice 7
- **THEN** Voice 7 left and right mix registers are set to `71` (`2.0X`, `+6 dB` mixer ceiling)
- **AND WHEN** `sfx_play_invader_explosion` triggers on Voice 7
- **THEN** Voice 7 left and right mix registers are set to `55` (`0.50X`)

#### Scenario: UFO crash spiral fades voice mix level downward without exceeding initial gain
- **WHEN** the Mystery UFO explosion crash spiral steps across its 44 active frames on Voice 6
- **THEN** Voice 6 left and right mix levels start at `57` and decrease by 1 `DUF4.3+8 (+1)` step per frame down to `14` before muting to `0` on completion

### Requirement: Valid 6-bit timbre levels and sustains
Across all resident and swapped VCSS timbre patches, oscillator output levels (`+5`, `+13`), sustain levels (`+3`, `+11`), noise level (`+16`), and ring modulator level (`+17`) SHALL encode their unsigned `DUF4.3+8 (+1)` gain in bits `5:0` (`0..63`, where `63 = 1.0X`), leaving reserved level bits clear while preserving bit `7:6` envelope end-mode and oscillator playback-mode flags.

#### Scenario: Invader march timbre drives both oscillators in upper audible octave
- **WHEN** Timbre 1 holds the invader march patch
- **THEN** Oscillator 1 and Oscillator 2 output levels (`+5`, `+13`) are configured in `55..63` (`0.5X..1.0X`) with auto-release enabled (`$80`) on both sustain registers (`+3`, `+11`)

#### Scenario: Explosion timbre preserves full sustain, noise, and ring modulation levels
- **WHEN** Timbre 3 holds the explosion patch
- **THEN** Oscillator 1 sustain (`+3`) enables auto-release with `1.0X` sustain (`$80 | 63`), Oscillator 2 sustain (`+11`) is `63` (`1.0X`), noise level (`+16`) is `63` (`1.0X`), ring modulator level (`+17`) is `63` (`1.0X`), filter mode (`+19`) is 1-stage LPF (`$80`), cutoff (`+20`) is `220`, resonance (`+21`) is `0`, and filter drive (`+22`) is `67` (`1.5X`)

#### Scenario: UFO warble timbre sustains at full scale and restores march timbre on stop
- **WHEN** the Mystery UFO sound starts and later stops
- **THEN** Timbre 1 loads `63` (`1.0X`) sustain and non-attenuated dual-oscillator levels while active, and restores the invader march 6-bit level and rate configuration once the UFO stops

### Requirement: Logarithmic filter drive and drive modulation scaling
Across all VCSS timbre patches, filter drive (`+22`) SHALL use 7-bit `DUF4.3+8 (+1)` encoding in `0..95` (where `63 = 1.0X` unity and `95 = 16.0X` max), and any modulation matrix route targeting filter drive (`MOD_DST_DRIVE = 10`) SHALL scale its depth for the `Q2.15` quadratic taper.

#### Scenario: Background music timbre sets unity filter drive
- **WHEN** Timbre 0 (`MUSIC_ATMOSPHERE`) is loaded
- **THEN** its filter drive register (`+22`) is set to `63` (`1.0X` unity)

#### Scenario: Player laser timbre uses pure filtered noise with EG2 cutoff sweep and 16X drive
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) is loaded into VCSS Timbre RAM (`$C0C0..$C0DF`)
- **THEN** filter mode (`+19`) is 2-stage LPF (`$C0`), base cutoff (`+20`) is `70`, resonance (`+21`) is `130`, filter drive (`+22`) is `95` (`16.0X` max), and Slot 1 routes `MOD_SRC_EG2` (`6`) to `MOD_DST_CUTOFF` (`8`) (`$86`) with depth `+59` (with Slots 2–4 unused)

### Requirement: Player missile timbre uses filtered white noise with auto-release envelopes
Timbre 2 (`SFX_MISSILE_SHOT`, `$C0C0`) SHALL generate the player missile launch sound from pure 48 kHz LFSR white noise (`NOISE_LEVEL = 63`, `OSC1_LEVEL = 0`, `OSC2_LEVEL = 0`) shaped by `AUTO-REL` full-sustain `UF4.2` envelopes (`EG1` release `15`, `EG2` release `26`) through a 2-stage resonant low-pass filter (`CUTOFF = 70`, `RES = 130`, `DRIVE = 95`) with a single `EG2 -> Cutoff` (`$86`, depth `+59`) modulation route.

#### Scenario: Player missile timbre mutes oscillators and drives unity white noise
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) is loaded into VCSS Timbre RAM (`$C0C0..$C0DF`)
- **THEN** `OSC1_LEVEL` (`+5`), `OSC2_LEVEL` (`+13`), and `RING_LEVEL` (`+17`) are `0`, `NOISE_LEVEL` (`+16`) is `63` (`1.0X`), `OSC1_SUSTAIN` (`+3`) and `OSC2_SUSTAIN` (`+11`) are `$80 | 63`, `OSC1_RELEASE` (`+4`) is `15`, `OSC2_RELEASE` (`+12`) is `26`, `T_EG2_DEST_MASK` (`+23`) is `0`, and Slot 1 (`+24..+25`) is `$86, 59`

### Requirement: Complete VCSS global control register initialization
On VC83 audio initialization, the audio driver SHALL initialize every writable VCSS global control register (`$C000–$C00D`), including disabling oscillator phase interrupts (`VCSS_INT_ENABLE = 0`), acknowledging all latched phase interrupt flags (`VCSS_INT_STATUS = $0F` W1C), and zeroing all four software modulation control registers (`VCSS_MOD_CTRL1..4 = 0`), in addition to setting master stereo volumes, LFO 1/2 registers, all 8 voices (`$C040–$C07F`, including per-voice `V_MOD` at `+7`), and all 4 timbres (`$C080–$C0FF`).

#### Scenario: Pre-dirtied VCSS global IRQ and software CV registers are cleared on sound init
- **WHEN** VCSS global registers (`$C000–$C00D`) and voice registers (`$C040–$C07F`, including `V_MOD` at `+7`) contain non-zero values before startup and audio initialization runs
- **THEN** `VCSS_INT_ENABLE` (`$C002`) is `0`, `VCSS_INT_STATUS` (`$C003`) is written with `$0F` to clear all pending phase interrupt bits, `VCSS_MOD_CTRL1..4` (`$C004–$C007`) are all `0`, LFO 1/2 are configured to their deterministic startup values, all 8 voices are silenced with `V_MOD = 0` and configured stereo mix levels, and all 4 timbres are loaded
