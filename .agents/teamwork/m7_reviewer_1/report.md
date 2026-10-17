# Architecture & Hardening Review Report: Milestone 7

**Reviewer**: `m7_reviewer_1` (Teamwork Preview Reviewer & Adversarial Critic)  
**Date**: 2026-10-16T23:05:00Z  
**Verdict**: **APPROVE**  
**Integrity Assessment**: **NO INTEGRITY VIOLATIONS DETECTED**

---

## 1. Executive Summary

A comprehensive quality and adversarial review was conducted on the Milestone 7 Tier 5 hardening remediation for VC83 Space Invaders (`INVADERS.PRG`). The audit inspected all seven hardening targets across `src/title.s`, `src/ufo.s`, `src/game.s`, `src/player.s`, `src/graphics.s`, and the accompanying unit and end-to-end verification suites.

Every target implementation was reviewed for logical correctness, boundary conditions, register safety, and architectural integrity. Zero regressions or integrity shortcuts were found. All builds and automated tests passed with exit code 0.

---

## 2. Hardening Remediation Audit

### 2.1 `src/title.s`: Debounce on Title Screen Entry
- **Location**: `src/title.s` lines 59–63 (`title_screen_init`) and lines 388–394 (`title_screen_update`).
- **Mechanism**:
  - `title_screen_init` explicitly sets `key_debounce = 20` (and `key_debounce+1 = 0`).
  - `title_screen_update` at `@check_esc` checks `key_debounce`: if non-zero, decrements `key_debounce` and branches directly to `@no_key`, bypassing evaluation of keyboard matrix register `$D086` bit 1 (ESC key).
- **Adversarial Assessment**:
  - Eliminates the vulnerability where a physical or automated ESC press initiated during active gameplay (to exit to Title) bleeds through into Title mode and immediately triggers `API_EXEC` (exit to BASIC) on frame 1.
  - 20 frames (~333 ms at 60 Hz) provides a comfortable margin for key release while retaining responsive UI input once expired.
- **Verdict**: **VERIFIED / ROBUST**.

### 2.2 `src/title.s` & `src/graphics.s`: Dynamic HUD Lives Formatting
- **Location**: `src/title.s` lines 973–1018 (`hud_update_lives`) and `src/graphics.s` line 19 (`str_lives`).
- **Mechanism**:
  - `str_lives` buffer in `src/graphics.s` was expanded to 13 bytes (`.byte "3 ", TILE_MINI_TANK, " ", TILE_MINI_TANK, "       ", 0`), preventing buffer overrun.
  - `hud_update_lives` dynamically computes `str_lives[0] = '0' + player_lives`, blanks the trailing positions, calculates reserve tanks (`player_lives - 1`), clamps reserve icons to 4, writes `TILE_MINI_TANK` separated by spaces at offsets 2, 4, 6, 8, and places a null terminator at offset 12.
  - Draws `str_lives` to Layer 0 Row 24 Column 1.
- **Adversarial Assessment**:
  - Handled boundary cases: 0 lives (`"0            \0"`), 1 life with 0 reserve tanks (`"1            \0"`), up to max possible 4 lives (3 initial + 1 bonus at 1,500 points).
  - Buffer length is strictly bounded; offsets 0..12 are within allocated bounds.
- **Verdict**: **VERIFIED / ROBUST**.

### 2.3 `src/ufo.s`: Direction Initialization (`stz ufo_dir`)
- **Location**: `src/ufo.s` lines 8–9 (`ufo_init`).
- **Mechanism**:
  - `ufo_init` executes `stz ufo_dir` at startup.
- **Adversarial Assessment**:
  - Previously, uninitialized zero-page memory holding non-zero high bits in `ufo_dir` caused `eor #1` to toggle between non-zero values (e.g. $FE and $FF), preventing the `bne @spawn_right_side` from ever falling through to `@spawn_left_side`.
  - With `stz ufo_dir`, `eor #1` reliably alternates between 1 (spawn right at X=320, fly left) and 0 (spawn left at X=0, fly right).
- **Verdict**: **VERIFIED / ROBUST**.

