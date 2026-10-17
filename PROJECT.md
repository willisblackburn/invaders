# Project: VC83 Space Invaders (`INVADERS.PRG`)

## Architecture
Space Invaders for the VC83 retrocomputer is a complete, authentic arcade game implemented in 65C02 assembly (`ca65`/`ld65`), targeting the VC83 simulator (`vc83_sim`) with VCGA 2.0 graphics and VCSS sound synthesis.

### Memory & Bus Architecture
- **CPU Address Space ($0000–$FFFF)**:
  - `$0000`–`$00FF`: Zero Page. System pointers, game state zero page variables, and Bus Accelerator registers at `$04`–`$1F`.
  - `$0100`–`$01FF`: 65C02 Hardware Stack.
  - `$0200`–`$07FF`: Low System RAM. Game buffers, sound sequence tables, high-score table buffer (`$0400`–$0431).
  - `$0800`–`$9FFF`: Game Code and static assets (Segment 0, loaded by OS `EXEC`).
  - `$A000`–`$AFFF`: CPU Window A (`BANK_SELECT_A = $81`). Direct access to physical VRAM `$81000`–`$81FFF` (Layer 1 bunker shields bitmap).
  - `$B000`–`$BFFF`: CPU Window B (`BANK_SELECT_B = $00`). Reserved / banking.
  - `$C000`–`$CFFF`: CPU Window C (`BANK_SELECT_C = $C0`). Direct access to physical VCSS Synthesizer Registers (`$C000`–`$C0FF`) and Wave RAM (`$C800`–`$CFFF`).
  - `$D000`–`$DFFF`: CPU Window D. Multiplexed between:
    - `BANK_SELECT_D = $B0`: VCGA Control Registers (`$D000`–`$D07F`), Sprite Registers (`$D100`–`$D1FF`), Palette RAM (`$D800`–`$DFFF`).
    - `BANK_SELECT_D = $E0`: Hardware Keyboard State Registers (`$D080`–`$D08F`).
  - `$E000`–`$FFFF`: Physical OS ROM / Kernal API.

### VCGA 4-Layer Configuration
- Centered 640×400 active area at screen coordinates `X=40, Y=40` on 720×480 CEA-861 display with 2X horizontal & vertical stretch (`stretch = $05`), creating an authentic 320×200 logical display space.
- **Layer 0 (Top)**: Full-screen 40×25 tilemap (4bpp), Tile RAM bank 4 (`$A2:$0000`), custom 1970s arcade font & glyphs, HUD & High-Score table.
- **Layer 1 (Shields)**: 320×32 bitmap (2bpp) at VRAM `$1000`–`$19FF` (`$81000`). CPU Window A permanently maps `$81` so missile/invader collisions read and carve crater zeros directly in `$A000`–`$A9FF`.
- **Layer 2 (Invaders)**: 320×152 bitmap (4bpp) at VRAM `$2000`–`$7EFF` (`$82000`–`$87EFF`). 55 invaders blitted via Zero Page Bus Accelerator (`COPY_SRC_DST`, `SRC_ADDR`, `DST_ADDR`, `MODE = 0`). Because 2 logical pixels = 1 byte in 4bpp, $\pm 2$ px invader steps equal exact $\pm 1$ byte pointer shifts without sub-byte bit shifting.
- **Layer 3 (Bottom)**: 320×200 bitmap (4bpp) at VRAM `$8000`–`$FD1F` (`$88000`–`$8FD1F`). Procedural starfield with Palette 3 color rotation.
- **Hardware Sprites**:
  - Group 0 (Sprites 0–3): 2×2 melded composite 16×16 player tank (2X stretch).
  - Group 1 (Sprites 4–7): 2×2 melded composite 16×16 mystery UFO (2X stretch).
  - Sprites 8–11: Player missile and up to 3 animated invader missiles.

