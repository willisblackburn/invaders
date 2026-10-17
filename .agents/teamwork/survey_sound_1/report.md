# VC83 Sound Synthesizer (VCSS) System Specification & Space Invaders Audio Design

**Author**: `survey_sound_1` (teamwork_preview_spec_miner)  
**Date**: 2026-10-16  
**Status**: Authoritative Reference Report  
**Target Architecture**: VC83 Retrocomputer (FPGA / `vc83_sim` Simulator) & Space Invaders (`INVADERS.PRG`)

---

## 1. Executive Summary & VCSS Architecture

The **VC83 Sound Synthesizer (VCSS)** is a digital dual-engine sound synthesis system combining analog-inspired subtractive synthesis (reminiscent of the Korg Minilogue) and phase-modulation synthesis (reminiscent of the Yamaha DX-7). 

Key architectural characteristics:
- **Audio Output**: 2-channel 16-bit stereo I2S audio at **48 kHz** master sample rate.
- **Internal Synthesis Engine**: Runs at **192 kHz** (4X oversampled) to eliminate oscillator aliasing, broaden the usable cutoff range of the Chamberlin State Variable Filter (SVF), and handle non-linear drive/wavefolding smoothly before decimation down to 48 kHz via a 32-tap equiripple FIR filter.
- **Clocking**: Asynchronous master audio clock (`i2s_mclk`) running at **24.576 MHz** (512 cycles per 48 kHz stereo frame).
- **Polyphony**: **8 independent polyphonic voices** (Voices 0–7).
- **Timbre Memory**: **4 independent timbre parameter banks** (Timbres 0–3) stored in on-chip distributed RAM. Any voice can be assigned to any of the four timbres dynamically.
- **Oscillators per Voice**: Dual oscillators (Osc 1 and Osc 2) supporting 4 built-in waveforms (Sine, Triangle, Sawtooth, Square) with shape/pulse-width control, plus 8 user-programmable 256-byte Waveform RAM banks.
- **Additional Sources**: 17-bit LFSR white noise generator and an active ring modulator ($\text{Osc 1} \times \text{Osc 2}$) with DC blocking.
- **Modulation**: Per-timbre 4-slot dynamic Modulation Matrix (14 sources, 15 destinations), dual ADSR envelope generators (EG1 amplitude, EG2 dedicated/cycling modulation), smooth polynomial exponential detuning, portamento, and two global shared LFOs.
- **Filters**: 2-stage Chamberlin digital state variable filter (lowpass, highpass, bandpass, notch, allpass, peak) with non-linear saturating drive and wavefolding.
- **Mixer**: 8-channel stereo accumulator with per-channel panning/level controls, master left/right volume, and output soft-clipping with a -2.5 dBFS saturation ceiling.

---

## 2. Memory Banking Setup & Base Addresses

### 2.1 Physical Address Space (20-Bit Wishbone Bus)
- **VCSS Control Registers**: `$C0000`–`$C00FF` (256 bytes)
- **Waveform RAM**: `$C0800`–`$C0FFF` (2,048 bytes; 8 banks × 256 bytes)

### 2.2 65C02 CPU Address Space Mapping
The 65C02 CPU addresses a 16-bit memory space ($0000–$FFFF). Zero page addresses `$00`–`$03` control the four 4 KB bank-switching windows:
- `$00`: Window A (`$A000`–`$AFFF`)
- `$01`: Window B (`$B000`–`$BFFF`)
- `$02`: Window C (`$C000`–`$CFFF`) — **VCSS Sound & Waveform RAM**
- `$03`: Window D (`$D000`–`$DFFF`) — VCGA / I/O / OS

To make VCSS registers and Waveform RAM accessible:
```assembly
    lda #$C0            ; Bank 192 ($C0)
    sta $02             ; Zero page $02: Map into Window C ($C000-$CFFF)
```

Once mapped into Window C:
- **VCSS Control Registers**: Base address **`$C000`**–**`$C0FF`** (256 bytes).
- **Waveform RAM**: Base address **`$C800`**–**`$CFFF`** (2,048 bytes).

---

## 3. Comprehensive VCSS Register Map

The VCSS control space spans 256 contiguous bytes divided into three primary segments:
1. **`$C000`–`$C03F` (64 bytes)**: Global Settings & LFOs (Registers `$C000`–`$C00D` active)
2. **`$C040`–`$C07F` (64 bytes)**: Voice Registers (8 voices × 8 bytes)
3. **`$C080`–`$C0FF` (128 bytes)**: Timbre Registers (4 timbres × 32 bytes)

```
       +--------------------------------------------------------+
$C000  | Global Registers (Master Vol, LFO1, LFO2, Mod Controls)|
       +--------------------------------------------------------+
$C040  | Voice 0 Registers (Pitch, Timbre/Port, Velocity, Mix)   |
$C048  | Voice 1 Registers                                      |
...    | ...                                                    |
$C078  | Voice 7 Registers                                      |
       +--------------------------------------------------------+
$C080  | Timbre 0 (Osc1, Osc2, Detune, Filter, Mod Matrix)      |
$C0A0  | Timbre 1                                               |
$C0C0  | Timbre 2                                               |
$C0E0  | Timbre 3                                               |
       +--------------------------------------------------------+
$C800  | Waveform RAM (8 banks x 256 bytes = 2048 bytes)        |
$CFFF  |                                                        |
       +--------------------------------------------------------+
```

### 3.1 Global Registers (`$C000`–`$C00F`)

| Offset | Address | Name | Format | Range | Description |
|:---|:---|:---|:---|:---|:---|
| `+0` | `$C000` | `MASTER_LEFT` | UQ1.7 | `0–255` | Master left output level (`128` = unity 1.0, `255` = ~2.0X boost). |
| `+1` | `$C001` | `MASTER_RIGHT` | UQ1.7 | `0–255` | Master right output level (`128` = unity 1.0, `255` = ~2.0X boost). |
| `+2` | `$C002` | `INT_ENABLE` | Bitfield | — | Bit 0: Voice 0 Osc 1 phase interrupt enable.<br>Bit 1: Voice 1 Osc 1 phase interrupt enable. |
| `+3` | `$C003` | `INT_STATUS` | Bitfield | — | Bits 0/1: Voice 0 phase cross 0.5/1.0.<br>Bits 2/3: Voice 1 phase cross 0.5/1.0. (Write 1 to clear). |
| `+4` | `$C004` | `MOD_CONTROL1` | UQ0.8 | `0–255` | Global software CV source 1 (Mod Matrix source 10). |
| `+5` | `$C005` | `MOD_CONTROL2` | UQ0.8 | `0–255` | Global software CV source 2 (Mod Matrix source 11). |
| `+6` | `$C006` | `MOD_CONTROL3` | UQ0.8 | `0–255` | Global software CV source 3 (Mod Matrix source 12). |
| `+7` | `$C007` | `MOD_CONTROL4` | UQ0.8 | `0–255` | Global software CV source 4 (Mod Matrix source 13). |
| `+8` | `$C008` | `LFO1_WAVE` | Enum | `0–3` | Global LFO 1 wave: `0`=Sine, `1`=Tri, `2`=Saw, `3`=Square. |
| `+9` | `$C009` | `LFO1_RATE_LO` | UQ-8.24 | `0–255` | LFO 1 cycling rate, low byte (little-endian 16-bit word). |
| `+10` | `$C00A` | `LFO1_RATE_HI` | UQ-8.24 | `0–255` | LFO 1 cycling rate, high byte. |
| `+11` | `$C00B` | `LFO2_WAVE` | Enum | `0–3` | Global LFO 2 wave: `0`=Sine, `1`=Tri, `2`=Saw, `3`=Square. |
| `+12` | `$C00C` | `LFO2_RATE_LO` | UQ-8.24 | `0–255` | LFO 2 cycling rate, low byte (little-endian 16-bit word). |
| `+13` | `$C00D` | `LFO2_RATE_HI` | UQ-8.24 | `0–255` | LFO 2 cycling rate, high byte. |
| `+14`..`+15` | `$C00E`–`$C00F` | *Reserved* | — | — | Unused / reserved. |

