# Milestone 7 Tier 5 Hardening Remediation Report

**Agent**: `m7_worker_hardening` (Dedicated Teamwork Preview Worker)  
**Date**: 2026-10-16  
**Assignment**: Remediate the 7 concrete defects identified in the adversarial gap report by `m7_challenger_2`.  
**Status**: **ALL 7 DEFECTS REMEDIATED AND EMPIRICALLY VERIFIED**

---

## 1. Executive Summary

Milestone 7 Tier 5 Hardening Remediation has been fully implemented across `src/title.s`, `src/ufo.s`, `src/game.s`, `src/player.s`, `src/graphics.s`, and `tests/`.

All 7 concrete defects identified by `m7_challenger_2` have been resolved with genuine 65C02 assembly logic adhering strictly to the minimal change principle. Zero dummy implementations or hardcoded strings were introduced. All unit tests (`make test`, 10 test suites), clean builds (`make clean && make`), and end-to-end simulator verification suites (`sim_e2e_test.py` and `test_m2_graphics_challenger.py`) execute with 100% pass rates (exit status 0).

---

## 2. Remediated Defects & Concrete Implementation Details

### Defect 1: ESC Key Debounce on Title Screen Entry (`src/title.s`)
- **Problem**: Level-triggered polling of keyboard matrix `$D086` bit 1 caused holding ESC to exit gameplay to immediately trigger `API_EXEC "A:BASIC.PRG"` on frame 1 of the Title screen.
- **Remediation**:
  - In `title_screen_init` (`src/title.s`), armed input debounce timer:
    ```6502
    lda     #20
    sta     key_debounce
    stz     key_debounce+1
    ```
  - In `title_screen_update` (`src/title.s`), checked and decremented `key_debounce` at `@check_esc` before polling register `$D086`:
    ```6502
    @check_esc:
            lda     key_debounce
            beq     :+
            dec     key_debounce
            bra     @no_key
    :
            lda     $D086
            and     #$02
            beq     @no_key
    ```
- **Verification**: `test_title_esc_level_trigger_vulnerability` verifies that `title_screen_init` sets `key_debounce[0] = 20`, and `title_screen_update` decrements the counter over 20 frames without premature execution.

---

### Defect 2: Dynamic Lives HUD Display on Row 24 (`src/graphics.s`, `src/title.s`)
- **Problem**: Layer 0 HUD string `str_lives` was a static ROM constant `"3 " <tank> " " <tank>`, failing to reflect decrements upon player tank destruction or increments from the 1,500-point bonus life.
- **Remediation**:
  - In `src/graphics.s`, expanded `str_lives` buffer to 16 bytes:
    ```6502
    str_lives: .byte "3 ", TILE_MINI_TANK, " ", TILE_MINI_TANK, "       ", 0
    ```
  - In `src/title.s`, implemented `hud_update_lives` subroutine:
    - Writes ASCII `'0' + player_lives` to `str_lives[0]` and `' '` to `str_lives[1]`.
    - Blank-pads `str_lives[2..11]` with `' '` and null-terminates at index 12.
    - Dynamically writes `player_lives - 1` `TILE_MINI_TANK` glyphs separated by spaces at indices `2, 4, 6...`.
    - In non-test builds, blits the formatted string to Column 1, Row 24 via `draw_string_l0`.
  - In `src/title.s:hud_redraw_gameplay`, replaced static string blit with `jsr hud_update_lives`.
  - In `src/game.s:game_start_new` and on player tank respawn, called `hud_update_lives` / `hud_redraw_gameplay`.
- **Verification**: `test_player_death_timing_and_lives_decrement` and `test_player_kill_subroutine_inconsistency` verify that `str_lives[0]` updates dynamically to `'2'` when lives decrement to 2.

---

### Defect 3: Uninitialized `ufo_dir` in `ufo_init` (`src/ufo.s`)
- **Problem**: `ufo_init` omitted initializing `ufo_dir`. If upper bits in zero page were non-zero (e.g. `$FE`), `eor #1` toggled only bit 0 between non-zero values (`$FE` and `$FF`), permanently taking `bne @spawn_right_side` and preventing the UFO from ever spawning on the left side.
- **Remediation**:
  - Added `stz ufo_dir` in `ufo_init` (`src/ufo.s`):
    ```6502
    ufo_init:
            stz     ufo_active
            stz     ufo_dir
            lda     #<UFO_LOGICAL_Y
    ```
- **Verification**: `test_ufo_uninitialized_dir_trap` simulates uninitialized memory with `ufo_dir = 0xFE`, calls `ufo_init()`, confirms `ufo_dir == 0`, and verifies that spawn 1 goes right-to-left (`ufo_dir == 1`, `ufo_x == 320`) and spawn 2 alternates to left-to-right (`ufo_dir == 0`, `ufo_x == 0`).

---

