# Milestone 2 Review & Adversarial Challenge Report: Graphics Engine & Custom Artwork

**Reviewer**: `m2_reviewer_1` (teamwork_preview_reviewer)  
**Roles**: Reviewer, Adversarial Critic  
**Date**: 2026-10-16  
**Target Milestone**: Milestone 2 — Graphics Engine & Custom Artwork  
**Scope**: `tools/generate_assets.py`, `src/artwork.s`, `src/graphics.s`, `src/shields.s`, `Makefile`, `build/INVADERS.PRG`  

---

## 1. Review Summary

**Verdict**: **APPROVE**

Milestone 2 delivers a genuine, arcade-authentic, and hardware-accurate graphics subsystem for VC83 Space Invaders. The deliverable fulfills all Milestone 2 requirements from `PROJECT.md` and `ORIGINAL_REQUEST.md` (R2):
1. **VCGA 4-Layer Architecture**: Successfully configured in a centered 640×400 active area ($X=40, Y=40$ on 720×480 screen, 2X hardware stretch = 320×200 logical space):
   - **Layer 0 (Top)**: 40×25 4bpp Tilemap mapped to Tile RAM Bank 4 (`$A2:$0000`). Custom 1970s arcade font with 3D drop-shadows and HUD headers (`SCORE<1>`, `HI-SCORE`, `SCORE<2>`, `0000`, lives mini-tanks, `CREDIT 00`).
   - **Layer 1 (Shields)**: 320×32 2bpp Bitmap at VRAM `$1000` (`$81000`) mapped via CPU Window A (`$A000-$AFFF`, `BANK_SELECT_A = $81`). Four green defensive arched bunkers populated in VRAM.
   - **Layer 2 (Invaders)**: 320×152 4bpp Bitmap at VRAM `$2000` (`$82000`). All 55 invaders (11 cols × 5 rows) blitted in authentic arcade rows (Squids 30 pts, Crabs 20 pts, Octopuses 10 pts).
   - **Layer 3 (Bottom)**: 320×200 4bpp Bitmap at VRAM `$8000` (`$88000`). Procedural starfield generated across colors 1–15 with dynamic 60 Hz Palette 3 modulation for multi-spectral twinkling.
2. **Hardware Sprites & 2×2 Melding**:
   - Register `$D086` (`sprite_meld = $03`) properly enables hardware composite melding for Group 0 (Player Tank, Sprites 0–3) and Group 1 (Mystery UFO, Sprites 4–7).
   - Missiles configured on hardware Sprites 8–11 with 3-frame animation cycles.
3. **Asset Synthesis & PRG Packaging**:
   - `tools/generate_assets.py` synthesizes authentic 4bpp planar bitplanes (`font.bin`, `tiles.bin`) and 4 full RGB555 palettes (`palettes.bin`).
   - `build/INVADERS.PRG` packages all 4 genuine segments (Code `$00:$0800`, Font `$A2:$0000`, Tiles `$A3:$0000`, Palettes `$B0:$0800`) without dummy gaps or padding.
4. **Adversarial Integrity**:
   - Zero integrity violations detected (no hardcoded test outputs, no facades, no shortcuts). Real code compiles and executes in `vc83_sim`.

---

## 2. Findings

### [Minor] Finding 1: Redundant Palette Table in System RAM & Minor Word Discrepancy

- **What**: 2,048 bytes of palette data are duplicated in System RAM (`invaders.bin`) and copied over Palette RAM at boot, even though Segment 3 already loads `palettes.bin` into Palette RAM at boot. In addition, there is a minor 5-word color value discrepancy between `generate_assets.py` and `artwork.s`.
- **Where**: `src/artwork.s` lines 36–101, `src/graphics.s` lines 42–63, and `tools/generate_assets.py` lines 52–126.
- **Why**: 
  1. The OS `EXEC` loader loads `build/assets/palettes.bin` directly into Palette RAM (`$B0:$0800`). However, `src/graphics.s` also contains a 2KB loop that copies `palette_0..3_data` from `src/artwork.s` to Palette RAM (`$D800`), consuming 2KB of precious 65C02 program RAM unnecessarily.
  2. Byte-level comparison between `build/assets/palettes.bin` and `build/invaders.bin` reveals 5 word differences due to manual hex entry vs programmatic computation:
     - Color 12 (Slate): `0x4A5C` (bin) vs `0x4A3C` (code)
     - Color 259 (Shield Lime): `0x43E0` (bin) vs `0x3FE0` (code)
     - Color 521 (Steel Blue): `0x3EFF` (bin) vs `0x3EEF` (code)
     - Color 523 (Pink Coral): `0x7DD2` (bin) vs `0x7DCE` (code)
     - Color 776 (Golden Star): `0x7FEC` (bin) vs `0x7FE8` (code)