### 3.2 Voice Registers (`$C040 + N * 8`, $N \in [0, 7]$)

Each voice occupies an 8-byte slice in distributed RAM:

| Offset | Name | Format | Range | Description |
|:---|:---|:---|:---|:---|
| `+0` | `VOICE_PITCH_LO` | UQ-4.20 | `0–255` | 16-bit oscillator phase step frequency (little-endian low byte). |
| `+1` | `VOICE_PITCH_HI` | UQ-4.20 | `0–255` | 16-bit oscillator phase step frequency (high byte). |
| `+2` | `VOICE_STYLE` | Bitfield | — | **Bits 1:0**: Timbre select (`0`–`3`).<br>**Bits 7:2**: Portamento glide rate (`0` = off/instant jump, `1` = slowest, `63` = fastest glide). |
| `+3` | `VOICE_VELOCITY` | Bitfield | — | **CRITICAL TRIGGER REGISTER**:<br>**Bits 6:0**: Note velocity (`0` = Note Off/silence, `1–127` = Note On intensity).<br>**Bit 7**: Legato flag (`1` = change note without retriggering EG1/EG2 attack).<br>*Writing this register latches the note trigger pulse in hardware.* |
| `+4` | `VOICE_LEFT_LVL` | UQ1.7 | `0–255` | Voice level in left master channel (`128` = unity, `0` = mute). |
| `+5` | `VOICE_RIGHT_LVL`| UQ1.7 | `0–255` | Voice level in right master channel (`128` = unity, `0` = mute). |
| `+6`..`+7` | *Reserved* | — | — | Unused. |

### 3.3 Timbre Registers (`$C080 + M * 32`, $M \in [0, 3]$)

Each timbre parameter block contains 32 bytes configuring synthesis, envelopes, filter, and modulation routing:

| Offset | Name | Format | Range | Description |
|:---|:---|:---|:---|:---|
| `+0` | `OSC1_CTRL` | Bitfield | — | **Bits 7:4**: Waveform (`0`=Sine, `1`=Tri, `2`=Saw, `3`=Square, `8`–`15`=RAM Waves 0–7).<br>**Bits 3:0**: Wave shape control (phase warp, saw split, pulse width). |
| `+1` | `OSC1_ATTACK` | UF4.4+20 | `0–255` | Osc 1 EG attack rate (`255` = immediate rise, `0` = slowest). |
| `+2` | `OSC1_DECAY` | UF4.4+20 | `0–255` | Osc 1 EG decay rate to sustain level. |
| `+3` | `OSC1_SUSTAIN` | Bitfield | — | **Bits 6:0**: Sustain volume level (`0–127`).<br>**Bit 7**: Auto-release mode (`1` = immediately release after decay). |
| `+4` | `OSC1_RELEASE` | UF4.4+20 | `0–255` | Osc 1 EG release rate to silence. |
| `+5` | `OSC1_LEVEL` | UQ0.7 | `0–127` | Output level for Osc 1 (`127` = full volume). |
| `+6` | `OSC2_DETUNE_LO` | Q1.15 | `0–255` | Signed 16-bit pitch detune in 1/32768ths of an octave (low byte). |
| `+7` | `OSC2_DETUNE_HI` | Q1.15 | `0–255` | Signed 16-bit pitch detune (high byte). Little-endian. |
| `+8` | `OSC2_CTRL` | Bitfield | — | Osc 2 Waveform (bits 7:4) and Shape (bits 3:0). Same as Osc 1. |
| `+9` | `OSC2_ATTACK` | UF4.4+20 | `0–255` | Osc 2 EG attack rate. |
| `+10` | `OSC2_DECAY` | UF4.4+20 | `0–255` | Osc 2 EG decay rate. |
| `+11` | `OSC2_SUSTAIN` | Bitfield | — | **Bits 6:0**: Sustain level (`0–127`).<br>**Bit 7**: Auto-release mode. |
| `+12` | `OSC2_RELEASE` | UF4.4+20 | `0–255` | Osc 2 EG release rate. |
| `+13` | `OSC2_LEVEL` | UQ0.7 | `0–127` | Output level for Osc 2 (`127` = full volume). |
| `+14` | `FM_DEPTH` | UQ2.6 | `0–255` | Frequency modulation depth from Osc 2 into Osc 1 (`64` = 1.0 cycle). |
| `+15` | `FEEDBACK_DEPTH`| UQ2.6 | `0–255` | Self-feedback modulation depth from Osc 2 into Osc 2 (`64` = 1.0 cycle). |
| `+16` | `NOISE_LEVEL` | UQ0.7 | `0–127` | White noise LFSR output level. |
| `+17` | `RING_LEVEL` | UQ0.7 | `0–127` | Ring modulator ($\text{Osc 1} \times \text{Osc 2}$) output level. |
| `+18` | `TIMBRE_OPTIONS`| Bitfield | — | **Bit 0**: Hard sync (sync Osc 1 phase reset to Osc 2 cycle).<br>**Bit 1**: EG 2 cycling mode (continuous looping envelope).<br>**Bits 7:4**: Osc 2 octave offset (signed 4-bit, `-8` to `+7` octaves). |
| `+19` | `FILTER_MODE` | Bitfield | — | **Bit 7**: Filter enable (`1` = active, `0` = bypass).<br>**Bit 6**: Stage select (`0` = 1st stage 6 dB/oct, `1` = 2nd stage 12 dB/oct).<br>**Bits 2:0**: Filter type:<br>&bull; `0`: Low-pass (`LPF`)<br>&bull; `1`: High-pass (`HPF`)<br>&bull; `2`: Band-pass (`BPF`)<br>&bull; `3`: Notch (`LPF + HPF`)<br>&bull; `4`: All-pass (`LPF - BPF + HPF`)<br>&bull; `5`: Peak (`2 * BPF`). |
| `+20` | `FILTER_CUTOFF` | DUF3.5+8 | `0–237` | Filter cutoff frequency (`0` = dark, `210` = warm ~5 kHz, `237` = bright 20 kHz max). |
| `+21` | `FILTER_RES` | DUF1.7+1 | `0–255` | Filter resonance damping factor $d = 2 - \text{resonance}$. (`0` = fully damped, `255` = self-oscillation squelch). |
| `+22` | `FILTER_DRIVE` | UQ2.6 | `0–255` | Post-filter amplifier gain (`64` = unity 1.0; `>64` drives wavefolder up to 4X). |
| `+23` | `EG2_DEST_MASK` | Bitfield | — | Dedicated direct EG2 routing bitmask:<br>Bit 0: Osc 1 level<br>Bit 1: Osc 2 level<br>Bit 2: FM depth<br>Bit 3: Feedback depth<br>Bit 4: Noise level<br>Bit 5: Ring level<br>Bit 6: Filter cutoff<br>Bit 7: Filter resonance. |
| `+24` | `MOD_ROUTE_1` | Bitfield | — | Matrix Slot 1: **Bits 3:0** = Source (0–13), **Bits 7:4** = Destination (0–14). |
| `+25` | `MOD_DEPTH_1` | Q1.7 | `-128..+127` | Matrix Slot 1 signed modulation depth (`0` = no effect, negative inverts). |
| `+26` | `MOD_ROUTE_2` | Bitfield | — | Matrix Slot 2 route. |
| `+27` | `MOD_DEPTH_2` | Q1.7 | `-128..+127` | Matrix Slot 2 signed depth. |
| `+28` | `MOD_ROUTE_3` | Bitfield | — | Matrix Slot 3 route. |
| `+29` | `MOD_DEPTH_3` | Q1.7 | `-128..+127` | Matrix Slot 3 signed depth. |
| `+30` | `MOD_ROUTE_4` | Bitfield | — | Matrix Slot 4 route. |
| `+31` | `MOD_DEPTH_4` | Q1.7 | `-128..+127` | Matrix Slot 4 signed depth. |

