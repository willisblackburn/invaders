# Tasks

## 1. Restore Player Missile Timbre (`SFX_MISSILE_SHOT`)

- [x] 1.1 Update Timbre 2 (`SFX_MISSILE_SHOT`, `$C0C0`) in `src/vc83/sound.s` to set `OSC1_DECAY` / `OSC1_RELEASE` (`+2`, `+4`) to `15`, `OSC2_DECAY` / `OSC2_RELEASE` (`+10`, `+12`) to `16`, and `T_EG2_DEST_MASK` (`+23`) to `0`, and verify `make vc83` builds cleanly.
- [x] 1.2 Update `expected_timbres` (Timbre 2 bytes) in `tests/sound_test.c` to match the updated `SFX_MISSILE_SHOT` preset and verify `make test` passes.

## 2. End-to-End Verification

- [x] 2.1 Run `make all`, `make test`, and `make sim-test` and verify all unit tests and simulator end-to-end checks pass.
