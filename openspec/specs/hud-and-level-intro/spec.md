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
Before each level begins, the game SHALL present the screen in the level's starting configuration—with all 55 invaders at that level's starting altitude, 4 intact shields, the player tank centered at its starting X position, no active missiles, Mystery UFO, score popups, or explosions, and updated HUD—while displaying `"LEVEL {n}"` (where `n` is the 1-based level number) centered on screen in front of playfield graphics.

#### Scenario: Starting Level 1 from the Title Screen
- **WHEN** the player starts a new game from the Title Screen
- **THEN** the playfield renders in its Level 1 starting configuration and `"LEVEL 1"` is displayed centered on the middle text row in front of the invader formation

#### Scenario: Advancing to the next level after clearing a wave
- **WHEN** the final living invader is destroyed and its explosion finishes
- **THEN** the player tank returns to its centered starting X coordinate, shields and 55 invaders appear in the next level's starting configuration, and `"LEVEL {n}"` for the new 1-based level number is displayed horizontally and vertically centered in front of the invader formation on both VC83 and AC6502

### Requirement: 90-frame pre-level countdown before gameplay begins
The game SHALL display the `"LEVEL {n}"` banner for 1500 ms (90 frames at 60 Hz) while holding gameplay inactive—preventing invader stepping, invader march audio triggers, player tank movement or firing, and Mystery UFO updates—and SHALL erase the `"LEVEL {n}"` banner and begin active play once the 90-frame timer expires.

#### Scenario: Playfield and march audio remain inactive during countdown
- **WHEN** fewer than 90 frames have elapsed since a level's `"LEVEL {n}"` banner appeared and the player holds movement or fire inputs
- **THEN** `"LEVEL {n}"` remains visible, the player tank does not move or fire, the invader formation does not step, no invader march notes trigger, and the Mystery UFO does not advance

#### Scenario: Banner clears and active gameplay begins after 90 frames
- **WHEN** the 90th frame of the pre-level display completes
- **THEN** `"LEVEL {n}"` is removed from the screen (restoring underlying playfield visibility) and normal player control, invader stepping, march audio, and UFO spawning begin on the following frame

#### Scenario: Player aborts to Title Screen during pre-level countdown
- **WHEN** the player presses Escape while `"LEVEL {n}"` is displayed
- **THEN** the pre-level countdown cancels cleanly and the screen transitions to the Title Screen with no leftover level banner text or foreground tile attributes
