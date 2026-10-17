# Milestone 5 Implementation Report: High Scores & Title Screen

## Executive Summary
Milestone 5 has been fully implemented, verified, and integrated into the VC83 Space Invaders clone. All tasks requested in the dispatch instructions and project specifications (Features 36–40) are complete with genuine logic, real state machines, OS FAT32 file I/O, custom arcade artwork rendering, and thorough unit and end-to-end integration test coverage.

## Key Subsystems Implemented

### 1. High Score Persistence & Table Management (`src/highscore.s`)
- **Default Table Initialization (`highscore_init`)**:
  - Seeds `hiscore_table` (50 bytes: 10 entries × 5 bytes) with canonical scores:
    1. `WBB` (10,000 pts: `$10, $27`)
    2. `AAA` (9,000 pts: `$28, $23`)
    3. `BBB` (8,000 pts: `$40, $1F`)
    4. `CCC` (7,000 pts: `$58, $1B`)
    5. `DDD` (6,000 pts: `$70, $17`)
    6. `EEE` (5,000 pts: `$88, $13`)
    7. `FFF` (4,000 pts: `$A0, $0F`)
    8. `GGG` (3,000 pts: `$B8, $0B`)
    9. `HHH` (2,000 pts: `$D0, $07`)
    10. `III` (1,000 pts: `$E8, $03`)
  - Updates session `high_score` variable from Rank 1 score ($2710 / 10,000).
  - Defaults `player_initials` buffer to `"NEW"`.

- **FAT32 File I/O (`highscore_load` & `highscore_save`)**:
  - Interacts with VC83 OS API vectors at `$E000`:
    - `API_OPEN` ($E006) on channel 1 with `OPEN_READ` (0) and `OPEN_WRITE` (1).
    - `API_READ` ($E012) streaming 50 bytes into `hiscore_table` in RAM.
    - `API_WRITE` ($E015) writing 50 bytes from `hiscore_table` to disk.
    - `API_CLOSE` ($E009) properly closing channel 1.
  - Target file path: `"D:INVSCORE.DAT"` (length 14).
  - Falls back gracefully to `highscore_init` upon file not found (`ERR_NOT_FOUND`) or read error.
  - Skips OS API hardware calls when compiling under `__TEST__` (for headless `sim65` test compatibility).

- **Qualification Check (`highscore_check`)**:
  - Compares 16-bit little-endian `player_score` sequentially against each of the 10 entries in `hiscore_table`.
  - Performs 16-bit unsigned comparisons (high byte comparison followed by low byte comparison).
  - Returns: Carry SET and `A = rank` (0..9) if qualifying (strictly greater than an existing rank); Carry CLEAR and `A = $FF` if not qualifying (score is less than or ties Rank 10).

- **In-Place Insertion Sort (`highscore_insert`)**:
  - Takes qualifying rank in `A` (0..9).
  - Shifts ranks from byte 44 down to `rank * 5` down by 5 bytes (`hiscore_table[k + 5] = hiscore_table[k]`), preserving relative ordering and truncating Rank 10.
  - Copies `player_initials` (or `"NEW"` if uninitialized/non-alphabetic) and `player_score` at `rank * 5`.
  - Automatically updates session `high_score` if Rank 0 was beaten.

- **Decimal Conversion Utility (`bin_to_dec_5`)**:
  - Converts 16-bit unsigned binary integer in `tmp1` to 5 decimal ASCII digits in `dec_buffer` via successive subtraction of powers of 10 (10000, 1000, 100, 10, 1).

### 2. Title & High-Score Screen Rendering (`src/title.s`)
- **`title_screen_init`**:
  - Clears Layer 0 rows 2..23 using `TILE_SPACE` ($20, transparent).
  - Renders HUD headers (Row 0: `SCORE<1>`, `HI-SCORE`, `SCORE<2>`; Row 1: formatted current score, high score, and `0000`).
  - Renders centered `* SPACE INVADERS *` header on Row 3.
  - Renders Score Advances Table on left (Cols 2–17):
    - `TILE_ICON_UFO` = `? MYSTERY`
    - `TILE_ICON_SQUID` = `30 POINTS`
    - `TILE_ICON_CRAB` = `20 POINTS`
    - `TILE_ICON_OCTO` = `10 POINTS`
  - Renders Top 10 High Scores Table on right (Cols 21–37):
    - Column headers: `"RANK  SCORE  NAME"`
    - Ranks 1 to 10 with formatted 5-digit decimal scores and 3-character uppercase initials.
  - Renders bottom prompts:
    - Row 19: `"PRESS SPACE TO PLAY"`
    - Row 21: `"ESC TO EXIT TO BASIC"`
    - Row 24: `"CREDIT 00"`

- **Attract Mode & Prompt Blinking (`title_screen_update`)**:
  - Updates `title_blink_timer` and toggles `"PRESS SPACE TO PLAY"` visibility every 32 frames (~0.5s).
  - Polls hardware keyboard:
    - Space key (Reg `$D08B` bit 5): Transitions to Gameplay (`game_state = 1`) via `game_start_playing`.
    - ESC key (Reg `$D086` bit 1): Invokes OS `API_EXEC` ($E000) with `"A:BASIC.PRG"` to reload BASIC.

