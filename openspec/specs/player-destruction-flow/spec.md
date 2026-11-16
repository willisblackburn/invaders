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
When the player loses their final life to a missile or when living invaders infiltrate tank altitude (`Y >= 184`), the game SHALL play out the full 70-tick tank explosion sequence with gameplay frozen before transitioning to Initials Entry or Game Over.

#### Scenario: Final tank destroyed by missile
- **WHEN** `player_lives` reaches `0` upon an invader missile hit
- **THEN** the 70-tick tank particle burst plays to completion before `game_state` transitions to State 2 (Initials) or State 3 (Game Over)

#### Scenario: Invader formation reaches tank altitude
- **WHEN** a living invader steps down to `Y >= 184`
- **THEN** `player_lives` is set to `0`, the player tank destruction burst and explosion sound trigger at the tank's current position, and Game Over / Initials transition waits until `player_die_timer` reaches `0`