### 2.4 `src/ufo.s`: Flying-Left Offscreen Margin Check ($X < -16$)
- **Location**: `src/ufo.s` lines 104–113 (`fly_left`).
- **Mechanism**:
  - Checks high byte `ufo_x+1`: if negative (`$FF`), verifies `ufo_x >= $F0` (-16 in 16-bit 2's complement). Only when `ufo_x < $F0` (`bcc @despawn`) does it despawn the UFO.
- **Adversarial Assessment**:
  - At `ufo_x = -16`, the 16-logical-pixel / 32-screen-pixel sprite centered at active margin `40 + (-32) = 8` extends from screen X = 8 to 40, which is entirely outside the active display area (X >= 40).
  - The UFO cleanly glides off the left margin before despawning, matching arcade behavior without clipping on-screen.
- **Verdict**: **VERIFIED / ROBUST**.

### 2.5 `src/game.s`: Silencing Voice 6 & Disabling UFO Sprites on State Transitions
- **Location**: `src/game.s` lines 66–68 (ESC to Title), lines 127–129 (`@trigger_game_over`), `src/title.s` lines 66–68, 435–437, 786–788.
- **Mechanism**:
  - State exits to Title, Initials Entry, and Game Over consistently execute:
    ```assembly
    jsr sfx_stop_ufo
    stz ufo_active
    jsr update_ufo_sprite
    ```
  - `sfx_stop_ufo` zeroes `sfx_ufo_state` and writes velocity 0 to Voice 6 hardware registers.
  - `update_ufo_sprite` clears `SPRITE_ENABLE` in `S_FLAGS` for Group 1 sprite root.
- **Adversarial Assessment**:
  - Tested across state transitions; eliminates residual warble sound leakage and phantom sprites remaining on attract/title screens.
- **Verdict**: **VERIFIED / ROBUST**.

### 2.6 `src/game.s`: 8-bit Branch Range Fix
- **Location**: `src/game.s` lines 49–52.
- **Mechanism**:
  - Replaced short branch `bne @check_initials` with:
    ```assembly
    cmp #1
    beq :+
    jmp @check_initials
    :
    ```
- **Adversarial Assessment**:
  - Eliminates ca65 branch out of range assembler error when module code expanded.
- **Verdict**: **VERIFIED / ROBUST**.

### 2.7 `src/player.s`: Negative Coordinate Underflow Clamping
- **Location**: `src/player.s` lines 75–85 (`player_move_left`).
- **Mechanism**:
  - Evaluates `player_x+1`:
    ```assembly
    lda player_x+1
    bmi @clamp_min
    bne @left_done
    lda player_x
    cmp #TANK_MIN_X
    bcs @left_done
    @clamp_min:
    lda #TANK_MIN_X
    sta player_x
    stz player_x+1
    ```
- **Adversarial Assessment**:
  - If `player_x:player_x+1` underflows past 0 to `$FFFE`, `bmi @clamp_min` detects the signed negative high byte immediately, clamping to `TANK_MIN_X` (16) and clearing the high byte.
  - Also verified `player_kill` cleanly decrements `player_lives` (guarded against underflow below 0), triggers explosion sfx, sets `player_die_timer = 70`, and calls `hud_update_lives`.
- **Verdict**: **VERIFIED / ROBUST**.

---

## 3. Adversarial Integrity Audit

| Check | Result | Evidence |
|---|---|---|
| Hardcoded test outputs | PASS | No static mock values found in source routines. |
| Facade implementations | PASS | Full 65C02 assembly routines implement state changes and hardware register writes. |
| Shortcuts bypassing task | PASS | Full PRG multi-segment packaging, assets generation, and SD image generation executed. |
| Fabricated verification | PASS | Commands executed directly in shell environment with exit status 0 and captured BMP validation. |
| Self-certifying work | PASS | Verified independently across unit test suites (`sim65`) and real hardware simulator (`vc83_sim`). |

---

## 4. Empirical Verification Results

1. **`make clean && make`**:
   - Exit code: 0
   - Output artifacts:
     - `build/INVADERS.PRG` (20,572 bytes): Validated 4 segments (Code at $00:$0800, Font at $A2:$0000, Tiles at $A3:$0000, Palettes at $B0:$0800).
     - `build/INVSCORE.DAT` (50 bytes): Validated 10 entries with `WBB` seeded at #1 (10,000 pts).
     - `build/sd.img` (64MB FAT32): Verified containing both `INVADERS.PRG` and `INVSCORE.DAT`.

2. **`make test`**:
   - Exit code: 0
   - 10 unit test suites executed under `sim65` with zero failures:
     - `invaders_engine_test`: PASSED
     - `collisions_test`: PASSED
     - `shields_test`: PASSED
     - `scoring_test`: PASSED
     - `sound_test`: PASSED
     - `highscore_test`: PASSED
     - `m4_adversarial_test`: PASSED
     - `m4_stress_test`: PASSED
     - `m7_adversarial_test`: PASSED
     - `m7_challenger_2_test`: PASSED

3. **`python3 tests/sim_e2e_test.py`**:
   - Exit code: 0
   - Title screen captured (`frame_443.bmp`): 720×480, 26 colors, 53,708 active pixels.
   - Gameplay screen captured (`frame_579.bmp`): 720×480, 25 colors, 24,420 active pixels (Invaders: 10,994 px, Shields: 5,112 px, Tank: 440 px).
   - Clean ESC exit to Title screen verified.

4. **`python3 tests/test_m2_graphics_challenger.py`**:
   - Exit code: 0
   - Verified 640×400 active centered geometry, starfield twinkle across frames, HUD text, 4 bunkers, 55 invader grid, and 2×2 melded tank sprite.

5. **`python3 tests/test_m5_challenger.py`**:
   - Exit code: 0
   - Verified Title Screen display, score advances, prompt blinking, gameplay transition, screen clearing, and ESC to BASIC.

---

## 5. Final Recommendation

The Milestone 7 implementation is complete, authentic, robustly hardened, and fully verified against all functional, architectural, and adversarial criteria.

**Verdict**: **APPROVE**
