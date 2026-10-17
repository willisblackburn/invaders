# Original User Request

## 2026-10-16T17:27:47Z

Build a complete, playable Space Invaders clone (`INVADERS.PRG`) in 65C02 assembly (`ca65`/`ld65`) for the VC83 retrocomputer, targeting the VC83 simulator (`/Users/wboyce/git/vc83computer/simulator`) using the VCGA graphics system and VCSS sound synthesizer. Organize the team with dedicated agents specifically working on: (a) graphics including invader bitmaps and sprites, (b) sound including the theme music (this agent should acquire a thorough understanding of the VCSS system, see `https://docs.google.com/document/d/11UQX7AcoosHXDxEi8jCxpoHl6dGf7vzrjYu_xTEKlew/edit?usp=sharing`), and (c) testing.

Working directory: /Users/wboyce/git/invaders
Integrity mode: demo

## Reference Material & Target Environment

- **VC83 Computer Repository**: `/Users/wboyce/git/vc83computer`
  - **Architecture & Bus Accelerator Docs**: `/Users/wboyce/git/vc83computer/doc/vc83_arch.md`, `/Users/wboyce/git/vc83computer/doc/bus_accel_spec.md`
  - **VCGA Graphics Docs**: `/Users/wboyce/git/vc83computer/doc/vcga_2.0_spec.md`
  - **VCSS Sound Docs**: `/Users/wboyce/git/vc83computer/doc/vcss_overview.md`, `/Users/wboyce/git/vc83computer/doc/vcss_calc.md`, `/Users/wboyce/git/vc83computer/doc/vcss_synth.md`, `/Users/wboyce/git/vc83computer/doc/vcss_patch_guide.md`, and the VCSS Google Doc specification (`https://docs.google.com/document/d/11UQX7AcoosHXDxEi8jCxpoHl6dGf7vzrjYu_xTEKlew/export?format=txt`, also cached locally at `/Users/wboyce/.gemini/antigravity/brain/8b0e996b-28b8-486b-92a4-2b5bb0fec0e1/.system_generated/steps/144/content.md`)
  - **I/O & Keyboard Docs**: `/Users/wboyce/git/vc83computer/doc/io_subsystem.md`, `/Users/wboyce/git/vc83computer/doc/os_io_system.md`, `/Users/wboyce/git/vc83computer/rtl/peripherals/wb_keyboard.sv`, `/Users/wboyce/git/vc83computer/simulator/src/devices/keyboard_device.cpp`
  - **VC83 OS & BASIC Build/Test Examples**: `/Users/wboyce/git/vc83computer/submodules/vc83os` (`Makefile`, `os.inc`, `macros.inc`, `os.s`) and `/Users/wboyce/git/vc83computer/submodules/vc83basic` (`Makefile`, `src/`, `tests/`, `targets/sim6502/`)
  - **VC83 Simulator**: `/Users/wboyce/git/vc83computer/simulator/build/vc83_sim`

## Requirements

### R1. Project Structure, Build System, and Multi-Segment PRG Packaging
- Place 65C02 assembly source files in `src/` with a single top-level `src/invaders.s` that `.include`s the other `.s` files so the assembler compiles everything as one translation unit without needing `.import`/`.export` between game modules (except as needed by `tests/`).
- Place all build products in `build/`, following the Makefile strategy used in `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile` and `/Users/wboyce/git/vc83computer/submodules/vc83os/Makefile`.
- Package the executable as a multi-segment `VC83` binary (`build/INVADERS.PRG`) using the OS `EXEC` loader format (`"VC83"` magic + entry point + `[2B offset][1B segment][2B length][data]` segments) so that `EXEC "D:INVADERS.PRG"` automatically loads the program code into RAM (`$00:$0800`) and packs the custom font/tile/sprite graphics and palettes directly into Tile RAM (`$A2`/`$A3`) and Palette RAM (`$B0:$0800`).
- Provide a `Makefile` target that builds `build/sd.img` (FAT32 disk image via `mformat` and `mcopy`) containing `INVADERS.PRG` and an initial `INVSCORE.DAT` seeded with `WBB` in the #1 spot.