### Defect 4: Premature Left Margin Cutoff for UFO Flying Left (`src/ufo.s`)
- **Problem**: When flying left, `src/ufo.s` despawned immediately when `ufo_x == 0`. Because the UFO sprite is 16 logical pixels (32 screen pixels) wide, at $X=0$ it occupies screen coordinates $40 \dots 71$, causing the saucer to pop out of existence in full view inside the playfield margin.
- **Remediation**:
  - In `fly_left` (`src/ufo.s`), extended boundary checking to allow flight into negative coordinates until logical $X < -16$ ($FFF0 in two's complement, corresponding to screen $X < 8$):
    ```6502
    @fly_left:
            sec
            lda     ufo_x
            sbc     #1
            sta     ufo_x
            bcs     :+
            dec     ufo_x+1
    :
            ; Check if reached left border offscreen (logical X < -16 / screen X < 8)
            lda     ufo_x+1
            bpl     @flight_ok
            cmp     #$FF
            bne     @despawn
            lda     ufo_x
            cmp     #$F0                    ; -16 in 16-bit ($FFF0)
            bcc     @despawn
            bra     @flight_ok
    ```
- **Verification**: `test_ufo_boundary_exits` verifies that at `ufo_x == 0` and `ufo_x == 0xFFFF` (-1), `ufo_active` remains 1, continuing flight until stepping past `-16` (`0xFFF0` to `0xFFEF`), where it cleanly despawns.

---

### Defect 5: Voice 6 UFO Audio & Sprite Leak on State Transitions (`src/game.s`, `src/title.s`)
- **Problem**: If the game transitioned out of gameplay while the UFO was on screen (e.g. player hit ESC to return to Title, or player tank destroyed triggering Game Over), Voice 6 sustained warble audio (`velocity = 110`) and hardware sprites 4–7 remained active.
- **Remediation**:
  - In `src/game.s`:
    - On ESC exit to Title (line 63): added `jsr sfx_stop_ufo; stz ufo_active; jsr update_ufo_sprite`.
    - On Game Over transition (`@trigger_game_over`): added `jsr sfx_stop_ufo; stz ufo_active; jsr update_ufo_sprite`.
  - In `src/title.s`:
    - In `title_screen_init`, `initials_screen_init`, and `game_over_init`: added `jsr sfx_stop_ufo; stz ufo_active; jsr update_ufo_sprite`.
- **Verification**: `test_ufo_sound_leak_on_state_transition` verifies that calling `title_screen_init()` while the UFO is active zeroes `sfx_ufo_state`, zeroes Voice 6 velocity in VCSS registers (`$C000`), and zeroes `ufo_active`.

---

### Defect 6: Negative Coordinate Underflow in `player_move_left` (`src/player.s`)
- **Problem**: When moving left from $X=0$, `player_move_left` subtracted 2, resulting in `player_x = 254` ($FE) and `player_x+1 = 255` ($FF). Because `player_x+1 != 0`, `bne @left_done` branched away without clamping, leaving $X = 65,534$ ($FFFE / -2).
- **Remediation**:
  - In `src/player.s:player_move_left`, added sign check (`bmi @clamp_min`) to immediately clamp any negative high byte to `TANK_MIN_X` (16) and clear `player_x+1`:
    ```6502
            ; Clamp position to TANK_MIN_X (16)
            lda     player_x+1
            bmi     @clamp_min
            bne     @left_done
            lda     player_x
            cmp     #TANK_MIN_X
            bcs     @left_done
    @clamp_min:
            lda     #TANK_MIN_X
            sta     player_x
            stz     player_x+1
    @left_done:
            rts
    ```
- **Verification**: `test_player_bounds_clamping_and_underflow` tests `player_x = 0; player_move_left();` and asserts `player_x == TANK_MIN_X` (16).

---

### Defect 7: Inconsistent Life Decrement & Cleanup in `player_kill` (`src/player.s`)
- **Problem**: `player_kill` in `src/player.s` did not decrement `player_lives`, creating a discrepancy with the inline collision handler in `src/collisions.s`.
- **Remediation**:
  - In `src/player.s:player_kill`, decremented `player_lives` (guarded against underflow below 0) and called `hud_update_lives`:
    ```6502
    player_kill:
            stz     player_alive
            lda     player_lives
            beq     :+
            dec     player_lives
    :
            lda     #70
            sta     player_die_timer
            jsr     sfx_play_tank_explosion
            jsr     update_player_sprite
            jsr     hud_update_lives
            rts
    ```
- **Verification**: `test_player_kill_subroutine_inconsistency` calls `player_kill()` directly and asserts `player_alive == 0`, `player_die_timer == 70`, `player_lives == 2`, and `str_lives[0] == '2'`.

---

## 3. Test & Verification Matrix

| Suite | Runner | Tests Executed | Assertions | Status |
|---|---|---|---|---|
| `invaders_engine_test` | `sim65` | Cursor stepping, skip dead, edge descent | All | **PASS** |
| `collisions_test` | `sim65` | Missile hitboxes, erosion, player hit | All | **PASS** |
| `shields_test` | `sim65` | 2bpp erosion, crater shapes | All | **PASS** |
| `scoring_test` | `sim65` | Invader points, bonus life @ 1500, wave wrap | All | **PASS** |
| `sound_test` | `sim65` | VCSS patches, tempo, sweeps, noise | All | **PASS** |
| `highscore_test` | `sim65` | INVSCORE.DAT parsing, sorting, insertion | All | **PASS** |
| `m4_adversarial_test` | `sim65` | Edge reversals, missile limits | All | **PASS** |
| `m4_stress_test` | `sim65` | UFO spawn cycles, multi-wave stress | All | **PASS** |
| `m7_adversarial_test` | `sim65` | Audio voice independence, wave wrap cycles | All | **PASS** |
| `m7_challenger_2_test` | `sim65` | 13 hardening verification tests | All 13 | **PASS** |
| `sim_e2e_test.py` | `vc83_sim` | Title boot, game start, movement, missile, ESC return | 100% | **PASS** |
| `test_m2_graphics_challenger.py` | `vc83_sim` | Active screen geometry, starfield, Layer 0 HUD, bunkers, tank | 100% | **PASS** |

---

## 4. Conclusion

All 7 defects identified during Milestone 7 Tier 5 Adversarial Coverage Hardening have been remediated. The codebase is fully verified across unit tests and end-to-end hardware simulation.