### 3.4 Modulation Matrix Source and Destination Indices

#### Modulation Sources (Bits 3:0 of Route Byte)
| ID | Source Name | Signal Format | Description |
|:---|:---|:---|:---|
| `0` | Constant +1.0 | Q1.15 (`32767`) | Fixed DC offset for static bias shifts. |
| `1` | Note Pitch | UQ0.8 | Upper 8 bits of active voice phase step rate. |
| `2` | Velocity | UQ0.7 $\to$ UQ0.15 | Active voice strike velocity. |
| `3` | EG 1 | UQ0.7 $\to$ UQ0.15 | Amplitude envelope generator output. |
| `4` | EG 2 | UQ0.7 $\to$ UQ0.15 | Modulation envelope generator output. |
| `5` | Global LFO 1 | Q1.15 | Shared LFO 1 output ($\pm 1.0$). |
| `6` | Global LFO 2 | Q1.15 | Shared LFO 2 output ($\pm 1.0$). |
| `7` | Oscillator 2 | Q1.15 | Audio-rate modulation from Osc 2. |
| `8` | Noise | Q1.15 | Audio-rate modulation from 17-bit LFSR. |
| `9` | Ring Modulator | Q1.15 | Audio-rate modulation from ring modulator. |
| `10` | Mod Control 1 | UQ0.8 $\to$ UQ0.15 | Global register `$C004` software CV. |
| `11` | Mod Control 2 | UQ0.8 $\to$ UQ0.15 | Global register `$C005` software CV. |
| `12` | Mod Control 3 | UQ0.8 $\to$ UQ0.15 | Global register `$C006` software CV. |
| `13` | Mod Control 4 | UQ0.8 $\to$ UQ0.15 | Global register `$C007` software CV. |
| `14–15` | *Unused* | — | Outputs 0. |

#### Modulation Destinations (Bits 7:4 of Route Byte)
| ID | Destination Name | Target Format | Description |
|:---|:---|:---|:---|
| `0` | None / Discard | — | Slot disabled. |
| `1` | Osc 1 Level | UQ0.7 | Modulates Osc 1 output volume. |
| `2` | Osc 2 Level | UQ0.7 | Modulates Osc 2 output volume. |
| `3` | Noise Level | UQ0.7 | Modulates white noise output volume. |
| `4` | Ring Level | UQ0.7 | Modulates ring modulator output volume. |
| `5` | FM Depth | UQ2.6 | Modulates FM phase modulation intensity. |
| `6` | Feedback Depth | UQ2.6 | Modulates Osc 2 self-feedback intensity. |
| `7` | Filter Cutoff | DUF3.5+8 | Modulates Chamberlin filter cutoff frequency. |
| `8` | Filter Resonance | DUF1.7+1 | Modulates filter resonance damping. |
| `9` | Filter Drive | UQ2.6 | Modulates post-filter gain / wavefolder. |
| `10` | Mod Depth 2 | Q1.7 | Modulates slot 2 depth (modulation chaining). |
| `11` | Mod Depth 3 | Q1.7 | Modulates slot 3 depth (modulation chaining). |
| `12` | Mod Depth 4 | Q1.7 | Modulates slot 4 depth (modulation chaining). |
| `13` | Osc 1 Detune | Q1.15 | Modulates Osc 1 pitch ($\pm$ octaves / vibrato). |
| `14` | Osc 2 Detune | Q1.15 | Modulates Osc 2 pitch ($\pm$ octaves / vibrato). |
| `15` | *Unused* | — | Discard. |

---

## 4. Pitch Calculations, Tuning Tables, & Formats

### 4.1 Note Pitch Calculation Formula
The 16-bit note pitch register holds a UQ-4.20 fixed-point phase increment calculated against the 192 kHz internal oversampling rate:

$$\text{Note Register Value} = \operatorname{round}\left( \frac{f_{\text{Hz}}}{192{,}000} \times 1{,}048{,}576 \right) = \operatorname{round}( f_{\text{Hz}} \times 5.4613333 )$$

Values are written to the voice registers in **little-endian byte order** (low byte at offset `+0`, high byte at offset `+1`).

### 4.2 Comprehensive Note Frequency Reference Table
The table below provides the exact 16-bit words and split hex bytes for musical notes across 5 octaves (A0 through B5):

