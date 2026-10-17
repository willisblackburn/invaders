# Milestone 7 Tier 5 Adversarial Coverage Hardening Report

**Agent**: `m7_challenger_1` (Teamwork Preview Challenger)  
**Role**: Critic, Specialist  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m7_challenger_1`  
**Date**: 2026-10-16  
**Scope**: White-box adversarial stress testing on core engine and subsystems (`src/invaders_engine.s`, `src/collisions.s`, `src/sound.s`, `src/game.s`).  

---

## Executive Summary

- **Overall Risk Assessment**: LOW
- **Remaining Gaps Assessment**: **NONE**
- **Test Results**:
  - `make clean && make`: SUCCESS (Zero warnings/errors, PRG 20,423 bytes, FAT32 sd.img generated)
  - `make test`: SUCCESS (All 9 unit test suites compiled with `cl65` and executed under `sim65` with status 0; 100% assertions passed)
  - `python3 tests/sim_e2e_test.py`: SUCCESS (Full automated simulator run with `vc83_sim --automation 8384`, verified Title screen `frame_441.bmp` and Active Gameplay `frame_578.bmp` with deep pixel inspection)
- **New Adversarial Test Suite Added**: `tests/m7_adversarial_test.c` (10 comprehensive stress tests covering 1-invader speedup, boundary bounces, cursor out-of-bounds recovery, bunker edge erosions, guard band memory integrity, laser vs bomb tolerances, VCSS register bounds, tempo underflow immunity, SFX channel priority, and 10-wave progression cycles).

---

## 1. White-Box Analysis & Adversarial Findings

### 1.1 `src/invaders_engine.s` (Cursor Wrap, 1-Invader Speedup, Edge Reversal)

#### Target Area
- Cursor wraparound edge cases (fleet reduced to 1 invader, edge hits at screen boundaries X < 17 or X >= 240).
- Speedup tempo acceleration when invader count drops to 1.

#### Source Analysis
In `src/invaders_engine.s`:
- `invaders_step_one` (lines 31–124) scans from `invader_cursor` downward (`dex`) towards 0 for the next alive invader.
- When `invader_cursor` decrements below 0, it wraps to `$FF`. Lines 40–48 detect this wrap via `cpx #INVADERS_TOTAL` (`$FF >= 55`), reset `invader_cursor` to 54, and invoke `invaders_handle_wrap`.
- At the end of `@found_alive` (lines 113–122), `dex` stores the next cursor. If the last invader in the pass (invader 0) was stepped, `dex` produces `$FF`, immediately calling `invaders_handle_wrap` and resetting cursor to 54.
- In `invaders_handle_wrap` (lines 127–156):
  1. `invader_anim_frame` toggles once per fleet pass (`eor #1`).
  2. If `invader_edge_hit != 0`, `invader_dir` reverses (`eor #1`), `invader_drop_request = 1` is latched for the next pass, `invader_edge_hit = 0` is cleared, and `invader_origin_y` increments by 8 (`INVADER_DROP_PX`).
  3. If `invader_edge_hit == 0`, `invader_drop_request = 0` is cleared.
- In `invaders_kill` (lines 251–258):
  - When `invaders_alive_cnt` drops to 1, `cmp #4` branches to clamp `sound_march_tempo` to 4 (`max(4, alive_cnt)`), matching authentic arcade tempo floor.

#### Adversarial Challenges & Hypotheses
1. *Hypothesis 1*: When the fleet is reduced to a single living invader, does that invader step on every single frame, or are there "dead frames" where the cursor scans through the 54 dead invaders?
   - *Empirical Test*: `test_one_invader_speedup_duty_cycle()` in `tests/m7_adversarial_test.c` isolated invaders at indices 0 (squid), 10 (squid), 27 (crab), 44 (octopus), and 54 (octopus).
   - *Result*: In every frame, the single invader advanced by 2 pixels. Because `@scan_loop` wraps in the same frame if it reaches `$FF` without finding an alive invader, the alive invader is located and stepped immediately on every frame (100% duty cycle).