### VCSS Audio Subsystem
- 8 Voices, 4 Timbres in Bank `$C0` (`$C0000`–`$C00FF`):
  - **Voices 0–3 (Timbre 0)**: Quiet atmospheric background theme music (minimalist C-minor arpeggio).
  - **Voice 4 (Timbre 1)**: Authentic 4-note descending bass invader march, tempo synchronized to $\max(4, \text{Alive Invaders})$.
  - **Voice 5 (Timbre 2)**: Player missile laser launch (hardware EG2 $\to$ Detune pitch sweep).
  - **Voice 6 (Timbre 2)**: Mystery UFO continuous warble (hardware LFO1 $\to$ Detune modulation).
  - **Voice 7 (Timbre 3)**: Invader and player tank explosions (resonant LFSR noise + sub-bass saw).
- **Execution**: 60 Hz frame-polled `sound_tick` subroutine called from game VBLANK, eliminating IRQ concurrency bugs and allowing complete unit testability under `sim65`.

---

## Code Layout
```
/Users/wboyce/git/invaders/
├── Makefile                    # Top-level build file: PRG, sd.img, test, sim-test
├── invaders.cfg                # ca65 / ld65 linker configuration
├── src/
│   ├── invaders.s              # Single translation unit root (.include submodules)
│   ├── config.inc              # Global equates, memory maps, system constants
│   ├── os.inc                  # VC83 OS API & zero-page vector equates
│   ├── vcga.inc                # VCGA registers, layer offsets, sprite registers
│   ├── vcss.inc                # VCSS register offsets, patch constants, note values
│   ├── accel.inc               # Bus Accelerator zero-page registers and macros
│   ├── graphics.s              # VCGA layer init, palette init, starfield procedural gen
│   ├── artwork.s               # Custom 4bpp font, invader bitmap frames, sprite patterns
│   ├── sound.s                 # VCSS patches, sequencer, sound_tick, SFX triggers
│   ├── invaders_engine.s       # One-by-one stepping cursor, formation bounds, edge descent
│   ├── player.s                # Tank movement, keyboard reading, bounds clipping
│   ├── missiles.s              # Player missile, invader missiles (3 max), animations
│   ├── shields.s               # Shield erosion, crater drawing, bitmap collision tests
│   ├── collisions.s            # Hitbox & pixel collision dispatch, score awards
│   ├── highscore.s             # INVSCORE.DAT file I/O, table sorting, initial entry
│   ├── title.s                 # Title screen rendering, credits, state transitions
│   └── game.s                  # Main game loop, VBLANK sync, state machine
├── tests/
│   ├── Makefile                # Test build rules for sim65
│   ├── sim6502.cfg             # Linker script for sim6502 target
│   ├── test.h                  # C unit test assertion macros and prototypes
│   ├── c_wrappers.s            # C-to-6502 assembly calling wrappers
│   ├── invaders_engine_test.c  # Subsystem 1: Stepping cursor, speedup, edge descent
│   ├── collisions_test.c       # Subsystem 2: Hitbox & missile-missile collisions
│   ├── shields_test.c          # Subsystem 3: 2bpp bitmap crater erosion & hit tests
│   ├── scoring_test.c          # Subsystem 4: Scores, bonus tank at 1500, wave wrap
│   ├── highscore_test.c        # Subsystem 5: High score sorting, insertion, entry
│   ├── sound_test.c            # Subsystem 6: Sound sequencer & SFX state transitions
│   └── sim_e2e_test.py         # Automated vc83_sim runner with --automation & screenshots
└── build/                      # Build artifacts (INVADERS.PRG, sd.img, test binaries)
```

---

