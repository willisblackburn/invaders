# DISPATCH — m2_challenger_1

## Identity
- Role: M2 Empirical Graphics Challenger
- Archetype: teamwork_preview_challenger
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_challenger_1
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Scope
Empirically test and stress-verify Milestone 2 graphics rendering:
1. Boot `vc83_sim` via automation socket using `build/sd.img`.
2. Type `EXEC "D:INVADERS.PRG"` (ensuring sufficient inter-character delay >= 0.12s so no keystrokes are dropped).
3. Capture simulator screenshot frame dumps.
4. Empirically verify:
   - Screen geometry (active 640x400 centered with 40px borders).
   - Starfield twinkle across consecutive frames (verify color changes in Layer 3).
   - HUD text on Layer 0 (check character codes / non-blank).
   - 4 green defensive bunkers on Layer 1.
   - 55 invader formation on Layer 2 (check non-zero pixels at expected invader grid locations).
   - Group 0 melded player tank sprite at bottom center.
5. Record findings in `report.md` and write `handoff.md` with explicit verdict: `APPROVE` or `REJECT`.
6. Notify orchestrator via `send_message`.

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/handoff.md`

## 2026-10-16T19:28:37Z
Received dispatch from acda4d25-0073-4350-be2c-74fb3b33a915.