2. *Hypothesis 2*: When a single invader hits the right screen edge (X >= 240) or left screen edge (X < 17), does edge reversal latch and drop properly without double-dropping or skipping?
   - *Empirical Test*: `test_one_invader_edge_bounces()` placed a single invader at X=238 moving right. Frame 1 reached X=240, set `invader_edge_hit = 1`, wrapped, and set `invader_drop_request = 1`. Frame 2 dropped by 8px to Y=58, stepped left to X=238, and cleared `invader_drop_request`. Same verification for left edge at X=16 (< 17).
   - *Result*: PASS.
3. *Hypothesis 3*: Can `invader_cursor` get stuck in an infinite loop if corrupted to out-of-bounds values (e.g. 100 or 255)?
   - *Empirical Test*: `test_invader_cursor_bounds_recovery()` initialized `invader_cursor` to 100 and 255.
   - *Result*: PASS. `cpx #INVADERS_TOTAL` immediately catches any value >= 55 and resets cursor to 54.

---

### 1.2 `src/collisions.s` (Bunker Erosion at Bitmap Boundaries, Laser vs Bomb Mid-Air)

#### Target Area
- Pixel-perfect bunker erosion boundary cases (missiles at exact edges of 2bpp bunker bitmaps).
- Collision of player laser with alien bombs mid-air.

#### Source Analysis
In `src/shields.s` & `src/collisions.s`:
- The 4 bunkers span X = 32..55, 104..127, 176..199, 248..271 across Y = 152..167.
- `shield_check_collision` (lines 139–158 in `shields.s`) tests logical coordinate `shield_px_x` and if empty, tests `shield_px_x + 1`, accounting for the 2px missile shaft width.
- `shield_clear_single_pixel` (lines 364–414 in `shields.s`) performs strict bounds checking:
  - Vertical: `SHIELD_TOP_Y` (144) to `SHIELD_BOTTOM_Y` (175). Skips if out of range.
  - Horizontal: checks `tmp1+1` (must be 0 or 1, and if 1, `tmp1 < 64`). Skips if out of range.
- `collision_missile_vs_missile` (lines 357–424 in `collisions.s`):
  - Horizontal: checks `0 <= (p_missile_x + 1) - im_x[x] < 3`, exactly capturing the 2px horizontal overlap condition.
  - Vertical: checks `|p_missile_y - im_y[x]| <= 4`, matching the 9-pixel vertical collision window.

#### Adversarial Challenges & Hypotheses
1. *Hypothesis 1*: Can a missile grazing the outer boundary of a bunker slip through or cause an out-of-bounds write?
   - *Empirical Test*: `test_bunker_bitmap_edge_erosion()` tested all 4 bunkers at left boundaries (left_x, left_x - 1, left_x - 2) and right boundaries (right_x, right_x + 1).
   - *Result*: PASS. `left_x - 1` collides because the 2px missile shaft at `[left_x - 1, left_x]` overlaps the solid bunker pixel at `left_x`. `left_x - 2` misses. `right_x` collides; `right_x + 1` misses.
2. *Hypothesis 2*: Do upward craters at Y=144 or downward craters at Y=175 overflow or underflow past Window A (`$A000-$A9FF`)?
   - *Empirical Test*: `test_shield_erosion_guard_bands()` filled guard bytes at `$9FF0-$9FFF` and `$AA00-$AA0F` with canary `$5A` and eroded craters at Y=144, Y=175, X=0, and X=319.
   - *Result*: PASS. All canary bytes remained 100% intact ($5A). Zero memory corruption.
