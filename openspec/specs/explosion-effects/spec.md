# explosion-effects Specification

## Purpose

Defines the visual particle-burst explosion animations, mystery UFO score popup behavior, and audio synthesis effects for UFO and player tank destruction across both VC83 and AC6502 platforms.

## Requirements

### Requirement: Multi-sprite particle burst on UFO destruction
When the player's missile hits an active Mystery UFO, the game SHALL trigger a 4-sprite (`16x16`) particle-burst explosion centered at the UFO's impact coordinates that expands outward and downward across multiple sprite animation frames while active gameplay continues.

#### Scenario: UFO hit near playfield center
- **WHEN** the player's missile collides with an active UFO near the horizontal center of the playfield
- **THEN** the UFO sprite hides and 4 `16x16` explosion sprites animate from an initial central flash into outward- and downward-moving spark clusters until their burst timer expires

#### Scenario: UFO hit near horizontal screen edge
- **WHEN** an explosion particle sprite's logical X coordinate moves below `0` or above `304`
- **THEN** that individual particle terminates and hides immediately without wrapping across the opposite screen border

### Requirement: Multi-sprite particle burst on player tank destruction
When the player's tank is destroyed, the game SHALL trigger a 4-sprite (`16x16`) particle-burst explosion at the tank's position that launches hull fragments and fire sparks upward and outward along ballistic arcs before fading out within the tank destruction delay.

#### Scenario: Player tank hit by invader missile
- **WHEN** an active invader missile collides with a living player tank
- **THEN** the intact tank sprite hides and 4 `16x16` explosion sprites animate from a hull-rupture flash into upward-arcing fragments that clamp at ground altitude (`Y = 184`) and clear before respawn

### Requirement: Mystery UFO score popup display
When the Mystery UFO is destroyed by a player missile, the game SHALL display the awarded point value (`50`, `100`, `150`, or `300`) near the UFO's horizontal impact position on the HUD text layer for a timed duration and then erase it.

#### Scenario: UFO awards 300 points
- **WHEN** the player destroys the UFO on a frame that selects the `300`-point entry from the mystery score table
- **THEN** `"300"` is rendered on Layer 0 Row 2 near the clamped hit column without corrupting Row 1 score digits and is cleared to spaces once `ufo_score_timer` reaches zero

#### Scenario: Gameplay exits or resets while popup is visible
- **WHEN** the player's tank is destroyed, the wave advances, Game Over triggers, or the player exits to the Title screen before `ufo_score_timer` expires
- **THEN** `ufo_score_timer` resets to zero and the score popup text is cleared

### Requirement: Clean UFO warble stop without timbre transient
When the continuous Mystery UFO warble sound effect stops without an explosion (such as flying offscreen or leaving gameplay), the audio driver SHALL silence the UFO voice cleanly without producing an audible timbre-switch transient.

#### Scenario: UFO exits playfield border
- **WHEN** an active UFO reaches the left or right offscreen boundary and despawns
- **THEN** the UFO voice output is muted before any shared timbre registers are restored to the invader march patch

### Requirement: Dedicated UFO explosion sound effect
When the Mystery UFO is destroyed by a player missile, the audio driver SHALL play a dedicated UFO explosion effect combining a descending UFO warble spiral with an explosion noise blast that is longer and deeper than a standard invader hit.

#### Scenario: Player shoots active UFO
- **WHEN** `collision_player_missile_vs_ufo` confirms a hit on the UFO
- **THEN** the platform audio driver triggers the descending UFO spiral and sustained explosion blast across its UFO and explosion voices, restoring normal invader march audio capability once the spiral completes
