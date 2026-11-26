# Spec Delta: two-player-mode

## Purpose

Defines 1-player and 2-player mode selection, isolated per-player game state, alternating turn progression, and two-player end-of-game high-score qualification across VC83 and AC6502.

## ADDED Requirements

### Requirement: Title screen player count selection
The Title Screen SHALL display a player-count selector (`1 PLAYER` / `2 PLAYERS`) defaulting to 1-player mode on boot. The user SHALL be able to toggle between 1-player and 2-player mode using Left/Right (keyboard or Joystick 1) or directly select with the `1` and `2` keys, and start the game in the selected mode using Space, Enter, or Joystick 1 Fire.

#### Scenario: Default mode is 1-player on boot
- **WHEN** the game boots to the Title Screen and the user presses Space or Joystick 1 Fire without changing the selector
- **THEN** a 1-player game begins with Player 1 active

#### Scenario: Selecting 2-player mode before starting
- **WHEN** the user selects `2 PLAYERS` via Left/Right or the `2` key on the Title Screen and presses Space, Enter, or Joystick 1 Fire
- **THEN** a 2-player game begins with both Player 1 and Player 2 initialized to Level 1, 3 lives, score `00000`, pristine shields, and a full 55-invader formation, and Player 1 takes the first turn

### Requirement: Independent per-player gameplay state
In 2-player mode, Player 1 and Player 2 SHALL each maintain completely independent game state—score, remaining lives, 1,500-point bonus-life award flag, level and wave number, 55-invader formation (alive flags, coordinates, direction, and step cadence), and 4-bunker destructible shield state. Switching turns SHALL save the outgoing player's state and restore the incoming player's state and playfield visuals without leaking progress or damage between players.

#### Scenario: Player 2 starts with a fresh wave and shields after Player 1 plays
- **WHEN** Player 1 destroys invaders, erodes shields, and earns points before losing a life in a 2-player game
- **THEN** when Player 2's first turn begins, Player 2 sees Level 1 with all 55 invaders alive, 4 intact shields, 3 lives, and `SCORE<2>` at `00000`, while `SCORE<1>` preserves Player 1's score

#### Scenario: Returning to Player 1 restores Player 1's exact wave and shield state
- **WHEN** Player 2 subsequently loses a life and play returns to Player 1
- **THEN** Player 1 resumes on their previous level with the exact remaining invaders, formation position, shield craters, lives, and score from the end of Player 1's prior turn

### Requirement: Two-player end-of-game high-score qualification
In 2-player mode, the match SHALL end only when both Player 1 and Player 2 have 0 lives remaining. Upon match end, the game SHALL evaluate Player 1's final score and Player 2's final score sequentially against the Top-10 high-score table, prompting for initials for each qualifying player (identifying `"PLAYER 1"` or `"PLAYER 2"` on screen) and persisting each qualifying entry to `INVSCORE.DAT`. If neither player qualifies, the game SHALL display the Game Over screen.

#### Scenario: Both players qualify for the high-score table
- **WHEN** a 2-player match ends and both Player 1 and Player 2 have scores exceeding the 10th-place high score
- **THEN** the game prompts Player 1 for initials first, inserts and saves Player 1's entry, then re-checks and prompts Player 2 for initials, inserts and saves Player 2's entry, and returns to the Title Screen

#### Scenario: Only Player 2 qualifies for the high-score table
- **WHEN** a 2-player match ends and Player 1 does not qualify while Player 2 does qualify
- **THEN** the game skips Player 1 initials entry, prompts Player 2 for initials (accepting keyboard or Joystick 2), inserts and saves Player 2's entry, and returns to the Title Screen

#### Scenario: Neither player qualifies for the high-score table
- **WHEN** a 2-player match ends and neither player's score exceeds the 10th-place high score
- **THEN** the game transitions directly to the Game Over screen
