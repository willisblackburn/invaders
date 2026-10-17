# Dispatch for Survey Sound

**Objective**: Survey authoritative sources on VC83 VCSS Sound Synthesizer, Patch Programming, Registers, Voice architecture, and Music/SFX composition.
**Authoritative Documents to Read**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `/Users/wboyce/git/vc83computer/doc/vcss_overview.md`
- `/Users/wboyce/git/vc83computer/doc/vcss_calc.md`
- `/Users/wboyce/git/vc83computer/doc/vcss_synth.md`
- `/Users/wboyce/git/vc83computer/doc/vcss_patch_guide.md`
- Google Doc specification cached locally at: `/Users/wboyce/.gemini/antigravity/brain/8b0e996b-28b8-486b-92a4-2b5bb0fec0e1/.system_generated/steps/144/content.md` (or online URL if needed)
- Any audio code/examples in `vc83computer` or `vc83os`.

**Deliverable**:
Produce `/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md` detailing:
1. VCSS register map, base addresses, voice registers (8 voices, 4 timbres), waveform types, envelope generators, filters.
2. Pitch calculation formula, register values, tuning, volume control.
3. Sound effects design for Space Invaders:
   - 4-note descending bass invader march (frequencies, tempo synchronization, dynamic speedup)
   - Player missile launch (pitch-swept laser)
   - Mystery UFO warble (continuous frequency modulation)
   - Invader explosion and player tank explosion (noise generator + low frequency boom)
4. Background theme music design (quiet, atmospheric melody running alongside SFX without voice collision).
5. 65C02 playback engine architecture: interrupt-driven vs frame-polled music/SFX sequencer, register write sequences.
Write `handoff.md` and report completion back to orchestrator.


## 2026-10-16T17:30:33Z
You are survey_sound_1, a teamwork_preview_spec_miner investigating the VCSS sound synthesizer system for VC83 Space Invaders.
Your working directory is: /Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your task assignment at: /Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/DISPATCH.md
Acquire a thorough understanding of the VCSS system by reading:
- /Users/wboyce/git/vc83computer/doc/vcss_overview.md
- /Users/wboyce/git/vc83computer/doc/vcss_calc.md
- /Users/wboyce/git/vc83computer/doc/vcss_synth.md
- /Users/wboyce/git/vc83computer/doc/vcss_patch_guide.md
- Google Doc specification cached locally at: /Users/wboyce/.gemini/antigravity/brain/8b0e996b-28b8-486b-92a4-2b5bb0fec0e1/.system_generated/steps/144/content.md (or URL: https://docs.google.com/document/d/11UQX7AcoosHXDxEi8jCxpoHl6dGf7vzrjYu_xTEKlew/export?format=txt)

Produce your comprehensive report at:
/Users/wboyce/git/invaders/.agents/teamwork/survey_sound_1/report.md
and write a standard handoff.md in your working directory.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
