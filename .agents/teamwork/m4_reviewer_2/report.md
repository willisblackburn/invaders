# Milestone 4 Review & Adversarial Challenge Report

**Reviewer**: `m4_reviewer_2` (Roles: Reviewer, Critic)  
**Target**: Milestone 4 (Controls & Entities: `src/player.s`, `src/missiles.s`, `src/ufo.s`, `src/sound.s`, `src/graphics.s`, `src/collisions.s`, `src/game.s`)  
**Date**: 2026-10-16  

---

## Executive Summary

- **Verdict**: **REQUEST_CHANGES**
- **Integrity Assessment**: **NO INTEGRITY VIOLATION**. The implementation consists of authentic, non-trivial 65C02 assembly routines, hardware register manipulation, VCSS voice programming, and genuine `sim65` unit test execution.
- **Risk Assessment**: **HIGH**. While the build compiles cleanly and basic unit tests pass, adversarial stress-testing revealed 1 critical flaw (18.2-minute UFO spawn lockout on destruction), 3 major gameplay defects (rightmost 3 invader columns permanently disabled from bombing, wave progression failing to lower invader sprites in VRAM, and infiltration detection testing the top row instead of lowest alive invaders), and 2 minor deficiencies.

---

## 1. Quality Review Findings

### [Critical] Finding 1: `ufo_timer` 16-Bit Underflow Locks Mystery UFO Out for 18.2 Minutes
- **What**: When the player shoots down the Mystery UFO, `ufo_timer` is not re-armed, causing it to underflow to 65,535 frames.
- **Where**: `src/collisions.s:140-143` and `src/ufo.s:33-40`
- **Why**: When the UFO spawns, `ufo_timer` reaches 0 (`ufo_update:41-43`). In `collision_player_missile_vs_ufo`, hitting the UFO zeroes `ufo_active` (`stz ufo_active`) and stops sound (`jsr sfx_stop_ufo`), but leaves `ufo_timer` at 0. On the subsequent frame, `ufo_update` sees `ufo_active == 0` and executes:
  ```assembly
  sec
  lda ufo_timer
  sbc #1
  sta ufo_timer
  lda ufo_timer+1
  sbc #0
  sta ufo_timer+1
  ```
  Subtracting 1 from 0 underflows `ufo_timer` to `$FFFF` (65,535). At 60 Hz, 65,535 frames is 1,092.25 seconds (~18.2 minutes). The UFO will never reappear in normal play after being destroyed once.
- **Suggestion**: In `src/collisions.s` (or via a shared routine in `src/ufo.s`), reload `ufo_timer` with 900 (15 seconds) when the UFO is destroyed:
  ```assembly
  lda #<900
  sta ufo_timer
  lda #>900
  sta ufo_timer+1
  ```

### [Major] Finding 2: Alien Missile Column Selection Excludes Columns 8, 9, and 10
- **What**: Invader bomb dropping randomly chooses only between columns 0 and 7; columns 8, 9, and 10 never fire bombs.
- **Where**: `src/missiles.s:169-174`
- **Why**: The random column picker executes:
  ```assembly
  lda game_frame_cnt
  and #$07
  cmp #11
  bcc :+
  sbc #11
  : sta tmp1 ; Column index (0..10)
  ```
  `and #$07` restricts the accumulator to the range `0..7`. Because `A <= 7`, `cmp #11; bcc :+` always branches, and `tmp1` is strictly in `[0, 7]`. Columns 8, 9, and 10 (the right 27% of the formation) never drop bombs, creating an artificial safe zone on the right side of the playfield.
- **Suggestion**: Mask with `#$0F` instead of `#$07`:
  ```assembly
  lda game_frame_cnt
  and #$0F
  cmp #11
  bcc :+
  sbc #11
  : sta tmp1
  ```

### [Major] Finding 3: Wave Progression Fails to Lower Invaders in VRAM
- **What**: When advancing to waves 1, 2, 3, and 4, `graphics_init_invaders` ignores `invader_origin_y` and resets all invaders to starting Y=36.
- **Where**: `src/game.s:191-198` vs `src/graphics.s:391-392`
- **Why**: In `game_next_wave`, `invader_origin_y` is correctly advanced by 8 pixels per wave (`current_wave * 8 + 36`). However, `graphics_init_invaders` contains a hardcoded literal:
  ```assembly
  lda #36 ; Starting Row Y
  sta tmp2 ; Current Row Y
  ```
  This overwrites `invader_pos_y` for all 55 invaders back to rows 36, 52, 68, 84, and 100, violating Requirement R3 ("starting 8 logical pixels lower each wave").
- **Suggestion**: In `src/graphics.s:391`, load `invader_origin_y` instead of `#36`:
  ```assembly
  lda invader_origin_y
  sta tmp2
  ```

### [Major] Finding 4: Infiltration Check Ignores Formation Height and Shield Erosion
- **What**: `invaders_check_low` compares Row 0 rather than the lowest alive row, and return code 1 (shield infiltration) is ignored in `src/game.s`.
- **Where**: `src/invaders_engine.s:153-170` and `src/game.s:96-105`
- **Why**:
  1. `invader_origin_y` anchors Row 0 (top row). The bottom row (Row 4) is 64 logical pixels lower. By comparing `invader_origin_y` directly against `SHIELD_TOP_Y` (144) and `TANK_LOGICAL_Y` (180), bottom invaders penetrate past the tank (reaching Y=244) before game over triggers.
  2. Requirement R3 specifies: "Invaders reaching shield level erode the shields; invaders reaching the player tank level trigger immediate Game Over." Return value `1` is unhandled in `game.s`, and no subroutine erodes bunker bitmaps on alien contact.