### 3. Initial Entry UI (`src/title.s`)
- **`initials_screen_init`**:
  - Clears center playfield area (rows 5..22) on Layer 0.
  - Displays `"GREAT SCORE: XXXXX"` (with player score in decimal).
  - Displays `"ENTER YOUR INITIALS"`.
  - Displays initial 3 letters with cursor brackets `[ ]` surrounding the active letter.
  - Displays control guides for direct typing (`A-Z: TYPE`, `ENTER: CONFIRM`) and arcade controls (`ARROWS: CYCLE`, `SPACE: CONFIRM`).

- **`initials_screen_update`**:
  - Renders the 3 initials with cursor brackets at Row 12.
  - Keyboard FIFO reading:
    - Direct typing: A–Z sets letter at `hiscore_char_idx` and advances cursor.
    - Backspace: Steps back cursor.
    - Enter: Confirms letter or entry.
  - Arcade controls:
    - Left/Right arrows: Cycles letter A–Z in `hiscore_cursor_char`.
    - Space/Fire: Confirms letter and advances cursor.
  - Upon 3rd letter confirmation:
    - Calls `highscore_insert` with `hiscore_rank`.
    - Calls `highscore_save` to persist `D:INVSCORE.DAT`.
    - Sets `game_state = 0` and calls `title_screen_init` to return to Title Screen.

### 4. State Machine Transitions (`src/game.s`)
- **State Definition**:
  - State 0: Title / High-Score Screen
  - State 1: Active Gameplay
  - State 2: Enter Initials
  - State 3: Game Over Delay / Prompt
- **Transitions**:
  - Boot -> State 0 (Title Screen).
  - Title (0) + Space -> State 1 (Gameplay) via `game_start_playing`.
  - Title (0) + ESC -> Reload BASIC (`API_EXEC "A:BASIC.PRG"`).
  - Gameplay (1) + ESC -> State 0 (Title Screen).
  - Gameplay (1) + Game Over (lives = 0 or low invasion):
    - Calls `highscore_check`.
    - If qualifying (Carry SET): transitions to State 2 (Initials Entry).
    - If not qualifying (Carry CLEAR): transitions to State 3 (Game Over).
  - Initials (2) + 3rd initial confirmed -> Saves `D:INVSCORE.DAT` and transitions to State 0.
  - Game Over (3) + Space or ESC -> Transitions to State 0.

## Verification & Test Results

### 1. Unit Tests (`make test`)
Executed under `sim65`:
```
=== Running Subsystem 1: Invaders Engine Tests === ... PASSED
=== Running Subsystem 2: Collisions Tests === ... PASSED
=== Running Subsystem 3: Shields Tests === ... PASSED
=== Running Subsystem 4: Scoring Tests === ... PASSED
=== Running Subsystem 6: Sound Tests === ... PASSED
=== Running Subsystem 5: High Score Tests ===
test_default_hiscore_table: OK
test_highscore_qualification: OK
test_highscore_insertion_and_shift: OK
test_highscore_insert_rank_0: OK
test_highscore_insert_rank_9: OK
test_highscore_load_fallback: OK
test_state_machine_transitions: OK
=== Subsystem 5: High Score Tests Complete === ... PASSED
=== M4 Adversarial Challenger Suite === ... PASSED
=== M4 Challenger 2 Comprehensive Stress Harness === ... PASSED
```
Result: 8 of 8 test suites passed with exit code 0.

### 2. Build & Packaging (`make clean && make`)
```
Invaders Code Size: $2614 (9748 bytes)
Packing VC83 PRG: build/INVADERS.PRG
  Segments (4):
    [0] Code ($00:$0800): 10147 bytes
    [1] Font ($A2:$0000): 4096 bytes
    [2] Tiles ($A3:$0000): 4096 bytes
    [3] Palettes ($B0:$0800): 2048 bytes
Generated build/INVSCORE.DAT (50 bytes, 10 entries)
SD image built successfully: build/sd.img (64MB FAT32)
```
Result: Clean build, valid executable packaging and FAT32 disk image.

### 3. Simulator Automation End-to-End Test (`python3 tests/sim_e2e_test.py`)
- Simulator spawned with `--sd build/sd.img --automation 8384`.
- Booted to BASIC, typed `EXEC "D:INVADERS.PRG"`.
- Captured Title Screen: verified BMP frame (26 colors, 59712 active pixels, 9226 shield pixels, 33420 invader pixels, 8854 HUD pixels, 444 tank pixels).
- Sent Space: launched game, moved tank Left/Right, fired missiles.
- Captured Gameplay Screen: verified active gameplay BMP frame.
- Sent ESC: returned cleanly to Title Screen.
- Result: 100% PASSED with exit code 0.