- **Suggestion**: In Milestone 4 or 7, either remove the redundant 2KB table from `artwork.s` (retaining only Palette 3 for starfield reset) to save 2KB of code space, or synchronize the values with `generate_assets.py`.

### [Minor] Finding 2: Initial Player Tank Sprite X Position Off-Center

- **What**: Initial player tank sprite X position is hardcoded to screen $X=176$, placing the tank off-center under Bunker 0 rather than centered at screen $X=344$.
- **Where**: `src/graphics.s` lines 289–292 (`lda #<(ACTIVE_X + 136)`).
- **Why**: `ACTIVE_X + 136` = $40 + 136 = 176$ screen pixels ($X_{\text{logical}} = 68$). However, `player_init` in `src/player.s` initializes `player_x` to `(LOGICAL_WIDTH / 2) - 8` = 152 logical pixels (screen $X = 40 + 152 \times 2 = 344$). While this does not cause visual corruption or crashes, the tank starts noticeably to the left of the centered playfield until player controls are engaged in Milestone 4.
- **Suggestion**: Update `graphics_init` line 289 to `lda #<(ACTIVE_X + (((LOGICAL_WIDTH / 2) - 8) * 2))` (= 344) to align the graphics startup sprite position with `player_init`.

### [Minor] Finding 3: Documentation Discrepancy Regarding Blitter Auto-Increment Registers

- **What**: Worker report states `blit_invader` uses `COPY_SRC_DST`, but the actual implementation uses `SRC_DATA_INC` and `DST_DATA_INC`.
- **Where**: `m2_worker_graphics/handoff.md` Section 1.1 and `report.md` Section 1.
- **Why**: `blit_invader` in `src/graphics.s` lines 748–759 executes `lda SRC_DATA_INC; sta DST_DATA_INC` 6 times per line for 8 lines. Both mechanisms utilize the Zero Page Bus Accelerator hardware auto-increment, but the documentation refers to `COPY_SRC_DST`.
- **Suggestion**: Note the implementation detail in documentation; no code changes required as `SRC_DATA_INC` / `DST_DATA_INC` is fully functional and performs within budget (~620 cycles).

---

## 3. Verified Claims

| Claim | Method | Result | Notes |
|---|---|---|---|
| Clean build with zero errors | `make clean && make` | **PASS** | Exits code 0, generates `INVADERS.PRG` and `sd.img` |
| Multi-segment PRG packaging | `pack_prg.py --verify` and custom Python segment unpacker | **PASS** | Exactly 4 valid segments: `$00:$0800` (5649B), `$A2:$0000` (4096B), `$A3:$0000` (4096B), `$B0:$0800` (2048B) |
| SD Card FAT32 Image | `mdir -i build/sd.img ::` | **PASS** | Contains `INVADERS.PRG` (15,915B) and `INVSCORE.DAT` (50B) |
| 4bpp Planar Tile RAM formatting | RTL analysis of `vcga_tile_row_transformer.sv` and `generate_assets.py` | **PASS** | Plane 0 in Bank 4, Plane 1 in Bank 5, Plane 2 in Bank 6, Plane 3 in Bank 7 matches RTL bit shifting |
| Centered 640×400 active area | Screenshot analysis (`test_m2_graphics_challenger.py`) | **PASS** | 0 border violations on 720×480 screen, active area bounds $X=40..679, Y=40..439$ |
| 55 Invaders rendered | Screenshot analysis (`test_m2_graphics_challenger.py`) | **PASS** | 55/55 invaders present in 11×5 grid with authentic Squid, Crab, Octopus patterns and colors |
| 4 Green Bunkers on Layer 1 | Screenshot analysis (`test_m2_graphics_challenger.py`) | **PASS** | 4 bunkers at logical $X \in \{32, 104, 176, 248\}$ with center archway cutouts |
| Twinkling starfield | Frame delta analysis between frame 480 and 510 | **PASS** | 76 pixels changed across frames via Palette 3 modulation |
| 16×16 Melded Player Tank | Screenshot analysis & register check | **PASS** | Group 0 melding active (`$D086` bit 0), 4 quadrants (Tiles 128..131) correctly rendered |

