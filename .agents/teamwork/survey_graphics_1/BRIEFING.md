# BRIEFING — 2026-10-16T17:38:00Z

## Mission
Survey and document the authoritative specification for the VC83 VCGA 2.0 graphics system and Bus Accelerator for Space Invaders.

## 🔒 My Identity
- Archetype: specification_miner
- Roles: teamwork_preview_spec_miner
- Working directory: /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1
- Original parent: acda4d25-0073-4350-be2c-74fb3b33a915
- Milestone: survey

## 🔒 Key Constraints
- Read-only miner: do NOT implement game code or change source repositories.
- Probe authoritative specifications thoroughly and extract registers, memory maps, modes, and timings.
- Keep agent files strictly inside `.agents/teamwork/survey_graphics_1`.
- Never place source code, tests, or data files in `.agents/teamwork/`.

## Current Parent
- Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915
- Updated: not yet

## Task Summary
- **What to build**: Investigation and documentation of VCGA 2.0 graphics architecture, layer configuration, hardware sprites, Bus Accelerator registers/ops, palette format/locations, shield erosion mechanics, and invader blitting techniques.
- **Success criteria**: Comprehensive `report.md` covering all 6 dispatch areas, standard 5-component `handoff.md`, and completion message sent to parent orchestrator.
- **Interface contracts**: Hardware specifications in `/Users/wboyce/git/vc83computer/doc/`, headers in `vc83os`.
- **Code layout**: N/A for miner; reports placed in `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/`.

## Key Decisions Made
- Prioritized authoritative hardware specification files (`vcga.md`, `bus_accelerator.md`, `block_diagram_changes.md`), RTL (`wb_vcga_control.v`), and simulator implementation (`simulator/src/main.cpp`).
- Documented remapped 20-bit address space: VRAM at `$80000`, Tile RAM at `$A0000`, VCGA control at `$B0000`, Palette RAM at `$B0800`.
- Outlined precise 4-layer VRAM layout totaling 59,880 bytes (fits in 64KB VRAM).
- Confirmed zero-overhead shield collision access via CPU Window A (`BANK_SELECT_A = $81`).
- Confirmed composite 2x2 sprite melding for Group 0 (Tank) and Group 1 (UFO).
- Confirmed byte-aligned $\pm 2$ pixel invader movement eliminating runtime sub-byte shifting.

## Artifact Index
- /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md — Comprehensive survey report on VCGA 2.0 & Bus Accelerator
- /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/handoff.md — Standard 5-component handoff report
- /Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/progress.md — Liveness heartbeat and progress log
