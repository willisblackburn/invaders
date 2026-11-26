# Proposal

## Why

VC83 Invaders currently supports only keyboard input on VC83 and single-player gameplay on both VC83 and AC6502, even though the HUD already displays `SCORE<1>` and `SCORE<2>` and both target platforms provide two hardware joystick ports. Adding VC83 Atari joystick GPIO support and classic alternating 2-player mode enables authentic two-player arcade play with either keyboard or each player's dedicated joystick.

## What Changes

- **VC83 Joystick GPIO Input**: Poll VC83 Joystick 1 (`$E0A00`) and Joystick 2 (`$E0B00`) via `GPIO_DATA_IN` (offset `+$11`), decoding active-low Atari joystick signals (bit 0 = Up, bit 1 = Down, bit 2 = Left, bit 3 = Right, bit 4 = Fire) alongside the VC83 keyboard matrix.
- **Per-Player Input Routing (VC83 & AC6502)**: Route `hal_read_input` so active gameplay and player-specific initials entry combine keyboard input with only the currently active player's joystick (Player 1 -> Joystick 1, Player 2 -> Joystick 2). Update AC6502's `hal_read_input` (which currently ORs both joysticks together) to enforce the same per-player routing.
- **Title Screen 1P / 2P Selection**: Add a `1 PLAYER` / `2 PLAYERS` mode selector on the Title Screen toggleable via Left/Right (keyboard or Joystick 1) or `1`/`2` keys, and startable via Space, Enter, or Fire.
- **Alternating 2-Player Mode**: Maintain independent per-player state in 2-player mode—score (`SCORE<1>` / `SCORE<2>`), lives, bonus life flag, level/wave, invader formation, and destructible shield bunkers—swapping turns after a player's 70-tick tank destruction sequence completes whenever the other player has remaining lives.
- **2-Player Turn Banner & HUD**: Display `"PLAYER 1"` / `"PLAYER 2"` turn identification in the pre-turn / pre-level banner during 2-player games, update `SCORE<1>` or `SCORE<2>` for the active player, and keep both players' scores visible in the top HUD.
- **2-Player End-of-Game & High Scores**: End the match only when both players have 0 lives remaining, then evaluate both players' scores for Top-10 qualification and prompt sequentially for initials (identifying Player 1 or Player 2) using keyboard or that player's joystick.

## Capabilities

### New Capabilities
- `joystick-input`: Hardware Atari joystick polling on VC83 (`$E0A00` / `$E0B00`, active-low GPIO), per-player joystick + keyboard input routing across VC83 and AC6502, and joystick navigation on Title, Gameplay, Initials Entry, and Game Over screens.
- `two-player-mode`: Title screen 1P/2P mode selection, isolated per-player game state (scores, lives, levels, invader formations, shields), alternating turn transitions, and 2-player end-of-game high-score qualification and initials entry.

### Modified Capabilities
- `hud-and-level-intro`: Display active player score in `SCORE<1>` or `SCORE<2>`, retain both scores in the top HUD, and include player identification in the 90-frame pre-turn / pre-level banner during 2-player games.
- `player-destruction-flow`: In 2-player mode, after a player's 70-tick tank explosion completes, alternate to the other player if they still have lives instead of immediately respawning the same player or ending the game; transition to Initials Entry / Game Over only when all players have 0 lives remaining.

## Impact

- **Core Engine (`src/`)**: `state.inc`, `hal.inc`, `game.s`, `title.s`, `player.s`, `invaders_engine.s`, `shields.s`, `highscore.s`, `collisions.s`.
- **VC83 HAL (`src/vc83/`)**: `os.inc` / `vcga.inc` (joystick GPIO register constants at `$DA11` / `$DB11`), `io.s` (`hal_read_input` active-player joystick polling + keyboard).
- **AC6502 HAL (`src/ac6502/`)**: `io.s` (`hal_read_input` per-player joystick port selection instead of ORing Port A and Port B together).
- **Tests (`tests/`)**: New C unit tests for 2-player state isolation, turn switching, and dual high-score qualification; updated `c_wrappers.s`, `test.h`, and E2E test verification (`sim_e2e_test.py`, `ac6502_e2e_test.py`).
- **Simulator Dependency**: `vc83_sim` currently initializes `joy1` and `joy2` `IoPortDevice` `gpio_in` to `0x0000` (all active-low bits asserted); `vc83_sim` must idle joystick GPIO inputs high (`0xFFFF`) for active-low hardware parity in E2E simulation.
