# Milestone 4 Empirical Challenge & Verification Report

## Challenge Summary

**Overall risk assessment**: CRITICAL
**Verdict**: REJECT

While Milestone 4 clean-builds without errors and passes all synthetic `sim65` unit tests provided by the worker, empirical evaluation, deep static code analysis, and live execution in the `vc83_sim` simulator revealed multiple critical flaws. Most notably, hardware sprites operate in a completely unmapped coordinate space that severs visual rendering from collision logic, fleet descent erases at the wrong coordinates leaving visual ghosting, infiltration low-altitude checks do not track living invaders, and 27% of the invader columns are mathematically starved from firing bombs.

---

## Detailed Challenges

### [Critical] Challenge 1: Hardware Sprite Coordinate Space Mismatch
- **Assumption challenged**: The worker assumed that writing logical coordinates (`player_x`, `p_missile_x`, `p_missile_y`, `ufo_x`) directly into the VCGA hardware sprite registers (`VCGA_SPRITE_BASE + S_X`, `S_Y`) places actors in their correct screen positions.
- **Attack scenario**:
  - The VCGA video output is 720×480 with an active display window of 640×400 centered at `ACTIVE_X = 40, ACTIVE_Y = 40` using 2X horizontal and vertical pixel stretch (`STRETCH_2X`).
  - Screen coordinates for any logical coordinate $(X, Y) \in [0, 319] \times [0, 199]$ are:
    $$X_{\text{screen}} = 40 + (2 \times X_{\text{logical}})$$
    $$Y_{\text{screen}} = 40 + (2 \times Y_{\text{logical}})$$
  - In `src/graphics.s`:
    - `update_player_sprite` writes `player_x` (152 at start) directly to `S_X`. This places the tank at physical screen $X = 152$ instead of $40 + (152 \times 2) = 344$. It is rendered far to the left ($X \approx 167$ center instead of $360$). Furthermore, when the tank moves to `TANK_MIN_X = 16`, it enters the left border margin ($X < 40$). When clamped to `TANK_MAX_X = 288`, it cannot even reach the right half of the active display (which extends to $X = 680$).
    - `update_missile_sprites` writes `p_missile_y` (180 upon launch) directly into `S_Y`. Physical scanline 180 is located in the top half of the screen. The bunkers are at physical scanlines $328 \dots 390$, and the player tank is at scanline 408. The player missile visually spawns 228 screen pixels above the tank and 148 scanlines ABOVE the bunkers!
    - For alien missiles, `im_x` and `im_y` are written directly to `S_X` and `S_Y`. An alien at logical $(48, 100)$ drops a bomb at logical $(53, 108)$. The alien is rendered on Layer 2 at screen $(136, 240)$, but the bomb sprite is rendered at screen $(53, 108)$—spawning 83 pixels to the left and 132 scanlines above the alien!
    - For UFO, `ufo_x` advances from 0 to 320. At $X = 320$, it reaches the midpoint of the 640px active area and despawns, disappearing into thin air halfway across the screen.
- **Blast radius**: Completely breaks all on-screen sprite visuals. Missiles appear detached from their shooters; player missiles spawn above shields and can never visually pass through or carve bunkers during actual play; player tank cannot navigate the right half of the screen; collision hitboxes (which use logical coordinates) completely diverge from what the player sees on screen.
- **Mitigation**: Update all sprite coordinate upload routines in `src/graphics.s` (`update_player_sprite`, `update_ufo_sprite`, `update_missile_sprites`) to translate logical coordinates into screen coordinates:
  $$S\_X = \text{ACTIVE\_X} + (X_{\text{logical}} \ll 1)$$
  $$S\_Y = \text{ACTIVE\_Y} + (Y_{\text{logical}} \ll 1)$$

---

### [Critical] Challenge 2: Invader Fleet Descent Erase Ghosting on Direction Reversal
- **Assumption challenged**: The worker assumed that updating `invader_pos_y` in `invaders_drop_and_reverse` does not interfere with the one-by-one erase/draw cycle in `invaders_step_one`.
- **Attack scenario**:
  - In `src/invaders_engine.s` lines 136–146 (`invaders_drop_and_reverse`):
    ```assembly
    @drop_loop:
            lda     invader_alive_grid, y
            beq     :+
            clc
            lda     invader_pos_y, y
            adc     #INVADER_DROP_PX        ; +8 px
            sta     invader_pos_y, y
    :       iny
    ```
    This immediately increments `invader_pos_y` for ALL alive invaders in memory.
  - On the very next frame, `invaders_step_one` steps invader 0:
    ```assembly
    @found_alive:
            ; 1. Erase invader at current position
            txa
            ldx     invader_anim_frame
            ldy     #1                      ; Erase flag
            jsr     blit_invader
    ```
  - In `src/graphics.s` line 674, `blit_invader` reads `invader_pos_y, x` to calculate the Layer 2 VRAM destination address.
  - Because `invader_pos_y` was ALREADY incremented by 8, `blit_invader` blanks the rectangle at $Y + 8$, NOT at $Y$!
  - The original invader bitmap drawn at $Y$ remains completely untouched in Layer 2 VRAM.
