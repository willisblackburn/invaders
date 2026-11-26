# Tasks

## 1. VCSS Equates and Voice Initialization

- [x] 1.1 Update `src/vc83/vcss.inc` with the `Q2.15` modulation matrix `MOD_SRC_*` (`0..15`) and `MOD_DST_*` (`0..15`) equates, add `V_MOD = 7` and `V_VEL_LEGATO = $80`, and update oscillator playback mode equates (`T_LEVEL_SYNC = $00`, `T_LEVEL_ONE_SHOT = $40`, `T_LEVEL_RANDOM = $80`, `T_LEVEL_FREE_RUN = $C0`); verify the VC83 target assembles cleanly with `make`.
- [x] 1.2 Zero `VCSS_VOICE_BASE + V_MOD, x` for all 8 voices in `sound_init` (`src/vc83/sound.s`) and assert `vcss[0x40 + i*8 + 7] == 0` after poisoning in `tests/sound_test.c`; verify `make test` passes.

## 2. Modulation Matrix Routes and UFO Spiral Legato Commit

- [x] 2.1 Update modulation routes and quadratic-taper depths in `src/vc83/sound.s` for Timbre 1 (`timbre_march_data`: `EG2 -> Cutoff` `$86`, depth `+43`), Timbre 2 (`SFX_MISSILE_SHOT`: `EG2 -> Cutoff` `$86`, depth `+59`), and `timbre_ufo_data` (`LFO1 -> PITCH` `$D7`, depth `+72`; `LFO1 -> Cutoff` `$87`, depth `+64`; Slots 3–4 zeroed), and update `expected_timbres` / `expected_ufo_timbre` in `tests/sound_test.c`; verify `make test` passes.
- [x] 2.2 Update `@update_ufo_spiral` in `src/vc83/sound.s` to write `V_VEL_LEGATO | 110` (`$EE`) to Voice 6 `V_VELOCITY` after updating `V_PITCH_LO`/`V_PITCH_HI`, and assert `voice6[3] == 0xEE` on every spiral step in `tests/sound_test.c` (`test_ufo_explosion_sfx_spiral`); verify `make test` passes.

## 3. Explosion Filter Drive and Mix Balance

- [x] 3.1 Update Timbre 3 (`SFX_EXPLOSION`) in `src/vc83/sound.s` to `NOISE_LEVEL = 63`, `FILTER_MODE = $80` (1-stage LPF), `FILTER_CUTOFF = 220`, `FILTER_RES = 0`, `FILTER_DRIVE = 67`, set Voice 7 L/R to `55` in `sfx_play_invader_explosion` while keeping `71` in `sfx_play_ufo_explosion` and `sfx_play_tank_explosion`, and update `tests/sound_test.c` (`expected_timbres`, `test_invader_explosion_sfx`); verify `make test` passes.
- [x] 3.2 Update `src/vc83/sound.s` to set Voice 4 (`SFX_MARCH`) L/R to `65` and dynamically set Voices 0–3 L/R to Title levels (`55/55`, `56/53`, `53/56`, `54/54`) when `game_state == 0` and ducked levels (`44/44`, `45/42`, `42/45`, `43/43`) when `game_state != 0` (initialized to Title levels in `sound_init` and kept in sync in `sound_tick`); add state-transition assertions in `tests/sound_test.c` and update voice level bounds in `tests/m7_adversarial_test.c`; verify `make test` passes.

## 4. Full Build and Simulator Verification

- [x] 4.1 Run `make`, `make test`, and `make sim-test` to verify the VC83 build, all `sim65` unit/adversarial tests, and the end-to-end VC83 simulator test pass cleanly.