| Note | Frequency | Decimal Word | Hex Word | Low Byte (`+0`) | High Byte (`+1`) |
|:---|:---|:---|:---|:---|:---|
| **A1** | 55.00 Hz | 300 | `$012C` | `$2C` (44) | `$01` (1) |
| **A#1 / Bb1** | 58.27 Hz | 318 | `$013E` | `$3E` (62) | `$01` (1) |
| **B1** | 61.74 Hz | 337 | `$0151` | `$51` (81) | `$01` (1) |
| **C2** | 65.41 Hz | 357 | `$0165` | `$65` (101) | `$01` (1) |
| **C#2 / Db2** | 69.30 Hz | 378 | `$017A` | `$7A` (122) | `$01` (1) |
| **D2** | 73.42 Hz | 401 | `$0191` | `$91` (145) | `$01` (1) |
| **D#2 / Eb2** | 77.78 Hz | 425 | `$01A9` | `$A9` (169) | `$01` (1) |
| **E2** | 82.41 Hz | 450 | `$01C2` | `$C2` (194) | `$01` (1) |
| **F2** | 87.31 Hz | 477 | `$01DD` | `$DD` (221) | `$01` (1) |
| **F#2 / Gb2** | 92.50 Hz | 505 | `$01F9` | `$F9` (249) | `$01` (1) |
| **G2** | 98.00 Hz | 535 | `$0217` | `$17` (23) | `$02` (2) |
| **G#2 / Ab2** | 103.83 Hz | 567 | `$0237` | `$37` (55) | `$02` (2) |
| **A2** | 110.00 Hz | 601 | `$0259` | `$59` (89) | `$02` (2) |
| **B2** | 123.47 Hz | 674 | `$02A2` | `$A2` (162) | `$02` (2) |
| **C3** | 130.81 Hz | 714 | `$02CA` | `$CA` (202) | `$02` (2) |
| **D3** | 146.83 Hz | 802 | `$0322` | `$22` (34) | `$03` (3) |
| **E3** | 164.81 Hz | 900 | `$0384` | `$84` (132) | `$03` (3) |
| **F3** | 174.61 Hz | 954 | `$03BA` | `$BA` (186) | `$03` (3) |
| **G3** | 196.00 Hz | 1070 | `$042E` | `$2E` (46) | `$04` (4) |
| **A3** | 220.00 Hz | 1201 | `$04B1` | `$B1` (177) | `$04` (4) |
| **B3** | 246.94 Hz | 1349 | `$0545` | `$45` (69) | `$05` (5) |
| **C4 (Middle C)** | 261.63 Hz | 1429 | `$0595` | `$95` (149) | `$05` (5) |
| **D4** | 293.66 Hz | 1604 | `$0644` | `$44` (68) | `$06` (6) |
| **E4** | 329.63 Hz | 1800 | `$0708` | `$08` (8) | `$07` (7) |
| **F4** | 349.23 Hz | 1907 | `$0773` | `$73` (115) | `$07` (7) |
| **G4** | 392.00 Hz | 2141 | `$085D` | `$5D` (93) | `$08` (8) |
| **A4 (Concert A)**| 440.00 Hz | 2403 | `$0963` | `$63` (99) | `$09` (9) |
| **B4** | 493.88 Hz | 2697 | `$0A89` | `$89` (137) | `$0A` (10) |
| **C5** | 523.25 Hz | 2858 | `$0B2A` | `$2A` (42) | `$0B` (11) |
| **D5** | 587.33 Hz | 3208 | `$0C88` | `$88` (136) | `$0C` (12) |
| **E5** | 659.25 Hz | 3600 | `$0E10` | `$10` (16) | `$0E` (14) |
| **A5** | 880.00 Hz | 4806 | `$12C6` | `$C6` (198) | `$12` (18) |

### 4.3 LFO Rate Calculation
Global LFOs update phase at the 48 kHz output rate with a UQ-8.24 accumulator format:
$$\text{LFO Rate Register} = \operatorname{round}\left( \frac{f_{\text{LFO}}}{48{,}000} \times 16{,}777{,}216 \right) = \operatorname{round}( f_{\text{LFO}} \times 349.525 )$$

- **0.5 Hz Slow Sweep**: $0.5 \times 349.5 \approx 175$ (`$00AF`)
- **2.9 Hz Vibrato**: $2.93 \times 349.5 \approx 1024$ (`$0400` $\implies$ Low `$00`, High `$04`)
- **5.5 Hz UFO Warble**: $5.5 \times 349.5 \approx 1922$ (`$0782` $\implies$ Low `$82`, High `$07`)
- **6.0 Hz Fast Warble**: $6.0 \times 349.5 \approx 2097$ (`$0831` $\implies$ Low `$31`, High `$08`)

---

## 5. Space Invaders Sound Effects Design & Patches

### 5.1 Voice and Timbre Allocation Budget (100% Collision-Free)

VCSS provides 8 voices and 4 timbres. By partitioning the voices cleanly between background music and real-time sound effects, all sound effects can fire concurrently without interrupting the music:

```
+-------------------------------------------------------------------------------+
| VCSS HARDWARE (8 VOICES, 4 TIMBRES)                                           |
+------------------------------------+------------------------------------------+
| BACKGROUND THEME MUSIC (Voices 0-3)| SOUND EFFECTS (Voices 4-7)               |
| • Voice 0: Bass / Arp (Timbre 0)   | • Voice 4: Invader March (Timbre 1)      |
| • Voice 1: Lead Melody (Timbre 0)  | • Voice 5: Player Missile Launch (Timb 2)|
| • Voice 2: Mid Pad / Chord (Timb 0)| • Voice 6: Mystery UFO Warble (Timbre 2) |
| • Voice 3: Counterpoint (Timbre 0) | • Voice 7: Explosions (Timbre 3)         |
+------------------------------------+------------------------------------------+
```

#### Timbre Assignment Matrix
- **Timbre 0**: `MUSIC_ATMOSPHERE` — Dual detuned sawtooth/triangle pad, warm Chamberlin low-pass filter, smooth 400ms release envelope.
- **Timbre 1**: `SFX_MARCH` — Punchy, percussive square/triangle bass thud, auto-release percussive envelope, filtered with gentle resonance.
- **Timbre 2**: `SFX_TONAL_SWEEP` — Pitch-swept synth laser and LFO-modulated UFO warble (Osc 1 square, EG2 or LFO1 modulating Detune).
- **Timbre 3**: `SFX_EXPLOSION` — 17-bit LFSR white noise generator + low-frequency saw sub-boom, heavy Chamberlin overdrive (`Drive = 110`), auto-release envelope.

---

### 5.2 SFX 1: The 4-Note Descending Bass Invader March

#### Musical & Historical Analysis
The arcade Space Invaders fleet march consists of four descending bass frequencies repeated sequentially: `Tone 1 -> Tone 2 -> Tone 3 -> Tone 4 -> Tone 1...`
In the 1978 Midway arcade hardware, these tones were produced by discrete analog timer circuits at approximately 58 Hz, 55 Hz, 52 Hz, and 49 Hz.

