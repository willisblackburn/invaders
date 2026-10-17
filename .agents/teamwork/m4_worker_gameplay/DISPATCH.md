# DISPATCH — m4_worker_gameplay

## Identity
- Role: M4 Gameplay & Collisions Worker
- Archetype: teamwork_preview_worker
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Exclusive Write Ownership
Implement Milestone 4: Core Gameplay Engine & Collisions for VC83 Space Invaders (`INVADERS.PRG`).

Exclusive Write Ownership:
- `src/invaders_engine.s`
- `src/player.s`
- `src/missiles.s`
- `src/shields.s` (crater erosion and shield collision routines)
- `src/collisions.s`
- `src/game.s`
- `src/ufo.s`

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/vc83computer/doc/vc83_arch.md`
- `/Users/wboyce/git/vc83computer/doc/vcga_spec.md`
- `/Users/wboyce/git/vc83computer/doc/io_subsystem.md`
- `/Users/wboyce/git/invaders/src/vcga.inc`
- `/Users/wboyce/git/invaders/src/vcss.inc`
- `/Users/wboyce/git/invaders/src/sound.s`

## Core Requirements to Implement
1. **Invader Stepping Cursor (`src/invaders_engine.s`)**:
   - 1 alive invader updated per frame (60 Hz), cycling bottom-to-top, left-to-right across 55 invaders.
   - When reaching edge (logical X <= 16 or X >= 292), drop fleet 8px and reverse direction.
   - If lowest invader reaches tank altitude (Y >= 176), trigger Game Over.
   - Blit invader using `blit_invader` in `src/graphics.s`.
2. **Player Tank Control (`src/player.s`)**:
   - Read keyboard matrix at `$E0000` via Window D (`$D000`–`$DFFF`):
     - Left Arrow: bit 0 of `$D08C`
     - Right Arrow: bit 2 of `$D08C`
     - Space (Fire): bit 5 of `$D08B`
   - Clamp position to $X \in [16, 288]$, update Group 0 composite hardware sprite.
3. **Missiles Engine (`src/missiles.s`)**:
   - Player missile: max 1 active, moves up 4px/frame.
   - Invader missiles: up to 3 concurrent (rolling, plunger, squiggly), moves down 2px/frame with animated 4-frame rotating glyphs.
4. **Shield Erosion (`src/shields.s`)**:
   - Window A ($A000) mapped to `$81` (Layer 1 VRAM).
   - Check non-zero 2bpp pixel under missile tip.
   - Carve 3x4 crater (player missile) or 4x4 crater (invader missile) by zeroing pixels in VRAM.
5. **Collision Detection (`src/collisions.s`)**:
   - Player missile vs invaders (10/20/30 pts, explosion glyph, sound voice 7 noise).
   - Player missile vs UFO (50/100/150/300 pts, sound trigger).
   - Player missile vs invader missile (destroy both).
   - Invader missile vs player tank (death explosion 70 frames, lives decrement, sound voice 7 rumble).
6. **Game State & Wave Progression (`src/game.s`)**:
   - 3 lives starting, bonus life at 1,500 pts.
   - Wave advance on 55 dead: lower fleet by 8px, restore pristine shields, wrap after wave 5.
7. **Mystery UFO (`src/ufo.s`)**:
   - Periodic flight across top row ($Y=16$), trigger VCSS Voice 6 warble.

Run `make clean && make`. Verify clean build with zero warnings.
Write report to `report.md` and produce `handoff.md`.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).

## 2026-10-16T19:41:23Z
You are m4_worker_gameplay, a dedicated teamwork_preview_worker implementing Milestone 4 (Core Gameplay Engine & Collisions).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md.

Exclusive write ownership:
- src/invaders_engine.s
- src/player.s
- src/missiles.s
- src/shields.s
- src/collisions.s
- src/game.s
- src/ufo.s
