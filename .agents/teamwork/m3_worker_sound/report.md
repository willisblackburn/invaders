# Milestone 3 Report: VCSS Sound Synthesizer & Audio Engine Implementation

**Author**: `m3_worker_sound` (teamwork_preview_worker)  
**Date**: 2026-10-16  
**Status**: COMPLETE (Zero Errors, Verified via `verify_sound.py` and `test_sound_engine.py`)  
**Target Environment**: VC83 Retrocomputer & Space Invaders (`INVADERS.PRG`)

---

## 1. Executive Summary

Milestone 3 implements the complete, collision-free sound synthesis and audio driver system for VC83 Space Invaders in 65C02 assembly, targeting the VC83 Sound Synthesizer (VCSS). The sound engine utilizes all 8 hardware polyphonic voices and 4 timbres partitioned into distinct functional channels, ensuring that sound effects never cut off background music or each other.

Key architectural deliverables:
1. **VCSS Register Definitions (`src/vcss.inc`)**:
   - Complete register definitions for global master volume, LFOs, voice control, timbre synthesis banks, filter modes, modulation matrix routes/destinations, and 192 kHz pre-calculated musical note frequency constants.
   - 100% backward/forward compatible aliases for both survey report names and project interface names.
2. **VCSS Audio Driver (`src/sound.s`)**:
   - `sound_init`: Configures zero-page window C mapping (`BANK_SELECT_C = $C0`), sets master volumes to unity ($128$), configures Global LFO1 to 6.0 Hz triangle wave, loads all 4 timbres into VCSS Timbre RAM ($C080–$C0FF), sets up individual voice panning/levels, and initializes sequencer state.
   - `sound_tick`: Synchronous 60 Hz audio engine routine called once per frame from the game's VBLANK loop, eliminating interrupt concurrency bugs. Updates SFX duration timers, applies dynamic low-pass filter cutoff sweeping to tank explosions, manages invader fleet march tempo acceleration based on $\max(4, \text{invaders\_alive\_cnt})$, and advances the 3-byte byte-stream background theme music sequencer.
   - `sfx_play_march`: Triggers the next note of the 4-note descending bass march on Voice 4 (Bb1, A1, Ab1, G1).
   - `sfx_play_laser`: Triggers player missile launch on Voice 5 using hardware EG2-to-Detune pitch sweep (+110 depth).
   - `sfx_start_ufo` / `sfx_stop_ufo`: Controls Voice 6 continuous Mystery UFO warble using hardware Global LFO1-to-Detune modulation (+70 depth).
   - `sfx_play_invader_explosion`: Triggers crisp 8-frame filtered LFSR noise burst on Voice 7.
   - `sfx_play_tank_explosion`: Triggers deep 70-frame sub-bass rumble explosion on Voice 7 with dynamic filter cutoff sweep from 160 down to 40.

---

## 2. Collision-Free Voice & Timbre Architecture

VCSS provides 8 polyphonic voices and 4 timbres. The allocation guarantees zero audio voice collisions:

| Voice | Channel / Function | Timbre | Preset Description | Mix Level (L / R) | Notes / Behavior |
|:---|:---|:---|:---|:---|:---|
| **Voice 0** | Theme Bass | Timbre 0 | Dual detuned Tri/Saw pad | 45 / 45 (Center low) | C2, Ab2, Bb2, G2 bass pulses |
| **Voice 1** | Theme Arpeggio | Timbre 0 | Dual detuned Tri/Saw pad | 50 / 35 (Slight Left) | 16th-note C-minor space arpeggio |
| **Voice 2** | Theme Pad / Chord | Timbre 0 | Dual detuned Tri/Saw pad | 35 / 50 (Slight Right) | Sustained pad tones (C3, Eb3, F3, D3) |
| **Voice 3** | Theme Accent | Timbre 0 | Dual detuned Tri/Saw pad | 40 / 40 (Center) | Atmospheric accents / counterpoint |
| **Voice 4** | Invader March | Timbre 1 | Percussive Square bass | 110 / 110 (Punchy Center) | Descending Bb1 $\to$ A1 $\to$ Ab1 $\to$ G1 |
| **Voice 5** | Player Laser SFX | Timbre 2 | 25% duty pulse + EG2 Mod | 120 / 120 (Wide Stereo) | Hardware pitch sweep (~2.2 kHz $\to$ 293 Hz) |
| **Voice 6** | Mystery UFO SFX | Timbre 2 | Pulse + LFO1 Mod | 90 / 90 (Stereo) | 6.0 Hz continuous warble at Concert A4 |
| **Voice 7** | Explosions SFX | Timbre 3 | LFSR White Noise + Saw | 127 / 127 (Max Stereo) | 8-frame invader burst / 70-frame tank boom |

---

## 3. Detailed Timbre Parameter Presets

Each timbre comprises 32 bytes in VCSS memory ($C080 + M \times 32$):

### Timbre 0: `MUSIC_ATMOSPHERE` ($C080)
- **Oscillator 1**: Triangle wave (Wave 1, Shape 0), Level = 100 ($64).
  - EG1 Envelope: Attack = 220 (soft 15ms swell), Decay = 140, Sustain = 60, Release = 100 (~400ms smooth tail).
- **Oscillator 2**: Sawtooth wave (Wave 2, Shape 0), Level = 50 ($32), Detune = +109 (+4 cents chorus).
  - EG2 Envelope: Attack = 220, Decay = 140, Sustain = 60, Release = 100.
