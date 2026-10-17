# Dispatch for M1 Explorer 2: Project Source Tree & Include Structure

**Milestone**: M1 (Build System, Packaging, & Project Skeleton)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2`
**Authoritative Documents & References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read this first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_graphics_1/report.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md`
- `/Users/wboyce/git/vc83computer/submodules/vc83os/os.inc`, `macros.inc`

**Objective**:
Recommend the concrete technical strategy for:
1. `src/invaders.s` structure: single top-level translation unit that `.include`s all game modules without needing `.import`/`.export` across game modules.
2. Include files:
   - `src/config.inc`: System equates, zero page layout ($00-$FF), RAM buffers ($0200-$07FF), display constants, game tuning.
   - `src/os.inc`: OS kernel vectors, file API constants (OPEN_READ, OPEN_WRITE, READ, WRITE, CLOSE), error codes.
   - `src/vcga.inc`: Layer registers ($D000, $D020, $D040, $D060), sprite registers ($D100+), sprite meld mask ($D086).
   - `src/vcss.inc`: VCSS registers ($C000+), voice layout, timbre offsets, modulation matrix registers.
   - `src/accel.inc`: Bus Accelerator zero-page addresses ($04-$1F), modes, copy registers.
3. Stub implementations for all modules so that M1 compiles cleanly with zero assembler warnings/errors:
   - `graphics.s`, `artwork.s`, `sound.s`, `invaders_engine.s`, `player.s`, `missiles.s`, `shields.s`, `collisions.s`, `highscore.s`, `title.s`, `game.s`.

Produce `/Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/report.md` and write `handoff.md`.


## 2026-10-16T17:41:01Z
[Message] sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH
You are m1_explorer_2, a teamwork_preview_explorer investigating Milestone 1 (Project Source Tree & Include Structure).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md.
Produce your report at /Users/wboyce/git/invaders/.agents/teamwork/m1_explorer_2/report.md and write handoff.md.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
