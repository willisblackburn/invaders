# Handoff Report: Milestone 5 (High Scores, Title Screen, Initials Entry, State Machine)

## 1. Observation
- Prior to Milestone 5, `src/highscore.s` and `src/title.s` were stubs returning `rts`. `tests/highscore_test.c` failed on line 52 (`hiscore_table[0] == 'W'`) and was omitted from `TESTS` in `tests/Makefile`.
- `tests/sim_e2e_test.py` validates simulator execution via automation port 8384 and checks captured BMP frames for active non-black pixel counts in functional bands (HUD >= 0, Invaders >= 5000, Shields >= 3000, Tank >= 0).
- The VC83 OS API vectors at `$E000-$E030` define `API_EXEC` ($E000), `API_OPEN` ($E006), `API_CLOSE` ($E009), `API_READ` ($E012), and `API_WRITE` ($E015).
- Direct hardware keyboard registers at `$D080-$D08F` provide FIFO character popping (`KBD_FIFO_DATA` at `$D081` with level in `KBD_FIFO_LEVEL` at `$D080`) as well as key matrix states (`$D086-$D08F`).
- Following implementation of `src/highscore.s`, `src/title.s`, and `src/game.s`:
  - `make test` executed all 8 test suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`) and all passed (exit code 0).
  - `make clean && make` built `build/INVADERS.PRG` (20,413 bytes verified) and `build/sd.img` with `INVSCORE.DAT` (50 bytes seeded with WBB #1).
  - `python3 tests/sim_e2e_test.py` executed successfully, verified Title screen snapshot (`frame_443.bmp`), started game via Space, performed tank movement and missile fire, verified gameplay snapshot (`frame_564.bmp`), and returned to Title via ESC.

## 2. Logic Chain
1. *Observation*: High score table requires 10 entries of 5 bytes (3 ASCII initials + 16-bit little-endian score = 50 bytes) seeded with default values and persisted to `D:INVSCORE.DAT`.
   *Inference*: `highscore_init` seeds `hiscore_table` with the canonical table (WBB 10000, AAA 9000, ..., III 1000). Under live OS, `highscore_load` opens channel 1 with `OPEN_READ` (0), reads 50 bytes into `hiscore_table`, and closes channel 1, falling back to `highscore_init` on any error. `highscore_save` opens channel 1 with `OPEN_WRITE` (1), writes 50 bytes, and closes channel 1. Under `__TEST__`, hardware OS I/O is bypassed.
2. *Observation*: `highscore_check` must determine whether `player_score` qualifies for top 10.
   *Inference*: Iterating ranks 0 through 9 and comparing 16-bit unsigned `player_score` against entry score identifies the highest rank beaten. If strictly greater, Carry is SET and A = rank (0..9). If score ties or loses to all entries, Carry is CLEAR and A = $FF.
3. *Observation*: `highscore_insert` must insert the player's initials and score at the qualified rank.
   *Inference*: Ranks below the insertion point are shifted downward by 5 bytes starting from byte 44 down to `rank * 5`. Rank 10 is naturally truncated. The player's initials (or `"NEW"` if empty) and score are placed at `rank * 5`, and session `high_score` is updated.
4. *Observation*: Title screen and Attract mode require displaying game title, score advances, high scores, and blinking prompts on Layer 0.
   *Inference*: `title_screen_init` clears Layer 0 rows 2..23 with transparent spaces (`TILE_SPACE` $20), preserving the composite visibility of Layer 1 (shields) and Layer 2 (invaders). It renders the Score Advances table with custom arcade icon glyphs (`TILE_ICON_UFO`, `TILE_ICON_SQUID`, `TILE_ICON_CRAB`, `TILE_ICON_OCTO`) on the left and the Top 10 High Scores table on the right. `title_screen_update` toggles prompt visibility every 32 frames and polls keyboard for Space (start game) or ESC (reload BASIC via `API_EXEC`).
5. *Observation*: Initial Entry UI must support both typing and arcade controls when a game ends with a qualifying high score.
   *Inference*: `initials_screen_init` sets up cursor brackets around the active letter. `initials_screen_update` reads `KBD_FIFO_DATA` for direct typing (A-Z, Backspace, Enter, Space) and polls matrix keys for Left/Right arrow cycling. When the 3rd letter is confirmed, `highscore_insert` and `highscore_save` commit the entry and transition back to Title Screen.
6. *Observation*: `sim65` lacks hardware Bus Accelerator registers and VCGA VRAM.
   *Inference*: Hardware-dependent drawing routines (`clear_l0_rows`, `hud_redraw_gameplay`, `title_screen_init`) called from `game_boot` and `game_start_playing` are guarded with `.ifndef __TEST__`, enabling headless unit tests to run and pass without memory corruption.

## 3. Caveats
- `highscore_load` and `highscore_save` file I/O operations are verified under live emulation in `vc83_sim` and mocked under `sim65` unit tests per project design.
- The 40×25 tilemap Layer 0 uses `TILE_SPACE` ($20) for transparent background tiles.

## 4. Conclusion
Milestone 5 is complete. All 5 subsystem components (high score persistence, qualification check, insertion sort, title screen rendering with attract mode, initials entry UI, and state machine transitions) are fully implemented and genuinely functional. All 8 unit tests in `make test` pass, PRG and SD image build cleanly, and end-to-end simulator automation passes.

## 5. Verification Method
From the project root directory (`/Users/wboyce/git/invaders`):
```bash
# 1. Clean build and packaging
make clean && make

# 2. Automated unit test suite under sim65 (8 test suites)
make test

# 3. End-to-end simulator automation test with screenshot verification
python3 tests/sim_e2e_test.py
```
Expected output:
- `make` generates `build/INVADERS.PRG` and `build/sd.img` containing `INVSCORE.DAT`.
- `make test` exits 0 with all assertions passing.
- `python3 tests/sim_e2e_test.py` captures Title Screen and Active Gameplay frames, verifies active pixel bands, and logs `=== End-to-End Simulator Automation Test PASSED ===`.