## Feature Inventory
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Multi-Segment PRG Packaging | "VC83" binary with code ($00:$0800), Tile RAM ($A2/$A3), Palette RAM ($B0:$0800) | M1 | R1 |
| 2 | Build System & Targets | Makefile targets: all, clean, prg, disk, test, sim-test | M1 | R1, R6 |
| 3 | FAT32 Disk Image Generation | `build/sd.img` containing `INVADERS.PRG` and seeded `INVSCORE.DAT` | M1 | R1, R4 |
| 4 | Centered 640×400 Display Area | X=40, Y=40 on 720×480 with 2X stretch (320×200 logical space) | M2 | R2 |
| 5 | Layer 0 Custom Font Tilemap | 40×25 tilemap with 1970s arcade font, shaded glyphs, mini-tank lives icon | M2 | R2 |
| 6 | Layer 1 Shields 2bpp Bitmap | 320×32 bitmap in Bank 1 ($81000) mapped via Window A ($A000-$AFFF) | M2 | R2 |
| 7 | Layer 2 Invaders 4bpp Bitmap | 320×152 bitmap for 55 invaders (3 types, 2 animation frames each) | M2 | R2 |
| 8 | Bus Accelerator Blitting | Fast offscreen-to-VRAM blitting using SRC, DST, COPY_SRC_DST, MODE=0 | M2 | R2 |
| 9 | Layer 3 Starfield & Twinkle | 320×200 4bpp procedural starfield with Palette 3 color cycling | M2 | R2 |
| 10 | Group 0 Melded Player Tank | Sprites 0–3 hardware melded 16×16 composite actor (2X stretch) | M2 | R2 |
| 11 | Group 1 Melded Mystery UFO | Sprites 4–7 hardware melded 16×16 composite actor (2X stretch) | M2 | R2 |
| 12 | Hardware Missile Sprites | Sprites 8–11 for player missile and up to 3 animated invader missiles | M2 | R2 |
| 13 | Custom Artwork & Palettes | Full pixel artwork for invaders, UFO, tank, explosions, font, palettes | M2 | R2 |
| 14 | VCSS Register Architecture | Base address $C000 via Window C, 8 voices, 4 timbres, zero-conflict setup | M3 | R5 |
| 15 | Atmospheric Background Theme | Quiet C-minor arpeggio melody on Voices 0–3 (Timbre 0) | M3 | R5 |
| 16 | 4-Note Descending March | Classic bass march on Voice 4 (Timbre 1) accelerating with formation tempo | M3 | R5 |
| 17 | Player Laser Launch SFX | Hardware EG2 -> Detune pitch sweep on Voice 5 (Timbre 2) | M3 | R5 |
| 18 | Mystery UFO Warble SFX | Continuous frequency modulation via LFO1 on Voice 6 (Timbre 2) | M3 | R5 |
| 19 | Invader & Tank Explosion SFX | Chamberlin filtered LFSR noise + sub-bass rumble on Voice 7 (Timbre 3) | M3 | R5 |
| 20 | 60 Hz Polled Sound Tick | Synchronous `sound_tick` called from VBLANK, zero OS API conflicts | M3 | R5, R6 |
| 21 | One-by-One Invader Stepping | 1 alive invader stepped per frame, natural speedup, edge detection, 8px drop | M4 | R3 |
| 22 | Player Tank Control | Left/Right arrow reading from keyboard matrix ($E0000), bounds checking | M4 | R3 |
| 23 | Player Missile System | Space/Shift firing, 1 active missile limit, vertical movement, bounds | M4 | R3 |
| 24 | Invader Missile System | Up to 3 concurrent animated invader missiles dropped from lowest invaders | M4 | R3 |
| 25 | Player Missile vs Shields | 2bpp bitmap collision detection and crater erosion at $A000 | M4 | R3 |
| 26 | Player Missile vs Invaders | Hitbox collision, invader removal, explosion display, 10/20/30 pts award | M4 | R3 |
| 27 | Player Missile vs Mystery UFO | Hitbox collision, UFO removal, 50/100/150/300 pts mystery award | M4 | R3 |
| 28 | Missile vs Missile Collision | Mid-air collision erasing both player and invader missiles | M4 | R3 |
| 29 | Invader Missile vs Shields | 2bpp bitmap erosion downwards into shields | M4 | R3 |
| 30 | Invader Missile vs Player Tank | Tank destruction, death animation, decrement lives | M4 | R3 |
| 31 | Invader Playfield Infiltration | Invaders erode shields; invaders reaching tank level trigger Game Over | M4 | R3 |
| 32 | Lives & Bonus Tank Logic | 3 starting tanks, bonus tank awarded at 1,500 points | M4 | R3 |
| 33 | Wave Progression & Reset | Advance wave on all 55 killed, start 8px lower, wrap at 5, restore shields | M4 | R3 |
| 34 | Mystery UFO Flying Engine | Periodic appearance, timer driven, flight across top row | M4 | R3 |
| 35 | Hardware Keyboard Matrix Polling | Direct matrix polling at $D086–$D08F, Arrow keys, Space, Shift, ESC | M4 | R3 |
| 36 | High Scores Persistence | Read/write `D:INVSCORE.DAT` (50B format), fallback default WBB #1 | M5 | R4 |
| 37 | Title / High-Score Screen | Top 10 scores display, instructions, blinking credits | M5 | R4 |
| 38 | High Score Table Sorting | Qualification, in-place insertion, top 10 truncation | M5 | R4 |
| 39 | Initial Entry Screen | Direct typing (A-Z, Backspace, Enter) and arcade Left/Right + Fire | M5 | R4 |
| 40 | State Machine Transitions | Title <-> Game <-> Game Over <-> Initials <-> Reload BASIC (ESC) | M5 | R4 |
| 41 | E2E Testing Track Infrastructure | `sim65` harness, C wrappers, mock stubs, `TEST_INFRA.md`, `TEST_READY.md` | M6 | R6 |
| 42 | Unit Tests: Invader Stepping | Comprehensive C test suite for stepping cursor, bounds, speedup, descent | M6 | R6 |
| 43 | Unit Tests: Collisions | Comprehensive C test suite for missile/invader/UFO/tank hitboxes | M6 | R6 |
| 44 | Unit Tests: Shield Erosion | Comprehensive C test suite for 2bpp pixel read and crater writing | M6 | R6 |
| 45 | Unit Tests: Scoring & Waves | Comprehensive C test suite for points, bonus life, wave lowering & wrap | M6 | R6 |
| 46 | Unit Tests: High Scores | Comprehensive C test suite for table reading, sorting, entry state | M6 | R6 |
| 47 | Unit Tests: Sound Sequencer | Comprehensive C test suite for march tempo, SFX timers, pitch tables | M6 | R6 |
| 48 | Simulator Automation Test Suite | Python test script controlling `vc83_sim --automation` and BMP snapshots | M6 | R6 |
| 49 | E2E 100% Pass & Hardening | Full verification of all Tiers 1-5, screenshot validation, victory report | M7 | Final |

