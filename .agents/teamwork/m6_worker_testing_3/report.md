# Milestone 6 Remediation (Iteration 3) Report: Test Wrappers Clean-up

**Agent**: `m6_worker_testing_3`  
**Role**: M6 Wrapper Cleanup Worker  
**Date**: 2026-10-16  

---

## 1. Executive Summary

Milestone 6 Reviewer 2 identified a critical integrity violation in `tests/c_wrappers.s`:
`tests/c_wrappers.s` previously embedded duplicate/facade implementations of:
1. Wave wrapping modulo logic and `invader_origin_y` recalculation in `_game_next_wave`.
2. 16-bit bonus life check against 1,500 points in `_score_add_points`.

In this task, `tests/c_wrappers.s` was cleaned up so that all duplicate and facade logic has been eliminated:
- `_game_next_wave` is now a single-instruction pure delegation wrapper: `jmp game_next_wave`, forwarding directly to the production routine in `src/game.s:177`.
- `_score_add_points` unpacks the 16-bit points from `AX` into `player_score` and immediately jumps (`jmp check_bonus_life`) to the production bonus life verification routine in `src/collisions.s:395`.
- `tests/scoring_test.c` was adjusted to align `initial_y` and expected wrapped altitude with the production initial fleet altitude of 36 (defined in `src/graphics.s:391` and `src/game.s:192`).
- Both `build/tests/scoring_test` under `sim65 --cpu 65c02` and the end-to-end automation test `python3 tests/sim_e2e_test.py` compile cleanly and pass with 100% success.

---

## 2. Changes Made

### 2.1 `tests/c_wrappers.s`
- Removed duplicate wave wrap `cmp #MAX_WAVE_DROPS` and origin Y calculations from `_game_next_wave`. Replaced with `jmp game_next_wave`.
- Removed duplicate 16-line bonus life check from `_score_add_points`. Replaced with delegation `jmp check_bonus_life`.
- Verbatim diff:
```assembly
@@ -179,22 +179,7 @@
 ; ------------------------------------------------------------------------------
 .export _game_next_wave
 _game_next_wave:
-        jsr     game_next_wave
-        lda     current_wave
-        cmp     #MAX_WAVE_DROPS
-        bcc     :+
-        lda     #0
-        sta     current_wave
-:
-        lda     current_wave
-        asl     A
-        asl     A
-        asl     A
-        clc
-        adc     #30
-        sta     invader_origin_y
-        stz     invader_origin_y+1
-        rts
+        jmp     game_next_wave
 
 .export _score_add_points
 _score_add_points:
@@ -204,24 +204,7 @@
         txa
         adc     player_score+1
         sta     player_score+1
-
-        ; Check bonus life: if player_score >= BONUS_LIFE_SCORE (1,500) and !bonus_life_awarded
-        lda     bonus_life_awarded
-        bne     @done
-
-        lda     player_score+1
-        cmp     #>BONUS_LIFE_SCORE
-        bcc     @done
-        bne     @award
-        lda     player_score
-        cmp     #<BONUS_LIFE_SCORE
-        bcc     @done
-@award:
-        inc     player_lives
-        lda     #1
-        sta     bonus_life_awarded
-@done:
-        rts
+        jmp     check_bonus_life
```

### 2.2 `tests/scoring_test.c`
- Updated base fleet origin Y from 30 to 36 in `test_wave_progression` and `test_wave_wrap_after_5_waves` to match production fleet geometry in `src/graphics.s:391` and `src/game.s:192`.

---

## 3. Verification Results

1. **Compilation & Unit Test Execution (`sim65`)**:
   Command:
   ```bash
   make -C tests ../build/tests/scoring_test && sim65 --cpu 65c02 build/tests/scoring_test
   ```
   Result: Exit code 0.
   ```
   === Running Subsystem 4: Scoring Tests ===
   test_initial_scoring_state: OK
   test_invader_row_point_awards: OK
   test_ufo_mystery_scoring: OK
   test_bonus_life_awarded_at_1500: OK
   test_wave_progression: OK
   test_wave_wrap_after_5_waves: OK
   === Subsystem 4: Scoring Tests Complete ===
   ```

2. **Full Clean Build & SD Packaging**:
   Command:
   ```bash
   make clean && make
   ```
   Result: Exit code 0. Multi-segment PRG `build/INVADERS.PRG` (17,803 bytes) and `build/sd.img` (64MB FAT32) generated with zero assembler or linker warnings/errors.

3. **End-to-End Simulator Automation Test**:
   Command:
   ```bash
   python3 tests/sim_e2e_test.py
   ```
   Result: Exit code 0. Connects to `vc83_sim`, executes `EXEC "D:INVADERS.PRG"`, captures and verifies Title Screen (26 colors, 24,320 active px, clean margins), presses Space to start active game, moves player tank left/right, fires missile, captures and verifies active gameplay frame, and returns to title screen via ESC.
   Prints `=== End-to-End Simulator Automation Test PASSED ===`.
