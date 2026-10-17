# DISPATCH — m4_auditor_1

## Identity
- Role: M4 Forensic Auditor
- Archetype: teamwork_preview_auditor
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_auditor_1
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Scope
Perform strict forensic integrity auditing of Milestone 4 (Core Gameplay Engine & Collisions):
1. **Assembly Logic Authenticity**:
   - Inspect all 7 modules: `src/invaders_engine.s`, `src/player.s`, `src/missiles.s`, `src/shields.s`, `src/collisions.s`, `src/game.s`, `src/ufo.s`.
   - Verify that all game mechanics (invader cursor, fleet drop/reverse, low altitude check, keyboard matrix polling, laser motion, bomb animation, 2bpp bunker erosion, hitboxes, scoring, UFO flight, wave progression) are implemented with genuine 65C02 assembly logic.
   - Verify absence of dummy facades, hardcoded results, or bypasses.
2. **Build and Test Authenticity**:
   - Run `make clean && make`, verify authentic binary packaging (all 4 segments in `INVADERS.PRG`).
   - Run unit test binaries under `sim65 --cpu 65c02` (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`).
   - Run simulator automation `python3 tests/sim_e2e_test.py` and inspect captured screenshots for genuine visual gameplay.
3. Report `CLEAN` or `INTEGRITY VIOLATION` with full evidence in `report.md` and `handoff.md`.
4. Notify orchestrator via `send_message`.

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay/handoff.md`

## 2026-10-16T20:00:05Z
You are m4_auditor_1, a teamwork_preview_auditor performing forensic integrity verification on Milestone 4 (Core Gameplay Engine & Collisions).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m4_auditor_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m4_auditor_1/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m4_worker_gameplay handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m4_worker_gameplay/handoff.md.

Perform strict forensic integrity auditing:
- Verify genuine 65C02 assembly logic in all 7 modules: src/invaders_engine.s, src/player.s, src/missiles.s, src/shields.s, src/collisions.s, src/game.s, src/ufo.s. Verify absence of dummy stubs or fake returns.
- Verify clean build and authentic 4-segment binary packaging.
- Verify unit tests under sim65 and live simulator execution in vc83_sim via tests/sim_e2e_test.py.
- Report CLEAN or INTEGRITY VIOLATION with full evidence in report.md and handoff.md.
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
