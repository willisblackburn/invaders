# Dispatch: m5_worker_highscore

## Objective
Implement Milestone 5: High Scores Persistence (`D:INVSCORE.DAT`), Title/High-Score Screen, Initial Entry UI, and State Machine Transitions.

## Context & Inputs
- Original Request: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (READ FIRST)
- Scope Document: `/Users/wboyce/git/invaders/PROJECT.md` (Features 36–40)
- Architecture & OS API: `/Users/wboyce/git/invaders/src/os.inc`, `/Users/wboyce/git/vc83computer/submodules/vc83os/os.inc`

## Exclusive Write Ownership
- `src/highscore.s`
- `src/title.s`
- `src/game.s`
- `src/invaders.s`
- `tests/highscore_test.c` (if adjustments needed)

## Detailed Implementation Tasks

### 1. High Score Persistence & Table Management (`src/highscore.s`)
- **Default Table (`highscore_init`)**:
  - Seed `hiscore_table` (50 bytes: 10 entries × 5 bytes) with:
    1. `WBB` (10,000 pts: `$10, $27`)
    2. `AAA` (9,000 pts: `$88, $23`)
    3. `BBB` (8,000 pts: `$40, $1F`)
    4. `CCC` (7,000 pts: `$58, $1B`)
    5. `DDD` (6,000 pts: `$70, $17`)
    6. `EEE` (5,000 pts: `$88, $13`)
    7. `FFF` (4,000 pts: `$A0, $0F`)
    8. `GGG` (3,000 pts: `$B8, $0B`)
    9. `HHH` (2,000 pts: `$D0, $07`)
    10. `III` (1,000 pts: `$E8, $03`)
- **File I/O (`highscore_load` and `highscore_save`)**:
  - Use OS API at `$E000` (`API_OPEN`, `API_READ`, `API_WRITE`, `API_CLOSE`):
    - Path string: `"D:INVSCORE.DAT"` (length 14).
    - `highscore_load`: If running under `__TEST__` or standalone sim65, skip OS calls and call `highscore_init`. Under live OS, open channel 1 for read (`OPEN_READ = 0`). If file not found (`ERR_NOT_FOUND`) or error, fall back to `highscore_init`. Otherwise read 50 bytes into `hiscore_table` and close channel 1.
    - `highscore_save`: If running under `__TEST__`, return. Under live OS, open channel 1 for write (`OPEN_WRITE = 1`), write 50 bytes from `hiscore_table`, close channel 1.
- **Qualification Check (`highscore_check`)**:
  - Compare `player_score` against each of the 10 entries in `hiscore_table`.
  - Return: Carry SET and `A = rank` (0..9) if qualifying (higher than an entry). Return Carry CLEAR and `A = $FF` if not qualifying (score <= rank 10).
- **Insertion Sort (`highscore_insert`)**:
  - Takes `A = rank` (0..9).
  - Shifts ranks 8 down to `rank` down by 1 slot (moving 5 bytes per entry to rank+1). Rank 10 is truncated.
  - Inserts at `rank * 5`:
    - 3 bytes of initials: `player_initials` (defaults to `"NEW"` if empty).
    - 2 bytes of score: `player_score` (little-endian).

### 2. Title & High-Score Screen Rendering (`src/title.s`)
- **`title_screen_init`**:
  - Clear Layer 0 text tilemap.
  - Render colorful "SPACE INVADERS" title header.
  - Render score advances table:
    - Mystery UFO = ? MYSTERY
    - Invader top row = 30 POINTS
    - Invader middle rows = 20 POINTS
    - Invader bottom rows = 10 POINTS
  - Render Top 10 High Scores table formatted:
    "RANK  SCORE   NAME"
    Displaying each rank, 5-digit decimal score, and 3-character initials.
  - Render prompts:
    - "PRESS SPACE TO PLAY" (with blink counter `title_blink_timer`)
    - "ESC TO EXIT TO BASIC"
- **`title_screen_update`**:
  - Update `title_blink_timer` and toggle "PRESS SPACE TO PLAY" visibility every 30 frames.
  - Poll hardware keyboard:
    - If Spacebar pressed: transition to Gameplay (`game_state = 1`, call `game_start_new`).
    - If ESC pressed: reload BASIC via `API_EXEC` (`"A:BASIC.PRG"`).