- **Filter**: Enabled ($C0), Stage 2 (12 dB/oct), Low-Pass. Cutoff = 150 (~3.2 kHz warm tone), Resonance = 20, Drive = 64 (unity).
- **Modulation Matrix**: Bypassed.

### Timbre 1: `SFX_MARCH` ($C0A0)
- **Oscillator 1**: Square wave (Wave 3, Shape 0, 50% duty), Level = 127.
  - EG1 Envelope: Attack = 255 (instant onset), Decay = 115 (~130ms punchy decay), Sustain = $80 (**Auto-Release = 1**, Sustain Level = 0), Release = 115.
- **Oscillator 2**: Disabled (Level = 0).
- **Filter**: Enabled ($C0), Stage 2 Low-Pass. Cutoff = 175 (preserves low harmonics, tames piercing treble), Resonance = 45 (analog thud), Drive = 75 (mild saturation).
- **Modulation Matrix**: Bypassed.

### Timbre 2: `SFX_TONAL_SWEEP` ($C0C0)
- **Oscillator 1**: Square wave with 25% pulse width (Wave 3, Shape 4), Level = 127.
  - EG1 Envelope: Attack = 255, Decay = 135, Sustain = 127 (sustains UFO hold), Release = 135.
- **Oscillator 2 / EG2**: Attack = 255, Decay = 140 (~180ms linear pitch decay plunge), Sustain = $80 (**Auto-Release = 1**, Sustain Level = 0), Release = 140.
- **Filter**: Bypassed (Mode = 0) for authentic, razor-sharp 1970s arcade harmonics.
- **Modulation Matrix**:
  - **Slot 1 (Laser)**: Route = `$D4` (Source 4 EG2 $\to$ Destination 13 Osc1 Detune), Depth = `+110`.
  - **Slot 2 (UFO)**: Route = `$D5` (Source 5 Global LFO1 $\to$ Destination 13 Osc1 Detune), Depth = `+70`.

### Timbre 3: `SFX_EXPLOSION` ($C0E0)
- **Noise Generator**: 17-bit Galois LFSR white noise generator, Level = 127.
- **Oscillator 1**: Sawtooth wave (Wave 2, Shape 0), Level = 110 (adds heavy visceral sub-bass body beneath the noise).
- **Filter**: Enabled ($C0), Stage 2 Low-Pass. Cutoff = 130 (dynamically modified), Resonance = 75 (rumbling resonant peak), Drive = 110 (heavy non-linear wavefolding overdrive).
- **Modulation Matrix**: Bypassed.

---

## 4. Background Theme Music Sequencer

A custom, minimalist sci-fi theme in C minor / Dorian mode plays across Voices 0, 1, and 2 in the style of John Carpenter and Tangerine Dream. The music is encoded in a lightweight 3-byte byte-stream format:
- `.byte voice (0..3), note_idx (0..21), velocity (1..127)`: Assigns and triggers note.
- `.byte $FE, delay_frames`: Pauses sequencer for $N$ 60 Hz frames.
- `.byte $FF`: Loops back to start of score.

Progression:
- **Bar 1**: C minor (C2 bass, C3 pad, C3 $\to$ Eb3 $\to$ G3 $\to$ Bb3 $\to$ C4 arpeggio).
- **Bar 2**: Ab major 7th / F minor (Ab2 bass, Eb3 pad, C3 $\to$ Eb3 $\to$ Ab3 $\to$ C4 $\to$ Eb4 arpeggio).
- **Bar 3**: Bb dominant (Bb2 bass, F3 pad, D3 $\to$ F3 $\to$ Bb3 $\to$ D4 $\to$ F4 arpeggio).
- **Bar 4**: G minor / turnaround (G2 bass, D3 pad, D3 $\to$ G3 $\to$ Bb3 $\to$ D4 $\to$ G4 arpeggio).

---

## 5. Verification Results

1. **Compilation & Packaging (`make clean && make`)**:
   - Clean compilation via `ca65` and `ld65` with zero errors.
   - Binary code size: `$0DE8` (3,560 bytes).
   - Multi-segment PRG packaging verified via `tools/pack_prg.py --verify`.
   - Bootable FAT32 `build/sd.img` (64 MB) created with `INVADERS.PRG` and `INVSCORE.DAT`.
2. **Binary Symbol & Data Verification (`verify_sound.py`)**:
   - All 12 public entry points verified in map file at correct addresses.
   - Timbre preset data verified in binary at offset `$0BD1` (memory `$13D1`).
   - March notes table verified: Bb1 (318), A1 (300), Ab1 (283), G1 (267).
3. **Engine Logic Simulation (`test_sound_engine.py`)**:
   - March tempo countdown validated: steps at 55 frames initially, accelerates with remaining invaders, and clamps safely at 4 frames.
   - Laser launch validated: triggers at velocity 127 and auto-mutes at exactly frame 10.
   - Mystery UFO validated: sustains indefinitely at velocity 110 with Concert A4 carrier and mutes cleanly upon `sfx_stop_ufo`.
   - Explosion dynamics validated: invader noise burst lasts exactly 8 frames; player tank explosion lasts 70 frames while sweeping filter cutoff from 160 down to 40, resetting to 130 upon completion.

Milestone 3 is complete and ready for integration.