### R2. VCGA 4-Layer Graphics Architecture & Custom Artwork
- Frame all layers in a centered 640×400 active area (`X=40, Y=40` on the 720×480 display, leaving a 20-logical-pixel / 40-screen-pixel margin top and bottom) using 2X horizontal and vertical pixel stretch (320×200 logical coordinate space):
  - **Layer 0 (Top — HUD & Title/High-Score Screen)**: Full-screen 40×25 tilemap (2X stretch) using a custom 4bpp 1970s arcade font with shaded/colorful glyphs and a mini-tank icon tile for remaining lives. Do not use the default OS font.
  - **Layer 1 (Shields)**: 2bpp bitmap (2X stretch) sized to the vertical band where the 4 classic bunkers reside. Keep one CPU memory bank (`BANK_SELECT_A`) pointed at the shields VRAM so missile and low-invader collisions can directly read the bitmap to test for hits and write `0`s to erode craters into the shields.
  - **Layer 2 (Invaders)**: 4bpp bitmap (2X stretch) sized to the invader playfield (excluding the top HUD/UFO row and bottom tank area). Draw the 55 invaders (11 columns × 5 rows, 3 distinct invader types with 2 animation frames each) as colorful 15-color (+ transparent 0) bitmaps blitted from offscreen buffers using the VC83 Bus Accelerator pointers (`SRC`, `DST`, `COPY_SRC_DST`, `MUL_A/B/C/MUL_TO_DST`). Always set `MODE` appropriately before using Bus Accelerator pointers.
  - **Layer 3 (Bottom — Twinkling Starfield)**: 320×200 4bpp bitmap populated procedurally in VRAM at startup with a fixed starfield across colors 1–15; smoothly cycle/modulate Palette 3 entries over time so groups of stars twinkle (fade in and out).
- **Hardware Sprites**:
  - Player tank: 16×16 melded sprite (Group 0, Sprites 0–3, 2X stretch).
  - Mystery UFO spaceship: 16×16 melded sprite (Group 1, Sprites 4–7, 2X stretch) periodically flying across the top of the playfield.
  - Missiles: Hardware sprites for the player missile (1 active at a time) and up to 3 concurrent animated invader missiles.

### R3. Authentic Wavy Invader Movement & Arcade Gameplay Mechanics
- Replicate the original arcade game's one-by-one invader movement: do **not** redraw all invaders in a single frame. Step **1 alive invader per frame** (iterating bottom-to-top, left-to-right, skipping dead invaders) by erasing its old rectangle and blitting its new animation frame at the updated position (+2/-2 logical pixels horizontally, dropping 8 pixels down on edge reversal). Because dead invaders are skipped, the formation naturally accelerates as invaders are destroyed.
- Implement full collision detection:
  - Player missile vs. Layer 1 shields (erode bitmap), Layer 2 invaders (erase invader, show brief explosion, award 10/20/30 points by row), Mystery UFO (award 50/100/150/300 points), and invader missiles (mid-air collision).
  - Invader missiles vs. Layer 1 shields (erode bitmap) and player tank (destroy tank with explosion animation and decrement lives).
  - Invaders reaching shield level erode the shields; invaders reaching the player tank level trigger immediate Game Over.
- Start the player with 3 tanks and award 1 bonus tank at 1,500 points. Clearing all 55 invaders advances to the next wave (starting 8 logical pixels lower each wave, wrapping after 5 waves, and restoring the shields).
- Read the hardware keyboard state registers directly (at `$E0000` via Window D, **not** the console device `C:`): Left/Right arrows move the tank, Space or Shift fires, `ESC` during gameplay returns to the Title screen, and `ESC` on the Title screen reloads BASIC (`EXEC "A:BASIC.PRG"`).

