# Forensic Audit Handoff Report: Milestone 4 Iteration 2

**Agent**: `m4_auditor_2`  
**Audit Target**: Milestone 4 Iteration 2 (Core Gameplay Engine & Collisions Remediation)  
**Verdict**: **CLEAN**

---

## 1. Observation

1. **Source Code Inspection**:
   - `src/graphics.s`:
     - Lines 796–839 (`update_player_sprite`), lines 844–882 (`update_ufo_sprite`), lines 891–935 (`update_missile_sprites`), and lines 941–1017 (`@inv_missiles` loop): Map logical coordinates to physical screen coordinates via 16-bit word operations:
       $$S\_X = \text{ACTIVE\_X} + (X_{logical} \times 2) = 40 + 2 X_{logical}$$
       $$S\_Y = \text{ACTIVE\_Y} + (Y_{logical} \times 2) = 40 + 2 Y_{logical}$$
     - Line 392 (`graphics_init_invaders`): Loads `invader_origin_y` dynamically into `tmp2` instead of hardcoding `lda #36`. Calls `graphics_clear_layer2` on line 390.
   - `src/player.s`:
     - Lines 49–55: Polls Spacebar (`$D08B` bit 5) or Shift key (`$D089` bit 7) for firing. Clamps tank movement to $[16, 288]$ on lines 76–83 and 94–108.
   - `src/invaders_engine.s`:
     - Lines 172–230 (`invaders_check_low`): Scans `invader_alive_grid` from index 54 down to 0, computes row quotient $row = index / 11$, and evaluates living row altitude $Y = invader\_origin\_y + 16 \times row$. Returns 2 if $Y \ge 184$, 1 if $Y \ge 144$, and 0 otherwise.
     - Lines 148–165 (`invaders_drop_and_reverse`): Clears Layer 2 VRAM with `graphics_clear_layer2` and re-blits all living invaders via `blit_invader`.
   - `src/missiles.s`:
     - Lines 167–175: Uses a subtraction loop (`sbc #11; bcs :-; adc #11`) to compute `game_frame_cnt % 11`, uniformly selecting from columns $0..10$.
   - `src/shields.s`:
     - Lines 386–456 (`shield_erode_low_invaders`): Checks all living invaders overlapping the shield band ($Y \in [137, 175]$) and clears overlapping bunker pixels across their $12 \times 8$ footprint using `shield_clear_single_pixel`.
   - `src/game.s`:
     - Lines 96–104: Dispatches return code 1 from `invaders_check_low` by calling `shield_erode_low_invaders`.
     - Lines 160–183 (`game_start_new`): Resets `invader_origin_y = 36`, calls `shields_init`, calls `graphics_init_invaders`, and re-initializes all subsystems.
   - `src/collisions.s`:
     - Lines 145–148: Resets `ufo_timer` to 900 frames upon shooting down the UFO.
2. **Prohibited Patterns Check**:
   - `find . -name '*.log' -o -name '*result*' -o -name '*output*'`: 0 matches found prior to testing.
   - Zero hardcoded test return strings, bypass flags, or dummy stubs found in `src/`.
3. **Build & Packaging**:
   - `make clean && make`: Exit code 0, generates `build/INVADERS.PRG` (18,151 bytes) and `build/sd.img` (64MB FAT32).
   - `python3 tools/pack_prg.py --inspect build/INVADERS.PRG`: 4 segments ($00:$0800 [7,885 B], $A2:$0000 [4,096 B], $A3:$0000 [4,096 B], $B0:$0800 [2,048 B]), 100% valid OS `EXEC` format.
4. **Unit Tests (`sim65`)**:
   - `make test`: Exit code 0 across all 6 test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`). 100% assertions PASSED.
5. **Live Simulator Automation (`vc83_sim`)**:
   - `python3 tests/sim_e2e_test.py`: Exit code 0. Captured Title snapshot (`frame_441.bmp`, 27 colors, 24,320 active px, 5,112 shield px, 11,194 invader px), started game with `SPACE`, moved tank left/right, fired missile, captured Gameplay snapshot (`frame_563.bmp`), returned to Title via `ESC`.
   - `python3 tests/test_m2_graphics_challenger.py`: Exit code 0. Confirmed 55 invaders, 4 bunkers with 1,200 green px each, starfield twinkling, and player tank melded at physical coordinates [344, 408].

---

## 2. Logic Chain

1. From Observation 1, the hardware sprite coordinate calculations in `src/graphics.s` correctly transform logical coordinates $(X, Y)$ to physical screen coordinates $(40 + 2X, 40 + 2Y)$. This places the player tank at physical scanline 408 ($40 + 2 \times 184$) and spawns player missiles at scanline 400 ($40 + 2 \times 180$).
2. Because the bunker shield band occupies physical scanlines 328 to 390 ($40 + 2 \times 144$ to $40 + 2 \times 175$), the player missile at scanline 400 spawns 10 scanlines below the shield baseline. Thus, player missiles cannot trigger false collisions with their own bunkers at launch.
3. From Observation 1, `invaders_check_low` inspects the lowest living row rather than top row `invader_origin_y`. When lower rows (e.g. Row 4) reach $Y=184$, it returns 2 (Game Over), directly verified by `m4_adversarial_test.c:39`. When rows reach $Y \ge 144$, it returns 1, triggering `shield_erode_low_invaders` in `src/game.s:103`.
4. In `src/invaders_engine.s:148-165`, calling `graphics_clear_layer2` and re-blitting all living invaders on fleet drop and direction reversal prevents any stale bitmap pixels from remaining at prior Y coordinates.
5. In `src/missiles.s:167-175`, calculating `game_frame_cnt % 11` via repeated subtraction and carry addition provides an exact modulo reduction in $[0, 10]$ across all 256 frame counter values, eliminating column starvation.
6. In `src/collisions.s:145-148`, resetting `ufo_timer` to 900 frames on UFO destruction prevents 16-bit underflow from 0 to 65,535, restoring normal periodic UFO spawning.
7. In `src/game.s:160-183`, resetting `invader_origin_y = 36` and regenerating shields and invader graphics restores the game to a clean initial state on replay after Game Over.
8. From Observations 2–5, the build is clean, packaging strictly adheres to OS `EXEC` specs, all 6 unit test suites pass under `sim65`, and live simulator automation succeeds with visual and behavioral verification.

---

## 3. Caveats

- High-score table disk persistence (`D:INVSCORE.DAT`) belongs to Milestone 5 and was kept intact for M5 implementation.
- All tests and automation were executed on the active macOS environment with `vc83_sim` automation port 8384/8386.

---

## 4. Conclusion

**Verdict: CLEAN**

Milestone 4 Iteration 2 satisfies all forensic integrity criteria. All seven remediation items are authentically implemented in genuine 65C02 assembly logic without stubs, facades, or test bypasses. Milestone 4 is fully verified and ready for approval.

---

## 5. Verification Method

To independently reproduce and verify this audit verdict:
```bash
# 1. Clean build and packaging inspection
make clean && make
python3 tools/pack_prg.py --inspect build/INVADERS.PRG

# 2. sim65 unit test execution
make test

# 3. Live simulator automation verification
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
```

Expected results:
- `make clean && make`: Exit code 0, produces 18,151-byte `build/INVADERS.PRG` and 64MB `build/sd.img`.
- `pack_prg.py --inspect`: 4 segments ($00:$0800, $A2:$0000, $A3:$0000, $B0:$0800), 100% valid.
- `make test`: All 6 test suites pass with 0 failures under `sim65`.
- `sim_e2e_test.py` and `test_m2_graphics_challenger.py`: Exit code 0, 100% pass.
