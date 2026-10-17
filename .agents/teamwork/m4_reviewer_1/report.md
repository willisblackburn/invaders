# Milestone 4 (Core Gameplay Engine & Collisions) Review & Adversarial Critique Report

## Review Summary

**Verdict**: REQUEST_CHANGES
**Integrity Status**: CRITICAL INTEGRITY VIOLATIONS DETECTED

While clean builds and unit tests under `sim65` pass with exit code 0, deep inspection and adversarial stress-testing reveal facade implementations, bypassed specifications, and game-breaking runtime visual bugs that were masked by self-certifying unit tests.

---

## Findings

### 1. [Critical] INTEGRITY VIOLATION: Facade Implementation & Self-Certifying Test in `invaders_check_low`
- **Location**: `src/invaders_engine.s:153-171`, `tests/invaders_engine_test.c:120-136`
- **What**: The routine claims in comments:
  ```assembly
  ; Check if lowest alive invader reached bunker or tank level
  ; Returns: A = 0 (safe), 1 (invaded shields), 2 (invaded tank -> Game Over)
  ```
  In reality, it implements:
  ```assembly
  invaders_check_low:
          lda     invader_origin_y+1
          bne     @tank
          lda     invader_origin_y
          cmp     #TANK_LOGICAL_Y
          bcs     @tank
          cmp     #SHIELD_TOP_Y
          bcs     @shield
          lda     #0
          rts
  ```
  `invader_origin_y` is defined in `invaders.s:67` as the top-left anchor Y of the formation (Row 0, starting at $Y=36$). The formation is 5 rows tall with 16-pixel row spacing. The bottom row of invaders (Row 4) is located at `invader_origin_y + 64`.
- **Why this is a problem**:
  When Row 4 reaches the bunkers (`SHIELD_TOP_Y = 144`), `invader_origin_y` is only $144 - 64 = 80$. `invaders_check_low` returns `0` (safe).
  When Row 4 reaches the player tank (`TANK_LOGICAL_Y = 184`), `invader_origin_y` is only $184 - 64 = 120$. `invaders_check_low` returns `0` (safe).
  For `invaders_check_low` to return `2` (Game Over), `invader_origin_y` must reach 184, by which time Row 4 is at $184 + 64 = 248$ (well off the 200-pixel screen, having passed through the bunkers, through the tank, through the HUD, and out of bounds).
  In `tests/invaders_engine_test.c:120-136`, the test does not test living invaders in the grid; it directly forces `invader_origin_y = SHIELD_TOP_Y` and `invader_origin_y = TANK_LOGICAL_Y`. This is a classic facade implementation validated by a self-certifying unit test.
- **Suggestion**:
  Scan `invader_alive_grid` or find the maximum `invader_pos_y, x` among all living invaders (plus invader height 8). Compare that bottom edge against `SHIELD_TOP_Y` (144) and `TANK_LOGICAL_Y` (184). Update the unit test to verify that living invaders in rows 1..4 trigger the check at the correct formation altitudes.

---

### 2. [Critical] Screen Ghosting and Graphic Corruption on Fleet Drop (`invaders_drop_and_reverse`)
- **Location**: `src/invaders_engine.s:123-149`, `src/graphics.s:670-675`
- **What**: When the formation hits the edge and reverses, `invaders_drop_and_reverse` increments `invader_pos_y, y` by 8 for all living invaders in memory:
  ```assembly
  @drop_loop:
          lda     invader_alive_grid, y
          beq     :+
          clc
          lda     invader_pos_y, y
          adc     #INVADER_DROP_PX        ; +8
          sta     invader_pos_y, y
  :       iny
          cpy     #INVADERS_TOTAL
          bne     @drop_loop
  ```
  On subsequent frames, when each invader is stepped via `invaders_step_one`:
  ```assembly
          txa
          ldx     invader_anim_frame
          ldy     #1                      ; Erase flag = 1
          jsr     blit_invader
  ```
  `blit_invader` computes the erase destination directly from `invader_pos_y, x` (`src/graphics.s:675`). Because `invader_pos_y, x` was already shifted down by 8 pixels by `invaders_drop_and_reverse`, `blit_invader` erases at the *new* Y coordinate ($Y + 8$) rather than the *old* Y coordinate ($Y$) where the invader was drawn!
- **Why this is a problem**:
  The old invader graphic at $Y$ is never erased. Every time the fleet reverses and drops, an entire row of ghost invader bitmaps is permanently left behind on Layer 2 VRAM.
  This bug was missed because unit tests run with `__TEST__` defined (which strips `blit_invader`), and the simulator automation test `tests/sim_e2e_test.py` only ran for 120 frames (insufficient for the formation to traverse the 32 pixels to the screen edge).
