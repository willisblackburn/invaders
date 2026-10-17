# Milestone 4 Iteration 2 Challenger Handoff Report

## 1. Observation
- In `src/missiles.s`:
  - Lines 177–188:
    ```assembly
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
            ply                             ; Restore stack
    ```
  - Lines 200–213:
    ```assembly
            ; X position: invader_pos_x[Y] + 5
            clc
            lda     invader_pos_x, y
            adc     #5
            sta     im_x, x
            stz     im_x+1, x

            ; Y position: invader_pos_y[Y] + 8
            clc
            lda     invader_pos_y, y
            adc     #8
            sta     im_y, x
            stz     im_y+1, x
    ```
- In `tests/m4_stress_test.c`:
  - When an invader in Column 5, Row 4 (index 49) at $(X=128, Y=104)$ drops a bomb, `im_y[0]` is set to `48` ($invader\_pos\_y[4] + 8$) instead of `112` ($invader\_pos\_y[49] + 8$).
  - When an invader in Column 10, Row 4 (index 54) at $(X=208, Y=104)$ drops a bomb, `im_x[0]` is set to `117` ($invader\_pos\_x[4] + 5$, Column 4) instead of `213` ($invader\_pos\_x[54] + 5$, Column 10).
- In `build/screenshots/frame_563.bmp`:
  - Player tank rendered with green pixels `(0, 255, 0)` spanning $X \in [346, 373]$, centered at $X = 359.5$ (active area center is 360), and scanlines $Y \in [414, 425]$.
- Test commands executed:
  - `make clean && make`: exit code 0 (`INVADERS.PRG`, 18,151 bytes; `sd.img`, 64MB FAT32).
  - `make test`: exit code 0 (7 test suites: `invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `m4_adversarial_test`, `m4_stress_test`).
  - `python3 tests/sim_e2e_test.py`: exit code 0 (`=== End-to-End Simulator Automation Test PASSED ===`).

## 2. Logic Chain
1. In `src/missiles.s`, line 179 (`phy`) saves the current row loop index ($0 \dots 4$) on the stack. Lines 180–183 compute the invader grid index $index = row \times 11 + col \in [0, 54]$ and place it in register $Y$.
2. When an alive invader is found, line 188 executes `ply` to clean up the stack. This pulls the saved row loop index ($0 \dots 4$) directly into register $Y$, overwriting and destroying the invader grid index ($0 \dots 54$).
3. Lines 202 and 209 read `invader_pos_x, y` and `invader_pos_y, y` using the clobbered register $Y$. Because $Y \in [0, 4]$, these arrays are always indexed by the row number rather than the invader index.
4. Invaders 0 through 4 are located in Row 0 at Columns 0 through 4. Therefore, regardless of which column ($0 \dots 10$) or row ($0 \dots 4$) drops the bomb, the bomb's starting $(X, Y)$ coordinate is always taken from invaders in Row 0 (Columns 0..4).
5. As observed in `m4_stress_test.c`, an invader in Column 10 drops a bomb that spawns in Column 4 (displaced horizontally by 96 logical pixels), and an invader in Row 4 drops a bomb that spawns at Row 0 altitude (displaced vertically by 64 logical pixels).
6. This directly violates Requirement R3 ("Up to 3 concurrent animated invader missiles dropped from lowest invaders").
7. The required fix is trivial: replace `ply` at line 188 with `pla` (discarding the stacked row byte into accumulator $A$, which is overwritten on line 190 anyway), leaving register $Y$ untouched with the computed invader index.

## 3. Caveats
- The other 6 remediation items (hardware sprite active coordinates, fleet reversal Layer 2 clear, lowest-alive altitude detection across patterns, bunker erosion by low invaders, UFO timer underflow prevention, and replay lifecycle reset) were rigorously verified and confirmed fully functional.
- High score persistence file operations (`D:INVSCORE.DAT`) belong to Milestone 5 and were not tested in Milestone 4 scope.

## 4. Conclusion
**Verdict: REJECT**

Milestone 4 Iteration 2 successfully remediates 6 of the 7 issues, including hardware sprite coordinates and lowest-alive altitude tracking. However, line 188 of `src/missiles.s` introduces a critical register corruption regression via `ply` that breaks alien bomb spawn locations across the entire game. The change must be rejected until `src/missiles.s:188` is fixed (replacing `ply` with `pla`).

## 5. Verification Method
Run the project build and test suite:
```bash
make test
```
Inspect `src/missiles.s` lines 177–213 and observe line 188:
```assembly
        ; Found alive invader at index Y!
        ply                             ; Restore stack
```
To verify the bug fix when implemented:
1. Replace `ply` at `src/missiles.s:188` with `pla`.
2. In `tests/m4_stress_test.c`, verify that:
   - `im_y[0] == invader_pos_y[49] + 8` (112, not 48).
   - `im_x[0] == invader_pos_x[54] + 5` (213, not 117).
3. Run `make test` and `python3 tests/sim_e2e_test.py`.