- **Blast radius**: Every time the invader fleet hits an edge and drops 8 pixels, every living invader leaves behind an un-erased duplicate ("ghost") at its previous altitude, severely corrupting the Layer 2 playfield bitmap.
- **Mitigation**: Do not mass-update all `invader_pos_y` in `invaders_drop_and_reverse`. Instead, set an `invader_drop_request` flag on fleet boundary wrap, and during the next fleet pass, each invader must: (1) erase at its old $(X, Y)$, (2) apply $\Delta Y = +8$, and (3) redraw at the new $(X, Y)$.

---

### [Critical] Challenge 3: Infiltration Altitude Detection Ignores Lowest Living Invader
- **Assumption challenged**: The worker assumed `invaders_check_low` correctly detects when living invaders invade bunkers or the player tank by checking `invader_origin_y`.
- **Attack scenario**:
  - In `src/invaders_engine.s` lines 153–163:
    ```assembly
    invaders_check_low:
            lda     invader_origin_y+1
            bne     @tank
            lda     invader_origin_y
            cmp     #TANK_LOGICAL_Y         ; 184
            bcs     @tank
            cmp     #SHIELD_TOP_Y           ; 144
            bcs     @shield
            lda     #0
            rts
    ```
  - `invader_origin_y` tracks the top row (Row 0) of the fleet.
  - The formation is 5 rows tall: Row 4 is 64 pixels lower than Row 0.
  - If a player destroys rows 0, 1, 2, and 3, leaving only Row 4 alive:
    - When Row 4 reaches the player tank ($Y = 184$), `invader_origin_y` is at $184 - 64 = 120$.
    - `invaders_check_low()` compares $120$ against $144$, finds $120 < 144$, and returns `0` (SAFE).
  - Empirically reproduced in `tests/m4_adversarial_test.c`:
    `Row 4 invaders at Y=184 (Tank level), invader_origin_y=120 -> invaders_check_low() = 0`.
- **Blast radius**: Alive invaders in lower rows can march completely through the bunkers, trample the player tank, and walk off the bottom of the screen without `invaders_check_low` ever triggering shield invasion or Game Over.
- **Mitigation**: `invaders_check_low` must scan the living grid from Row 4 down to Row 0 to find the maximum `invader_pos_y` among alive invaders (`invader_alive_grid[i] != 0`), or track `formation_max_y` dynamically.

---

### [High] Challenge 4: Bomb Column Selection Mask Starves Columns 8, 9, 10
- **Assumption challenged**: The worker assumed `game_frame_cnt and #$07` uniformly distributes bomb drops across columns 0..10.
- **Attack scenario**:
  - In `src/missiles.s` lines 169–174:
    ```assembly
    @try_spawn_bomb:
            lda     game_frame_cnt
            and     #$07
            cmp     #11
            bcc     :+
            sbc     #11
    :       sta     tmp1                    ; Column index (0..10)
    ```
  - `game_frame_cnt & 0x07` produces only integers in the range $0 \dots 7$.
  - The subsequent `cmp #11` is dead code because values are strictly $\le 7$.
  - Columns 8, 9, and 10 are NEVER chosen.
  - Empirically verified in `tests/m4_adversarial_test.c`: Across all 256 frame counter values, Columns 0–7 each received 32 drops, while Columns 8, 9, 10 received exactly 0 drops (100% starved).
- **Blast radius**: The right 27% of the alien fleet (3 out of 11 columns) is permanently disabled from dropping bombs.
- **Mitigation**: Change the mask to `and #$0F` (0..15) and properly reduce modulo 11, or use an LFSR pseudo-random generator.

---