- **Suggestion**: Scan the alive grid to determine the maximum alive row Y, or add bottom-row offset (64px) to the check. Handle return code 1 in `game.s` to erode bunkers at invader footprint.

### [Minor] Finding 5: Shift Key Firing Omitted
- **What**: `player_read_controls` only checks Spacebar (`$D08B:5`).
- **Where**: `src/player.s:49-54`
- **Why**: R3 states: "Left/Right arrows move the tank, Space or Shift fires". Polling for Shift (`$D089:7` Left Shift, `$D08E:4` Right Shift, or `$D083:1..2` bucky) is absent.
- **Suggestion**: Check `$D083` (INST_BUCKY) bits 1 or 2, or `$D089` bit 7, to trigger `player_missile_fire`.

### [Minor] Finding 6: Unused Exported Function `invader_missile_remove`
- **What**: `invader_missile_remove` is defined and exported in `src/missiles.s:244-247`, but never called by `src/collisions.s`.
- **Where**: `src/missiles.s:244` and `src/collisions.s:248, 303, 380`
- **Why**: `src/collisions.s` directly writes `stz im_active, x`.
- **Suggestion**: Call `invader_missile_remove` or remove the dead export for cleaner encapsulation.

---

## 2. Adversarial Challenge Report

### Challenge 1: UFO Respawn Underflow (CRITICAL)
- **Assumption**: Hitting a UFO resets its state cleanly so the periodic timer continues.
- **Attack Scenario**: Player shoots down the UFO on its first appearance (around frame 600).
- **Blast Radius**: `ufo_timer` underflows from 0 to 65,535. The UFO never spawns again for ~18.2 minutes of gameplay. VCSS Voice 6 remains idle, and scoring opportunities from UFOs (50–300 pts) are lost.
- **Result**: **FAIL** (Confirmed via source inspection and state trace).

### Challenge 2: Fleet Right-Flank Invulnerability to Bombing (HIGH)
- **Assumption**: All alive columns have equal probability of dropping bombs.
- **Attack Scenario**: Player positions tank beneath Column 8, 9, or 10.
- **Blast Radius**: Because `game_frame_cnt & $07` caps the column index at 7, invaders in columns 8, 9, and 10 never drop bombs. The player can camp under the right flank with zero bomb threats.
- **Result**: **FAIL** (Confirmed via static logic verification).

### Challenge 3: Wave Lowering Disconnect (MEDIUM)
- **Assumption**: Wave progression lowers the fleet 8 pixels per wave.
- **Attack Scenario**: Player clears all 55 invaders in Wave 0.
- **Blast Radius**: `game_next_wave` sets `invader_origin_y = 44`, but `graphics_init_invaders` blits and sets coordinates at row 36. Formation does not lower on the display or in collision detection.
- **Result**: **FAIL** (Confirmed via `graphics_init_invaders:391`).

---

## 3. Verified Claims

| Claim from Worker Handoff | Verification Method | Status | Notes |
|---|---|---|---|
| `make clean && make` produces valid PRG & SD image | Run `make clean && make` | **PASS** | 17,803 bytes, zero errors, FAT32 64MB sd.img |
| Keyboard matrix mapped at `$E0000` via Window D | Code inspection & sim E2E | **PASS** | Window D mapped to `$E0`, reads `$D08C`, `$D08B`, restores `$B0` |
| Group 0 composite player tank sprite | Simulator screenshots & challenger | **PASS** | Sprites 0–3 melded, 2X stretch, 624 px |
| Melded UFO sprite & continuous warble | Code inspection & sound_test | **PASS** | Sprites 4–7, VCSS Voice 6, LFO1 -> Detune modulation |
| 3 concurrent animated alien missiles | Code inspection & collisions_test | **PASS** | 3 slots, 4-frame animation, 2px speed, midair collision |
| 70-frame player death sequence | Code review & collisions_test | **PASS** | 70-frame lockout, Voice 7 sub-bass rumble, sprite hidden |
| 1-by-1 invader stepping cursor | `invaders_engine_test` | **PASS** | Stepping cursor advances, skips dead, edge reversal |
| Shields 2bpp crater carving | `shields_test` | **PASS** | Upward and downward 12px crater patterns |
| 1,500-pt bonus life | `scoring_test` | **PASS** | Extra life awarded at 1500, once only |
| E2E Simulator Automation test passes | `python3 tests/sim_e2e_test.py` | **PASS** | Automation socket boots game, moves left/right, fires, returns ESC |

---

## 4. Coverage Gaps & Unverified Items

- **High-Score subsystem (Milestone 5)**: Not evaluated as it is scheduled for M5 worker.
- **Invader erosion of shields**: Unimplemented in M4 (called out in Finding 4).

---

## 5. Required Actions for Approval

1. Fix `src/collisions.s`: Reset `ufo_timer` to 900 upon UFO destruction.
2. Fix `src/missiles.s`: Change `and #$07` to `and #$0F` in alien bomb column selection.
3. Fix `src/graphics.s`: In `graphics_init_invaders`, initialize `tmp2` with `invader_origin_y` rather than `#36`.
4. Fix `src/invaders_engine.s`: Update `invaders_check_low` to account for formation height.
5. Fix `src/player.s`: Add Shift key support to `player_read_controls`.
