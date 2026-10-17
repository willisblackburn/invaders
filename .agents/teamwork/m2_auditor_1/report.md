# Forensic Audit Report: Milestone 2 (Graphics Engine & Custom Artwork)

**Auditor**: `m2_auditor_1` (teamwork_preview_auditor: critic, specialist, auditor)  
**Target**: Milestone 2 — Graphics Engine & Custom Artwork for VC83 Space Invaders (`INVADERS.PRG`)  
**Profile**: General Project  
**Integrity Mode**: Demo Mode (from `ORIGINAL_REQUEST.md`)  
**Verdict**: **CLEAN**  

---

## 1. Executive Summary

A comprehensive, adversarial forensic integrity audit was conducted on all Milestone 2 deliverables:
1. `tools/generate_assets.py` (Custom 4bpp arcade font, hardware sprite bitplanes, RGB555 palettes)
2. `build/assets/font.bin` (4,096 bytes), `tiles.bin` (4,096 bytes), `palettes.bin` (2,048 bytes)
3. `src/graphics.s`, `src/shields.s`, `src/artwork.s`, `src/invaders.s` (VCGA 4-layer engine, 2bpp bunker shields, Bus Accelerator blitting)
4. `build/INVADERS.PRG` (15,915-byte multi-segment executable) and `build/sd.img` (64MB FAT32 disk image)
5. Runtime behavioral verification via `vc83_sim` automation socket (`8390`), keystroke injection (`EXEC "D:INVADERS.PRG"` with delay $\ge 0.12\text{s}$), and pixel-level forensic frame analysis of rendered BMP screenshots.

Every check passed completely and independently. No hardcoded test results, facade implementations, or fabricated verification artifacts were detected. The work product is certified **CLEAN**.

---

## 2. Phase 1: Mode-Agnostic Source & Binary Investigation

### 2.1 Asset Generation Authenticity (`tools/generate_assets.py`)
- **Binary Sizes & Entropy**:
  - `build/assets/font.bin`: Exactly 4,096 bytes. Shannon entropy: 2.158 bits/byte. 1,045 non-zero bytes spanning bitplanes 0 & 1 (Bank 4 and Bank 5).
  - `build/assets/tiles.bin`: Exactly 4,096 bytes. Shannon entropy: 0.959 bits/byte. 424 non-zero bytes spanning bitplanes 2 & 3 (Bank 6 and Bank 7).
  - `build/assets/palettes.bin`: Exactly 2,048 bytes (1,024 16-bit little-endian words). Verified all 1,024 words have bit 15 = 0, complying strictly with 15-bit RGB555 specification.
- **Glyph & Sprite Pixel Decoding**:
  - Reconstructed 4bpp tile pixels across all 4 bitplane banks (`$A2000`, `$A2800`, `$A3000`, `$A3800`):
    - Tile `0x41` (`'A'`): Verified foreground pixels (Color 1, white) and offset $(+1, +1)$ 3D drop-shadow pixels (Color 7, dark gray).
    - Tile `0x10` (Mini-tank lives icon): Verified barrel tip (Color 1), green body (Color 3), and shadow base (Color 7).
    - Tiles `128..131` (16×16 Melded Player Tank): Verified complete 16×16 chassis with white cannon tip, cyan barrel shaft, lime cupola highlights, green body, and steel blue treads with white wheels.
    - Tiles `132..135` (16×16 Melded Mystery UFO): Verified saucer shape with red hull, magenta dome, yellow/cyan porthole lights, and orange thrusters.
    - Tile `136` (Player Missile) and Tiles `137..145` (Invader Rolling, Plunger, and Squiggly missiles): Verified multi-frame animated sprites.
- **Palette Verification**:
  - Palette 0 (HUD & Font): Color 1 = `$7FFF` (White), Color 3 = `$03E0` (Green), Color 7 = `$2108` (Dark Gray).
  - Palette 1 (Shields 2bpp): Color 0 = `$0000`, Color 1 = `$01C0` (Dark Green Shadow), Color 2 = `$03E0` (Arcade Green), Color 3 = `$3FE0` (Lime Highlight).
  - Palette 2 (Invaders & Sprites): Color 2 = `$7C00` (Red UFO), Color 3 = `$03E0` (Green Tank/Octopus), Color 5 = `$7FE0` (Yellow Crab), Color 7 = `$7C1F` (Magenta Squid), Color 9 = `$3EEF` (Steel Blue Treads).
  - Palette 3 (Starfield): Verified 15 distinct celestial star colors.