---

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| M1 | Build System, Packaging & Skeleton | `Makefile`, `invaders.cfg`, `src/invaders.s`, multi-segment PRG packaging, `sd.img` creation, project skeleton | None | DONE |
| M2 | Graphics Engine & Custom Artwork | VCGA layer setup, custom font & glyphs, 2bpp shields, 4bpp invader bitmaps, starfield palette cycling, melded sprites | M1 | DONE |
| M3 | VCSS Sound Synthesizer & Audio Engine | VCSS patches, sound effects (march, laser, UFO, explosions), quiet theme, frame-polled `sound_tick` | M1 | DONE |
| M4 | Core Gameplay Engine & Collisions | Invader stepping cursor, player tank, missiles, collisions, shield erosion, scoring, wave progression, keyboard polling | M1, M2, M3 | DONE |
| M5 | High Scores & Title Screen | `D:INVSCORE.DAT` persistence, top 10 table, initial entry, Title Screen rendering, state machine | M1, M2, M4 | DONE |
| M6 | E2E Testing Track & Automation Harness | `sim65` C unit tests (6 subsystems), simulator automation runner (`vc83_sim --automation`), `TEST_INFRA.md`, `TEST_READY.md` | M1 | DONE |
| M7 | Final Milestone: E2E Verification & Hardening | Pass 100% E2E tests (Tiers 1-4), Tier 5 adversarial hardening, screenshot verification, victory audit report | M4, M5, M6 | DONE |

