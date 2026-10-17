# Dispatch Instructions: m5_challenger_2

## Role
Teamwork Preview Challenger for Milestone 5 Iteration 2 (Empirical Stress Testing).

## Mission
Empirically stress test the fixes in Milestone 5 Iteration 2 under `sim65` and `vc83_sim`.

## Test Scope
1. Unit tests under `sim65 --cpu 65c02`: `make test` across all 8 suites (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`).
2. High score persistence & bounds: check ties, full table (10 items), score formatting.
3. Reverse cursor drop: verify that invaders step 54 down to 0, row 4 drops before row 3, etc.
4. Layer 0 row clearing: verify `clear_l0_rows` writes genuine space characters ($20) without corrupting adjacent rows or writing countdown bytes.

## Background & Inputs
- `ORIGINAL_REQUEST.md`: `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `PROJECT.md`: `/Users/wboyce/git/invaders/PROJECT.md`
- Worker handoff: `/Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md`

## Output Requirements
- Provide an explicit verdict: `APPROVE` or `REJECT`.
- Write report to `report.md` and `handoff.md` in your working directory.
- Notify orchestrator via `send_message`.

## 2026-10-16T22:09:30Z
You are m5_challenger_2, a teamwork_preview_challenger empirically testing Milestone 5 Iteration 2 (Empirical Stress Testing).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md and m5_worker_remediation handoff at /Users/wboyce/git/invaders/.agents/teamwork/m5_worker_remediation/handoff.md.

Empirically test:
1. `make test` across all 8 unit test suites under sim65 (`invaders_engine_test`, `collisions_test`, `shields_test`, `scoring_test`, `sound_test`, `highscore_test`, `m4_adversarial_test`, `m4_stress_test`).
2. Verify high score persistence, ties, bounds, and table sorting.
3. Verify reverse cursor drop order (54 down to 0) in sim65 and formation descent.
4. Verify Layer 0 row clearing writes clean space tiles without clobbering.

Write report to /Users/wboyce/git/invaders/.agents/teamwork/m5_challenger_2/report.md and produce handoff.md with an explicit verdict (APPROVE / REJECT).
When complete, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
