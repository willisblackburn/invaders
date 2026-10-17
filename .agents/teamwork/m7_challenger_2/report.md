# Milestone 7 Tier 5 Adversarial Coverage Hardening Report

**Agent**: `m7_challenger_2` (Empirical Challenger)  
**Date**: 2026-10-16  
**Focus Subsystems**: UI, State Machine, and Persistence (`src/title.s`, `src/highscore.s`, `src/player.s`, `src/ufo.s`)  
**Assessment**: **GAPS IDENTIFIED**

---

## 1. Executive Summary

As part of Milestone 7 Tier 5 Adversarial Coverage Hardening, a white-box empirical stress investigation was performed across `src/title.s`, `src/highscore.s`, `src/player.s`, and `src/ufo.s`.

A dedicated adversarial test harness (`tests/m7_challenger_2_test.c`) was authored, integrated into `tests/Makefile`, and verified under `sim65`. In addition, full end-to-end automation verification (`tests/sim_e2e_test.py`) was executed against the VC83 hardware simulator.

### Risk Assessment: **HIGH**
Multiple critical and medium severity defects were discovered and empirically verified:
1. **Critical UX Failure**: ESC key matrix level-polling causes holding ESC during gameplay to bypass the Title Screen and instantly terminate to BASIC.
2. **High Gameplay Defect**: Uninitialized `ufo_dir` in `ufo_init` permanently traps the mystery flying saucer into spawning only on the right edge and flying left, never alternating or flying right.
3. **High UI Stagnation Defect**: Remaining lives HUD display string (`str_lives`) is hardcoded to "3" and never dynamically updated when `player_lives` decrements or increments.
4. **Medium Audio / Sprite Leak**: UFO sustained Voice 6 warble audio and hardware sprites leak across state transitions into Title and Game Over screens.
5. **Medium Geometry / Underflow Defects**: Tank left movement allows negative coordinate underflow ($X = 0 \to 65534$) bypassing left clamping; UFO flying left despawns prematurely at $X=0$ inside the active playfield.

---

## 2. Adversarial Challenges & Empirical Findings

### Challenge 1 (CRITICAL): Keyboard Matrix ESC Level-Triggering Instant Exit
- **Target File**: `src/title.s` (lines 376–395) & `src/game.s` (lines 55–68)
- **Assumption Challenged**: That pressing ESC during active gameplay cleanly returns the user to the Title Screen.
- **Attack Scenario**:
  In active gameplay (`game_state == 1`), the user presses the physical ESC key to pause/exit to the Title Screen.
  Physical keystrokes on hardware or in the simulator last 100–200 ms.
  On frame $N$, `src/game.s` detects `$D086` bit 1 is set, sets `game_state = 0`, calls `title_screen_init`, and returns to `game_main_loop`.
  On frame $N+1$ (~16.6 ms later), `title_screen_update` polls `$D086` bit 1 directly without any edge-triggering check or debounce (`key_debounce` is 0).
  Because the key is still physically held down, `$D086` bit 1 remains HIGH.
  `title_screen_update` immediately executes line 392: `jmp API_EXEC "A:BASIC.PRG"`.
- **Blast Radius**: The user is never able to return to the Title Screen from gameplay; pressing ESC immediately kills the game process and exits to the OS BASIC prompt.
- **Empirical Proof**: Verified in `test_title_esc_level_trigger_vulnerability` (`tests/m7_challenger_2_test.c:51-86`).
- **Recommended Mitigation**:
  In `title_screen_init` (or when entering `STATE_TITLE`), initialize `key_debounce = 30` (~0.5s), and in `title_screen_update`, skip ESC matrix polling until `key_debounce == 0` and the key has been observed in an unpressed state (edge-triggering).

---