#### VCSS Pitch Tuning
- **Note 0 (High)**: ~58.27 Hz (A#1 / Bb1) $\implies$ Register Value = **318** (`$013E`: Low `$3E`, High `$01`)
- **Note 1 (Mid-High)**: ~55.00 Hz (A1) $\implies$ Register Value = **300** (`$012C`: Low `$2C`, High `$01`)
- **Note 2 (Mid-Low)**: ~51.91 Hz (G#1 / Ab1) $\implies$ Register Value = **283** (`$011B`: Low `$1B`, High `$01`)
- **Note 3 (Low)**: ~48.99 Hz (G1) $\implies$ Register Value = **267** (`$010B`: Low `$0B`, High `$01`)

#### Timbre 1 Configuration (`SFX_MARCH` at `$C0A0`):
- **Osc 1**: Square wave (`$30`), 50% pulse width (`Shape = 0`).
- **Osc 1 Envelope**: `Attack = 255` (instant), `Decay = 115` (~130ms punchy decay), `Sustain = $80` (0 level with **Auto-Release = 1**), `Release = 115`.
- **Osc 1 Level**: `127` (full volume).
- **Osc 2**: Off (`Level = 0`).
- **Filter**: Enabled (`$C0`), Stage 2 tap, Low-pass. `Cutoff = 175` (keeps body, removes harsh high harmonics), `Resonance = 45` (subtle analog thump), `Drive = 75` (mild saturation).
- **Mod Matrix**: Bypassed / inactive.

#### Dynamic Tempo Speedup Algorithm
In the arcade original, the fleet tempo is locked to invader movement. Because the game moves **one alive invader per 60 Hz frame**, moving the full 55-invader formation takes 55 frames (~0.92 seconds) between note beats at the start. As invaders are destroyed, the frame period per cycle drops proportionally:
$$\text{March Period (frames)} = \max\left(4, \text{Alive Invader Count}\right)$$
When only 1 invader remains, the note triggers every 4 frames (15 notes/second!), creating intense panic and arcade authenticity.

---

### 5.3 SFX 2: Player Missile Launch (Pitch-Swept Synth Laser)

#### Sound Profile
The player laser cannon produces a bright, rapid downward pitch sweep from ~2.2 kHz down to ~350 Hz over approximately 150 milliseconds.

#### Synthesis via Hardware Modulation Matrix (Hands-Free CPU Operation)
By assigning Timbre 2's Modulation Matrix to route **EG 2** to **Osc 1 Detune**, the pitch sweep executes entirely in hardware with zero CPU intervention after triggering:
1. `Osc 1`: Square wave (`$34` $\implies$ 25% duty cycle pulse for authentic 1970s arcade twang).
2. `EG 1 (Amplitude)`: `Attack = 255`, `Decay = 135` (~160ms decay), `Sustain = $80` (Auto-release), `Release = 135`.
3. `EG 2 (Pitch Decay)`: `Attack = 255`, `Decay = 140` (~180ms linear pitch decay drop), `Sustain = $80` (Auto-release).
4. `Mod Matrix Slot 1` (Offset `+24`, `+25` at `$C0D8`):
   - `Route`: Source 4 (EG2) $\to$ Destination 13 (Osc 1 Detune) $\implies$ Byte = `(13 << 4) | 4 = $D4` (decimal 212).
   - `Depth`: `+110` (strong downward pitch plunge).
5. Base Pitch: Written to Voice 5 as **1604** (`$0644`, D4 ~293 Hz). The +110 detune offset elevates the start frequency above 2 kHz and sweeps down to base frequency.

---

### 5.4 SFX 3: Mystery UFO Warble (Continuous LFO Frequency Modulation)

#### Sound Profile
When the red Mystery Saucer flies across the upper playfield, it emits an eerie, oscillating high-pitched warble: a ~450 Hz carrier wave vibrato-modulated at ~6.0 Hz.

#### Hardware Configuration (Using Global LFO 1 & Voice 6)
- **Global LFO 1 Registers** (`$C008`–`$C00A`):
  - `LFO1_WAVE` (`$C008`): `1` (Triangle wave for smooth analog warble).
  - `LFO1_RATE` (`$C009`–`$C00A`): `2097` (`$0831` $\implies$ Low `$31`, High `$08`, exactly 6.0 Hz).
- **Timbre 2 Slot 2 Mod Matrix** (`$C0DA`–`$C0DB`):
  - `Route`: Source 5 (Global LFO 1) $\to$ Destination 13 (Osc 1 Detune) $\implies$ Byte = `(13 << 4) | 5 = $D5` (decimal 213).
  - `Depth`: `+70` (wide $\pm 2.5$ semitone warble depth).
- **Voice 6 Control**:
  - `Base Pitch`: **2403** (`$0963`, Concert A4 = 440 Hz).
  - `Timbre`: Timbre 2 (`Style = $02`).
  - `Mix Level`: Center pan (`Left = 90, Right = 90`).
  - `Trigger on UFO Spawn`: Write `127` to Voice 6 Velocity (`$C073`). The note holds sustained while the UFO is on screen.
  - `Mute on UFO Despawn / Hit`: Write `0` to Voice 6 Velocity (`$C073`).

---

### 5.5 SFX 4 & 5: Invader Explosion & Player Tank Explosion

Both explosions share **Timbre 3** (`SFX_EXPLOSION` at `$C0E0`), driven on **Voice 7**:

#### Timbre 3 Base Parameters
- **Noise Generator**: `Noise Level = 127` (full white noise LFSR).
- **Osc 1**: Sawtooth wave (`$20`), `Level = 110` (adds visceral low-frequency harmonic rumble beneath the noise).
- **Chamberlin Filter**: Enabled (`$C0`), Low-pass Stage 2.
  - `Cutoff = 130` (subdued high sizzle, massive low-end body).
  - `Resonance = 75` (rumbling resonant peak).
  - `Drive = 110` (heavy non-linear wavefolding for aggressive arcade punch).

#### Invader Explosion (Short, Sharp Burst)
- **Voice 7 Pitch**: Note = **401** (D2).
- **Voice 7 Trigger**: Write `110` to Voice 7 Velocity (`$C07B`).
- **Duration / Mute**: The sound engine timer holds the note for **8 frames (~133 ms)**, then writes `0` to Voice 7 Velocity.

#### Player Tank Explosion (Massive Saturated Low Boom)
- **Voice 7 Pitch**: Note = **180** (~33 Hz sub-audio rumble).
- **Timbre 3 Cutoff Modulation**: The sound engine updates `Filter Cutoff` (`$C0F4`) from `160` sweeping down to `40` over 60 frames.
- **Voice 7 Trigger**: Write `127` to Voice 7 Velocity (`$C07B`).
- **Duration / Mute**: The sound engine timer holds the blast for **70 frames (~1.16 seconds)** while the player tank death animation plays.

---

## 6. Background Theme Music Design

Requirement R5 specifies:
> "Play a quiet, atmospheric background theme melody during gameplay alongside distinct sound effects... quiet, atmospheric melody running alongside SFX without voice collision."

### 6.1 Musical Arrangement Concept
In the 1978 original, there was no background music—only the heavy 4-note invader heartbeat. For this modern retrocomputer enhancement, we implement a **dark, atmospheric, minimalist space arpeggio** that complements rather than competes with the invader march:
- **Style**: John Carpenter / Tangerine Dream minimalist sci-fi sequence in C minor / Dorian mode.
- **Mix Level**: Mixed at low volume (`Voice Left/Right = 35–45` vs. SFX levels `90–127`) so it sits comfortably in the acoustic background.
- **Timbre 0 (`MUSIC_ATMOSPHERE` at `$C080`)**:
  - `Osc 1`: Triangle wave (`$10`, Shape 0), `Level = 100`.
  - `Osc 2`: Sawtooth wave (`$20`, Shape 0), `Level = 50`, `Detune = +109` (+4 cents acoustic chorus).
  - `Filter`: Enabled (`$C0`), Stage 2 Low-pass. `Cutoff = 150` (soft, warm timbre), `Resonance = 20`, `Drive = 64` (clean unity gain).
  - `Envelopes`: `Attack = 220` (soft 15ms swell), `Decay = 140`, `Sustain = 60`, `Release = 100` (~400ms smooth note tail).

### 6.2 Compact Byte Stream Sequencer Format
Music data is encoded in a lightweight 3-byte event format easily parsed in 65C02 assembly:
```
Byte 0: Voice Number (0-3) or $FF (End of Song / Loop) or $FE (Tick Delay Marker)
Byte 1: Pitch Index / Note Value (High byte or chromatic index; 0 = Note Off / Rest)
Byte 2: Velocity / Duration
```

---

## 7. 65C02 Playback Engine Architecture

### 7.1 Interrupt-Driven vs. Frame-Polled Evaluation

| Evaluation Criteria | Interrupt-Driven (VCGA/VCSS IRQ) | Frame-Polled (`sound_tick` per VBLANK) |
|:---|:---|:---|
| **Simplicity & Predictability** | High context-switching overhead (saving A, X, Y, zero-page bank registers). | Zero interrupt overhead; perfectly deterministic execution. |
| **API Re-entrancy Risk** | High: OS API functions share argument slots `$04`–`$07`. IRQ calling API causes corruption. | None: Sound updates run strictly inside the synchronous frame loop. |
| **Game Synchronization** | Harder: March tempo must sync with live invader movement cursor. | Natural: Invader step and sound march update in the exact same frame boundary. |
| **`sim65` Unit Testability** | Complex: Requires mock CPU IRQ vectors and interrupt simulation. | **Trivial**: `tests/*_test.c` simply calls `sound_tick()` in a loop and asserts state. |

**Architectural Decision**: Adopt a **Synchronous 60 Hz Frame-Polled Sequencer** (`sound_tick`). The main game loop calls `sound_tick` once per frame after VBLANK synchronization.

### 7.2 Playback Engine Architecture Diagram

```
                 +-------------------------------+
                 |  60 Hz Main Game Loop Frame   |
                 +---------------+---------------+
                                 |
                                 v
                 +-------------------------------+
                 |     CALL sound_tick           |
                 +---------------+---------------+
                                 |
         +-----------------------+-----------------------+
         |                                               |
         v                                               v
+-------------------------------+               +-------------------------------+
|     SFX Engine Subsystem      |               |     Music Sequencer Subsystem |
+-------------------------------+               +-------------------------------+
| 1. March Timer:               |               | 1. Decrement track timers     |
|    If tick == 0:              |               | 2. If timer == 0:             |
|    - Play Note[march_idx]     |               |    - Read next song event     |
|    - march_idx = (idx+1) & 3  |               |    - Update Voice 0-3 pitch   |
|    - timer = max(4, invaders) |               |    - Write Velocity (Trigger) |
| 2. Laser / Explosion Timers:  |               +-------------------------------+
|    - Decrement sfx_timer      |
|    - If expired: Mute Voice   |
+-------------------------------+
```

### 7.3 Assembly Sound Driver Interface (`src/sound.s`)

The sound module exposes four public assembly subroutines:
1. `sound_init`: Configures Zero Page `$02 = $C0`, writes master output volumes, initializes Timbres 0–3, and silences all 8 voices.
2. `sound_tick`: Called once per 60 Hz frame. Handles music sequence ticks, march tempo counter, and SFX expiration timers.
3. `sfx_play_march`: Triggers the next note of the descending 4-note march on Voice 4.
4. `sfx_play_laser`: Fires player missile laser on Voice 5.
5. `sfx_play_ufo_start` / `sfx_play_ufo_stop`: Enables/disables UFO warble on Voice 6.
6. `sfx_play_invader_hit`: Fires crisp invader explosion on Voice 7.
7. `sfx_play_player_hit`: Fires deep rumbling player tank explosion on Voice 7.

#### Register Equates Include File (`src/vcss.inc`)
```assembly
; ==============================================================================
; VC83 Sound Synthesizer (VCSS) Hardware Equates
; Mapped into CPU Window C ($C000-$CFFF) when Zero Page $02 = $C0
; ==============================================================================

VCSS_BASE           = $C000

; Global Registers ($C000-$C00D)
VCSS_MASTER_LEFT    = VCSS_BASE + $00
VCSS_MASTER_RIGHT   = VCSS_BASE + $01
VCSS_INT_ENABLE     = VCSS_BASE + $02
VCSS_INT_STATUS     = VCSS_BASE + $03
VCSS_MOD_CTRL1      = VCSS_BASE + $04
VCSS_MOD_CTRL2      = VCSS_BASE + $05
VCSS_MOD_CTRL3      = VCSS_BASE + $06
VCSS_MOD_CTRL4      = VCSS_BASE + $07
VCSS_LFO1_WAVE      = VCSS_BASE + $08
VCSS_LFO1_RATE_LO   = VCSS_BASE + $09
VCSS_LFO1_RATE_HI   = VCSS_BASE + $0A
VCSS_LFO2_WAVE      = VCSS_BASE + $0B
VCSS_LFO2_RATE_LO   = VCSS_BASE + $0C
VCSS_LFO2_RATE_HI   = VCSS_BASE + $0D

; Voice Offsets ($C040 + N * 8, N = 0..7)
VCSS_VOICE_BASE     = VCSS_BASE + $40
VOICE_STRIDE        = 8
V_PITCH_LO          = 0
V_PITCH_HI          = 1
V_STYLE             = 2         ; Bits 1:0 = Timbre, Bits 7:2 = Portamento
V_VELOCITY          = 3         ; Bit 7 = Legato, Bits 6:0 = Velocity (TRIGGER)
V_LEFT_LEVEL        = 4
V_RIGHT_LEVEL       = 5

; Timbre Offsets ($C080 + M * 32, M = 0..3)
VCSS_TIMBRE_BASE    = VCSS_BASE + $80
TIMBRE_STRIDE       = 32
T_OSC1_CTRL         = 0         ; Bits 7:4 = Wave, Bits 3:0 = Shape
T_OSC1_ATTACK       = 1
T_OSC1_DECAY        = 2
T_OSC1_SUSTAIN      = 3         ; Bit 7 = Auto-Release, Bits 6:0 = Sustain Level
T_OSC1_RELEASE      = 4
T_OSC1_LEVEL        = 5
T_OSC2_DETUNE_LO    = 6
T_OSC2_DETUNE_HI    = 7
T_OSC2_CTRL         = 8
T_OSC2_ATTACK       = 9
T_OSC2_DECAY        = 10
T_OSC2_SUSTAIN      = 11
T_OSC2_RELEASE      = 12
T_OSC2_LEVEL        = 13
T_FM_DEPTH          = 14
T_FEEDBACK_DEPTH    = 15
T_NOISE_LEVEL       = 16
T_RING_LEVEL        = 17
T_OPTIONS           = 18        ; Bit 0 = Sync, Bit 1 = EG2 Cyc, Bits 7:4 = Octave
T_FILTER_MODE       = 19        ; Bit 7 = En, Bit 6 = Stage, Bits 2:0 = Type
T_FILTER_CUTOFF     = 20
T_FILTER_RES        = 21
T_FILTER_DRIVE      = 22
T_EG2_DEST_MASK     = 23
T_MOD_ROUTE1        = 24        ; Bits 7:4 = Dest, Bits 3:0 = Source
T_MOD_DEPTH1        = 25
T_MOD_ROUTE2        = 26
T_MOD_DEPTH2        = 27
T_MOD_ROUTE3        = 28
T_MOD_DEPTH3        = 29
T_MOD_ROUTE4        = 30
T_MOD_DEPTH4        = 31
```

---

## 8. Specification Miner Tables

### 8.1 Features Discovered

| # | Category | Feature | Description | Inputs | Outputs | Error Behavior | Discovered Via |
|:---|:---|:---|:---|:---|:---|:---|:---|
| 1 | Memory Bus | Banking Window C | Maps VCSS registers and Waveform RAM into CPU `$C000`–`$CFFF`. | Write `$C0` to ZP `$02` | Window C access | Invalid bank yields open bus / crash | `doc/vcss_quick_start.md` |
| 2 | Mixer | Master Stereo Gain | Controls master left/right volume with UQ1.7 multiplier. | `$C000`, `$C001` (0–255; 128=unity) | Stereo output | Levels >128 drive mixer soft clipper | `vcss_overview` & RTL |
| 3 | Voice | Velocity Note Trigger | Initiates note onset on active voice. | `$C043 + N*8` (bits 6:0 velocity) | EG1/2 enter Attack | Writing 0 initiates Release phase | `vcss_device.cpp:64` |
| 4 | Voice | Legato Trigger | Changes note frequency without retriggering envelopes if voice active. | Bit 7 of Velocity (`$80`) | Retains EG level | If voice was idle, triggers normal Attack | `vcss_envelope_generator.h:44` |
| 5 | Voice | Portamento Glide | Logarithmic pitch glide between consecutive notes. | Bits 7:2 of `$C042 + N*8` (0–63) | Smooth pitch slew | Value 0 disables (instant jump) | `vcss_voice.h:129` |
| 6 | Voice | Stereo Panning | Per-voice left/right channel volume scaling. | `$C044`, `$C045` (0–255; 128=unity) | Stereo bus mix | Value 0 mutes channel | `vcss_device.cpp:133` |
| 7 | Timbre | Built-in Waveforms | Dual oscillators produce Sine, Triangle, Saw, Square. | Bits 7:4 of `T_OSC_CTRL` (0–3) | Q1.15 audio sample | Values 4–7 reserved / wrap | `vcss_waveform_generator.h:48` |
| 8 | Timbre | Wave Shape / PWM | Phase warp (Sine/Tri), secondary saw (Saw), duty cycle (Square). | Bits 3:0 of `T_OSC_CTRL` (0–15) | Harmonic modulation| Value 0 = 50% duty / unwarped | `vcss_waveform_generator.h:21` |
| 9 | Timbre | Custom Wave RAM | Plays single-cycle 256-byte waveforms from Waveform RAM. | Bits 7:4 = `8–15` (Bank 0–7) | Custom audio sample| Values read from `$C800`–`$CFFF` | `doc/vcss_quick_start.md:226` |
| 10 | Timbre | Polynomial Detuning | Smooth exponential detuning in 1/32768th octave units. | 16-bit signed Q1.15 (`T+6`, `T+7`)| Target phase delta | Out-of-range detunes clamped in DSP | `vcss_voice.h:213` |
| 11 | Timbre | Octave Shift | Signed octave shift for Oscillator 2 (-8 to +7 octaves). | Bits 7:4 of `T_OPTIONS` (signed) | Bit-shifted rate | Overflow bits clamped to 24-bit max | `vcss_voice.h:228` |
| 12 | Timbre | Auto-Release Mode | Envelopes automatically enter Release immediately after Decay. | Bit 7 of `T_SUSTAIN` (`$80`) | Percussive envelope| Bypasses sustain phase hold | `vcss_envelope_generator.h:74` |
| 13 | Timbre | EG2 Cycling Mode | Envelope 2 continuously loops Attack $\to$ Decay $\to$ Attack. | Bit 1 of `T_OPTIONS` | Cyclic LFO-like mod| Ignored if gate is low (vel = 0) | `vcss_envelope_generator.h:76` |
| 14 | Timbre | Hard Sync | Forces Oscillator 1 phase reset when Oscillator 2 completes cycle. | Bit 0 of `T_OPTIONS` | Hard sync harmonics| No effect if Osc 2 rate is zero | `vcss_voice.h:254` |
| 15 | Timbre | Phase FM Synthesis | Linear frequency modulation of Osc 1 phase by Osc 2. | `T_FM_DEPTH` (UQ2.6; 64=1.0) | Phase modulation | Extreme values produce metallic noise | `vcss_voice.h:271` |
| 16 | Timbre | Self Feedback | Modulates Osc 2 phase by Osc 2 itself. | `T_FEEDBACK_DEPTH` (UQ2.6; 64=1.0) | Harmonic enrichment| Extreme values produce white noise | `vcss_voice.h:272` |
| 17 | Timbre | Noise Generator | 17-bit Galois LFSR pseudo-random white noise. | `T_NOISE_LEVEL` (UQ0.7, 0–127) | White noise audio | Level 0 turns off noise contribution | `vcss_voice.h:148` |
| 18 | Timbre | Ring Modulator | Multiplies Osc 1 $\times$ Osc 2 with DC blocking filter. | `T_RING_LEVEL` (UQ0.7, 0–127) | Sum/diff sidebands | Level 0 turns off ring mod | `vcss_voice.h:259` |
| 19 | Timbre | Chamberlin SVF | 2-stage state-variable filter: LP, HP, BP, Notch, Allpass, Peak. | `T_FILTER_MODE` (bits 2:0) | Filtered audio | Mode >5 defaults to silence | `vcss_filter.h:118` |
| 20 | Timbre | Filter Cutoff | Sets filter cutoff frequency relative to 192 kHz rate. | `T_FILTER_CUTOFF` (DUF3.5+8; 0–237)| Cutoff $\alpha$ coeff | Values >237 cause Nyquist aliasing | `vcss_overview.md:607` |
| 21 | Timbre | Filter Resonance | Sets Chamberlin damping factor $d = 2 - \text{resonance}$. | `T_FILTER_RES` (DUF1.7+1; 0–255) | Resonant peak $Q$ | Value 255 approaches self-oscillation | `vcss_filter.h:47` |
| 22 | Timbre | Drive & Wavefolder | Amplifies signal up to 4X and applies non-linear wavefolding. | `T_FILTER_DRIVE` (UQ2.6; 64=1.0) | Soft wavefolding | Signal clamped smoothly at Q1.15 | `vcss_drive.h` & `vcss_voice.h:284` |
| 23 | Timbre | Dedicated EG2 Mask | Hardwired routing of EG2 to 8 synthesis parameters. | `T_EG2_DEST_MASK` (8-bit bitmask) | Direct parameter mod| Setting all 0 disables direct EG2 | `vcss_voice.h:195` |
| 24 | Timbre | Modulation Matrix | 4 dynamic routing slots connecting 14 sources to 15 destinations. | Slots 1–4 Route & Depth | Dynamic parameter mod| Dest 0 discards modulation | `vcss_mod_matrix.h` |
| 25 | Global | Shared LFOs | Dual global low-frequency oscillators (0.01 Hz – 50 Hz). | `$C008`–`$C00D` (Wave, Rate) | Mod Matrix source | Rate 0 stops LFO phase progression | `vcss_device.cpp:113` |
| 26 | Global | Software Mod Controls | 4 software-written CV registers available to Mod Matrix. | `$C004`–`$C007` (UQ0.8, 0–255) | Mod Matrix sources | Values latched at frame start (`count=0`)| `vcss_device.cpp:106` |
| 27 | Timing | Decimation FIR | 32-tap equiripple FIR filter decimate 192 kHz $\to$ 48 kHz. | Internal 4X sub-samples | Decimated 48 kHz | Clamps to Q1.15 prevent overflow | `vcss_cycle_schedule.md:68` |
| 28 | Mixer | Soft Output Clipper | Non-linear gentle saturation above -6 dBFS with -2.5 dBFS ceiling. | Master stereo mix bus | Clean saturated mix | Eliminates harsh digital wrapping | `vcss_soft_clipper.h` |

---

### 8.2 Edge Cases

| # | Feature | Input / Condition | Observed Hardware / Simulator Behavior |
|:---|:---|:---|:---|
| 1 | Note Trigger | Write to pitch registers (`VOICE_PITCH_LO/HI`) only | Pitch updates immediately (or begins gliding if portamento $>0$), but envelopes do NOT retrigger. Envelopes only retrigger upon writing `VOICE_VELOCITY`. |
| 2 | Note Off | Write `0` to `VOICE_VELOCITY` | Voice does NOT cut off abruptly; EG enters the Release phase and fades out according to `OSC_RELEASE` rate. If release is long, voice continues sounding. |
| 3 | Legato Trigger | Write to `VOICE_VELOCITY` with Bit 7 = 1 (`$80 | vel`) | If envelope is currently in Attack, Decay, or Sustain, EG does not reset to 0; it stays at current level. If voice was in IDLE or RELEASE, it triggers Attack normally. |
| 4 | Auto-Release | Bit 7 of `T_SUSTAIN` set (`$80`), key held down | Once the Attack and Decay phases conclude, the envelope immediately transitions to Release and decays to zero, ignoring the fact that velocity $>0$. |
| 5 | Filter Cutoff | Register `T_FILTER_CUTOFF > 237` | Filter cutoff exceeds 20 kHz and approaches 24 kHz Nyquist boundary. Stopband limitations of the decimation filter cause resonant peaks above 24 kHz to alias back into the audible spectrum (e.g. 30 kHz reflects to 18 kHz). |
| 6 | Filter Resonance | Register `T_FILTER_RES = 255` | Damping factor $d \to 0$. Chamberlin state variable filter enters self-oscillation, generating a pure sinusoidal tone at the cutoff frequency even with no input signal. |
| 7 | Filter Bypass | Bit 7 of `T_FILTER_MODE = 0` | The Chamberlin SVF is completely bypassed, saving ~16 clock cycles in the voice pipeline. Summed oscillator signal passes directly to the post-filter VCA and decimation filter. |
| 8 | Drive Overload | `T_FILTER_DRIVE = 255` (4.0X boost) | Signal peaks exceed Q1.15 range. Instead of wrapping or hard clipping, `vcss_drive` applies non-linear wavefolding, folding excess amplitude back towards zero and producing rich, fuzzy harmonics. |
| 9 | Mixer Saturation| All 8 voices active at max volume (`Level = 255`) | The voice combiner's internal -12 dB attenuation prevents intermediate bus clipping. Summed mixer output engages the soft clipper knee at -6 dBFS, compressing smoothly to -2.5 dBFS without harsh digital wrap. |
| 10 | Portamento | Note pitch written while portamento active (`rate = 32`) | Frequency slews towards new pitch with a time constant determined by `shift = 16 - (rate >> 2)`. Setting `rate = 0` instantly disables slew. |
| 11 | Hard Sync | Osc 1 synced to Osc 2, Osc 2 rate is higher than Osc 1 | Osc 1's phase accumulator is forcibly reset to 0 every time Osc 2 wraps around, creating aggressive, harmonically rich sync sweep tones. |
| 12 | Mod Matrix Chaining | Slot 1 Dest = 10 (`Mod Depth 2`), Slot 2 Dest = 13 (`Detune`) | Slot 1 dynamically modulates the depth of Slot 2, enabling envelope-controlled vibrato or LFO-swept modulation depths. |

---

## 9. Conclusion & Recommendations for Space Invaders Implementation

1. **Hardware Memory Mapping**:
   The game's initialization sequence must write `#$C0` to Zero Page address `$02` (`BANK_SELECT_C`) to expose VCSS at `$C000`–`$C0FF`.
2. **Dedicated Voice Budget**:
   Isolate Voices 0–3 for background atmospheric music and Voices 4–7 for sound effects. This prevents SFX from cutting off music notes and vice versa.
3. **Synchronous 60 Hz Audio Tick**:
   Integrate `sound_tick` directly into the game's vertical blank loop alongside the 1-invader stepping logic. This avoids complex interrupt handling, guarantees zero OS API re-entrancy conflicts, and allows unit testing under `sim65` via `make test`.
4. **Authentic Invader March Tempo**:
   Tie the 4-note march interval to $\max(4, \text{Alive Invader Count})$ frames. The march naturally and menacingly accelerates as the player shoots invaders, providing the iconic Space Invaders gameplay tension.
5. **Hardware Sweeps vs. Software Stepping**:
   Utilize VCSS Timbre 2's Modulation Matrix (EG2 $\to$ Osc 1 Detune) for the player missile laser and Global LFO 1 for the UFO warble. These execute continuously in hardware, freeing the 65C02 CPU to focus entirely on sprite rendering and bunker collision erosion.
