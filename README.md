# VC83 Invaders (`INVADERS.PRG`)

A classic arcade alien-invasion game written in 65C02 assembly (`ca65`/`ld65`) for the **VC83** retrocomputer, using the **VCGA** 4-layer graphics controller, the **VC83 Bus Accelerator**, and the **VCSS** 8-voice sound synthesizer.

---

## Controls

| Key | Action |
| :--- | :--- |
| **Left / Right Arrow** | Move tank left / right (or select letter on High Score entry screen) |
| **Space** or **Shift** | Start game / Fire missile / Confirm letter |
| **A–Z**, **Backspace**, **Enter** | Direct keyboard entry on the High Score initials screen |
| **ESC** (during gameplay) | Return to Title / High Score screen |
| **ESC** (on Title screen) | Exit back to VC83 BASIC (`EXEC "A:BASIC.PRG"`) |

---

## Required Tools

- **cc65 Toolchain** (`ca65`, `ld65`, `cl65`, `sim65`) — 65C02 assembler, linker, C compiler, and simulator for unit tests:
  ```sh
  brew install cc65
  ```
- **mtools** (`mformat`, `mcopy`) — builds the bootable FAT32 SD card image (`build/sd.img`):
  ```sh
  brew install mtools
  ```
- **Python 3** (`python3`, standard library only) — converts indexed-color PNG assets, generates the default high-score file, and packs the multi-segment `INVADERS.PRG` binary.
- **VC83 Simulator** (`vc83_sim`) — located at `/Users/wboyce/git/vc83computer/simulator/build/vc83_sim`.

---

## Building and Running

### Build the Executable and SD Image

```sh
make
```