### 2.2 Multi-Segment Executable Inspection (`build/INVADERS.PRG`)
- Inspected `build/INVADERS.PRG` (15,915 bytes) using `tools/pack_prg.py --inspect`:
  ```
  Magic:       VC83
  Entry Point: $0800
  Segments:
    [0] Bus $00:$0800 (phys $00800) len= 5649 ($1611) -> Game code & static data
    [1] Bus $A2:$0000 (phys $A2000) len= 4096 ($1000) -> Tile RAM Banks 4 & 5 (font.bin)
    [2] Bus $A3:$0000 (phys $A3000) len= 4096 ($1000) -> Tile RAM Banks 6 & 7 (tiles.bin)
    [3] Bus $B0:$0800 (phys $B0800) len= 2048 ($0800) -> Palette RAM Palettes 0..3 (palettes.bin)
  Total payload: 4 segments, 100% valid OS EXEC structure.
  ```
- **Payload Identity**:
  - Segment 1 payload matches `build/assets/font.bin` byte-for-byte.
  - Segment 2 payload matches `build/assets/tiles.bin` byte-for-byte.
  - Segment 3 payload matches `build/assets/palettes.bin` byte-for-byte.
  - Segment 0 machine code begins with authentic 65C02 initialization opcodes: `78 D8 A2 FF 9A` (`SEI`, `CLD`, `LDX #$FF`, `TXS`).

### 2.3 FAT32 Disk Image (`build/sd.img`)
- Disk size: Exactly 67,108,864 bytes (64MB).
- Validated FAT32 directory table:
  - `INVADERS.PRG`: 15,915 bytes.
  - `INVSCORE.DAT`: 50 bytes.
- Seed verification: `INVSCORE.DAT` bytes 0..4 contain `57 42 42 10 27` (`WBB` initials with score `10000` little-endian).

---

## 3. Phase 2: Runtime & Behavioral Verification via `vc83_sim`

### 3.1 Live Simulator Execution
- Simulator was launched with:
  `vc83_sim --sd build/sd.img --automation 8390 --screenshot-dir .../screenshots --screenshot-interval 15 --no-audio`
- Connected to automation TCP socket: `ping` $\to$ `pong`.
- Waited 1.5 seconds for OS / BASIC prompt.
- Injected `EXEC "D:INVADERS.PRG"` with a character delay of **0.15s** (strictly satisfying the dispatch constraint $\ge 0.12\text{s}$).
- Injected `enter` keypress and waited 4.0 seconds for execution.
- Captured 40 frame screenshots.

### 3.2 Pixel-Level Forensic Frame Analysis
Inspected `frame_600.bmp` (720×480, 24bpp, 1,036,854 bytes):

1. **Display Window Margins**:
   - Screen bounds outside active area ($X < 40$ or $X \ge 680$ or $Y < 40$ or $Y \ge 440$) are 100% pure black (`0, 0, 0`).
2. **Layer 0 (HUD & Text)**:
   - Rows $Y \in [40, 60]$ contain 2,536 pure white pixels (`#FFFFFF`) and 1,364 dark gray drop-shadow pixels (`#424242`).
   - String contents display `SCORE<1>`, `HI-SCORE`, `SCORE<2>`, and `0000`.
   - Row 24 ($Y \in [424, 440]$) displays lives counter with 176 arcade green pixels representing mini-tank icons.
3. **Layer 2 (Invader Fleet)**:
   - Rows $Y \in [100, 230]$ contain:
     - Row 0 (Squids): 1,408 magenta pixels (`#FF00FF`)
     - Rows 1–2 (Crabs): 2,732 yellow pixels (`#FFFF00`)
     - Rows 3–4 (Octopuses): 1,672 green pixels (`#00FF00`)
     - White eyes: 264 pure white pixels across the fleet
   - **Spatial Grid Check**: Verified all 55 individual invader bounding boxes ($11\times 5$ grid at column stride 32 screen pixels and row stride 32 screen pixels). All 55/55 invaders are intact and rendered at their exact spatial coordinates.