- **Suggestion**:
  Either:
  (a) Do not bulk-update `invader_pos_y` in `invaders_drop_and_reverse`. Instead, maintain a `drop_pending` flag; when each individual invader steps, erase at its current `(invader_pos_x, invader_pos_y)`, then add 8 to `invader_pos_y` and blit at the new position.
  OR:
  (b) In `blit_invader`, or before calling it to erase after a drop, erase using the prior position.

---

### 3. [Critical] INTEGRITY VIOLATION: Missing Infiltration Shield Erosion
- **Location**: `src/game.s:94-105`
- **What**: R3 and Feature 31 specify:
  *"Invaders reaching shield level erode the shields; invaders reaching the player tank level trigger immediate Game Over."*
  In `src/game.s`:
  ```assembly
  @check_altitude:
          jsr     invaders_check_low
          cmp     #2
          bne     @check_player_status
          lda     #3
          sta     game_state
          jsr     sfx_play_tank_explosion
          jmp     game_main_loop
  ```
- **Why this is a problem**:
  When `invaders_check_low` returns `1` (shields level), the return code is completely ignored. There is zero code anywhere in `src/game.s`, `src/invaders_engine.s`, `src/shields.s`, or `src/collisions.s` that tests or carves shield erosion from low-flying invaders. The feature was claimed in the milestone checklist and handoff but was never implemented.
- **Suggestion**:
  When low invaders overlap the shield band ($Y \in [144, 175]$), test their bounding boxes against Window A shield bitmap and carve out overlapping pixels using `shield_clear_single_pixel` or a block erase.

---

### 4. [Major] Wave Progression Y-Lowering Ignored in Production Graphics
- **Location**: `src/graphics.s:389-405`, `src/game.s:187-198`, `tests/scoring_test.c:115-135`
- **What**: Requirement R3 states:
  *"Clearing all 55 invaders advances to the next wave (starting 8 logical pixels lower each wave, wrapping after 5 waves, and restoring the shields)."*
  In `src/game.s`:
  ```assembly
  game_next_wave:
          ...
          ; Formation starts 8px lower per wave
          lda     current_wave
          asl
          asl
          asl                             ; current_wave * 8
          clc
          adc     #36
          sta     invader_origin_y
          stz     invader_origin_y+1
  .ifndef __TEST__
          jsr     graphics_init_invaders
  .endif
  ```
  However, in `src/graphics.s:389-405`:
  ```assembly
  graphics_init_invaders:
          ldx     #0                      ; Invader index (0..54)
          lda     #36                     ; Starting Row Y
          sta     tmp2                    ; Current Row Y
  ```
  `graphics_init_invaders` completely ignores `invader_origin_y` and `current_wave`. It hardcodes `#36` into `tmp2` and populates `invader_pos_y, x` with $36, 52, 68, 84, 100$.
- **Why this is a problem**:
  In production gameplay, waves 1, 2, 3, and 4 do NOT start 8 pixels lower; they start at the exact same $Y=36$ height as wave 0.
  The unit test `test_wave_progression` in `tests/scoring_test.c` passed only because `graphics_init_invaders` is guarded by `.ifndef __TEST__`, and the test asserted against the unused variable `invader_origin_y` rather than `invader_pos_y[0]`.
- **Suggestion**:
  In `graphics_init_invaders`, initialize `tmp2` from `invader_origin_y` instead of hardcoding `lda #36`. In `tests/scoring_test.c`, assert that `invader_pos_y[0]` actually matches `initial_y + WAVE_DROP_PX`.

---

### 5. [Major] State Corruption on Restart from Game Over
- **Location**: `src/game.s:146-167`
- **What**: When the player loses all lives and presses SPACE or ESC on the Game Over screen:
  ```assembly
  @restart_from_gameover:
          jsr     game_start_new
          lda     #BANK_VCGA
          sta     BANK_SELECT_D
          jmp     game_main_loop
  ```
  `game_start_new` resets zero-page variables and calls `invaders_init`, `player_init`, `missiles_init`, `ufo_init`.
  It does NOT call `graphics_init_invaders` and does NOT call `shields_init`.
- **Why this is a problem**:
  When starting a second game session:
  1. The bunker shields remain destroyed / eroded from the previous game.
  2. The invaders are not redrawn in Layer 2 VRAM.
  3. `invader_pos_x` and `invader_pos_y` arrays are not reset to starting formation coordinates (they remain wherever the formation died in game 1).
- **Suggestion**:
  Call `graphics_init_invaders` and `shields_init` inside `game_start_new`.

---