3. *Hypothesis 3*: Can opposing missiles tunnel through each other mid-air without colliding?
   - *Empirical Test*: `test_midair_missile_collision_tolerances()` tested all integer vertical deltas $dy \in [-6, 6]$.
   - *Result*: Exactly $dy \in [-4, 4]$ triggers mutual destruction. With player missile speed = 4 and alien bomb speed = 2, relative speed is 6. Because the collision interval $[-4, 4]$ contains 9 integer values and $9 > 6$, tunneling is mathematically impossible.

---

### 1.3 `src/sound.s` (Register Bounds, Tempo Overflow Protection)

#### Target Area
- Frequency registers and tempo overflow/underflow protection.
- SFX priority and channel voice conflict safety.

#### Source Analysis
In `src/sound.s`:
- All 8 voices map to `$C040 + N * 8` (`$C040`–`$C07F`), and 4 timbres map to `$C080 + M * 32` (`$C080`–`$C0FF`).
- Voice assignments: Voices 0–3 (Music), Voice 4 (March), Voice 5 (Laser), Voice 6 (UFO), Voice 7 (Explosions).
- SFX Priority: In `sfx_play_invader_explosion` (lines 417–420):
  ```assembly
  lda sfx_explosion_timer
  cmp #9
  bcs @skip_invader_exp
  ```
  Player tank explosion loads `sfx_explosion_timer = 70`. Any invader explosions triggered during the tank explosion are blocked while `sfx_explosion_timer >= 9`.
- March Tempo: In `sound_tick` (lines 227–233):
  ```assembly
  lda invaders_alive_cnt
  cmp #4
  bcs :+
  lda #4
  :
  sta sound_march_tempo
  sta sound_march_timer
  ```

#### Adversarial Challenges & Hypotheses
1. *Hypothesis 1*: Are VCSS voice and timbre registers confined strictly within Window C (`$C000-$CFFF`)?
   - *Empirical Test*: `test_vcss_register_bounds()` verified master volumes, style masks, and pan levels.
   - *Result*: PASS. All registers in range.
2. *Hypothesis 2*: Can `sound_march_timer` underflow to 255 if living invaders count is 1 or 0?
   - *Empirical Test*: `test_sound_tempo_overflow_protection()` ran 500 consecutive `sound_tick` frames with `invaders_alive_cnt = 1`.
   - *Result*: PASS. `sound_march_timer` cycled cleanly between 1 and 4 without ever underflowing to 255. When count = 0, countdown was halted completely.
3. *Hypothesis 3*: Can simultaneous SFX triggers overwrite or conflict on shared voices?
   - *Empirical Test*: `test_sfx_priority_and_channel_safety()` triggered laser (Voice 5), UFO (Voice 6), march (Voice 4), and tank explosion (Voice 7) simultaneously.
   - *Result*: PASS. All 4 voices operated simultaneously without interference. Tank explosion blocked invader explosion while timer > 8.

---

### 1.4 `src/game.s` (Wave Wrap Progression)

#### Target Area
- Wave wrap progression (wave 5 wrapping back to wave 1 with 8px lowering up to limits).

#### Source Analysis
In `src/game.s` (lines 211–236):
- `game_next_wave`:
  ```assembly
  inc current_wave
  lda current_wave
  cmp #MAX_WAVE_DROPS ; 5
  bcc :+
  stz current_wave ; Wrap after 5 waves
  :
  jsr invaders_init
  lda current_wave
  asl
  asl
  asl ; current_wave * 8
  clc
  adc #36
  sta invader_origin_y
  stz invader_origin_y+1
  ```
- Wave progression:
  - Wave 0: `current_wave = 0`, `invader_origin_y = 36`
  - Wave 1: `current_wave = 1`, `invader_origin_y = 44`
  - Wave 2: `current_wave = 2`, `invader_origin_y = 52`
  - Wave 3: `current_wave = 3`, `invader_origin_y = 60`
  - Wave 4: `current_wave = 4`, `invader_origin_y = 68`
  - Wave 5: `current_wave = 0`, `invader_origin_y = 36` (wrapped!)

