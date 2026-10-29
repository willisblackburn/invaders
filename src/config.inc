; ==============================================================================
; src/config.inc - Shared Logical Playfield & Game Tuning Constants
; ==============================================================================

; --- Logical Playfield Dimensions ---
LOGICAL_WIDTH       = 320       ; Active playfield logical width (pixels)
LOGICAL_HEIGHT      = 200       ; Active playfield logical height (pixels)

; --- Shared Tile & Sprite Pattern Equates ---
TILE_SPACE          = $20
TILE_MINI_TANK      = $10
TILE_ICON_SQUID     = $11
TILE_ICON_CRAB      = $12
TILE_ICON_OCTO      = $13
TILE_ICON_UFO       = $14
TILE_FLOOR_LINE     = $15

TILE_TANK_TL        = 128
TILE_TANK_TR        = 129
TILE_TANK_BL        = 130
TILE_TANK_BR        = 131

TILE_UFO_TL         = 132
TILE_UFO_TR         = 133
TILE_UFO_BL         = 134
TILE_UFO_BR         = 135

TILE_PLAYER_MISSILE   = 136
TILE_INV_MISSILE_BASE = 137     ; 137..139: Rolling, 140..142: Plunger, 143..145: Squiggly

; --- Game Tuning & Rules ---
INITIAL_LIVES       = 3         ; 3 starting tanks
BONUS_LIFE_SCORE    = 1500      ; 1,500 points awards extra tank
INVADERS_TOTAL      = 55        ; 11 cols x 5 rows
INVADERS_ROWS       = 5
INVADERS_COLS       = 11
INVADER_STEP_PX     = 3         ; 3 logical pixels per step
INVADER_DROP_PX     = 8         ; 8 logical pixels drop on edge bounce
WAVE_DROP_PX        = 8         ; Each wave starts 8px lower
MAX_WAVE_DROPS      = 5         ; Wraps after 5 waves

; --- Point Awards ---
SCORE_SQUID         = 30        ; Top row (Row 0)
SCORE_CRAB          = 20        ; Middle rows (Rows 1-2)
SCORE_OCTOPUS       = 10        ; Bottom rows (Rows 3-4)

; --- Movement Boundaries (Logical X) ---
TANK_MIN_X          = 16        ; Left edge stop
TANK_MAX_X          = 288       ; Right edge stop (288 + 16 = 304)
INVADER_MIN_X       = 16        ; Left edge stop (16..27, 16px from left border)
INVADER_MAX_X       = 292       ; Right edge stop (292..303, 16px from right border)
TANK_SPEED          = 2         ; Logical pixels per frame
MISSILE_PLAYER_SPD  = 4         ; Pixels up per frame
MISSILE_INV_SPD     = 2         ; Pixels down per frame

; --- Playfield Vertical Bands (Logical Y) ---
TANK_LOGICAL_Y      = 184
UFO_LOGICAL_Y       = 12
SHIELD_TOP_Y        = 144
SHIELD_BOTTOM_Y     = 175
