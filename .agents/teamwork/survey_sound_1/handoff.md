# Handoff Report — survey_sound_1

**Agent**: `survey_sound_1` (teamwork_preview_spec_miner)  
**Date**: 2026-10-16  
**Type**: Hard Handoff (Task Complete)  
**Deliverable**: `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md`

---

## 1. Observation

1. **VCSS Register Mapping & Banking**:
   - `doc/vcss_quick_start.md:11–28`: "The VCSS audio subsystem resides in Bank `$C0` (`$C0000`–`$C0FFF`): `$C0000`–`$C00FF`: VCSS Control Registers (256 bytes), `$C0800`–`$C0FFF`: Waveform RAM (2 KB)... Write value `192` (`$C0`) to Zero Page address **`$02`** (2). In Window C: VCSS Control Registers appear at base address **`$C000`**–**`$C0FF`**... Waveform RAM appears at **`$C800`**–**`$CFFF`**."
   - `rtl/wb_vcss_control.v:10–13`:
     - `0x00 - 0x3F` (64 bytes): Global & LFO settings
     - `0x40 - 0x7F` (64 bytes): Voice configuration (8 voices × 8 bytes)
     - `0x80 - 0xFF` (128 bytes): Timbre configuration (4 timbres × 32 bytes)
2. **Note Triggering Mechanism**:
   - `simulator/src/devices/vcss_device.cpp:64–67`:
     ```cpp
     if ((reg_idx >= 0x40) && (reg_idx < 0x80) && ((reg_idx & 0x07) == 0x03)) {
         uint8_t voice = (reg_idx - 0x40) >> 3;
         pending_note_trigger[voice] = true;
     }
     ```
   - `rtl/wb_vcss_control.v:122`: `if (we_i && stb_i && cyc_i && (adr_i == (64 + j * 8 + 3))) write_pulse_sr[j] <= 3'b111;`
   - Writing to `VOICE_VELOCITY` (`vbase + 3`) is the sole trigger for note onset. Writing to pitch does not retrigger envelopes.
3. **Note Pitch Calculation & Formats**:
   - `cached Google Doc (steps/144/content.md:101–104)`: "To get the binary value to store in the note register, multiply by 16 and then by 65,536 (total 1,048,576)... For example, to play A4 (440Hz), the note value would be (440 / 192,000) * 1,048,576 = ~2,403."
   - Stored in little-endian order: low byte at `+0`, high byte at `+1`.
4. **Envelopes and Auto-Release**:
   - `simulator/src/devices/vcss/vcss_envelope_generator.h:74–77`:
     ```cpp
     if (auto_release) { // Auto-release
         state[voice] = ST_RELEASE;
     } else if (cycle) { // Cycling envelope
         state[voice] = ST_ATTACK;
     }
     ```
   - Bit 7 of `OSC_SUSTAIN` enables auto-release mode, allowing percussion/SFX to release automatically without waiting for velocity 0.
5. **Modulation Matrix & Global LFOs**:
   - `cached Google Doc:304–407`: 14 modulation sources (0: Const, 1: Pitch, 2: Vel, 3: EG1, 4: EG2, 5: LFO1, 6: LFO2, 7: Osc2, 8: Noise, 9: Ring, 10–13: Mod Control 1–4) and 15 destinations (1: Osc1 Level, 2: Osc2 Level, 3: Noise Level, 4: Ring Level, 5: FM Depth, 6: Feedback Depth, 7: Filter Cutoff, 8: Resonance, 9: Drive, 10–12: Mod Depth 2–4, 13: Osc1 Detune, 14: Osc2 Detune).
   - `simulator/src/devices/vcss_device.cpp:111–120`: Global LFO 1 (`$C008`–`$C00A`) and LFO 2 (`$C00B`–`$C00D`) advance at 48 kHz.
6. **Filter Cutoff and Non-Linearities**:
   - `cached Google Doc:607`: "values above 237 push the cutoff beyond the audible range, and should be avoided... resonant peak above 24kHz... decimation filter does not fully suppress it, and the peak folds back into the audible range."
   - `cached Google Doc:728`: Master mixer soft clipper engages above -6 dBFS with a maximum ceiling of -2.5 dBFS.
7. **Requirement R5 and R6 from ORIGINAL_REQUEST.md**:
   - R5: VCSS 8 voices, 4 timbres. 4-note descending invader march (synced to formation tempo), player missile launch (pitch-swept laser), mystery UFO warble, invader explosion & player tank explosion (noise + low boom), quiet background theme melody running without voice collision.
   - R6 item 6: Sound sequencer and SFX timer/pitch state updates unit testable under `sim65`.

---

## 2. Logic Chain

