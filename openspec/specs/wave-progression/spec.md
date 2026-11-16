# wave-progression Specification

## Purpose

Defines monotonic level numbering, invader formation starting altitude progression down to the shield boundary, and post-clamp invader firing rate scaling across levels.

## Requirements

### Requirement: Monotonic level numbering
The game SHALL start each new game at Level 1 and increment the level number monotonically by 1 upon clearing all 55 invaders in a wave without wrapping back to an earlier level.

#### Scenario: Starting a new game resets to Level 1
- **WHEN** a new game begins after a previous game reached a higher level
- **THEN** the level number resets to `1`

#### Scenario: Advancing past five cleared waves
- **WHEN** the player clears Level 5 and advances through Level 6, Level 7, and beyond
- **THEN** the level number increments sequentially (`6`, `7`, `8`, ...) without resetting to `1`

### Requirement: Clamped invader starting altitude above shields
At the start of Level 1, the invader formation SHALL spawn at top-row `Y = 36`, and on each successive level SHALL spawn 8 pixels lower until reaching top-row `Y = 76` on Level 6 (placing the bottom invader row at `Y = 140..147`, 4 pixels above the visible shield bunkers at `Y = 152`), where the starting altitude SHALL remain clamped for Level 7 and all subsequent levels.

#### Scenario: Invaders descend 8 pixels per level from Level 1 through Level 6
- **WHEN** the player begins Levels 1, 2, 3, 4, 5, and 6 in sequence
- **THEN** the invader formation top-row starting Y coordinate is `36`, `44`, `52`, `60`, `68`, and `76` respectively, and at `Y = 76` the lowest invader row spawns just above the shields without triggering immediate shield contact erosion

#### Scenario: Invader starting altitude stays just above shields after Level 6
- **WHEN** the player advances to Level 7, Level 8, or any higher level
- **THEN** the invader formation top-row starting Y coordinate remains `76` and does not wrap back to `36` or spawn overlapping the shields

### Requirement: Post-clamp invader firing rate progression
Through Level 6 (while starting altitude is still descending), invaders SHALL fire at the baseline reload rate; starting on Level 7 (after reaching the lowest starting altitude), the invader firing rate SHALL increase on each successive level by shortening missile reload delays until reaching the cross-platform maximum of 3 concurrent invader missiles supported by VC83 and AC6502 hardware sprites.

#### Scenario: Levels 1 through 6 maintain baseline firing rate
- **WHEN** gameplay runs on any level from Level 1 through Level 6 with the same count of living invaders
- **THEN** invader missile reload intervals match the baseline firing schedule

#### Scenario: Levels 7 and above fire progressively faster each level
- **WHEN** gameplay advances from Level 6 to Level 7, Level 8, and subsequent levels with the same count of living invaders
- **THEN** invader missile reload delays decrease with each level until reaching minimum reload delay

#### Scenario: Maximum firing rate saturates up to 3 concurrent invader missiles
- **WHEN** gameplay reaches the maximum firing rate tier on high levels while living invader columns remain
- **THEN** invaders spawn new missiles as soon as a missile slot opens while never exceeding 3 concurrent invader missiles on either VC83 or AC6502
