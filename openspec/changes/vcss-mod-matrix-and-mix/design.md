# Design

## Context

See `proposal.md` for motivation. Invaders' VC83 sound driver (`src/vc83/vcss.inc`, `src/vc83/sound.s`) targets the `vc83computer` VCSS synthesizer across 8 voices and 4 timbres (with Timbre 1 shared between Invader March and Mystery UFO). All audio updates run at 60 Hz inside `sound_tick`.

## Goals / Non-Goals

**Goals:**
- Bring `vcss.inc` and `sound.s` into full register and behavioral parity with `vc83computer`'s `vcss-mod-matrix` (`Q2.15` potentiometer model) and `vcss-voice-lifecycle` (staged pitch commit and oscillator mode bits).
- Increase UFO and tank explosion loudness without clipping the voice mixer while attenuating invader explosions.
- Make Title-screen music louder and non-Title music softer so the Invader March clearly leads during gameplay.

**Non-Goals:**
- Redesigning the music score, voice allocation, or AC6502 audio driver (`src/ac6502/sound.s`).
- Changing VCGA registers (handled separately in `vcga-sprites-below-cleanup`).

## Decisions

### 1. Quadratic Taper Depth Remapping
Under `vc83computer`'s `Q2.15` potentiometer model, entry depth `d` maps to normalized pot deflection `f = (|d| * (|d| + 2)) / 16384` (with `127 -> 1.0`).
- **March (`EG2 -> Cutoff`, `$86`)**: Old linear `+30` out of `255` (`11.8%`) maps to `d = +43` (`43 * 45 / 16384 = 11.8%`, `+30.1` cutoff steps).
- **Laser (`EG2 -> Cutoff`, `$86`)**: Old linear `+56` out of `255` (`22.0%`) maps to `d = +59` (`59 * 61 / 16384 = 22.0%`, `+56.0` cutoff steps).
- **UFO (`LFO1 -> Cutoff`, `$87`)**: Old linear `+65` out of `255` (`25.5%`) maps to `d = +64` (`64 * 66 / 16384 = 25.8%`, `+65.7` cutoff steps).
- **UFO (`LFO1 -> Pitch`, `$D7`)**: Replaces the two stacked `LFO1 -> DETUNE1 (+127)` slots with a single `LFO1 -> PITCH` slot at `d = +72` (`72 * 74 / 16384 = 0.325` octaves ≈ `±390` cents on both Osc 1 and Osc 2).
- *Alternative considered*: Keeping old depth integers unchanged. Rejected because small linear values like `30` drop by ~50% under the quadratic taper, dulling the march transient.

### 2. Staged Pitch Legato Commit for UFO Crash Spiral
`vcss-voice-lifecycle` stages `V_PITCH_LO`/`V_PITCH_HI` writes until `V_VELOCITY` is written. `@update_ufo_spiral` writes `V_VEL_LEGATO | 110` (`$EE`) immediately after updating Voice 6 `V_PITCH_LO`/`V_PITCH_HI` so `target_note` updates every frame without restarting `EG1`/`EG2`.
- *Alternative considered*: Using portamento gliding to pitch `180`. Rejected because the existing per-frame linear pitch + level fade loop is already deterministic and unit-tested across all 44 steps.

### 3. Explosion Headroom via Timbre 3 Filter Drive + Per-Trigger Voice 7 Mix
Voice 7 is already at the hardware mixer ceiling (`71` = `2.0X`), so raising UFO/tank explosions requires gain inside Timbre 3:
- Raise `NOISE_LEVEL` from `57` (`0.625X`) to `63` (`1.0X`, `+4.0 dB`).
- Enable a wide-open 1-stage LPF (`FILTER_ENABLE | FILTER_STAGE1 | FILTER_LPF = $80`, `CUTOFF = 220`, `RES = 0`) with gentle `FILTER_DRIVE = 67` (`1.5X`, `+3.5 dB`).
- Keep Voice 7 mix at `71` for `sfx_play_ufo_explosion` and `sfx_play_tank_explosion`, and lower Voice 7 mix to `55` (`0.50X`, `-12 dB` relative to `71`, net ~`-4.5` to `-8.5 dB` quieter than prior behavior) in `sfx_play_invader_explosion`.
- *Alternative considered*: Keeping the filter bypassed and only raising `NOISE_LEVEL` to `63`. Rejected because modest filter drive adds warmth and extra headroom for low-pitched UFO/tank blasts without touching other voices.

### 4. State-Dependent Music Mix (Voices 0–3) and March Level (Voice 4)
Update Voices 0–3 `V_LEFT_LVL`/`V_RIGHT_LVL` in a small helper called from `sound_init` (starting at Title levels) and `sound_tick` based on `game_state == 0` vs `game_state != 0`:
- **Title (`game_state == 0`)**: V0 `55/55`, V1 `56/53`, V2 `53/56`, V3 `54/54` (`+3.75 dB` over prior `48..51`).
- **Non-title (`game_state != 0`)**: V0 `44/44`, V1 `45/42`, V2 `42/45`, V3 `43/43` (`-4.5 dB` under prior `48..51`).
- **March (Voice 4)**: `65/65` (`+3.75 dB` over prior `60`), placing March `+15.75 dB` above individual gameplay music voices.
- *Alternative considered*: Updating music mix only at `game.s` state transition call sites. Rejected because checking `game_state` in `sound_tick` keeps `src/game.s` platform-independent, requires zero new HAL entry points or zero-page variables, and guarantees unit tests mutating `game_state` see the updated mix immediately.

## Risks / Trade-offs

- [Perceived explosion balance on hardware] → Filter drive `67` and invader Voice 7 mix `55` are single-byte constants in `src/vc83/sound.s`, easy to fine-tune by a couple of DUF steps (`0.75 dB`/step) after listening on hardware/simulator.
- [Existing unit/adversarial tests assert exact timbre bytes and Voice 0–3/4/7 levels] → Update `tests/sound_test.c` and `tests/m7_adversarial_test.c` in lockstep, keeping bounds checks strict for both Title and non-Title states.