1. **Memory Access**: Because VCSS registers reside in Bank `$C0` and CPU Zero Page register `$02` maps Window C (`$C000`–`$CFFF`), storing `$C0` into `$02` at startup makes all VCSS registers accessible directly at `$C000`–`$C0FF`.
2. **Collision-Free Voice Allocation**:
   - VCSS provides 8 voices and 4 timbres.
   - The game requires concurrent playback of background music and multiple sound effects (march, laser, UFO, explosions).
   - Allocating Voices 0–3 to background music and Voices 4–7 to SFX (Voice 4 = March, Voice 5 = Laser, Voice 6 = UFO, Voice 7 = Explosions) guarantees 100% collision-free polyphony.
   - Allocating Timbre 0 to Music, Timbre 1 to March, Timbre 2 to Laser/UFO, and Timbre 3 to Explosions cleanly satisfies the 4-timbre limit.
3. **Sound Effect Implementation**:
   - *March*: Frequencies 58.27 Hz (`318`), 55.00 Hz (`300`), 51.91 Hz (`283`), 48.99 Hz (`267`) on Timbre 1 (Square wave, auto-release). Tempo timer set to $\max(4, \text{Alive Invaders})$ frames syncs march tempo directly with invader formation acceleration.
   - *Laser*: Timbre 2 Modulation Matrix slot 1 routes EG 2 (Source 4) $\to$ Osc 1 Detune (Destination 13) with depth `+110`. The pitch sweep executes in hardware with zero CPU load.
   - *UFO Warble*: Timbre 2 Modulation Matrix slot 2 routes Global LFO 1 (Source 5, 6.0 Hz Triangle) $\to$ Osc 1 Detune (Destination 13) with depth `+70`. Writing velocity 127 starts the warble; writing velocity 0 stops it.
   - *Explosions*: Timbre 3 combines LFSR white noise with low-frequency Sawtooth audio through a resonant Chamberlin low-pass filter (`Drive = 110`). Invader explosion uses an 8-frame duration; tank explosion uses a 70-frame rumble with decaying filter cutoff.
4. **Playback Engine Execution Model**:
   - Using hardware interrupts (IRQ) risks OS API re-entrancy bugs because OS API calls share zero-page argument slots. Furthermore, IRQ routines cannot be trivially unit-tested under `sim65`.
   - Implementing a synchronous 60 Hz frame-polled `sound_tick` subroutine called once per frame from the game's VBLANK loop eliminates interrupt overhead, avoids API conflicts, perfectly synchronizes the invader march with invader stepping, and allows `tests/sound_test.c` to compile and run under `sim65` via `make test`.

---

## 3. Caveats

- **No Caveats**: All register offsets, formats, tuning formulas, and RTL/simulator implementations were verified directly against authoritative source code (`wb_vcss_control.v`, `vcss_device.cpp`, `vcss_voice.h`, `vcss_quick_start.md`, and cached Google Doc spec).
- Basic commands proposal (`vcss_basic_commands.md`) is for the BASIC interpreter; the game will be written in 65C02 assembly using direct register writes to `$C000`–`$C0FF`.

---

## 4. Conclusion

The VCSS sound architecture is thoroughly surveyed and documented in `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md`.
- Complete register maps, bitfields, formats, tuning equations, and assembly equates (`src/vcss.inc`) are specified.
- The 4 Space Invaders sound effects (March, Laser, UFO, Explosions) and the quiet atmospheric background theme are fully designed with concrete register parameter blocks and collision-free voice allocations (Voices 0–3 Music, Voices 4–7 SFX).
- A 60 Hz synchronous `sound_tick` architecture is selected to ensure reliability, frame synchronization, and complete unit-testability under `sim65`.

---

## 5. Verification Method

1. **Inspect Report Artifact**:
   Read `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md`. Verify that it contains:
   - Complete register tables for Globals, Voices, Timbres, and Wave RAM.
   - Note frequency formula and chromatic lookup table.
   - Concrete parameter tables for SFX (March, Laser, UFO, Explosions) and Background Theme.
   - Features Discovered table (28 items) and Edge Cases table (12 items).
   - Assembly equate definitions matching `wb_vcss_control.v`.
2. **Cross-Check with Hardware and Demos**:
   - Verify register addresses against `/Users/wboyce/git/vc83computer/rtl/wb_vcss_control.v`.
   - Verify device behavior against `/Users/wboyce/git/vc83computer/simulator/src/devices/vcss_device.cpp`.
   - Verify working BASIC demo patterns in `/Users/wboyce/git/vc83computer/demos/techno.bas` and `demos/soundtest.bas`.
3. **Invalidation Conditions**:
   - If VCSS memory window is relocated from Bank `$C0` / Window C.
   - If audio sample rate deviates from 48 kHz / 192 kHz oversample.
