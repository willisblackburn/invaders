# Handoff Report: Simulator Automation Carriage Return Preamble

## 1. Observation
- User requested via follow-up instruction (recorded in `ORIGINAL_REQUEST.md:173-176` and `DISPATCH.md:7-12`):
  > "when running the simulator and entering the EXEC commands, send a few carriage returns first. Sometimes I am typing when the sim window appears and it captures some keypresses."
- Code search across `tests/` identified three simulator automation test scripts sending `EXEC "D:INVADERS.PRG"`:
  1. `tests/sim_e2e_test.py:248-255`
  2. `tests/test_m5_challenger.py:149-154`
  3. `tests/test_m2_graphics_challenger.py:112-120`
- In `tests/sim_e2e_test.py`, lines 248-250 typed `EXEC "D:INVADERS.PRG"` immediately after the initial 1.5s boot sleep without clearing any pre-existing text in the BASIC input buffer:
  ```python
  log("Typing: EXEC \"D:INVADERS.PRG\"")
  command_str = 'EXEC "D:INVADERS.PRG"'
  ```
- In `tests/test_m5_challenger.py`, lines 149-153 sent the `EXEC "D:INVADERS.PRG"` characters without clearing the prompt.
- In `tests/test_m2_graphics_challenger.py`, lines 112-117 typed `EXEC "D:INVADERS.PRG"` without clearing the prompt.

## 2. Logic Chain
1. When `vc83_sim` initializes with an SDL2 window, keyboard focus transitions to the newly opened window. Any keystrokes typed by the user while the simulator window appears are received by the retrocomputer keyboard device driver and echoed onto the BASIC console line (Obs 1).
2. If stray characters are present on the current line when the automation script begins typing `EXEC "D:INVADERS.PRG"`, BASIC fails to recognize the command (e.g. `asdfEXEC "D:INVADERS.PRG"` causes a `SYNTAX ERROR`) and fails to load the game (Obs 1).
3. Sending 3 carriage returns (`send_cmd("keypress return")` or `\r`) with ~0.15s delay before typing `EXEC "D:INVADERS.PRG"` commits and discards any partial command line or stray keypresses in the BASIC interpreter buffer, returning a clean `READY` prompt before the automation script types the executable load command (Obs 1, 2).
4. Updating `tests/sim_e2e_test.py`, `tests/test_m5_challenger.py`, and `tests/test_m2_graphics_challenger.py` uniformly protects all automated simulator test suites against stray keystrokes during boot (Obs 1, 3).

## 3. Caveats
No caveats. All simulator automation scripts in `tests/` have been updated and verified against the live simulator.

## 4. Conclusion
All simulator test scripts now transmit a 3 carriage return preamble with 0.15s inter-keystroke spacing prior to entering `EXEC "D:INVADERS.PRG"`. Both end-to-end and challenger test suites run to completion and pass 100%.

## 5. Verification Method
Independently verify by running:
```bash
python3 tests/sim_e2e_test.py
python3 tests/test_m2_graphics_challenger.py
python3 tests/test_m5_challenger.py
make test
```
Expected output:
- `tests/sim_e2e_test.py`: Outputs `[sim_e2e_test] Clearing prompt with 3 carriage returns...`, executes automation sequence, and prints `=== End-to-End Simulator Automation Test PASSED ===` with exit code 0.
- `tests/test_m2_graphics_challenger.py`: Outputs `[CHALLENGER] Sending 3 carriage returns to clear prompt...` and prints `VERDICT: ALL CRITICAL GRAPHICS SPECIFICATIONS VERIFIED!` with exit code 0.
- `tests/test_m5_challenger.py`: Outputs `[M5_CHALLENGER] Clearing prompt with 3 carriage returns...` and prints `M5 EMPIRICAL CHALLENGER VERDICT: ALL PASS` with exit code 0.
- `make test`: All C unit tests pass with exit code 0.

Invalidation conditions:
- Any test script typing `EXEC "D:INVADERS.PRG"` before sending the 3 carriage return preamble.
- Non-zero exit code or timeout when running any of the verification commands.
