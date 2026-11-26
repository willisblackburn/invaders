# player-destruction-flow Specification

## Purpose

Defines gameplay state, playfield freeze behavior, projectile and UFO cleanup, HUD life updates, and respawn or Game Over transitions during the player tank destruction sequence.

## Requirements

### Requirement: Playfield freeze during tank explosion
While the player's tank is exploding (`player_die_timer > 0`), the game SHALL stop invader formation stepping, invader march audio triggers, missile movement and spawning, and Mystery UFO spawning or flight while continuing to advance the tank explosion animation, audio envelopes, and starfield twinkle.

#### Scenario: Invaders and march pause while tank explodes
- **WHEN** `player_die_timer` is non-zero during active gameplay
- **THEN** living invaders hold their current coordinates and animation frame, no new invader march notes are triggered, and `player_die_timer` decrements once per 60 Hz frame

### Requirement: Active projectile and UFO cleanup on tank destruction
At the moment the player's tank is destroyed, the game SHALL clear all in-flight player and invader missiles, despawn and silence any active Mystery UFO, and cancel any active UFO particle burst or score popup so the tank explosion plays on an uncluttered playfield.

#### Scenario: Tank hit while alien missiles and UFO are active
- **WHEN** an invader missile hits the player's tank while other invader missiles and a Mystery UFO are in flight
- **THEN** all missile slots and `ufo_active` become `0`, their sprites hide, UFO warble audio stops cleanly, and only the tank's 4-sprite explosion burst animates

### Requirement: Immediate HUD life counter update on tank hit
When an invader missile destroys the player's tank, the game SHALL decrement `player_lives` (if non-zero) and immediately refresh the Layer 0 reserve-tank HUD display on the same frame rather than waiting until respawn.

#### Scenario: Player loses one of three starting lives
- **WHEN** the player begins with 3 lives and an invader missile hits the tank
- **THEN** `player_lives` becomes `2` and the bottom HUD row updates immediately as the 70-tick tank explosion begins

### Requirement: Tank explosion before Game Over on final life or infiltration
When a player loses their final life to a missile or when living invaders infiltrate tank altitude (`Y >= 184`), the game SHALL play out the full 70-tick tank explosion sequence with gameplay frozen before transitioning to the other player's turn (in 2-player mode, if the other player has remaining lives) or to Initials Entry / Game Over (when no player has lives remaining).

#### Scenario: Final tank destroyed by missile
- **WHEN** `player_lives` reaches `0` upon an invader missile hit in 1-player mode
- **THEN** the 70-tick tank particle burst plays to completion before `game_state` transitions to State 2 (Initials) or State 3 (Game Over)

#### Scenario: Final tank destroyed by missile in 2-player mode while opponent remains alive
- **WHEN** Player 1's `player_lives` reaches `0` upon an invader missile hit in 2-player mode while Player 2 still has lives
- **THEN** the 70-tick tank particle burst plays to completion before switching to Player 2's turn

#### Scenario: Invader formation reaches tank altitude
- **WHEN** a living invader steps down to `Y >= 184`
- **THEN** the active player's `player_lives` is set to `0`, the player tank destruction burst and explosion sound trigger at the tank's current position, and the turn switch or Game Over / Initials transition waits until `player_die_timer` reaches `0`

### Requirement: Alternating player turn transition after tank explosion
In 2-player mode, when the active player's 70-tick tank explosion completes (`player_die_timer == 0`), the game SHALL switch to the other player if they have at least 1 remaining life—saving the outgoing state, restoring the incoming player's playfield and HUD, and displaying the 90-frame turn banner—or respawn the current player directly if the opponent has 0 lives remaining.

#### Scenario: Player 1 loses a life while Player 2 still has lives
- **WHEN** Player 1's tank explosion finishes in 2-player mode and Player 2 has at least 1 life remaining
- **THEN** Player 1's state is saved, Player 2 becomes active with their saved playfield and HUD restored, and the 90-frame turn banner appears

#### Scenario: Remaining player continues solo after opponent is eliminated
- **WHEN** Player 1's tank explosion finishes in 2-player mode while Player 1 still has lives and Player 2 has 0 lives remaining
- **THEN** Player 1 remains active and respawns directly on their current playfield without switching to Player 2