### 3. Initial Entry UI (`src/title.s` or `src/highscore.s`)
- When a game ends with a qualifying high score (`hiscore_rank < 10`):
  - Transition to `GAME_STATE_INITIALS` (state 2).
  - Display:
    "GREAT SCORE: XXXXX"
    "ENTER YOUR INITIALS"
    Display current 3 initials with cursor at `hiscore_char_idx` (0..2).
  - Input:
    - Direct typing: A–Z sets character, advances `hiscore_char_idx`. Backspace steps back. Enter confirms.
    - Arcade controls: Left/Right arrows cycle letter A–Z in `hiscore_cursor_char`. Space/Fire confirms letter and advances cursor.
  - When 3rd letter confirmed:
    - Call `highscore_insert` with `hiscore_rank`.
    - Call `highscore_save` to persist `D:INVSCORE.DAT`.
    - Return to Title Screen (`game_state = 0`).

### 4. State Machine Transitions (`src/game.s`)
- `game_state`:
  - 0: Title Screen
  - 1: Gameplay
  - 2: Enter Initials
  - 3: Game Over delay
- ESC key handling:
  - In Gameplay (state 1): pressing ESC returns immediately to Title Screen (state 0).
  - In Title Screen (state 0): pressing ESC invokes `API_EXEC` for `"A:BASIC.PRG"`.

## Verification Commands
Execute from project root:
```bash
make clean && make
make test
python3 tests/sim_e2e_test.py
```
Verify:
1. `make test` passes all 7 unit test suites under `sim65` (including `highscore_test`).
2. `make clean && make` produces valid PRG and sd.img with `INVSCORE.DAT`.
3. `python3 tests/sim_e2e_test.py` boots, shows Title screen, starts game, and returns to Title.

## Mandatory Integrity Warning
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

## Deliverables
- Write report to `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_highscore/report.md`
- Write handoff to `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_highscore/handoff.md`
- Message orchestrator (`acda4d25-0073-4350-be2c-74fb3b33a915`) when complete.

## 2026-10-16T21:19:56Z
You are m5_worker_highscore, a dedicated teamwork_preview_worker implementing Milestone 5: High Scores Persistence (D:INVSCORE.DAT), Title/High-Score Screen, Initial Entry UI, and State Machine Transitions.
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_highscore
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_highscore/DISPATCH.md
Read PROJECT.md (Features 36-40), src/os.inc, and tests/highscore_test.c.

Exclusive write ownership:
- src/highscore.s
- src/title.s
- src/game.s
- src/invaders.s

Implement:
1. High score persistence & table management in src/highscore.s:
   - highscore_init: Seed hiscore_table (50 bytes, 10 entries) with default WBB #1 10000, AAA 9000, ..., III 1000.
   - highscore_load: Open D:INVSCORE.DAT via API_OPEN ($E006), read 50 bytes via API_READ ($E012), close via API_CLOSE ($E009). Fall back to highscore_init on error. (Skip I/O if __TEST__).
   - highscore_save: Open D:INVSCORE.DAT via API_OPEN (OPEN_WRITE), write 50 bytes via API_WRITE, close via API_CLOSE. (Skip I/O if __TEST__).
   - highscore_check: Check if player_score qualifies for top 10 (returns Carry SET and A=0..9; Carry CLEAR and A=$FF if ties or loses to rank 10).
   - highscore_insert: Shift ranks down by 1 entry, truncate rank 10, insert player_initials (default "NEW") and player_score at rank.
2. Title screen rendering & attract mode in src/title.s:
   - title_screen_init: Clear Layer 0, render "SPACE INVADERS", score advances table, top 10 high scores table, and "PRESS SPACE TO PLAY" / "ESC TO EXIT".
   - title_screen_update: Handle blinking of prompts, check Spacebar (start game) and ESC (reload BASIC via API_EXEC $E000 with "A:BASIC.PRG").
3. Initial entry screen in src/title.s / src/highscore.s:
   - When game over with qualifying score, display prompt for 3 initials. Support typing (A-Z, Backspace, Enter) and arcade controls (Left/Right arrows cycle A-Z, Space confirms). Insert into table and save to D:INVSCORE.DAT.
4. State machine transitions in src/game.s:
   - State 0: Title, State 1: Gameplay, State 2: Initials, State 3: Game Over delay.
   - In gameplay, ESC returns to Title screen.

Verify with:
make clean && make
make test
python3 tests/sim_e2e_test.py

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Write your report to /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_highscore/report.md and produce handoff.md.
When complete, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
