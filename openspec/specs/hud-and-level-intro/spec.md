# hud-and-level-intro Specification

## Purpose

Defines HUD chrome presentation and the timed pre-level banner sequence displayed over a reset playfield before each level begins across VC83 and AC6502.

## Requirements

### Requirement: Omit coin-operated credit counter
The game SHALL NOT display a coin-operated credit label (such as `"CREDIT 00"` or `"CREDITS: 00"`) on the boot screen, Title Screen, Gameplay HUD, Initials Entry screen, or Game Over screen on either platform.

#### Scenario: Title screen omits credit counter
- **WHEN** the game initializes or transitions to the Title Screen
- **THEN** the bottom HUD row contains no `"CREDIT"` or `"CREDITS"` text

#### Scenario: Active gameplay HUD omits credit counter
- **WHEN** active gameplay or a new level initializes and redraws the HUD
- **THEN** the bottom HUD row displays the remaining life count and reserve tank icons on the left while leaving the bottom-right region blank

### Requirement: Pre-level starting configuration and centered level banner
Before each level begins—and before each player's turn resumes in 2-player mode—the game SHALL present the playfield in that player's current configuration (with their living invaders, shields, centered player tank, no active missiles, Mystery UFO, score popups, or explosions, and updated HUD) while displaying a horizontally and vertically centered banner in front of playfield graphics: `"LEVEL {n}"` in 1-player mode, `"PLAYER {p} - LEVEL {n}"` when a player begins a new level in 2-player mode, and `"PLAYER {p}"` when resuming an in-progress level after a turn switch in 2-player mode (where `p` is `1` or `2` and `n` is the 1-based level number).

#### Scenario: Starting Level 1 from the Title Screen
- **WHEN** the player starts a new 1-player game from the Title Screen
- **THEN** the playfield renders in its Level 1 starting configuration and `"LEVEL 1"` is displayed centered on the middle text row in front of the invader formation

#### Scenario: Starting Level 1 in 2-player mode
- **WHEN** a new 2-player game starts from the Title Screen
- **THEN** the playfield renders in Player 1's Level 1 starting configuration and `"PLAYER 1 - LEVEL 1"` is displayed centered on the middle text row in front of the invader formation

#### Scenario: Advancing to the next level after clearing a wave
- **WHEN** the final living invader is destroyed and its explosion finishes
- **THEN** the player tank returns to its centered starting X coordinate, shields and 55 invaders appear in the next level's starting configuration, and `"LEVEL {n}"` (1-player) or `"PLAYER {p} - LEVEL {n}"` (2-player) for the new 1-based level number is displayed horizontally and vertically centered in front of the invader formation on both VC83 and AC6502

#### Scenario: Resuming an in-progress wave after a turn switch in 2-player mode
- **WHEN** a turn switches to a player who already has an in-progress wave
- **THEN** that player's saved invader formation and shields are restored with the tank centered and `"PLAYER {p}"` is displayed centered on the middle text row in front of playfield graphics

### Requirement: 90-frame pre-level countdown before gameplay begins
The game SHALL display the pre-level or turn-start banner for 1500 ms (90 frames at 60 Hz) while holding gameplay inactive—preventing invader stepping, invader march audio triggers, player tank movement or firing, and Mystery UFO updates—and SHALL erase the banner and begin active play once the 90-frame timer expires.

#### Scenario: Playfield and march audio remain inactive during countdown
- **WHEN** fewer than 90 frames have elapsed since a pre-level or turn-start banner appeared and the player holds movement or fire inputs
- **THEN** the banner remains visible, the player tank does not move or fire, the invader formation does not step, no invader march notes trigger, and the Mystery UFO does not advance

#### Scenario: Banner clears and active gameplay begins after 90 frames
- **WHEN** the 90th frame of the pre-level or turn-start display completes
- **THEN** the banner is removed from the screen (restoring underlying playfield visibility) and normal player control, invader stepping, march audio, and UFO spawning begin on the following frame

#### Scenario: Player aborts to Title Screen during pre-level countdown
- **WHEN** the player presses Escape while a pre-level or turn-start banner is displayed
- **THEN** the countdown cancels cleanly and the screen transitions to the Title Screen with no leftover banner text or foreground tile attributes

### Requirement: Dual-player score display in top HUD
The top HUD SHALL display Player 1's score beneath `SCORE<1>`, the session high score beneath `HI-SCORE`, and Player 2's score beneath `SCORE<2>`. Scoring by the active player SHALL update only that player's score column and `HI-SCORE` (when exceeded), while keeping the other player's score visible.

#### Scenario: Player 2 scoring updates SCORE<2> without altering SCORE<1>
- **WHEN** Player 2 destroys an invader or Mystery UFO during a 2-player game
- **THEN** `SCORE<2>` updates immediately with Player 2's new score, `HI-SCORE` updates if Player 2's score exceeds it, and `SCORE<1>` remains unchanged

#### Scenario: Single-player mode displays Player 1 score in SCORE<1> and zeros in SCORE<2>
- **WHEN** a 1-player game is active
- **THEN** `SCORE<1>` displays Player 1's score and `SCORE<2>` displays `0000`
