# Dispatch for M2 Graphics Worker: Graphics Engine & Custom Artwork Implementation

**Milestone**: M2 (Graphics Engine & Custom Artwork)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics`
**Authoritative References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md`
- `/Users/wboyce/git/vc83computer/doc/vcga_2.0_spec.md`
- `/Users/wboyce/git/vc83computer/doc/bus_accel_spec.md`

**Exclusive Write Ownership**:
- `src/graphics.s`
- `src/artwork.s`
- `tools/generate_assets.py` (if generating binary assets)
- `build/assets/` generation rules in `Makefile` (collaborating via cleanly defined targets)

**Tasks & Deliverables**:
1. **Custom Artwork & Assets**:
   - Custom 4bpp 1970s arcade font & glyphs in `build/assets/font.bin` (4,096 bytes for Tile RAM Bank 4 `$A2:$0000`). Include shaded numbers, uppercase letters, punctuation, and game icons (mini-tank icon tile for remaining lives at bottom HUD, invader icons, UFO icon). Do not use the default OS font.
   - 4bpp Invader bitmaps: 55 invaders (11 columns × 5 rows, 3 types: Top/Squid 30pts, Middle/Crab 20pts, Bottom/Octopus 10pts, with 2 animation frames each, 15 colors + transparent 0).
   - 4bpp Hardware sprite patterns: 16×16 player tank (melded Group 0, Sprites 0–3), 16×16 mystery UFO (melded Group 1, Sprites 4–7), missile sprites. Stored in `build/assets/tiles.bin` (4,096 bytes for Tile RAM Bank 5 `$A3:$0000`).
   - Palette data: 512 bytes (or 2KB) in `build/assets/palettes.bin` for Palette RAM `$B0:$0800` (Palette 0: HUD font/lives; Palette 1: 2bpp Shields; Palette 2: 4bpp Invaders & Sprites; Palette 3: Starfield).
   - Update `Makefile` so building PRG packages these genuine artwork binaries.
2. **VCGA 4-Layer Graphics Engine (`src/graphics.s`)**:
   - Implement `graphics_init`:
     - Centered 640×400 active display area (`X=40, Y=40` on 720×480 screen, 2X stretch = 320×200 logical space).
     - Layer 0 (Top): 40×25 tilemap (4bpp), Tile Bank `$A2`. Clear HUD tilemap, display initial headers.
     - Layer 1 (Shields): 320×32 bitmap (2bpp) at VRAM `$1000` (`$81000`), Window A mapped to `$81`. Populate initial 4 bunker shapes.
     - Layer 2 (Invaders): 320×152 bitmap (4bpp) at VRAM `$2000` (`$82000`). Clear playfield.
     - Layer 3 (Bottom): 320×200 bitmap (4bpp) at VRAM `$8000` (`$88000`). Procedural starfield generation across colors 1–15.
     - Hardware sprites: Set `$D086` (`sprite_meld = $03`) for Group 0 (Tank) and Group 1 (UFO) composite 16×16 melding. Configure root Sprites 0 and 4, and missile Sprites 8–11.
   - Implement `graphics_update_starfield`: Modulates Palette 3 color entries for twinkling star animation.
   - Implement `blit_invader`: Blit invader animation frames (16x16 screen / 12x8 logical) to Layer 2 VRAM using Zero Page Bus Accelerator (`COPY_SRC_DST`, `SRC_ADDR`, `DST_ADDR`, `MODE = 0`). Because 2 logical pixels = 1 byte in 4bpp, invader movement is permanently byte-aligned.
   - Implement `update_player_sprite`, `update_ufo_sprite`, `update_missile_sprites`.
3. Build and verify: `make clean && make`, verify `build/INVADERS.PRG` packages genuine artwork segments and `build/sd.img` is updated.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Produce report at `/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/report.md` and write `handoff.md`.

## 2026-10-16T18:54:52Z
[Message] timestamp=2026-10-16T18:54:52Z sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH content=You are m2_worker_graphics, a dedicated teamwork_preview_worker implementing Milestone 2 (Graphics Engine & Custom Artwork).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and survey report: /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md.
Implement custom artwork (4bpp arcade font, 55 invader bitmaps with 2 frames each, melded tank & UFO sprites, missile sprites, palettes) and the full VCGA 4-layer engine in src/graphics.s.
Run `make clean && make`, verify build/INVADERS.PRG packages genuine artwork and build/sd.img is updated.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/report.md and produce handoff.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When done, message orchestrator (acda4d25-0073-4350-be2c-74fb3b33a915).