#### Adversarial Challenges & Hypotheses
1. *Hypothesis 1*: Does wave wrapping remain stable over multiple consecutive wave cycles?
   - *Empirical Test*: `test_wave_wrap_progression_cycles()` tested 10 consecutive wave completions across two full 5-wave cycles.
   - *Result*: PASS. Waves 0..4 each dropped starting altitude by 8px, wrapped on wave 5 back to 0 (origin Y = 36), and repeated identically in cycle 2.
2. *Hypothesis 2*: Can corrupted wave state cause memory access violations or unbounded downward displacement?
   - *Empirical Test*: `test_wave_corruption_recovery()` set `current_wave = 99` and invoked `game_next_wave()`.
   - *Result*: PASS. `current_wave` self-healed to 0, resetting `invader_origin_y` to 36 and reviving 55 invaders.

---

## 2. Test Execution Log

```
=== Running Subsystem 1: Invaders Engine Tests ===
--- Test ../build/tests/invaders_engine_test PASSED ---

=== Running Subsystem 2: Collisions Tests ===
--- Test ../build/tests/collisions_test PASSED ---

=== Running Subsystem 3: Shields Tests ===
--- Test ../build/tests/shields_test PASSED ---

=== Running Subsystem 4: Scoring Tests ===
--- Test ../build/tests/scoring_test PASSED ---

=== Running Subsystem 5: High Score Tests ===
--- Test ../build/tests/highscore_test PASSED ---

=== Running Subsystem 6: Sound Tests ===
--- Test ../build/tests/sound_test PASSED ---

=== Running M4 Adversarial Empirical Stress Tests ===
--- Test ../build/tests/m4_adversarial_test PASSED ---

=== Running M4 Challenger 2 Comprehensive Stress Harness ===
--- Test ../build/tests/m4_stress_test PASSED ---

=== Running M7 Tier 5 Adversarial Coverage Hardening Tests ===
  test_one_invader_speedup_duty_cycle: OK
  test_one_invader_edge_bounces: OK
  test_invader_cursor_bounds_recovery: OK
  test_bunker_bitmap_edge_erosion: OK
  test_shield_erosion_guard_bands: OK
  test_midair_missile_collision_tolerances: OK
  test_vcss_register_bounds: OK
  test_sound_tempo_overflow_protection: OK
  test_sfx_priority_and_channel_safety: OK
  test_wave_wrap_progression_cycles: OK
  test_wave_corruption_recovery: OK
=== M7 Tier 5 Adversarial Coverage Hardening Tests Complete: ALL PASSED ===
--- Test ../build/tests/m7_adversarial_test PASSED ---

[sim_e2e_test] Spawning simulator: /Users/wboyce/git/vc83computer/simulator/build/vc83_sim --sd build/sd.img --automation 8384 --screenshot-dir build/screenshots --no-audio
[sim_e2e_test] Connected to simulator automation server.
[sim_e2e_test] Typing: EXEC "D:INVADERS.PRG"
[sim_e2e_test] Capturing Title Screen snapshot...
[sim_e2e_test] Verified BMP build/screenshots/frame_441.bmp: 720x480, 27 colors, 53708 active px, Shields: 9226 px, Invaders: 33248 px, HUD: 5962 px, Tank: 444 px
[sim_e2e_test] Capturing Active Gameplay snapshot...
[sim_e2e_test] Verified BMP build/screenshots/frame_578.bmp: 720x480, 26 colors, 24376 active px, Shields: 5112 px, Invaders: 10946 px, HUD: 5962 px, Tank: 444 px
[sim_e2e_test] === End-to-End Simulator Automation Test PASSED ===
```

---

## 3. Conclusion & Final Assessment

- **Remaining Gaps**: **NONE**
- All 4 target areas in `src/invaders_engine.s`, `src/collisions.s`, `src/sound.s`, and `src/game.s` were subjected to white-box stress testing, boundary condition verification, and empirical test execution.
- All 9 unit test suites and the simulator E2E automation test pass with 100% success.