### R4. High Scores Persistence (`D:INVSCORE.DAT`) & Initial Entry
- Open with the Title/High-Score screen displaying the top 10 scores with 3-character initials.
- Read `D:INVSCORE.DAT` (fixed-width 50-byte binary format: 10 entries × 5 bytes of 3 ASCII initials + 16-bit little-endian score) at startup, falling back to built-in defaults (`WBB` at #1) if the file is absent, and write `D:INVSCORE.DAT` out whenever the table changes.
- When a game ends with a qualifying top-10 score, prompt the player to enter their 3 initials supporting both direct keyboard typing (`A`–`Z`, `Backspace`, `Enter`) and arcade-style `Left`/`Right` + `Fire` selection, then save `D:INVSCORE.DAT`.

### R5. VCSS Sound Effects & Background Theme Music
- Use VCSS (8 voices, 4 timbres) for all audio after thoroughly studying `/Users/wboyce/git/vc83computer/doc/vcss_*.md` and `https://docs.google.com/document/d/11UQX7AcoosHXDxEi8jCxpoHl6dGf7vzrjYu_xTEKlew/export?format=txt`.
- Play a quiet, atmospheric background theme melody during gameplay alongside distinct sound effects for:
  - Classic 4-note descending bass invader march (synced to the formation's movement tempo, accelerating as invaders speed up),
  - Player missile launch (pitch-swept synth laser),
  - Mystery UFO warble while on screen,
  - Invader explosion and player tank explosion (filtered noise + low boom).

### R6. Unit & Integration Testing (`tests/`)
- Follow the VC83 BASIC unit testing strategy (`/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile` and `tests/`):
  - Place C unit test files (`tests/*_test.c`), C-to-assembly wrappers (`tests/c_wrappers.s`), and test harness (`tests/invaders_tests.s`, `tests/test.h`) in `tests/`, compiling test build products into `build/tests/` and running them with `sim65` via `make test`.
  - Structure the assembly code so that hardware-dependent Bus Accelerator / VCGA / OS I/O calls can be cleanly stubbed or software-emulated in the `sim6502` test target, enabling thorough C unit tests of:
    1. One-by-one invader stepping cursor, skipping dead invaders, edge detection, direction reversal, and 8px descent.
    2. Player missile and invader missile movement and hitbox collisions against invaders, the UFO, the player tank, and opposing missiles.
    3. Shield 2bpp bitmap pixel read/collision detection and crater erosion in mapped memory (`$A000`).
    4. Scoring (10/20/30 pts, UFO 50/100/150/300 pts), 1,500-point bonus life award, and wave progression.
    5. High-score table qualification, sorting, insertion, and initial-entry state transitions.
    6. Sound sequencer and SFX timer/pitch state updates.
- In addition to the `sim65` unit tests, provide an automated end-to-end simulator test script/target that launches `vc83_sim --sd build/sd.img --automation`, sends `EXEC "D:INVADERS.PRG"`, verifies the Title Screen, starts a game, moves the player tank, fires missiles, and verifies that the invaders move across the screen.

## Acceptance Criteria

### Build & Packaging
- [ ] `make` cleanly builds `build/INVADERS.PRG` and `build/sd.img` with zero assembler/linker errors.
- [ ] `build/INVADERS.PRG` is a valid multi-segment VC83 executable containing code (`$00:$0800`), Tile RAM (`$A2`/`$A3`), and Palette RAM (`$B0:$0800`) segments.
- [ ] `build/sd.img` is a valid FAT32 image containing `INVADERS.PRG` and `INVSCORE.DAT` (50 bytes, with `WBB` as the #1 high score entry).

### Automated Unit Tests (`sim65`)
- [ ] `make test` compiles and runs all C unit tests in `tests/*_test.c` under `sim65` (built in `build/tests/`), and every test suite exits with status 0.
- [ ] The `sim65` C unit test suites verify invader one-by-one stepping/edge-reversal, missile/shield/invader/UFO/tank collisions, shield 2bpp bitmap erosion, score & bonus-tank logic, high-score table sorting/insertion, and sound state updates.

### End-to-End Simulator Verification (`vc83_sim`)
- [ ] Running `/Users/wboyce/git/vc83computer/simulator/build/vc83_sim` with `--sd build/sd.img` and `--automation`, and entering `EXEC "D:INVADERS.PRG"` in BASIC, launches the game to the Title Screen showing the top 10 high scores (`WBB` #1) over the twinkling starfield.
- [ ] Using the simulator's automation server (`--automation`) to start a new game (`SPACE`), move the player tank (`LEFT`/`RIGHT`), and fire (`SPACE`) visibly moves the player tank, fires missiles, plays VCSS audio, and moves the colorful invaders one by one across the screen (verified via captured simulator screenshots).

## Follow-up — 2026-10-16T20:44:20Z

URGENT USER PLAYTESTING FEEDBACK — Must be fixed and verified before project completion:

The user just tested the current build (`build/INVADERS.PRG`) in the simulator and reported two bugs:

1. **Invaders jump down as a unit at screen edges instead of rippling down one-by-one**:
   - **User comment**: "When the invaders reach the side of the screen, they jump down as a unit, instead of rippling down."
   - **Root cause in `src/invaders_engine.s`**: `invaders_drop_and_reverse` loops through all 55 invaders, adds `INVADER_DROP_PX` (8) to `invader_pos_y` for the entire fleet at once, calls `graphics_clear_layer2`, and redraws all 55 invaders in a single frame. Also, lines 93-95 toggle `invader_anim_frame` on every single invader step rather than once per fleet pass.
   - **Required fix**:
     - Never bulk-update `invader_pos_y` or clear/redraw all of Layer 2 when reversing at a screen edge.
     - When `invader_cursor` wraps to 0 at the end of a pass:
       - Toggle `invader_anim_frame` once per pass (not per invader step).
       - If `invader_edge_hit != 0`, flip `invader_dir`, set `invader_drop_request = 1` for the upcoming pass, clear `invader_edge_hit = 0`, and increment `invader_origin_y` by 8. (If `invader_edge_hit == 0` when wrapping, clear `invader_drop_request = 0`).
     - In `invaders_step_one`, for the single alive invader `X` being stepped on the current frame:
       1. Erase invader `X` at its current `(invader_pos_x[X], invader_pos_y[X])` before updating its X or Y.
       2. If `invader_drop_request != 0`, add `INVADER_DROP_PX` (8) to `invader_pos_y[X]` for this single invader `X` so it drops down on its own turn (rippling down one by one across the fleet!).
       3. Step `invader_pos_x[X]` by `+2` or `-2` in `invader_dir` and set `invader_edge_hit = 1` if it hits the right (`>= 240`) or left (`< 17`) edge.
       4. Blit invader `X` at its updated `(invader_pos_x[X], invader_pos_y[X])` using the current pass's `invader_anim_frame`.
     - Update `tests/invaders_engine_test.c` to verify that dropping happens one invader per `invaders_step_one` call during the drop pass rather than all 55 at once.

2. **Missile collision detection is 3 pixels to the left of where the missile appears (sprite origin vs. missile pixel offset)**:
   - **User comment**: "The collision detection is not very accurate. It seems to think the missile is 2 or 3 pixels to the left of where it appears. Possibly it's confused about the position of the sprite vs. the position of the missile itself"
   - **Root cause in `tools/generate_assets.py`, `src/graphics.s`, `src/missiles.s`, and `src/collisions.s`**:
     - In `tools/generate_assets.py` (lines 439-506), the 8x8 missile sprite tiles (Tile 136 for player missile, Tiles 137-145 for invader missiles) draw the visible 2px-wide missile shaft in the center of the 8x8 tile at columns `x = 3..4` (leaving columns `0..2` transparent).
     - However, `update_missile_sprites` in `src/graphics.s` sets the hardware sprite's left edge `S_X` to `ACTIVE_X + p_missile_x * 2` (and `ACTIVE_X + im_x * 2`). That renders the visible missile shaft at logical X = `p_missile_x + 3..4` (3-4 logical pixels to the right of `p_missile_x`, which also makes the player laser appear 3 pixels to the right of the tank's cannon barrel when spawned at `player_x + 7`!).
     - Meanwhile, `src/collisions.s` and `src/shields.s` test `p_missile_x` and `im_x` directly as if the visible missile were at column `x = 0` of the sprite!
   - **Required fix**:
     - Make `p_missile_x` and `im_x` represent the true logical X coordinate of the visible missile shaft itself:
       - Either offset the hardware sprite X position in `update_missile_sprites` (`src/graphics.s`) by `-3` logical pixels (`-6` screen pixels, i.e. `ACTIVE_X - 6 = 34` instead of `ACTIVE_X = 40`) so that tile columns `x = 3..4` align directly with `p_missile_x`..`p_missile_x + 1` (and `im_x`..`im_x + 1`), OR move the missile pixels in `tools/generate_assets.py` to columns `x = 0..1` of the 8x8 tile.
       - Also account for the 2px width of the missile (`p_missile_x`..`p_missile_x + 1`) when testing horizontal overlap against the 12px invader (`p_missile_x + 1 >= invader_pos_x` and `p_missile_x < invader_pos_x + 12`), 16px UFO, 16px player tank, and 2bpp shields (check `shield_px_x` and if miss, check `shield_px_x + 1` so neither pixel of the 2px-wide laser slips through a 1px shield column!).
     - Update the unit tests in `tests/collisions_test.c` to verify this alignment.


## 2026-10-16T20:44:18Z

URGENT USER PLAYTESTING FEEDBACK — Must be fixed and verified before project completion:

The user just tested the current build (`build/INVADERS.PRG`) in the simulator and reported two bugs:

1. **Invaders jump down as a unit at screen edges instead of rippling down one-by-one**:
   - **User comment**: "When the invaders reach the side of the screen, they jump down as a unit, instead of rippling down."
   - **Root cause in `src/invaders_engine.s`**: `invaders_drop_and_reverse` loops through all 55 invaders, adds `INVADER_DROP_PX` (8) to `invader_pos_y` for the entire fleet at once, calls `graphics_clear_layer2`, and redraws all 55 invaders in a single frame. Also, lines 93-95 toggle `invader_anim_frame` on every single invader step rather than once per fleet pass.
   - **Required fix**:
     - Never bulk-update `invader_pos_y` or clear/redraw all of Layer 2 when reversing at a screen edge.
     - When `invader_cursor` wraps to 0 at the end of a pass:
       - Toggle `invader_anim_frame` once per pass (not per invader step).
       - If `invader_edge_hit != 0`, flip `invader_dir`, set `invader_drop_request = 1` for the upcoming pass, clear `invader_edge_hit = 0`, and increment `invader_origin_y` by 8. (If `invader_edge_hit == 0` when wrapping, clear `invader_drop_request = 0`).
     - In `invaders_step_one`, for the single alive invader `X` being stepped on the current frame:
       1. Erase invader `X` at its current `(invader_pos_x[X], invader_pos_y[X])` before updating its X or Y.
       2. If `invader_drop_request != 0`, add `INVADER_DROP_PX` (8) to `invader_pos_y[X]` for this single invader `X` so it drops down on its own turn (rippling down one by one across the fleet!).
       3. Step `invader_pos_x[X]` by `+2` or `-2` in `invader_dir` and set `invader_edge_hit = 1` if it hits the right (`>= 240`) or left (`< 17`) edge.
       4. Blit invader `X` at its updated `(invader_pos_x[X], invader_pos_y[X])` using the current pass's `invader_anim_frame`.
     - Update `tests/invaders_engine_test.c` to verify that dropping happens one invader per `invaders_step_one` call during the drop pass rather than all 55 at once.

2. **Missile collision detection is 3 pixels to the left of where the missile appears (sprite origin vs. missile pixel offset)**:
   - **User comment**: "The collision detection is not very accurate. It seems to think the missile is 2 or 3 pixels to the left of where it appears. Possibly it's confused about the position of the sprite vs. the position of the missile itself"
   - **Root cause in `tools/generate_assets.py`, `src/graphics.s`, `src/missiles.s`, and `src/collisions.s`**:
     - In `tools/generate_assets.py` (lines 439-506), the 8x8 missile sprite tiles (Tile 136 for player missile, Tiles 137-145 for invader missiles) draw the visible 2px-wide missile shaft in the center of the 8x8 tile at columns `x = 3..4` (leaving columns `0..2` transparent).
     - However, `update_missile_sprites` in `src/graphics.s` sets the hardware sprite's left edge `S_X` to `ACTIVE_X + p_missile_x * 2` (and `ACTIVE_X + im_x * 2`). That renders the visible missile shaft at logical X = `p_missile_x + 3..4` (3-4 logical pixels to the right of `p_missile_x`, which also makes the player laser appear 3 pixels to the right of the tank's cannon barrel when spawned at `player_x + 7`!).
     - Meanwhile, `src/collisions.s` and `src/shields.s` test `p_missile_x` and `im_x` directly as if the visible missile were at column `x = 0` of the sprite!
   - **Required fix**:
     - Make `p_missile_x` and `im_x` represent the true logical X coordinate of the visible missile shaft itself:
       - Either offset the hardware sprite X position in `update_missile_sprites` (`src/graphics.s`) by `-3` logical pixels (`-6` screen pixels, i.e. `ACTIVE_X - 6 = 34` instead of `ACTIVE_X = 40`) so that tile columns `x = 3..4` align directly with `p_missile_x`..`p_missile_x + 1` (and `im_x`..`im_x + 1`), OR move the missile pixels in `tools/generate_assets.py` to columns `x = 0..1` of the 8x8 tile.
       - Also account for the 2px width of the missile (`p_missile_x`..`p_missile_x + 1`) when testing horizontal overlap against the 12px invader (`p_missile_x + 1 >= invader_pos_x` and `p_missile_x < invader_pos_x + 12`), 16px UFO, 16px player tank, and 2bpp shields (check `shield_px_x` and if miss, check `shield_px_x + 1` so neither pixel of the 2px-wide laser slips through a 1px shield column!).
     - Update the unit tests in `tests/collisions_test.c` to verify this alignment.


## 2026-10-16T21:38:19Z

URGENT USER FEEDBACK ON RIPPLE DROP ORDER:

User message: "When rippling down, you need to iterate over the invaders in reverse order, otherwise the invaders overwrite the ones below them."

Details & Required Fix in `src/invaders_engine.s` (and `tests/invaders_engine_test.c`):
- Because indices `0..10` are the top row (Row 0) and `44..54` are the bottom row (Row 4), iterating `invader_cursor` from `0` up to `54` steps the top rows BEFORE the rows below them have moved/dropped out of the way (and also violates R3's bottom-to-top ripple order).
- Fix `invaders_init` and `invaders_step_one` in `src/invaders_engine.s` so `invader_cursor` iterates in **reverse order** from `INVADERS_TOTAL - 1` (54, bottom row) down to `0` (top row) (or bottom-to-top row order so lower rows always step/drop before upper rows):
  - Initialize `invader_cursor` to `INVADERS_TOTAL - 1` (54).
  - In `invaders_step_one`, scan downward (`dex`) from `invader_cursor` down to `0`. When `invader_cursor` wraps below `0` (`$FF` / negative), reset `invader_cursor` to `INVADERS_TOTAL - 1` (54) and call `invaders_handle_wrap`.
  - Also in `invaders_check_low`, check the actual `invader_pos_y, x` of the lowest living invader (or ensure `invader_origin_y` isn't prematurely added before the bottom row drops).
  - Update `tests/invaders_engine_test.c` to expect reverse-order (`54` down to `0`) stepping and verify `make test` and `build/sd.img` are rebuilt immediately.


## 2026-10-16T23:04:55Z

USER INSTRUCTION FOR SIMULATOR AUTOMATION SCRIPTS:
"Please tell subagents: when running the simulator and entering the EXEC commands, send a few carriage returns first. Sometimes I am typing when the sim window appears and it captures some keypresses."

Please update `tests/sim_e2e_test.py` (and any other simulator test scripts in `tests/`) so that before typing `EXEC "D:INVADERS.PRG"`, the script sends a few carriage returns (`RETURN` / `\r`) first to clear any accidental keypresses captured when the SDL window opens, and instruct any subagents running `vc83_sim` to do the same.