4. **Layer 1 (Defensive Bunkers)**:
   - All 4 bunkers verified at screen $Y \in [328, 380]$:
     - Bunker 0 ($X \in [104, 152]$): 960 green pixels, 64 shadow pixels, 224 hollow arch cutout pixels.
     - Bunker 1 ($X \in [248, 296]$): 960 green pixels, 64 shadow pixels, 224 hollow arch cutout pixels.
     - Bunker 2 ($X \in [392, 440]$): 960 green pixels, 64 shadow pixels, 224 hollow arch cutout pixels.
     - Bunker 3 ($X \in [536, 584]$): 960 green pixels, 64 shadow pixels, 224 hollow arch cutout pixels.
5. **Hardware Sprites (Group 0 Player Tank)**:
   - Sized 16×16 at 2X stretch (32×32 screen pixels) rendered at $X \in [176, 208]$, $Y \in [408, 440]$:
     - Cannon tip: 28 white pixels
     - Barrel shaft: 16 cyan pixels
     - Hull & chassis: 392 arcade green pixels
     - Treads & wheels: 172 steel blue pixels (`123, 189, 123`) and white pins
6. **Layer 3 (Twinkling Starfield)**:
   - Background contains 5,308 multi-colored star pixels scattered across non-invader space.
   - **Twinkle Modulation**: Comparing `frame_450.bmp` and `frame_600.bmp` revealed 252 star pixels dynamically changing color/brightness, confirming `graphics_update_starfield` is actively running in real-time.

---

## 4. Adversarial Review & Findings

### Finding 1 (Informational for M6 / Testing Track): GNU Make 3.81 `.PHONY` Pattern Rule in `tests/Makefile`
- **Observation**: Running `make test` invokes `make -C tests test`, which outputs `make[1]: Nothing to be done for 'test'`.
- **Root Cause**: `tests/Makefile` declares `.PHONY: ... $(addprefix run_, $(TESTS))`. Under macOS default GNU Make 3.81, pattern rules (such as `run_%: $(BUILD_TESTS_DIR)/%`) are not applied to targets explicitly listed as `.PHONY`. Consequently, GNU Make considers targets `run_*` satisfied without executing their recipes.
- **Impact**: Does not affect Milestone 2 (Graphics Engine & Artwork). Unit test harness is an M6 deliverable currently in progress.
- **Recommendation**: In `tests/Makefile`, remove `$(addprefix run_, $(TESTS))` from `.PHONY`, or write an explicit loop/target rule for running test binaries.

---

## 5. Integrity Forensics Checklist

| Check | Requirement | Result | Evidence |
|---|---|:---:|---|
| 1 | Asset Synthesis Logic | PASS | `tools/generate_assets.py` algorithmically constructs glyphs, planar bitplanes, and RGB555 words. |
| 2 | Non-Dummy Asset Binaries | PASS | `font.bin` (1045 non-zero bytes), `tiles.bin` (424 non-zero bytes), `palettes.bin` (1024 15-bit words). |
| 3 | Genuine Assembly Implementation | PASS | `src/graphics.s`, `src/shields.s`, `src/artwork.s` contain complete 65C02 routines, Bus Accelerator registers, and VCGA setups. |
| 4 | Multi-Segment PRG Packaging | PASS | `build/INVADERS.PRG` contains 4 segments mapping to Banks $00, $A2, $A3, $B0. |
| 5 | Clean Build From Scratch | PASS | `make clean && make` succeeds with 0 errors. |
| 6 | Live Simulator Execution | PASS | `vc83_sim` boots `INVADERS.PRG` via automation socket with character delay 0.15s. |
| 7 | Pixel Analysis: HUD & 3D Font | PASS | 2,536 white pixels, 1,364 shadow pixels, 176 green lives pixels. |
| 8 | Pixel Analysis: 55 Invaders | PASS | 55/55 distinct invaders detected in magenta (Squids), yellow (Crabs), green (Octopuses). |
| 9 | Pixel Analysis: 4 Bunkers | PASS | 4 identical pristine bunkers with hollow archway cutouts in Layer 1 VRAM. |
| 10 | Pixel Analysis: Melded Tank | PASS | Group 0 composite sprite verified at screen Y=408..440. |
| 11 | Pixel Analysis: Starfield | PASS | 5,308 celestial pixels with 252 pixels actively modulating between frames. |
| 12 | Demo Mode Constraints | PASS | No hardcoded test mocks, facades, or external tool delegations. |

**Final Verdict**: **CLEAN**
