# Milestone 4 Iteration 2 Empirical Challenge & Verification Report

## Challenge Summary

**Overall risk assessment**: CRITICAL  
**Verdict**: REJECT  

Milestone 4 Iteration 2 successfully resolved 6 of the 7 previously reported defects:
1. Hardware sprites now accurately map to physical screen coordinates ($40 + 2X, 40 + 2Y$), centering the player tank at physical scanline 408 ($X \in [346, 373]$, centered at 359.5 on the 720×480 screen), allowing player missiles to spawn at scanline 400 below the bunkers.
2. Fleet direction reversal clears Layer 2 VRAM and re-blits the living invaders cleanly without ghost duplicates.
3. Lowest-alive altitude detection reliably calculates genuine lowest living row altitude across sparse, middle, and bottom row configurations.
4. Bunker erosion by low-altitude invaders functions correctly via `shield_erode_low_invaders`.
5. Mystery UFO timer reset prevents the 65,535-frame (~18 minute) underflow freeze upon being destroyed or despawning off-screen.
6. Replay lifecycle correctly regenerates shields, resets wave drop to 36, and restores all 55 invaders.

However, an empirical stress test of the alien bomb mechanics revealed a **CRITICAL NEW DEFECT** introduced during the remediation of Challenge 4 in `src/missiles.s`:
A stack cleanup instruction (`ply` at line 188) clobbers CPU register $Y$ with the row counter ($0 \dots 4$), destroying the computed invader index ($0 \dots 54$). Consequently, **every single alien bomb in the game spawns at Row 0 altitude ($Y \approx 48$) and at Columns $0 \dots 4$**, completely disconnecting bomb spawn coordinates from the actual living invaders that drop them.

---

## Detailed Challenges

### [Critical] Challenge 1: Alien Bomb Spawn Coordinates Scrambled by Register $Y$ Stack Clobber (`ply`)
- **Assumption challenged**: The worker assumed that after scanning for an alive invader in the selected column, `src/missiles.s` reads the coordinates of that alive invader to set `im_x` and `im_y`.
- **Attack scenario**:
  - In `src/missiles.s` lines 177–213:
    ```assembly
            ; Scan from bottom row (4) up to row (0) for alive invader in this column
            ldy     #4
    @row_scan:
            phy
            lda     row_mul11_table, y
            clc
            adc     tmp1                    ; Invader index = row * 11 + col
            tay
            lda     invader_alive_grid, y
            beq     @row_miss

            ; Found alive invader at index Y!
            ply                             ; Restore stack  <--- CRITICAL BUG: OVERWRITES Y WITH ROW (0..4)!
            ; Initialize missile slot in X
            lda     #1
            sta     im_active, x
            txa
            sta     im_type, x              ; Slot 0=rolling, 1=plunger, 2=squiggly
            stz     im_anim_frame, x

            txa
            asl
            tax                             ; Coordinate word index

            ; X position: invader_pos_x[Y] + 5
            clc
            lda     invader_pos_x, y        ; <--- Indexes invader_pos_x[0..4] (Row 0, Cols 0..4)!
            adc     #5
            sta     im_x, x
            stz     im_x+1, x

            ; Y position: invader_pos_y[Y] + 8
            clc
            lda     invader_pos_y, y        ; <--- Indexes invader_pos_y[0..4] (Row 0 altitude ~40)!
            adc     #8
            sta     im_y, x
            stz     im_y+1, x
    ```
  - At line 179, `phy` pushes the row counter ($Y \in [0, 4]$) onto the 65C02 stack.
  - Lines 180–183 compute the actual invader grid index: $index = row \times 11 + col \in [0, 54]$, and transfer it into register $Y$ (`tay`).
  - Line 184 checks `invader_alive_grid, y`. When an alive invader is found (e.g., Column 10, Row 4 $\to index = 4 \times 11 + 10 = 54$):
    - Line 188 executes: `ply`.
    - `ply` pulls the stacked row counter ($4$) into register $Y$, **completely clobbering the invader index $54$ with $4$**!
  - When line 202 executes:
    - `lda invader_pos_x, y` reads `invader_pos_x[4]` (which is Column 4 at $X=112$), NOT Column 10 (at $X=208$)! The bomb spawns at $X = 117$, a massive 96 logical pixels (192 screen pixels) to the left!
  - When line 209 executes:
    - `lda invader_pos_y, y` reads `invader_pos_y[4]` (which is Row 0 at $Y=40$), NOT Row 4 (at $Y=104$)! The bomb spawns at $Y = 48$, 64 logical pixels (128 screen scanlines) above the alien firing it!
  - **Empirical reproduction in `tests/m4_stress_test.c`**:
    - Invader 49 (Row 4, Column 5) drops bomb:
      - Expected spawn: $X = 133, Y = 112$.
      - Actual spawn: $X = 117$ (Column 4), $Y = 48$ (Row 0 altitude).
    - Invader 54 (Row 4, Column 10) drops bomb:
      - Expected spawn: $X = 213, Y = 112$.
      - Actual spawn: $X = 117$ (Column 4), $Y = 48$ (Row 0 altitude).
