# Proposal

## Why

Recent updates in `vc83computer` introduced the standardized `Q2.15` potentiometer modulation matrix model (renumbering modulation sources/destinations and adding quadratic depth tapering) and staged voice pitch latching (`note_on` / legato commit), which broke VC83 Invaders' modulated timbres (March, Laser, UFO) and froze the UFO crash spiral pitch sweep. In addition, gameplay audio balance needs tuning: invader explosions are still too loud relative to UFO and tank explosions, and the invader march should sit clearly above background music during gameplay while title-screen music can play louder.

## What Changes

- **BREAKING** Update VCSS modulation matrix source/destination equates (`MOD_SRC_*`, `MOD_DST_*`) in `src/vc83/vcss.inc` to match the `vc83computer` `Q2.15` potentiometer model, add `V_MOD` (`+7`) and `V_VEL_LEGATO` (`$80`), and correct `T_LEVEL_ONE_SHOT` (`$40`) and oscillator playback mode equates.
- Update `sound_init` in `src/vc83/sound.s` to zero `V_MOD` (`Voice +7`) across all 8 voices.
- Remap modulation routes and rescale depths for the quadratic taper across Timbre 1 (`SFX_MARCH`), Timbre 2 (`SFX_MISSILE_SHOT`), and alternate Timbre 1 (`timbre_ufo_data`), consolidating UFO pitch warble to a single `LFO1 -> PITCH` slot.
- Fix `@update_ufo_spiral` in `src/vc83/sound.s` to commit each frame's staged pitch via a legato `V_VELOCITY` write (`$80 | 110`).
- Enable a wide-open 1-stage LPF with modest `FILTER_DRIVE` and full `NOISE_LEVEL` on Timbre 3 (`SFX_EXPLOSION`) so UFO and player tank explosions hit harder at Voice 7 mix `71`, while lowering Voice 7 mix specifically for `sfx_play_invader_explosion`.
- Dynamically switch background music (Voices 0–3) mix levels by `game_state`: louder on the Title screen (`game_state == 0`) and softer everywhere else (`game_state != 0`), and raise Voice 4 (`SFX_MARCH`) mix level so the march sits clearly above gameplay music.
- Update `tests/sound_test.c` and `tests/m7_adversarial_test.c` to verify the new mod matrix routes/depths, `V_MOD` initialization, legato UFO spiral commits, explosion levels, and state-dependent music mix balance.

## Capabilities

### New Capabilities

### Modified Capabilities
- `vcss-audio`: Update modulation matrix routes/depths for the `Q2.15` potentiometer model, add `V_MOD` initialization and legato pitch commits for the UFO crash spiral, add modest filter drive and per-explosion Voice 7 mix levels, and add Title-vs-non-Title music mix ducking with louder gameplay march.

## Impact

- `src/vc83/vcss.inc` — Hardware register and modulation matrix equates.
- `src/vc83/sound.s` — VCSS initialization, timbre presets, UFO crash spiral tick, explosion triggers, and state-based music mix levels.
- `tests/sound_test.c` and `tests/m7_adversarial_test.c` — Unit and adversarial audio test expectations.
- `openspec/specs/vcss-audio/spec.md` — Updated VCSS audio specification via delta spec.