---

## Interface Contracts

### 1. Graphics Engine ↔ Core Game Loop (`src/graphics.s`)
- `graphics_init`: Sets up VCGA layers 0–3, active display window (X=40, Y=40, 640×400), loads palettes, generates starfield.
  - Inputs: None. Outputs: VCGA configured, Window A mapped to `$81` (Shields).
- `graphics_update_starfield`: Modulates Palette 3 entries for twinkle effect. Called every 4 frames from VBLANK.
- `blit_invader`: Blits invader animation frame to Layer 2 VRAM using Bus Accelerator.
  - Inputs: `A` = Invader index (0..54), `X` = Frame (0 or 1), `Y` = Erase flag (0=draw, 1=erase).
- `update_player_sprite`: Updates Group 0 root sprite (Sprite 0 at `$D100`) X coordinate.
  - Inputs: `player_x` (16-bit screen X).
- `update_ufo_sprite`: Updates Group 1 root sprite (Sprite 4 at `$D120`) X coordinate and visibility flag.
  - Inputs: `ufo_x` (16-bit screen X), `ufo_active` (0=disabled, 1=visible).
- `update_missile_sprites`: Updates Sprites 8–11 for active player and invader missiles.

### 2. Audio Engine ↔ Game Engine (`src/sound.s`)
- `sound_init`: Initializes VCSS registers, loads 4 timbres, sets up Voice 0–3 (Music), Voice 4 (March), Voice 5 (Laser), Voice 6 (UFO), Voice 7 (Explosions).
  - Inputs: None. Registers: Clobbers A, X, Y.
- `sound_tick`: Called once per 60 Hz frame from VBLANK loop. Advances theme music sequencer, checks SFX timers, handles pitch sweeps and frequency modulation.
  - Inputs: `march_tempo` (timer countdown based on alive invaders).
- SFX Trigger Routines:
  - `sfx_play_march`: Retriggers next note of 4-note descending bass sequence.
  - `sfx_play_laser`: Triggers player missile launch sweep on Voice 5.
  - `sfx_start_ufo` / `sfx_stop_ufo`: Enables/disables continuous UFO warble on Voice 6.
  - `sfx_play_invader_explosion`: Triggers 8-frame noise burst on Voice 7.
  - `sfx_play_tank_explosion`: Triggers 70-frame rumble explosion on Voice 7.

### 3. Shields Subsystem ↔ Missiles & Invaders (`src/shields.s`)
- `shields_init`: Populates initial pristine bunker bitmaps into VRAM `$1000`–`$19FF` (Window A `$A000`–`$A9FF`).
- `shield_check_collision`: Checks if logical coordinate `(X, Y)` overlaps a solid bunker pixel.
  - Inputs: `X_coord` (0..319), `Y_coord` (shield band 136..167).
  - Outputs: `C` flag (1=hit, 0=miss).
- `shield_erode_crater`: Writes a crater pattern of zeros centered at `(X, Y)`.
  - Inputs: `X_coord`, `Y_coord`, `crater_type` (0=player missile upwards crater, 1=invader missile downwards crater).

### 4. High Score Subsystem ↔ Game State (`src/highscore.s`)
- `highscore_load`: Reads `D:INVSCORE.DAT` via OS file API into table buffer at `$0400`. If absent, seeds with default table (`WBB` #1 with 10,000 pts).
- `highscore_save`: Writes table buffer at `$0400` to `D:INVSCORE.DAT` (50 bytes).
- `highscore_check`: Tests if current score qualifies for top 10.
  - Inputs: `score_lo`, `score_hi`. Outputs: `A` = rank (0..9, or $FF if not qualified).
- `highscore_insert`: Inserts new entry (initials + score) at given rank, shifting lower entries down.