- **Blast radius**:
  - Severely corrupts Requirement R3 ("Up to 3 concurrent animated invader missiles dropped from lowest invaders").
  - Invader bombs are spatially scrambled across the playfield: right-side invaders (Columns 5..10) drop bombs that appear on the left side (Columns 0..4).
  - Descended invaders near the shields drop bombs that spawn at the very top of the playfield (Row 0).
  - When aliens in Row 0 (Columns 0..4) have been shot and erased, bombs materialize from empty air where those dead aliens used to be.
- **Mitigation**:
  - In `src/missiles.s` line 188, replace `ply` with `pla`:
    ```assembly
            ; Found alive invader at index Y!
            pla                             ; Discard saved row index from stack, leaving Y intact
    ```
    Because line 190 immediately clobbers $A$ (`lda #1; sta im_active, x`), pulling the stacked row byte into accumulator $A$ discards the stack entry without modifying register $Y$ (which holds the genuine invader index $0 \dots 54$).

---

## Remediation Item Audit (7 Items)

| Item | Description | Empirical Verification Result | Status |
| :--- | :--- | :--- | :--- |
| **1. Hardware Sprites Physical Coordinates** | Sprites map to $40 + 2X, 40 + 2Y$. Tank at 408, missile at 400. | Verified in `m4_stress_test.c` and simulator screenshot `frame_563.bmp`. Tank is centered at $X = 359.5$ (active center 360), scanline 408. Player missile spawns at scanline 400 below bunkers (328..390). | **PASS** |
| **2. Invader Fleet Descent Ghosting** | Reversal clears Layer 2 VRAM before redrawing to prevent ghost tiles. | Verified in `src/invaders_engine.s:149`. `graphics_clear_layer2` cleanly clears VRAM before re-blitting all alive invaders at updated positions. | **PASS** |
| **3. Lowest-Alive Altitude Detection** | Tracks lowest living row altitude across varied wave patterns. | Verified across 4 fleet patterns in `m4_stress_test.c` (Pattern A: all alive, Pattern B: top row only, Pattern C: single middle alien, Pattern D: all dead). Evaluates $Y \ge 144$ (shields, code 1) and $Y \ge 184$ (tank, code 2) perfectly. | **PASS** |
| **4. Alien Bomb Column Selection & Coordinates** | Modulo-11 column selection covers columns $0 \dots 10$. | Modulo-11 logic works across all 256 frame values. However, `ply` at line 188 corrupts register $Y$, causing bombs to spawn at Row 0 altitude ($Y=48$) and Columns $0..4$. | **FAIL (Critical Bug)** |
| **5. Low Alien Bunker Infiltration** | Low-flying aliens erode bunker pixels. | Verified in `m4_stress_test.c`: Alien 44 at $(X=36, Y=152)$ directly overlapping Bunker 0 erodes solid bunker bytes from 320 to 296 bytes. $12 \times 8$ footprint cleared to 0. | **PASS** |
| **6. UFO Spawn Timer Underflow** | Destruction re-arms timer to 900 frames, preventing 65,535 lockout. | Verified in `m4_stress_test.c`: Shooting UFO sets `ufo_timer` to 900. Next tick decrements to 899 (no underflow). Despawn off-screen also sets `ufo_timer` to 900. | **PASS** |
| **7. Replay Lifecycle Reset** | Reset from Game Over restores shields, wave offset, and alive grid. | Verified in `m4_stress_test.c`: `game_start_new` resets `current_wave = 0`, `invader_origin_y = 36`, `player_lives = 3`, `player_score = 0`, `invaders_alive_cnt = 55`, all 55 grid elements to 1, and regenerates bunkers. | **PASS** |