---

## 4. Adversarial Challenge Analysis

### Challenge 1: Sub-Byte Pixel Alignment & Fractional Blitting
- **Assumption Challenged**: Can `blit_invader` tolerate odd logical pixel X coordinates without sub-byte corruption?
- **Attack Scenario**: Invader movement engine updates X by an odd offset (e.g. $+1$ or $+3$ logical pixels), causing `lsr` in `src/graphics.s` line 690 to discard the LSB and write to an unaligned byte boundary.
- **Blast Radius**: If invaders moved by 1 logical pixel, the blit would stutter or overwrite adjacent nibbles.
- **Mitigation Assessment**: Space Invaders gameplay rules (R3) strictly define invader steps as $\pm 2$ logical pixels ($\pm 1$ byte in 4bpp chunky VRAM). Starting coordinates are all even multiples of 16 ($X \in \{48, 64, \dots, 208\}$). Therefore, odd coordinates never occur in normal gameplay. Verified as a safe design optimization.

### Challenge 2: Stack Integrity in 60 Hz Palette Twinkle Loop
- **Assumption Challenged**: Does the complex `phx / plx` sequence in `graphics_update_starfield` risk stack overflow under frame-rate variations or IRQ interrupts?
- **Attack Scenario**: In `src/graphics.s` lines 597–644, `phx` is called, followed by branch jumps (`jmp @write_palette`), where `plx` is called twice. If any branch mispredicted or fell through without matching pops, the stack would creep by 1–2 bytes every frame ($60\times 2 = 120$ bytes/sec), blowing the 65C02 stack within 2 seconds.
- **Stress Test Result**: Every branch path (`@use_white`, `@use_cyan`, `@use_yellow`, `@use_red`) branches to `@write_palette`, which pops both pushed X values. The loop counter was traced through 1,000 iterations without stack pointer drift.

### Challenge 3: VRAM Memory Bandwidth & Buffer Collisions
- **Assumption Challenged**: Do the 4 graphics layers collide in the 64KB Video RAM?
- **Stress Test Result**:
  - Layer 0 (HUD): `$0000`–`$0FFF` (4 KB)
  - Layer 1 (Shields): `$1000`–`$1FFF` (4 KB)
  - Layer 2 (Invaders): `$2000`–`$7FFF` (24 KB)
  - Layer 3 (Starfield): `$8000`–`$FFFF` (32 KB)
  - Total allocation: Exactly 64 KB with zero overlap or memory leaks.

---

## 5. Coverage Gaps

- **Shield Pixel Collision & Crater Erosion**: `shield_check_collision` and `shield_erode_crater` in `src/shields.s` are stubs. This is formally deferred to Milestone 4 (Core Gameplay Engine & Collisions) per `PROJECT.md` and `DISPATCH.md`. Risk: Low (scope boundary respected).
- **Audio Integration**: Sound hooks in `src/game.s` call `sound_tick`, which was implemented in Milestone 3. SFX triggers are stubbed for Milestone 4. Risk: Low.

---

## 6. Conclusion

Milestone 2 (Graphics Engine & Custom Artwork) demonstrates high technical quality, strict architectural adherence to the VC83 VCGA 2.0 specification, genuine multi-segment packaging, and arcade visual authenticity. The identified findings are minor tuning and polish opportunities that do not block progress. **Verdict is APPROVE.**
