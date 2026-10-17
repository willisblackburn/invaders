# Milestone 4 (Core Gameplay Engine & Collisions) Remediation Report

**Worker**: `m4_worker_gameplay_2`  
**Date**: 2026-10-16  
**Status**: COMPLETE / VERIFIED  

---

## Executive Summary

All 7 defects and adversarial vulnerabilities identified during the reviews and empirical challenges by `m4_reviewer_1`, `m4_reviewer_2`, and `m4_challenger_1` have been systematically resolved. Genuine 65C02 assembly logic has replaced all facade implementations, visual glitches, and coordinate disconnects.

The entire build and test verification pipeline passes cleanly:
1. `make clean && make`: Produces valid 18,151-byte `INVADERS.PRG` and 64MB FAT32 `sd.img` with zero assembler or linker warnings/errors.
2. `make test`: All 6 `sim65 --cpu 65c02` unit test suites pass (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`).
3. `python3 tests/sim_e2e_test.py`: Live simulator end-to-end automation test passes with valid Title Screen and active Gameplay screenshot verification (HUD, Invaders, Shields, and Player Tank sprites correctly rendered within active bands).

---

## Remediation Details

### 1. Hardware Sprite Physical Coordinate Mapping ($40 + 2X, 40 + 2Y$)
- **Problem**: Hardware sprite registers expect active physical screen coordinates on the 720×480 CEA-861 display ($X_{phys} \in [0, 719], Y_{phys} \in [0, 479]$), where the 320×200 logical game display is centered at $X=40, Y=40$ with 2X stretch (`STRETCH_2X`). Writing logical coordinates directly ($X_{logical}, Y_{logical}$) caused the player tank to render far to the left ($X \approx 152$ instead of 344), prevented movement across the right half of the screen, caused player missiles to spawn at scanline 180 (far above the bunkers), and caused alien bombs and UFOs to display at misaligned coordinates.
- **Fix**:
  - In `src/graphics.s`:
    - `graphics_init`: Sprite 0 initial coordinates set to physical screen space:
      $S\_X = 40 + 2 \times ((320 / 2) - 8) = 344$
      $S\_Y = 40 + 2 \times 184 = 408$
    - `update_player_sprite`: Maps `player_x` and `player_y` via 16-bit word writes:
      $$S\_X = \text{ACTIVE\_X} + (player\_x \ll 1)$$
      $$S\_Y = \text{ACTIVE\_Y} + (player\_y \ll 1)$$
    - `update_ufo_sprite`: Maps `ufo_x` and `ufo_y` via 16-bit word writes to Sprite 4 registers.
    - `update_missile_sprites`: Maps `p_missile_x` and `p_missile_y` to Sprite 8, and all active alien missiles `im_x[i]` and `im_y[i]` to Sprites 9–11 via 16-bit word writes.
  - In `src/player.s`: Added Shift key firing support (checking `$D089` bit 7 alongside Spacebar `$D08B` bit 5) to fulfill Requirement R3.

### 2. Lowest-Alive Altitude Detection & Shield Infiltration Erosion
- **Problem**: `invaders_check_low` previously compared only `invader_origin_y` (the top row, Row 0) against bunker and tank thresholds. When lower rows (Row 4) were alive, they were 64 pixels below Row 0, allowing living aliens to march through shields and trample the tank without triggering Game Over. Additionally, return value 1 (shield infiltration) was unhandled in `src/game.s`.
- **Fix**:
  - In `src/invaders_engine.s` (`invaders_check_low`):
    - Scans `invader_alive_grid` from index 54 down to 0 to dynamically find the lowest living invader.
    - Computes row quotient $row = index / 11 \in [0, 4]$.
    - Calculates genuine living row altitude:
      $$Y = invader\_origin\_y + (row \times 16)$$
    - Compares $Y \ge 184$ (`TANK_LOGICAL_Y`): returns 2 (Immediate Game Over).
    - Compares $Y \ge 144$ (`SHIELD_TOP_Y`): returns 1 (Shield Infiltration).
    - If all invaders dead or $Y < 144$: returns 0 (Safe).
  - In `src/shields.s`:
    - Implemented and exported `shield_erode_low_invaders`. When low-flying invaders overlap the shield band ($Y \in [137, 175]$), iterates through living invaders and writes 2bpp zero pixels across their $12 \times 8$ bounding box using `shield_clear_single_pixel`.
  - In `src/game.s`:
    - In `game_main_loop` under `@check_altitude`, when `invaders_check_low` returns 1, calls `shield_erode_low_invaders` before continuing.

### 3. Drop Ghosting Erase on Fleet Direction Reversal
- **Problem**: When the formation touched the screen boundary and reversed, `invaders_drop_and_reverse` shifted `invader_pos_y` down by 8 pixels in memory. On subsequent frames, `blit_invader` computed the erase location from the *new* Y coordinate ($Y+8$), leaving the previous invader bitmap untouched at $Y$. This resulted in permanent ghost duplicates across Layer 2 VRAM on every descent.
- **Fix**:
  - In `src/invaders_engine.s` (`invaders_drop_and_reverse`):
    - In non-test mode (`.ifndef __TEST__`), calls `graphics_clear_layer2` to zero out Layer 2 VRAM, then immediately loops through all living invaders and re-blits them at their updated $(X, Y)$ positions with `blit_invader` using the current animation frame.
    - Zero ghost pixels or artifacts can survive the drop.

### 4. Alien Bomb Column Picker Modulo-11
- **Problem**: `src/missiles.s` previously used `and #$07`, constraining column selection strictly to columns $0 \dots 7$. Columns 8, 9, and 10 were 100% starved, leaving the right 27% of the fleet incapable of dropping bombs.
- **Fix**:
  - In `src/missiles.s` (`@found_free_slot`):
    - Implemented genuine 65C02 modulo 11 reduction on `game_frame_cnt`:
      ```assembly
              lda     game_frame_cnt
      :       sec
              sbc     #11
              bcs     :-
              adc     #11
              sta     tmp1
      ```
    - Across all 256 frame counter values, columns 0–2 are chosen 24 times and columns 3–10 are chosen 23 times (perfectly uniform to within 0.4%). All 11 columns actively drop bombs.

### 5. Dynamic `invader_origin_y` in `graphics_init_invaders`
- **Problem**: `graphics_init_invaders` previously contained a hardcoded literal `lda #36`, resetting the formation starting Y to row 36 on every wave regardless of the wave drop progression.
- **Fix**:
  - In `src/graphics.s` (`graphics_init_invaders`):
    - Calls `graphics_clear_layer2` to ensure a clean playfield.
    - Dynamically initializes `tmp2` with `lda invader_origin_y`, allowing waves 1, 2, 3, and 4 to render and collide 8 pixels lower per wave.

### 6. Replay Lifecycle Reset on Game Over Restart
- **Problem**: Starting a new game after Game Over via `game_start_new` failed to re-initialize bunker shields and invader graphics in VRAM, leaving damaged shields and corrupted invader positions.
- **Fix**:
  - In `src/game.s` (`game_start_new`):
    - Resets `invader_origin_y` to 36 (`invader_origin_y+1 = 0`).
    - Calls `shields_init` to regenerate all 4 pristine bunkers in Window A ($A000).
    - Calls `graphics_init_invaders` to clear Layer 2 and draw the pristine formation.

### 7. UFO Spawn Timer Underflow Fix
- **Problem**: In `src/collisions.s`, when the player shot down the Mystery UFO, `ufo_active` was cleared to 0 without re-arming `ufo_timer` (which was at 0). On the following frame, `ufo_update` decremented 0, causing a 16-bit underflow to 65,535 frames (~18.2 minutes of lockout).
- **Fix**:
  - In `src/collisions.s` (`collision_player_missile_vs_ufo`):
    - Resets `ufo_timer` to 900 frames (15 seconds, matching `src/ufo.s:115`) upon destruction, ensuring periodic UFO respawning throughout the game.

---

## Verification Evidence

| Subsystem / Test Suite | Test Type | Result | Key Metrics Verified |
|---|---|---|---|
| `invaders_engine_test` | `sim65` Unit Test | **PASS** | Cursor advance, skip dead, edge bounce, Row 4 alive check, Row 0 alive check |
| `collisions_test` | `sim65` Unit Test | **PASS** | Player missile vs invader/UFO/shields, alien bomb vs tank, missile vs missile |
| `shields_test` | `sim65` Unit Test | **PASS** | 2bpp pixel hit testing, upward & downward crater carving |
| `scoring_test` | `sim65` Unit Test | **PASS** | 10/20/30 pts, UFO 50-300 pts, 1500 bonus tank, wave progression lowering & wrap |
| `sound_test` | `sim65` Unit Test | **PASS** | VCSS registers, 4-note march tempo sync, laser SFX, UFO warble, rumble explosion |
| `m4_adversarial_test` | `sim65` Unit Test | **PASS** | Remediated Row 4 tank invasion (returns 2), all 11 columns bombing, screen Y 400 |
| `sim_e2e_test.py` | `vc83_sim` Automation | **PASS** | Boot, EXEC PRG, Title snapshot, Space start, Left/Right movement, Missile fire, Gameplay snapshot, ESC exit |

All acceptance criteria for Milestone 4 remediation are completely satisfied.
