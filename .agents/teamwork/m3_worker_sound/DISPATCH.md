# Dispatch for M3 Sound Worker: VCSS Synthesizer & Audio Engine Implementation

**Milestone**: M3 (VCSS Sound Synthesizer & Audio Engine)
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/m3_worker_sound`
**Authoritative References**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (Read first!)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md` (Thoroughly study this report!)
- `/Users/wboyce/git/vc83computer/doc/vcss_*.md`
- Cached VCSS Google Doc: `/Users/wboyce/.gemini/antigravity/brain/8b0e996b-28b8-486b-92a4-2b5bb0fec0e1/.system_generated/steps/144/content.md`

**Exclusive Write Ownership**:
- `src/sound.s`
- `src/vcss.inc`

**Tasks & Deliverables**:
1. **VCSS Register Definitions (`src/vcss.inc`)**:
   - Ensure all base offsets, voice offsets, timbre offsets, modulation matrix registers, and note tuning lookup tables match `survey_sound_1/report.md`.
2. **Audio Architecture (`src/sound.s`)**:
   - Collision-Free Voice & Timbre Setup:
     - Voices 0–3: Background Theme Music (Timbre 0)
     - Voice 4: 4-note descending bass Invader March (Timbre 1)
     - Voice 5: Player Laser Launch SFX (Timbre 2)
     - Voice 6: Mystery UFO Continuous Warble SFX (Timbre 2)
     - Voice 7: Invader & Tank Explosions (Timbre 3)
   - Implement `sound_init`:
     - Load 4 timbres into VCSS ($C080–$C0FF via Window C).
     - Configure modulation matrix:
       - Slot 1 (Laser): Source 4 (EG2) -> Destination 13 (Osc1 Detune) with depth +110 (hardware pitch sweep).
       - Slot 2 (UFO): Source 5 (Global LFO1) -> Destination 13 (Osc1 Detune) with depth +70 (hardware warble).
     - Initialize voice registers (assign timbres, panning, envelopes).
   - Implement `sound_tick`:
     - 60 Hz frame-polled routine called from VBLANK loop.
     - Advances background theme music sequencer (quiet, minimalist C-minor arpeggio).
     - Handles march tempo countdown timer (dynamic tempo based on `invaders_alive_cnt`).
     - Manages explosion timer (8-frame noise for invader, 70-frame rumble for tank).
   - Implement SFX Triggers:
     - `sfx_play_march`: Plays next note of 4-note descending sequence (318, 300, 283, 267).
     - `sfx_play_laser`: Triggers Voice 5 velocity 127 for hardware pitch-swept laser.
     - `sfx_start_ufo` / `sfx_stop_ufo`: Enables/disables Voice 6 for continuous LFO1 warble.
     - `sfx_play_invader_explosion`: Triggers Voice 7 for 8-frame filtered noise burst.
     - `sfx_play_tank_explosion`: Triggers Voice 7 for 70-frame low-frequency boom.
3. Build and verify: `make clean && make`, verify zero errors.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Produce report at `/Users/wboyce/git/invaders/.agents/teamwork/m3_worker_sound/report.md` and write `handoff.md`.


## 2026-10-16T18:54:52Z
You are m3_worker_sound, a dedicated teamwork_preview_worker implementing Milestone 3 (VCSS Sound Synthesizer & Audio Engine).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m3_worker_sound
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions: /Users/wboyce/git/invaders/.agents/teamwork/m3_worker_sound/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and survey report: /Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md.
Acquire a thorough understanding of the VCSS system from the survey report and documentation.
Implement collision-free VCSS audio in src/sound.s:
- 4 timbres loaded into VCSS
- Voices 0-3: Quiet atmospheric C-minor theme melody
- Voice 4: 4-note descending bass invader march with tempo acceleration
- Voice 5: Player laser launch pitch sweep (hardware EG2 -> Detune mod)
- Voice 6: Mystery UFO warble (hardware LFO1 -> Detune mod)
- Voice 7: Invader explosion (8-frame noise) and tank explosion (70-frame boom)
- 60 Hz frame-polled sound_tick
Run `make clean && make`, verify zero errors.
Write report to /Users/wboyce/git/invaders/.agents/teamwork/m3_worker_sound/report.md and produce handoff.md.