This produces:
- `build/INVADERS.PRG` — multi-segment VC83 executable (`Code` + `Tile RAM` + `Palette RAM`).
- `build/INVSCORE.DAT` — initial 50-byte high-score table (`WBB` at #1 with 10,000 points).
- `build/sd.img` — 64 MB FAT32 SD card image containing `INVADERS.PRG` and `INVSCORE.DAT`.

### Run in the VC83 Simulator

Launch `vc83_sim` with the generated SD card image:

```sh
/Users/wboyce/git/vc83computer/simulator/build/vc83_sim --sd build/sd.img
```

At the VC83 BASIC `Ready` prompt, type:

```basic
EXEC "D:INVADERS.PRG"
```

### Run Automated Tests

1. **`sim65` Unit Test Suites** (10 C + 65C02 test suites covering invader stepping, collisions, shield erosion, scoring, sound state, and high-score persistence):
   ```sh
   make test
   ```
2. **End-to-End Simulator Automation Test** (boots `vc83_sim` via TCP automation port, runs `EXEC "D:INVADERS.PRG"`, verifies the Title Screen and active gameplay screenshots):
   ```sh
   make sim-test
   ```

---

## Technical Details

### 1. Memory Map & Multi-Segment Executable Format

`build/INVADERS.PRG` uses the VC83 OS `EXEC` multi-segment loader format (`"VC83"` magic + 16-bit entry point + `[2B offset][1B segment][2B length][payload]` records) packed by `tools/pack_prg.py`:

| Segment | Bus Address | Size | Description |
| :--- | :--- | :--- | :--- |
| **Segment 0** | `$00:$0800` (`$00800`) | ~10.8 KB | 65C02 game code and read-only tables (`invaders.bin`) |
| **Segment 1** | `$A2:$0000` (`$A2000`) | 4,096 B | Custom 4bpp arcade font & HUD tiles (Tile RAM 0, tiles `0..127`) |
| **Segment 2** | `$A3:$0000` (`$A3000`) | 4,096 B | Hardware sprite tiles for Tank, UFO, & Missiles (Tile RAM 1, tiles `128..255`) |
| **Segment 3** | `$B0:$0800` (`$B0800`) | 2,048 B | VCGA Palettes 0–3 (4 × 256 RGB555 entries) |

At runtime, the CPU's 4 KB memory windows (`BANK_SELECT_A..D` at zero page `$00..$03`) are mapped as:
- **Window A (`$A000–$AFFF`, bank `$81`)**: Layer 1 Shields 2bpp VRAM (`$81000–$819FF`) for direct CPU pixel collision reads and crater erosion.
- **Window C (`$C000–$CFFF`, bank `$C0`)**: VCSS sound synthesizer registers (`$C0000`).
- **Window D (`$D000–$DFFF`, bank `$B0` or `$E0`)**: VCGA graphics registers & palettes (`$B0000`) and hardware keyboard matrix/FIFO registers (`$E0080`).

### 2. VCGA 4-Layer Graphics & Palette Architecture

All four VCGA layers are framed in a centered `640×400` active window (`X = 40, Y = 40` on the `720×480` display) with 2× horizontal and vertical pixel stretch (`320×200` logical coordinate space):

| Layer / Group | Mode & Depth | Logical Region | VRAM Offset | Palette | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Layer 0 (Top)** | Tilemap (4bpp) | `320×200` (`40×25` tiles) | `$0000` (`2,000` B) | **Palette 0** (`0..15`) | HUD score/lives, Title screen, High-Score table |
| **Layer 1** | Bitmap (2bpp) | `320×32` (`Y = 144..175`) | `$1000` (`2,560` B) | **Palette 1** (`0..3`) | 4 destructible green bunkers (`24×16` px each) |
| **Layer 2** | Bitmap (4bpp) | `320×152` (`Y = 28..179`) | `$2000` (`24,320` B) | **Palette 2** (`0..15`) | 55-invader fleet (`11×5`) and 3-frame explosions |
| **Layer 3 (Bottom)** | Bitmap (4bpp) | `320×200` (`Y = 0..199`) | `$8000` (`32,000` B) | **Palette 1** (`16..31`, `L_COLOR_SHIFT = 16`) | Procedural twinkling starfield |
| **Sprites 0–3** | Melded `16×16` (4bpp) | `Y = 184` | Tile `128..131` | **Palette 3** (`0..15`) | Player tank (Group 0) |
| **Sprites 4–7** | Melded `16×16` (4bpp) | `Y = 12` | Tile `132..135` | **Palette 3** (`0..15`) | Mystery UFO (Group 1) |
| **Sprites 8–11** | `8×8` (4bpp) | Dynamic | Tile `136..145` | **Palette 3** (`0..15`) | Player laser (`8`) & 3 animated invader bombs (`9–11`) |

### 3. Bus Accelerator Blitting (`COPY_SRC_DST` & `MUL_TO_DST`)

Like the original arcade hardware, only **one living invader is stepped per 60 Hz frame** (scanning bottom-to-top, right-to-left, skipping destroyed invaders so the formation naturally accelerates as invaders are eliminated). Each step moves the invader horizontally by **3 logical pixels** (`INVADER_STEP_PX = 3`), alternating between even (byte-aligned, `DST_FRAC = 0`) and odd (nibble-shifted, `DST_FRAC = 4`) pixel alignments in the 4bpp Layer 2 bitmap.

`blit_invader` in `src/graphics.s` uses the VC83 Bus Accelerator's 24-bit block-copy barrel shifter (`COPY_SRC_DST` at `$15`) and hardware multiplier (`MUL_A/B/C` + `MUL_TO_DST` at `$1F`) to blit both alignments with a **single unified loop**:
- `MUL_A` holds the scanline index, `MUL_B` holds the 160-byte stride, and `MUL_C` holds `$2000 + (X >> 1)`.
- At the start of each scanline, `sta MUL_TO_DST` loads the row's starting byte address into `DST_ADDR` and automatically arms `DST_MASK` for the first byte (`$00` when `d = 0`, `$F0` when `d = 4`).
- Each row executes 1 unconditional priming read (`bit COPY_SRC_DST`) followed by 7 byte transfers (`D0` under the auto-armed first-byte mask, 5 unmasked middle bytes `D1..D5`, and a 7th trailing byte `D6` under mask `$FF >> d`, which is `$FF`—a no-op write—when `d = 0`, and `$0F` when `d = 4`).
- At the end of the row, `SRC_ADDR` steps back by 2 bytes (`6 - 8 = -2`) and `inc MUL_A` advances to the next scanline.

### 4. Editing Artwork (`assets/*.png`)

The invader bitmaps, tank/UFO sprites, and their 16-color palettes are stored as standard 8-bit indexed-color PNG files in `assets/`:

- **`assets/invaders.png` (`12×72` px, 16-color indexed PNG -> Palette 2)**:
  Contains 9 vertically stacked `12×8` frames (color index `0` is transparent):
  - `Y = 0..7`, `8..15`: Top-row Squid (Frame 0, Frame 1)
  - `Y = 16..23`, `24..31`: Middle-row Crab (Frame 0, Frame 1)
  - `Y = 32..39`, `40..47`: Bottom-row Octopus (Frame 0, Frame 1)
  - `Y = 48..55`, `56..63`, `64..71`: Invader Explosion (Frames 0, 1, 2)
- **`assets/sprites.png` (`16×32` px, 16-color indexed PNG -> Palette 3)**:
  Contains 2 vertically stacked `16×16` sprites (color index `0` is transparent):
  - `Y = 0..15`: Player Tank (`16×16`)
  - `Y = 16..31`: Mystery UFO (`16×16`)

During `make`, `tools/generate_assets.py` reads the pixel indices and `PLTE` RGB tables from both PNGs and generates `build/assets/invaders_bitmaps.inc`, `build/assets/tiles.bin`, and `build/assets/palettes.bin`.

### 5. VCSS Sound Architecture

`src/sound.s` drives all 8 voices and 4 timbres of the VCSS synthesizer at 60 Hz:
- **Timbre 0 (Voices 0–2)**: Background atmospheric theme music (triangle + sine waves with LFO vibrato).
- **Timbre 1 (Voice 3)**: Classic 4-note descending sawtooth bass march, tempo-locked to the number of surviving invaders.
- **Timbre 2 (Voices 4 & 6)**: Square-wave synth effects for the pitch-swept player laser (Voice 4) and continuous LFO-modulated Mystery UFO warble (Voice 6).
- **Timbre 3 (Voices 5 & 7)**: Dual-voice explosions combining a downward-swept low-pass filtered noise burst (Voice 5) with a sub-bass triangle body transient (Voice 7).

---

## Project Layout

```text
.
├── Makefile                # Top-level build, packaging, disk image, and test rules
├── invaders.cfg            # ld65 linker configuration ($0800 entry point)
├── assets/
│   ├── invaders.png        # Editable 12x72 16-color indexed PNG (Invaders & Explosions, Palette 2)
│   └── sprites.png         # Editable 16x32 16-color indexed PNG (Player Tank & UFO, Palette 3)
├── src/
│   ├── invaders.s          # Master translation unit & zero-page / BSS allocations
│   ├── config.inc          # Game constants, coordinates, and tuning parameters
│   ├── accel.inc           # VC83 Bus Accelerator register definitions ($04-$1F)
│   ├── vcga.inc            # VCGA layer, sprite, and palette register definitions
│   ├── vcss.inc            # VCSS voice and timbre register definitions
│   ├── os.inc              # VC83 OS syscall and I/O definitions
│   ├── artwork.s           # Palettes, bunker template, and included invader bitmaps
│   ├── graphics.s          # VCGA layer/sprite setup, starfield, and Bus Accelerator blitter
│   ├── invaders_engine.s   # One-by-one invader stepping, edge reversal, and descent
│   ├── player.s            # Hardware keyboard polling and player tank state machine
│   ├── missiles.s          # Player laser and 3-slot invader missile movement/spawning
│   ├── shields.s           # 2bpp bunker initialization, pixel collision, and crater erosion
│   ├── collisions.s        # Hitbox and bitmap collision detection, scoring, and bonus life
│   ├── sound.s             # VCSS patches, SFX state machines, and theme music sequencer
│   ├── highscore.s         # D:INVSCORE.DAT persistence, sorting, and table management
│   ├── title.s             # Title screen, HUD rendering, and high-score initial entry
│   └── game.s              # 60 Hz VBLANK main loop and state machine
├── tools/
│   ├── generate_assets.py  # Converts assets/*.png and builds font.bin, tiles.bin, palettes.bin
│   ├── generate_score_dat.py # Generates default 50-byte INVSCORE.DAT
│   └── pack_prg.py         # Packs code, tiles, and palettes into multi-segment INVADERS.PRG
└── tests/
    ├── Makefile            # sim65 unit test build & runner
    ├── invaders_tests.s    # Test harness translation unit
    ├── c_wrappers.s        # C-to-assembly fastcall wrappers
    ├── *_test.c            # C unit test suites executed under sim65
    └── sim_e2e_test.py     # End-to-end vc83_sim automation test
```