### Challenge 2 (HIGH): Uninitialized `ufo_dir` Traps Flying Saucer
- **Target File**: `src/ufo.s` (lines 7–21, 49–54)
- **Assumption Challenged**: That the UFO alternates flight direction across the screen (left-to-right and right-to-left).
- **Attack Scenario**:
  `ufo_init` zeroes `ufo_active`, sets `ufo_timer = 600`, but **does NOT initialize `ufo_dir`**.
  If the zero-page byte for `ufo_dir` contains any value with non-zero upper bits (e.g. $FE, $FF, $80 from prior game state or uninitialized RAM):
  On saucer spawn:
  ```6502
  lda ufo_dir
  eor #1
  sta ufo_dir
  bne @spawn_right_side
  ```
  `eor #1` only flips bit 0. If bits 7..1 are non-zero, the result is NEVER zero (`bne` is ALWAYS taken).
  `@spawn_left_side` is completely unreachable!
  The UFO is permanently trapped into spawning at $X=320$ and flying left on every single spawn pass.
- **Blast Radius**: UFO never spawns on the left side or flies left-to-right.
- **Empirical Proof**: Verified in `test_ufo_uninitialized_dir_trap` (`tests/m7_challenger_2_test.c:454-489`).
- **Recommended Mitigation**:
  Add `stz ufo_dir` to `ufo_init` (`src/ufo.s:8`).

---

### Challenge 3 (HIGH): Hardcoded Lives HUD Display Stagnation
- **Target File**: `src/graphics.s` (line 19) & `src/title.s` (lines 931–938)
- **Assumption Challenged**: That the remaining lives counter on the Layer 0 HUD reflects the true `player_lives` count.
- **Attack Scenario**:
  In `src/graphics.s:19`, `str_lives` is defined as a static literal:
  ```6502
  str_lives: .byte "3 ", TILE_MINI_TANK, " ", TILE_MINI_TANK, 0
  ```
  In `hud_redraw_gameplay` (`src/title.s:931-938`), `str_lives` is blitted directly to Row 24 without formatting `player_lives`.
  When the player loses a tank (e.g. `player_lives` decrements from 3 to 2, or 2 to 1), or when the player crosses 1,500 points and earns a bonus tank (`player_lives` increments from 3 to 4), the HUD continues to display `"3 <tank> <tank>"`.
- **Blast Radius**: The player has no visual feedback on remaining lives or bonus lives earned.
- **Empirical Proof**: Verified in `test_player_death_timing_and_lives_decrement` (`tests/m7_challenger_2_test.c:321-367`).
- **Recommended Mitigation**:
  In `hud_redraw_gameplay`, convert `player_lives` to ASCII (`clc; adc #'0'`) and draw dynamic mini-tank glyphs corresponding to `player_lives - 1`.

---

### Challenge 4 (MEDIUM): Voice 6 Audio & Hardware Sprite Leak Across State Transitions
- **Target File**: `src/ufo.s` (lines 19, 112) & `src/game.s` (lines 62–67, 118–138)
- **Assumption Challenged**: That gameplay sound effects terminate cleanly when exiting gameplay.
- **Attack Scenario**:
  When the Mystery UFO is flying across the top row, `sfx_start_ufo` triggers continuous LFO1 modulation on Voice 6 (velocity = 110) and hardware Sprites 4–7 are enabled.
  If the player tank is destroyed (triggering Game Over / Initials Entry) or the player presses ESC (returning to Title) while the UFO is on screen:
  Neither `title_screen_init`, `initials_screen_init`, nor `game_over_init` calls `sfx_stop_ufo` or `update_ufo_sprite`.
  Voice 6 continuous warble audio continues to scream in the background indefinitely across the Title screen, Initials Entry screen, and Game Over screen, and the UFO sprite remains hovering at the top of the screen.
- **Blast Radius**: Audio cacophony and visual sprite residue corrupting attract mode and UI screens.
- **Empirical Proof**: Verified in `test_ufo_sound_leak_on_state_transition` (`tests/m7_challenger_2_test.c:533-566`).
- **Recommended Mitigation**:
  Call `sfx_stop_ufo` and disable UFO sprites in `title_screen_init`, `initials_screen_init`, and `game_over_init`.

---

