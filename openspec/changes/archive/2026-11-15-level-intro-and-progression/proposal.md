# Proposal

## Why

VC83 Invaders currently displays an inapplicable coin-op `"CREDIT 00"` counter, starts waves abruptly without announcing the level, wraps invader starting altitude back to the top after five waves instead of holding them above the shields, and leaves invader firing rate capped far below the hardware missile sprite limit on higher levels. Addressing these four behaviors completes core level presentation and sustained late-game difficulty progression across both VC83 and AC6502.

## What Changes

- Remove the `"CREDIT 00"` bottom-right HUD label from boot initialization, the Title Screen, and active gameplay HUD redraws across VC83 and AC6502 (the game is not coin-operated).
- Before Level 1 and each subsequent level, present the playfield in its starting configuration (55 invaders at the level's starting altitude, restored shields, centered player tank, cleared projectiles/UFO/popups/explosions, updated HUD) with `"LEVEL {n}"` centered on screen for 1500 ms (90 frames at 60 Hz), suppressing gameplay movement, firing, UFO updates, and invader march audio until the timer expires, then remove the label and begin play.
- Replace the 5-wave wraparound of invader starting altitude (`36..68` resetting to `36`) with a monotonic descent of 8 pixels per level down to `invader_origin_y = 76` on Level 6 (bottom invader row at `Y = 140..147`, 4 pixels above the visible shield bunkers at `Y = 152`), clamping `invader_origin_y` at `76` for all subsequent levels.
- Starting on Level 7 (the first level after invaders reach their lowest starting altitude), progressively increase invader firing rate on each successive level by stepping down invader missile reload delays toward continuous saturation of the 3 concurrent invader missile hardware sprites supported across both VC83 (VCGA) and AC6502 (PICOVDP).

## Capabilities

### New Capabilities
- `hud-and-level-intro`: Non-coin-op HUD chrome (omitting any credit counter) and the 90-frame (`1500 ms`) centered `"LEVEL {n}"` pre-level intro banner over a starting-configuration playfield before gameplay begins.
- `wave-progression`: Monotonic level numbering, clamped invader starting altitude descent to just above the shields (`origin_y = 76`), and progressive post-clamp invader firing rate increases up to the cross-platform 3-missile sprite limit.

### Modified Capabilities

## Impact

- **Core Game Engine (`src/`)**:
  - `src/config.inc` and `src/state.inc`: Level counter, pre-level intro timer (`90` frames), clamped wave drop constants (`origin_y = 36..76`), and post-clamp reload scaling constants.
  - `src/title.s`: Removal of `str_credit` and `"CREDIT 00"` draws; helpers to render and clear centered `"LEVEL {n}"` text on Row 12.
  - `src/game.s`: Pre-level intro timer lifecycle on Level 1 (`game_start_playing`) and subsequent levels (`game_next_wave`), centering the player tank on new waves, freezing active gameplay while the intro timer runs, and monotonic level/altitude progression.
  - `src/missiles.s`: Level-dependent invader missile reload calculation for Level 7+ up to 3-slot sprite saturation.
- **Platform HALs (`src/vc83/`, `src/ac6502/`)**:
  - `src/vc83/graphics.s`: Removal of initial `"CREDIT 00"` draw; Layer 0 tilemap naturally renders `"LEVEL {n}"` above Layer 2 invaders.
  - `src/ac6502/graphics.s`: Layer 1 attribute priority handling (`VRAM_L1_ATTR` bit 6 = `$40`) on Row 12 so `"LEVEL {n}"` renders in front of priority-1 invader sprites (`$42`), restored to `$00` when cleared.
  - `src/vc83/sound.s` and `src/ac6502/sound.s`: Suppressing invader march bass triggers while the pre-level intro timer is non-zero.
- **Test Suites (`tests/`)**:
  - `tests/test.h` and `tests/c_wrappers.s`: Expose new level/timer symbols to `sim65` C unit tests.
  - `tests/scoring_test.c`, `tests/m4_stress_test.c`, `tests/m7_adversarial_test.c`, and new unit tests: Update outdated 5-wave altitude wrap assertions and verify clamped descent, 90-frame `"LEVEL {n}"` intro freeze/expiry, and Level 7+ firing rate scaling.
  - `tests/sim_e2e_test.py`, `tests/ac6502_e2e_test.py`, and `tests/test_m2_graphics_challenger.py`: Remove `"CREDIT 00"` expectations, verify `"LEVEL 1"` intro display and post-90-frame removal/gameplay start.