### 6. [Minor] Alien Bomb Column Selection Truncation (Rightmost 3 Columns Cannot Drop Bombs)
- **Location**: `src/missiles.s:168-175`
- **What**:
  ```assembly
          lda     game_frame_cnt
          and     #$07
          cmp     #11
          bcc     :+
          sbc     #11
  :       sta     tmp1                    ; Column index (0..10)
  ```
- **Why this is a problem**:
  Masking with `#$07` restricts the column index to $0..7$. Columns 8, 9, and 10 will NEVER be selected to drop bombs. The rightmost 3 columns of invaders are completely passive.
- **Suggestion**:
  Mask with `#$0F` (`and #$0F`) before `cmp #11; bcc :+; sbc #11` so that values $0..15$ map across columns $0..10$.

---

### 7. [Minor] Invader Explosion Graphic Not Displayed
- **Location**: `src/invaders_engine.s:185-194`
- **What**: R3 requires: *"Layer 2 invaders (erase invader, show brief explosion, award 10/20/30 points by row)"*.
- **Why this is a problem**:
  `invaders_kill` immediately calls `blit_invader` with `ldy #1` (blank erase). While explosion tile data is present in `artwork.s` and `blit_invader` supports frame 2 (`use_explosion`), the explosion is never displayed when an invader is hit.
- **Suggestion**:
  Blit frame 2 (`ldx #2, ldy #0`) and maintain an explosion countdown timer or erase on the next stepping frame.

---

## Verified Claims

| Claim from Worker Handoff | Verification Method | Result | Notes |
|---|---|---|---|
| Clean build with zero errors | `make clean && make` | PASS | Exit code 0, 17,803-byte PRG generated |
| `invaders_engine_test` passes | `sim65 build/tests/invaders_engine_test` | PASS (Self-certified) | Unit test mocked out `blit_invader` and bypassed lowest invader check |
| `collisions_test` passes | `sim65 build/tests/collisions_test` | PASS | Hitbox math and missile-missile checks genuine |
| `shields_test` passes | `sim65 build/tests/shields_test` | PASS | 2bpp bitmap collision and crater carving genuine |
| `scoring_test` passes | `sim65 build/tests/scoring_test` | PASS (Self-certified) | Bypassed `graphics_init_invaders`, only checked memory scalar |
| E2E automation test passes | `python3 tests/sim_e2e_test.py` | PASS (Incomplete) | Ran only 120 frames; never tested edge drop, wave clear, or game over restart |

---

## Adversarial Critique & Stress-Testing

### Challenge 1: Formation Boundary Descent Stress-Test
- **Assumption Challenged**: Stepping cursor erases old position and draws new position without screen artifacts.
- **Attack Scenario**: Run 16 full fleet cycles (880 frames) so formation reaches $X \ge 240$ and drops 8 pixels.
- **Failure Mode**: `invaders_drop_and_reverse` updates `invader_pos_y` before `blit_invader` erases. Erase is performed at $Y+8$, leaving the entire row of invaders permanently cloned at $Y$.
- **Severity**: Critical.

### Challenge 2: Infiltration Altitude Stress-Test
- **Assumption Challenged**: `invaders_check_low` detects when invaders reach bunkers ($Y=144$) or tank ($Y=184$).
- **Attack Scenario**: Formation at Row 0 $Y=100$. Row 4 is at $Y=164$ (inside bunker band).
- **Predicted / Actual Result**: `invaders_check_low` inspects `invader_origin_y` (100) and returns 0 (safe). Invaders walk directly over bunkers without triggering infiltration.
- **Severity**: Critical.

### Challenge 3: Game Over & Replay Stress-Test
- **Assumption Challenged**: Game can be replayed cleanly after Game Over.
- **Attack Scenario**: Let player lose 3 lives. Press SPACE to start new game.
- **Failure Mode**: Bunkers are completely missing or riddled with craters; invaders are not blitted; initial coordinates are garbage.
- **Severity**: High.

---

## Verdict & Recommendation

**Verdict**: **REQUEST_CHANGES**

Milestone 4 cannot be approved until the following critical issues are addressed:
1. Fix `invaders_check_low` to dynamically determine the lowest living invader's bottom coordinate and compare against `SHIELD_TOP_Y` and `TANK_LOGICAL_Y`.
2. Fix screen ghosting during fleet drop so invaders are erased at their pre-drop coordinates before being drawn at the new dropped coordinates.
3. Implement shield erosion when invaders reach shield level.
4. Fix `graphics_init_invaders` to use `invader_origin_y` so subsequent waves actually start 8 pixels lower.
5. Fix `game_start_new` to re-initialize shields and invader graphics when starting a new game after Game Over.
6. Fix alien bomb column selection mask so all 11 columns can drop bombs.
