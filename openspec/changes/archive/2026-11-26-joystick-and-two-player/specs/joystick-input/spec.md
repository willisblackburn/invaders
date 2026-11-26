# Spec Delta: joystick-input

## Purpose

Defines Atari-compatible hardware joystick polling on VC83, active-player joystick and keyboard input routing across VC83 and AC6502, and joystick navigation across all game screens.

## ADDED Requirements

### Requirement: VC83 Atari joystick GPIO polling
On VC83, the platform input layer SHALL poll the active player's Atari joystick from the memory-mapped GPIO input register (`GPIO_DATA_IN`, offset `+$11`) at `$E0A00` (Joystick 1, CPU `$DA11` in I/O bank `$E0`) or `$E0B00` (Joystick 2, CPU `$DB11` in I/O bank `$E0`), decoding active-low (`0` = pressed, `1` = released) signals in standard Atari pin order: bit 0 = Up, bit 1 = Down, bit 2 = Left (`INPUT_LEFT`), bit 3 = Right (`INPUT_RIGHT`), and bit 4 = Fire (`INPUT_FIRE`).

#### Scenario: Joystick 1 left, right, and fire map to normalized input flags
- **WHEN** Player 1 is active on VC83 and `$E0A11` reads active-low bit 2 (`0`), bit 3 (`0`), or bit 4 (`0`)
- **THEN** `hal_read_input` sets `INPUT_LEFT`, `INPUT_RIGHT`, or `INPUT_FIRE` respectively in the returned bitmask

#### Scenario: Joystick 2 inputs map when Player 2 is active
- **WHEN** Player 2 is active on VC83 and `$E0B11` reads active-low bit 2 (`0`), bit 3 (`0`), or bit 4 (`0`)
- **THEN** `hal_read_input` sets `INPUT_LEFT`, `INPUT_RIGHT`, or `INPUT_FIRE` respectively in the returned bitmask

#### Scenario: Released joystick pins produce no spurious inputs
- **WHEN** all active-low joystick bits in `GPIO_DATA_IN` are high (`1`) and no keyboard keys are pressed
- **THEN** `hal_read_input` returns `$00`

### Requirement: Active-player joystick and keyboard input routing
During active gameplay and player-attributed Initials Entry on both VC83 and AC6502, `hal_read_input` SHALL combine keyboard input with only the joystick corresponding to the active player (Joystick 1 for Player 1, Joystick 2 for Player 2) and SHALL ignore inputs from the inactive player's joystick.

#### Scenario: Player 1 turn accepts keyboard and Joystick 1 only
- **WHEN** Player 1 is active in gameplay on VC83 or AC6502
- **THEN** keyboard controls and Joystick 1 move and fire the tank, while deflections or fire presses on Joystick 2 have no effect

#### Scenario: Player 2 turn accepts keyboard and Joystick 2 only
- **WHEN** Player 2 is active in gameplay on VC83 or AC6502
- **THEN** keyboard controls and Joystick 2 move and fire the tank, while deflections or fire presses on Joystick 1 have no effect

### Requirement: Joystick navigation on UI screens
The game SHALL allow players to navigate and confirm UI screens using either keyboard or joystick input: Joystick 1 on the Title Screen and Game Over screen, and the qualifying player's joystick on the Initials Entry screen.

#### Scenario: Title screen mode toggle and game start via Joystick 1
- **WHEN** the game is on the Title Screen and the user deflects Joystick 1 Left or Right
- **THEN** the player-count selector toggles between 1-player and 2-player mode, and pressing Joystick 1 Fire starts the game in the selected mode

#### Scenario: Initials entry via the qualifying player's joystick
- **WHEN** Player 2 qualifies for the high-score table and the Initials Entry screen is active
- **THEN** Joystick 2 Left/Right cycles the active initial letter (`A`–`Z`) and Joystick 2 Fire confirms each character, while keyboard input also remains active

#### Scenario: Game Over screen dismissal via joystick
- **WHEN** the Game Over screen is displayed and debounce has elapsed
- **THEN** pressing Fire on Joystick 1 (or Space/ESC on keyboard) returns to the Title Screen
