# Spec Delta: player-destruction-flow

## ADDED Requirements

### Requirement: Alternating player turn transition after tank explosion
In 2-player mode, when the active player's 70-tick tank explosion completes (`player_die_timer == 0`), the game SHALL switch to the other player if they have at least 1 remaining life—saving the outgoing state, restoring the incoming player's playfield and HUD, and displaying the 90-frame turn banner—or respawn the current player directly if the opponent has 0 lives remaining.

#### Scenario: Player 1 loses a life while Player 2 still has lives
- **WHEN** Player 1's tank explosion finishes in 2-player mode and Player 2 has at least 1 life remaining
- **THEN** Player 1's state is saved, Player 2 becomes active with their saved playfield and HUD restored, and the 90-frame turn banner appears

#### Scenario: Remaining player continues solo after opponent is eliminated
- **WHEN** Player 1's tank explosion finishes in 2-player mode while Player 1 still has lives and Player 2 has 0 lives remaining
- **THEN** Player 1 remains active and respawns directly on their current playfield without switching to Player 2

## MODIFIED Requirements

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
