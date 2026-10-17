# Progress Log - m5_explorer_remediation

Last visited: 2026-10-16T21:53:30Z

- Initialized BRIEFING.md and DISPATCH.md
- Analyzed m5_auditor_1/report.md, handoff.md, ORIGINAL_REQUEST.md
- Conducted deep dive on clear_l0_rows in src/title.s:
  - Identified stack clobber (pla destroying end_row)
  - Identified loop accumulator clobber (tmp1 overwriting A, writing countdown bytes $4F down to $01)
  - Designed clean 65C02 fix using scratch_byte and ldx #TILE_SPACE / stx DST_DATA_INC
  - Formulated title_clear_l0_rows.patch
- Conducted deep dive on reverse ripple drop order in src/invaders_engine.s:
  - Addressed user playtesting feedback: stepping fleet in reverse order (54 down to 0) ensures lower rows (Row 4) drop before upper rows (Row 0), preventing overwriting lower rows.
  - Implemented cursor decrement (dex), wrap handling when cursor < 0 ($FF) resetting to 54.
  - Resolved altitude check in invaders_check_low using actual invader_pos_y, x of lowest living invader with fallback for headless unit tests.
  - Formulated invaders_engine_reverse_ripple.patch
- Updated unit test strategy in tests/invaders_engine_test.c for reverse-order stepping:
  - Formulated invaders_engine_test_reverse.patch
- Hardened tests/sim_e2e_test.py:
  - Added mode-specific integrity checks (title vs gameplay)
  - Verified row 2 is clean (< 200 px vs 5,108 px during bug)
  - Verified rows 4..23 text (Row 19, Row 21, high score table) is cleanly erased during gameplay
  - Formulated sim_e2e_test_hardening.patch
- Drafting report.md and handoff.md