---

## Stress Test Results

| Test Scenario | Expected Outcome | Actual Behavior | Result |
| :--- | :--- | :--- | :--- |
| **Alien Bomb Spawn Y Coordinate (Row 4 Invader)** | Bomb spawns at $Y = invader\_pos\_y[49] + 8 = 112$ | Spawns at $Y = invader\_pos\_y[4] + 8 = 48$ (Row 0 altitude) | **FAIL (Bug Confirmed)** |
| **Alien Bomb Spawn X Coordinate (Column 10 Invader)** | Bomb spawns at $X = invader\_pos\_x[54] + 5 = 213$ | Spawns at $X = invader\_pos\_x[4] + 5 = 117$ (Column 4) | **FAIL (Bug Confirmed)** |
| **Alien Bomb Dead Column Handling** | Selected column with 0 alive invaders aborts drop | Slot remains inactive, reload timer set to 15 frames | **PASS** |
| **Tank Physical Screen Centering** | Centered in 640px active area at $S\_X \approx 360$ | Measured center: $X = 359.5$ in `frame_563.bmp` | **PASS** |
| **Tank Bounds Movement Range** | Tank moves across full display from $S\_X = 72$ to $616$ | Sprite registers verified for $X_{min}=16 \to 72, X_{max}=288 \to 616$ | **PASS** |
| **Player Missile Scanline Spawning** | Spawns at scanline 400 (below bunkers at 328..390) | Sprite register verified $S\_Y = 400$ ($40 + 180 \times 2$) | **PASS** |
| **UFO Flight & Respawn Lifecycle** | Timer decrements from 900 to 899 after destruction | Verified $ufo\_timer$ decrements smoothly and respawns at 0 | **PASS** |
| **Lowest-Alive Altitude Tracking (Sparse Fleet)** | Single alive alien in Row 2 triggers Game Over at $Y=184$ | Evaluated genuine altitude $invader\_origin\_y + 32$, returns 2 | **PASS** |
| **Low Alien Bunker Erosion** | Overlapping bunker pixels eroded to 0 | 24 bytes (12x8 footprint) zeroed in Window A ($A000) | **PASS** |
| **Wave Descent & Replay Wrap** | Wave 0..4 drops by 8px, wraps at 5, restores on replay | Verified wave 0: 36, 1: 44, 2: 52, 3: 60, 4: 68, 5: 36 | **PASS** |
| **Unit Test Suite Execution (`make test`)** | 7 test suites pass under `sim65` | All 7 test suites pass | **PASS** |
| **Live Simulator End-to-End (`sim_e2e_test.py`)** | Automated boot, title screen, gameplay, screenshots | Clean exit code 0, captured `frame_441.bmp` and `frame_563.bmp` | **PASS** |

---

## Unchallenged Areas

- **VCSS Sound synthesis quality**: Audio playback was verified under `sound_test.c` and is handled in M3.
- **High score file persistence**: Pertains strictly to Milestone 5 and was excluded from M4 scope.
