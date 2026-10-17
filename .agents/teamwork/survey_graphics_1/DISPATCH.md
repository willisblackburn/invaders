# Dispatch for Survey Graphics

**Objective**: Survey authoritative sources on VC83 VCGA 2.0 Graphics System, Bus Accelerator, Layers, Palettes, and Hardware Sprites.
**Authoritative Documents to Read**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `/Users/wboyce/git/vc83computer/doc/vcga_2.0_spec.md`
- `/Users/wboyce/git/vc83computer/doc/bus_accel_spec.md`
- `/Users/wboyce/git/vc83computer/doc/vc83_arch.md`
- Any graphics header files or macros in `/Users/wboyce/git/vc83computer/submodules/vc83os`

**Deliverable**:
Produce `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md` detailing:
1. VCGA registers, memory map, layer configuration (Layer 0 40x25 tilemap, Layer 1 2bpp bitmap for shields, Layer 2 4bpp bitmap for invaders, Layer 3 4bpp bitmap for starfield, active area 640x400 @ 2X stretch).
2. Hardware sprite registers, melded sprites (Group 0 Sprites 0-3 for 16x16 tank, Group 1 Sprites 4-7 for 16x16 UFO, missile sprites).
3. Bus Accelerator registers and operations (SRC, DST, COPY_SRC_DST, MUL_A/B/C/MUL_TO_DST, MODE).
4. Palette format and memory locations (Palette RAM `$B0:$0800`, Tile RAM `$A2`/`$A3`), starfield palette cycling.
5. Shield erosion bitmap format (2bpp crater writing and collision reading via CPU window / `BANK_SELECT_A`).
6. Invader bitmap blitting techniques, dimensions, color palettes, offscreen storage.
Write `handoff.md` and report completion back to orchestrator.

## 2026-10-16T17:30:33Z
You are survey_graphics_1, a teamwork_preview_spec_miner investigating the VCGA 2.0 graphics system and bus accelerator for VC83 Space Invaders.
Your working directory is: /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your task assignment at: /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/DISPATCH.md
Also inspect:
- /Users/wboyce/git/vc83computer/doc/vcga_2.0_spec.md
- /Users/wboyce/git/vc83computer/doc/bus_accel_spec.md
- /Users/wboyce/git/vc83computer/doc/vc83_arch.md
- /Users/wboyce/git/vc83computer/submodules/vc83os (macros and includes for VCGA)

Produce your comprehensive report at:
/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md
and write a standard handoff.md in your working directory.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