### [High] Challenge 5: `graphics_init_invaders` Wipes Out Wave Drop Offset
- **Assumption challenged**: The worker assumed wave progression lowering works in the production display.
- **Attack scenario**:
  - In `src/game.s` lines 186–198:
    ```assembly
    game_next_wave:
            ...
            ; Formation starts 8px lower per wave
            lda     current_wave
            asl
            asl
            asl                             ; current_wave * 8
            clc
            adc     #30
            sta     invader_origin_y
    .ifndef __TEST__
            jsr     graphics_init_invaders
    .endif
    ```
  - In `src/graphics.s` line 391:
    ```assembly
    graphics_init_invaders:
            ldx     #0
            lda     #36                     ; Starting Row Y hardcoded!
            sta     tmp2
    ```
  - `graphics_init_invaders` completely ignores `invader_origin_y` and resets all invader Y coordinates starting at hardcoded 36!
  - `scoring_test.c` passed only because in `__TEST__` mode, line 196 conditionally skipped calling `graphics_init_invaders`.
- **Blast radius**: In actual gameplay, advancing to waves 1, 2, 3, 4 never lowers the invaders on screen; they reset to the exact same top altitude every wave.
- **Mitigation**: Update `graphics_init_invaders` to initialize `tmp2` with `invader_origin_y` rather than hardcoded `#36`.

---

### [High] Challenge 6: Flakiness and Race Conditions in Simulator Automation
- **Assumption challenged**: The worker assumed `tests/sim_e2e_test.py` is deterministic and reliable.
- **Attack scenario**:
  - `sim_e2e_test.py` pauses for only 1.5 seconds after launching `vc83_sim` before sending `EXEC "D:INVADERS.PRG"`. If the simulator takes slightly longer to boot OS and BASIC, keystrokes are dropped or injected into the bootloader, causing BASIC to throw `ERR: SYNTAX` and aborting the test.
  - `wait_for_new_screenshot` returns as soon as a filename appears via `glob.glob()`. When `vc83_sim` writes a 1MB BMP file, the test reads the file before writing is completed, triggering `ERROR: Insufficient color diversity: 2 unique colors`.
- **Blast radius**: The test suite fails intermittently (failed 2 out of 4 empirical runs during review).
- **Mitigation**: Increase boot delay to 2.5s or poll until BASIC is confirmed ready, and ensure `wait_for_new_screenshot` verifies that `os.path.getsize(filepath) == expected_size` before returning.

---

## Stress Test Results

| Test Scenario | Expected Outcome | Actual Behavior | Result |
| :--- | :--- | :--- | :--- |
| **Row 4 Alive Invaders at Tank Level ($Y=184$)** | `invaders_check_low()` returns 2 (Game Over) | Returns 0 (SAFE) because `invader_origin_y = 120 < 144` | **FAIL (Bug Confirmed)** |
| **Alien Bomb Column Drop Distribution** | Uniform distribution across all 11 columns ($0 \dots 10$) | Columns 8, 9, 10 receive 0 drops (100% starved) | **FAIL (Bug Confirmed)** |
| **Player Missile Fired from Tank ($Y=184$)** | Missile sprite appears at tank scanline ($Y=408$) | Missile sprite written with $S\_Y = 180$ (spawns 228px above tank) | **FAIL (Bug Confirmed)** |
| **Player Tank Centering on Screen** | Centered in 640px active area at $X_{\text{screen}} = 344$ | Placed at $X_{\text{screen}} = 152$ (off-center left by 192px) | **FAIL (Bug Confirmed)** |
| **Player Tank Rightward Movement** | Can traverse entire active width ($X_{\text{screen}} \le 680$) | Clamped at $X_{\text{screen}} = 288$ (cannot reach right half) | **FAIL (Bug Confirmed)** |
| **Bunker Crater Erosion in Live Simulator** | Bunkers eroded when player missile fires | Bunker pixels unchanged (5112 px) because missile spawns above shields | **FAIL (Bug Confirmed)** |
| **Wave Progression Altitude Drop** | Wave 1 invaders render 8px lower on Layer 2 | `graphics_init_invaders` resets Y to hardcoded 36 | **FAIL (Bug Confirmed)** |
| **Clean Build (`make clean && make`)** | 0 errors, creates PRG and sd.img | Clean exit code 0 | **PASS** |
| **sim65 Unit Tests (5 suites)** | Exit code 0 under synthetic test mocks | All 5 test suites pass | **PASS** |

---

## Unchallenged Areas

- **Audio timbre synthesis and VCSS register updates**: VCSS audio tick and patch setups were verified in M3 and remained functional in unit tests.
- **High score file persistence**: Formally belongs to Milestone 5 and was excluded from M4 review scope.