### Challenge 5 (MEDIUM): Negative Coordinate Underflow Bypasses Left Bounds Clamping
- **Target File**: `src/player.s` (lines 67–84)
- **Assumption Challenged**: That the player tank is clamped to $X \ge 16$ under all conditions.
- **Attack Scenario**:
  In `player_move_left`:
  ```6502
  sec
  lda player_x
  sbc #TANK_SPEED
  sta player_x
  bcs :+
  dec player_x+1
  :
  lda player_x+1
  bne @left_done       ; <-- Bug: if player_x+1 is negative ($FF), skips clamping!
  lda player_x
  cmp #TANK_MIN_X
  bcs @left_done
  lda #TANK_MIN_X
  sta player_x
  @left_done:
  ```
  If `player_x == 0` and `player_x+1 == 0`, moving left subtracts 2, wrapping to `$FFFE` (65,534 / -2).
  Because `player_x+1` is $FF (non-zero), line 77 branches to `@left_done` without clamping!
- **Blast Radius**: Negative positions evade bounds clamping and wrap across screen memory.
- **Empirical Proof**: Verified in `test_player_bounds_clamping_and_underflow` (`tests/m7_challenger_2_test.c:286-320`).
- **Recommended Mitigation**:
  Check sign bit: if `player_x+1` is negative (`bmi @clamp_min`) or if `player_x < TANK_MIN_X`, clamp to `TANK_MIN_X` and `stz player_x+1`.

---

### Challenge 6 (LOW / MEDIUM): UFO Flying Left Despawns Abruptly Inside Playfield
- **Target File**: `src/ufo.s` (lines 103–109)
- **Assumption Challenged**: That the flying saucer exits off-screen before despawning.
- **Attack Scenario**:
  When flying right, the UFO despawns when $X \ge 320$. Screen $X = 40 + (320 \times 2) = 680$ (in the right margin, off the active 640px display).
  However, when flying left:
  ```6502
  lda ufo_x
  ora ufo_x+1
  bne @flight_ok
  @despawn:
  ```
  It despawns when $ufo_x == 0$.
  At $ufo_x == 0$, screen $X = 40$. Since the UFO sprite is 16 logical pixels (32 screen pixels) wide, its right half occupies screen coordinates $40 \dots 71$.
  The saucer abruptly pops out of existence in full view inside the left playfield rather than smoothly flying into the left margin.
- **Blast Radius**: Visual pop-out defect on right-to-left UFO passes.
- **Empirical Proof**: Verified in `test_ufo_boundary_exits` (`tests/m7_challenger_2_test.c:495-531`).
- **Recommended Mitigation**:
  Allow left flight to decrement past 0 until $X \le -16$ (e.g. $ufo\_x+1 == \$FF$ and $ufo\_x \le \$F0$) before calling `@despawn`.

---

### Challenge 7 (LOW): Dead Code & Inconsistent Life Decrement in `player_kill`
- **Target File**: `src/player.s` (lines 111–118) vs `src/collisions.s` (lines 333–345)
- **Assumption Challenged**: That `player_kill` in `src/player.s` is the canonical routine for player destruction.
- **Attack Scenario**:
  `player_kill` in `src/player.s` sets `player_alive = 0`, sets `player_die_timer = 70`, triggers SFX, and updates sprite, but **does not decrement `player_lives`**.
  Furthermore, `player_kill` is never called anywhere in the codebase.
  Instead, `src/collisions.s` duplicated and inlined the logic with `dec player_lives`.
- **Blast Radius**: Misleading dead code; any future caller of `player_kill` will create an infinite lives bug.
- **Empirical Proof**: Verified in `test_player_kill_subroutine_inconsistency` (`tests/m7_challenger_2_test.c:369-390`).
- **Recommended Mitigation**:
  Add `dec player_lives` to `player_kill` and call `player_kill` from `src/collisions.s`.

---

## 3. Empirical Test Results Summary

All tests in `tests/m7_challenger_2_test.c` pass with concrete, observable assertions:

