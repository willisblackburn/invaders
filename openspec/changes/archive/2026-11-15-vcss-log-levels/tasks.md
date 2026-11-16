# Tasks

## 1. VCSS Register Equates, Mixer Levels, and Timbre Patches

- [x] 1.1 Update VCSS register comments and add symbolic `DUF4.3+8 (+1)` / flag constants (`VCSS_LEVEL_UNITY = 63`, `VCSS_MIXER_MAX = 71`, `VCSS_DRIVE_MAX = 95`, `T_SUSTAIN_AUTO_REL = $80`) in `src/vc83/vcss.inc`, and update `sound_init`, `@update_ufo_spiral`, `sfx_play_laser`, `sfx_start_ufo`, `sfx_play_ufo_explosion`, `sfx_play_invader_explosion`, and `sfx_play_tank_explosion` in `src/vc83/sound.s` to write master stereo unity (`63`), logarithmic per-voice mix levels (V0 `50/50`, V1 `51/48`, V2 `48/51`, V3 `49/49`, V4 `55/55`, V5 `55/55`, V6 `53/53`, V7 `63/63`), and the `sfx_ufo_timer + 9` (`53..10`) UFO crash-spiral fade; verify clean VC83 assembly with `make vc83`.
- [x] 1.2 Convert all five 32-byte timbre patches (`TIMBRE_MUSIC`, `timbre_march_data`, `TIMBRE_SWEEP`, `TIMBRE_EXPLOSION`, and `timbre_ufo_data`) in `src/vc83/sound.s` to 6-bit `UF4.2` envelope rates (`0..63`), 6-bit `DUF4.3+8 (+1)` levels and sustains (`0..63`, preserving `$80` flags), 7-bit `DUF4.3+8 (+1)` filter drive (`0..95`), symbolic waveform/filter/mod-route constants, and `TIMBRE_SWEEP` Slot 2 `MOD_DST_DRIVE` depth `+14`, and update `tests/sound_test.c` and `tests/m7_adversarial_test.c` to assert unity master volume, voice mix bounds (`<= 71`) and spiral fade (`53..10`), and 6-bit/7-bit timbre bitfield bounds across resident and UFO-swapped patches; verify all `sim65` unit tests pass with `make test`.

## 2. Cross-Platform Build and Simulator Integration Verification

- [x] 2.1 Build both VC83 and AC6502 targets (`make all`) and run both end-to-end simulator test suites (`make sim-test` and `make ac6502-test`) to verify clean boot, Title Screen, pre-level intro, and active gameplay execution across both platforms with zero regressions.