| # | Test Function | Target Module | Subsystem Tested | Result |
|---|---|---|---|---|
| 1 | `test_title_esc_level_trigger_vulnerability` | `src/title.s` | ESC level vs edge polling | PASS (Defect Confirmed) |
| 2 | `test_initials_character_cycle_limits` | `src/title.s` | Initials A-Z underflow/overflow wrap | PASS |
| 3 | `test_initials_cursor_bounds_and_commit` | `src/title.s` | Backspace at index 0, Enter advance & commit | PASS |
| 4 | `test_highscore_missing_file_fallback` | `src/highscore.s` | Missing file error fallback to defaults | PASS |
| 5 | `test_highscore_full_table_insertion_all_ranks` | `src/highscore.s` | Table insertion & downward shift (0..9) | PASS |
| 6 | `test_highscore_ties_handling` | `src/highscore.s` | Tie score precedence & 10th-rank drop | PASS |
| 7 | `test_player_bounds_clamping_and_underflow` | `src/player.s` | Left/right clamping & negative underflow bug | PASS (Defect Confirmed) |
| 8 | `test_player_death_timing_and_lives_decrement` | `src/player.s` | 70-frame countdown & static HUD lives defect | PASS (Defect Confirmed) |
| 9 | `test_player_kill_subroutine_inconsistency` | `src/player.s` | Dead code & missing lives decrement | PASS (Defect Confirmed) |
| 10 | `test_ufo_spawn_timer_lifecycle` | `src/ufo.s` | 600-frame spawn & 900-frame respawn timer | PASS |
| 11 | `test_ufo_uninitialized_dir_trap` | `src/ufo.s` | Uninitialized `ufo_dir` high-bit trap bug | PASS (Defect Confirmed) |
| 12 | `test_ufo_boundary_exits` | `src/ufo.s` | Right exit ($X \ge 320$) vs Left pop ($X=0$) | PASS (Defect Confirmed) |
| 13 | `test_ufo_sound_leak_on_state_transition` | `src/ufo.s` | Voice 6 audio leak across state changes | PASS (Defect Confirmed) |

---

## 4. Subsystem Robustness & Validated Areas

The following core persistence and state logic were confirmed to be rock-solid:
1. **High Score Sorting & Shift Algorithm**:
   `highscore_insert` correctly calculates offsets ($r \times 5$), shifts bytes 44 down to $r \times 5$ into bytes 49 down to $(r+1) \times 5$, overwrites only the target rank, and cleanly drops the 11th entry.
2. **High Score Tie Qualification**:
   `highscore_check` correctly enforces arcade authenticity: ties with existing ranks always lose to the incumbent score; ties at Rank 10 are cleanly rejected (-1).
3. **Initials A-Z Cycling Math**:
   Underflow below 'A' wraps to 'Z'; overflow above 'Z' wraps to 'A'; cursor index cannot underflow below 0 on repeated backspace keystrokes.
4. **Build & Simulator End-to-End Execution**:
   `make clean && make`, `make test`, and `python3 tests/sim_e2e_test.py` execute with 100% pass rate.

---

## 5. Explicit Assessment of Remaining Gaps

**Assessment**: **GAPS IDENTIFIED**

The 7 identified defects must be remediated by a remediation worker agent:
- [ ] Fix ESC polling in `src/title.s` with edge detection or enter debounce (`key_debounce = 30`).
- [ ] Initialize `ufo_dir = 0` in `src/ufo.s:ufo_init`.
- [ ] Dynamically update remaining lives on the Layer 0 HUD in `src/title.s:hud_redraw_gameplay` instead of static `str_lives`.
- [ ] Silence Voice 6 (`sfx_stop_ufo`) and hide UFO sprite upon entering Title or Game Over states.
- [ ] Handle negative sign underflow in `player_move_left` (`src/player.s`).
- [ ] Extend left-flying UFO boundary check to allow smooth exit off left screen before despawn.
- [ ] Deduplicate `player_kill` in `src/player.s` and add `dec player_lives`.
